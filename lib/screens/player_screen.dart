import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/launcher.dart';

/// True when [url] points straight at a video file or stream that
/// video_player (ExoPlayer) can play: MP4, WebM, MKV, MOV, HLS, DASH.
bool isDirectVideoUrl(String url) {
  final path = (Uri.tryParse(url)?.path ?? '').toLowerCase();
  const exts = ['.mp4', '.m4v', '.webm', '.mkv', '.mov', '.m3u8', '.mpd'];
  return exts.any(path.endsWith);
}

/// Plays a server link inside the app:
///  - direct video links -> native player (chewie)
///  - anything else (embed pages) -> WebView
class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key, required this.url, this.title});

  final String url;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return isDirectVideoUrl(url)
        ? _DirectPlayer(url: url, title: title)
        : _EmbedPlayer(url: url, title: title);
  }
}

AppBar _appBar(BuildContext context, String? title, String url,
    {List<Widget> extra = const []}) {
  return AppBar(
    title: Text(title ?? 'المشغّل', maxLines: 1, overflow: TextOverflow.ellipsis),
    actions: [
      ...extra,
      IconButton(
        tooltip: 'فتح في تطبيق خارجي',
        icon: const Icon(Icons.open_in_new),
        onPressed: () => openExternal(context, url),
      ),
    ],
  );
}

class _PlayerError extends StatelessWidget {
  const _PlayerError({required this.url, required this.message, this.onRetry});

  final String url;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              children: [
                if (onRetry != null)
                  FilledButton.tonal(
                    onPressed: onRetry,
                    child: const Text('إعادة المحاولة'),
                  ),
                OutlinedButton(
                  onPressed: () => openExternal(context, url),
                  child: const Text('فتح في تطبيق خارجي'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- direct

class _DirectPlayer extends StatefulWidget {
  const _DirectPlayer({required this.url, this.title});

  final String url;
  final String? title;

  @override
  State<_DirectPlayer> createState() => _DirectPlayerState();
}

class _DirectPlayerState extends State<_DirectPlayer> {
  VideoPlayerController? _video;
  ChewieController? _chewie;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final video = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      _video = video;
      await video.initialize();
      if (!mounted) return;
      setState(() {
        _chewie = ChewieController(
          videoPlayerController: video,
          autoPlay: true,
          allowFullScreen: true,
          allowMuting: true,
          aspectRatio: video.value.aspectRatio > 0
              ? video.value.aspectRatio
              : 16 / 9,
          deviceOrientationsAfterFullScreen: const [
            DeviceOrientation.portraitUp,
          ],
          errorBuilder: (context, message) =>
              _PlayerError(url: widget.url, message: 'تعذّر تشغيل الفيديو'),
        );
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _retry() {
    _chewie?.dispose();
    _video?.dispose();
    setState(() {
      _chewie = null;
      _video = null;
      _failed = false;
    });
    _init();
  }

  @override
  void dispose() {
    _chewie?.dispose();
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chewie = _chewie;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _appBar(context, widget.title, widget.url),
      body: _failed
          ? _PlayerError(
              url: widget.url,
              message: 'تعذّر تحميل الفيديو. قد يكون الرابط منتهيًا أو غير مدعوم.',
              onRetry: _retry,
            )
          : chewie == null
              ? const Center(child: CircularProgressIndicator())
              : Center(child: Chewie(controller: chewie)),
    );
  }
}

// ---------------------------------------------------------------- embed

class _EmbedPlayer extends StatefulWidget {
  const _EmbedPlayer({required this.url, this.title});

  final String url;
  final String? title;

  @override
  State<_EmbedPlayer> createState() => _EmbedPlayerState();
}

class _EmbedPlayerState extends State<_EmbedPlayer> {
  WebViewController? _controller;
  int _progress = 0;
  bool _landscape = false;

  // Compares the last two host labels, so cdn.example.com and
  // www.example.com count as the same site.
  static String _site(String host) {
    final parts = host.split('.');
    return parts.length <= 2 ? host : parts.sublist(parts.length - 2).join('.');
  }

  @override
  void initState() {
    super.initState();
    final uri = Uri.tryParse(widget.url);
    if (uri == null || !uri.hasScheme) return;
    final site = _site(uri.host);
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        // Block main-frame jumps to other sites (ad popups / redirects).
        onNavigationRequest: (req) {
          final host = Uri.tryParse(req.url)?.host ?? '';
          if (req.isMainFrame && _site(host) != site) {
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ))
      ..loadRequest(uri);
  }

  void _toggleLandscape() {
    setState(() => _landscape = !_landscape);
    SystemChrome.setPreferredOrientations(
      _landscape
          ? const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : DeviceOrientation.values,
    );
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _appBar(
        context,
        widget.title,
        widget.url,
        extra: [
          IconButton(
            tooltip: 'تدوير الشاشة',
            icon: const Icon(Icons.screen_rotation),
            onPressed: _toggleLandscape,
          ),
          IconButton(
            tooltip: 'إعادة التحميل',
            icon: const Icon(Icons.refresh),
            onPressed: () => controller?.reload(),
          ),
        ],
      ),
      body: controller == null
          ? _PlayerError(url: widget.url, message: 'رابط غير صالح')
          : Stack(
              children: [
                WebViewWidget(controller: controller),
                if (_progress < 100)
                  LinearProgressIndicator(value: _progress / 100),
              ],
            ),
    );
  }
}
