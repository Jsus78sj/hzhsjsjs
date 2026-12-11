import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens [url] in an external app / browser, with a snackbar on failure.
Future<void> openExternal(BuildContext context, String url) async {
  var ok = false;
  try {
    final uri = Uri.tryParse(url);
    ok = uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تعذّر فتح الرابط')));
  }
}
