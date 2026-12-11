#!/usr/bin/env python3
"""Build the DFKZ Finder release APK in one command.

    python tools/build_apk.py --key YOUR_ARABY_KEY      (or set env ARABY_KEY)

What it does, in order:
  1. creates the android/ folder if it is missing (flutter create), keeping lib/ and pubspec.yaml
  2. patches AndroidManifest.xml  (INTERNET permission, cleartext traffic, app name)
  3. patches the app Gradle file  (release signing from android/key.properties)
  4. creates a release keystore if none exists (needs `keytool`, bundled with the JDK / Android Studio)
  5. generates launcher icons + splash screen
  6. flutter build apk --release --split-per-abi

Every patch is idempotent: running the script again changes nothing twice.
Requirements: Flutter on PATH, Android SDK (Android Studio), JDK 17.
"""
import argparse
import base64
import os
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP_NAME = "DFKZ Finder"
ORG = "com.dfkz"
PROJECT = "dfkz_finder"
MARK = "dfkz-signing"

# ---------------------------------------------------------------- patches (pure functions)


def patch_manifest(xml: str) -> str:
    if "android.permission.INTERNET" not in xml:
        xml = xml.replace(
            "<application",
            '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
            1,
        )
    m = re.search(r"<application\b[^>]*>", xml)
    if not m:
        raise SystemExit("AndroidManifest.xml has no <application> tag")
    tag = new = m.group(0)
    if "usesCleartextTraffic" not in new:
        new = new.replace("<application", '<application\n        android:usesCleartextTraffic="true"', 1)
    new = re.sub(r'android:label="[^"]*"', f'android:label="{APP_NAME}"', new)
    return xml.replace(tag, new, 1)


KTS_KEYSTORE = f"""// {MARK}
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {{
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}}

"""

KTS_SIGNING = """    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }
"""

GROOVY_KEYSTORE = f"""// {MARK}
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {{
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}}

"""

GROOVY_SIGNING = """    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            release {
                keyAlias keystoreProperties['keyAlias']
                keyPassword keystoreProperties['keyPassword']
                storeFile file(keystoreProperties['storeFile'])
                storePassword keystoreProperties['storePassword']
            }
        }
    }
"""


def patch_gradle(text: str, kts: bool) -> str:
    if MARK in text:
        return text
    block = re.search(r"^android\s*\{[ \t]*\n", text, re.M)
    if not block:
        raise SystemExit("could not find the `android {` block in the Gradle file")

    if kts:
        keystore, signing = KTS_KEYSTORE, KTS_SIGNING
        text = "import java.io.FileInputStream\nimport java.util.Properties\n\n" + text
        block = re.search(r"^android\s*\{[ \t]*\n", text, re.M)
        old = r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)'
        new = ('signingConfig = if (keystorePropertiesFile.exists()) '
               'signingConfigs.getByName("release") else signingConfigs.getByName("debug")')
    else:
        keystore, signing = GROOVY_KEYSTORE, GROOVY_SIGNING
        old = r"signingConfig\s+signingConfigs\.debug"
        new = "signingConfig keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug"

    # keystore loading goes before `android {`, the signingConfigs block right after it
    text = text[: block.start()] + keystore + text[block.start():]
    block = re.search(r"^android\s*\{[ \t]*\n", text, re.M)
    text = text[: block.end()] + signing + text[block.end():]

    text, n = re.subn(old, new, text, count=1)
    if n == 0:
        print("warning: release signingConfig line not found; the APK will use the default signing")
    return text


# ---------------------------------------------------------------- helpers


def run(cmd, secret=None):
    shown = " ".join(str(c) for c in cmd)
    if secret:
        shown = shown.replace(secret, "***")
    print(f"\n$ {shown}", flush=True)
    subprocess.run([str(c) for c in cmd], cwd=ROOT, check=True)


def find_keytool():
    k = shutil.which("keytool")
    if k:
        return k
    home = os.getenv("JAVA_HOME")
    if home:
        for name in ("keytool", "keytool.exe"):
            p = Path(home) / "bin" / name
            if p.exists():
                return str(p)
    return None


def ensure_android(flutter):
    if (ROOT / "android").exists():
        return
    backup = Path(tempfile.mkdtemp())
    keep = ["lib", "pubspec.yaml", "README.md"]
    for name in keep:
        src = ROOT / name
        if src.is_dir():
            shutil.copytree(src, backup / name)
        elif src.exists():
            shutil.copy2(src, backup / name)
    run([flutter, "create", "--project-name", PROJECT, "--org", ORG, "--platforms", "android", "."])
    # flutter create may rewrite these; put our versions back
    shutil.rmtree(ROOT / "lib", ignore_errors=True)
    shutil.copytree(backup / "lib", ROOT / "lib")
    for name in ("pubspec.yaml", "README.md"):
        if (backup / name).exists():
            shutil.copy2(backup / name, ROOT / name)
    (ROOT / "test" / "widget_test.dart").unlink(missing_ok=True)


def patch_android():
    manifest = ROOT / "android/app/src/main/AndroidManifest.xml"
    manifest.write_text(patch_manifest(manifest.read_text(encoding="utf-8")), encoding="utf-8")
    for name, kts in (("build.gradle.kts", True), ("build.gradle", False)):
        f = ROOT / "android/app" / name
        if f.exists():
            f.write_text(patch_gradle(f.read_text(encoding="utf-8"), kts), encoding="utf-8")
            return
    raise SystemExit("android/app/build.gradle(.kts) not found")


def ensure_signing(ci):
    props = ROOT / "android/key.properties"
    jks = ROOT / "android/app/dfkz-release.jks"
    if props.exists():
        print("signing: using existing android/key.properties")
        return
    if ci:
        b64 = os.getenv("KEYSTORE_BASE64")
        if not b64:
            print("signing: no KEYSTORE_BASE64 secret, the APK will be debug-signed")
            return
        jks.write_bytes(base64.b64decode(b64))
        props.write_text(
            f"storePassword={os.environ['KEYSTORE_PASSWORD']}\n"
            f"keyPassword={os.environ.get('KEY_PASSWORD', os.environ['KEYSTORE_PASSWORD'])}\n"
            f"keyAlias={os.environ.get('KEY_ALIAS', 'dfkz')}\n"
            "storeFile=dfkz-release.jks\n"
        )
        print("signing: keystore restored from secrets")
        return
    keytool = find_keytool()
    if not keytool:
        print("signing: `keytool` not found (install a JDK or set JAVA_HOME); the APK will be debug-signed")
        return
    pw = secrets.token_urlsafe(18)
    run([keytool, "-genkeypair", "-v", "-keystore", jks, "-alias", "dfkz", "-keyalg", "RSA",
         "-keysize", "2048", "-validity", "10000", "-storepass", pw, "-keypass", pw,
         "-dname", "CN=DFKZ Finder, O=DFKZ"], secret=pw)
    props.write_text(f"storePassword={pw}\nkeyPassword={pw}\nkeyAlias=dfkz\nstoreFile=dfkz-release.jks\n")
    print("\nIMPORTANT: back up android/app/dfkz-release.jks and android/key.properties.")
    print("Without them you can never publish an update that installs over this app.")


# ---------------------------------------------------------------- main


def main():
    ap = argparse.ArgumentParser(description="Build the DFKZ Finder release APK")
    ap.add_argument("--key", default=os.getenv("ARABY_KEY"), help="API key (or env ARABY_KEY)")
    ap.add_argument("--ci", action="store_true", help="non-interactive mode (GitHub Actions)")
    ap.add_argument("--no-icons", action="store_true", help="skip icon + splash generation")
    ap.add_argument("--single-apk", action="store_true", help="one fat APK instead of per-ABI APKs")
    a = ap.parse_args()

    if not a.key:
        sys.exit("API key missing: pass --key KEY or set the ARABY_KEY environment variable")
    flutter = shutil.which("flutter")
    if not flutter:
        sys.exit("`flutter` is not on PATH. Install Flutter first: https://docs.flutter.dev/get-started/install")

    ensure_android(flutter)
    patch_android()
    ensure_signing(a.ci)
    run([flutter, "pub", "get"])
    if not a.no_icons:
        for cmd in (["flutter_launcher_icons"], ["flutter_native_splash:create"]):
            try:
                run([flutter, "pub", "run", *cmd])
            except subprocess.CalledProcessError:
                print(f"warning: {cmd[0]} failed, continuing with default icon/splash")

    build = [flutter, "build", "apk", "--release", f"--dart-define=ARABY_KEY={a.key}"]
    if not a.single_apk:
        build.append("--split-per-abi")
    run(build, secret=a.key)

    out = ROOT / "build/app/outputs/flutter-apk"
    apks = sorted(out.glob("*.apk"))
    print("\nDone. APK files:")
    for p in apks:
        print(f"  {p}  ({p.stat().st_size / 1e6:.1f} MB)")
    print("Most phones: app-arm64-v8a-release.apk")


if __name__ == "__main__":
    main()
