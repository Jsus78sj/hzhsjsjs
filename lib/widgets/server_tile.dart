import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/launcher.dart';
import '../data/models.dart';
import '../screens/player_screen.dart';

/// One streaming server.
/// Tap = play inside the app, open icon = external app, long-press = copy link.
class ServerTile extends StatelessWidget {
  const ServerTile({super.key, required this.server, this.title});

  final ServerLink server;

  /// Shown in the player's app bar (work or episode title).
  final String? title;

  void _play(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(url: server.url, title: title),
      ),
    );
  }

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: server.url));
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تم نسخ الرابط')));
  }

  @override
  Widget build(BuildContext context) {
    final quality = server.quality;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.play_circle_outline),
        title: Text(server.name),
        subtitle: Text(
          server.url,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textDirection: TextDirection.ltr,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (quality != null) Chip(label: Text(quality)),
            IconButton(
              tooltip: 'فتح في تطبيق خارجي',
              icon: const Icon(Icons.open_in_new, size: 20),
              onPressed: () => openExternal(context, server.url),
            ),
          ],
        ),
        onTap: server.url.isEmpty ? null : () => _play(context),
        onLongPress: () => _copy(context),
      ),
    );
  }
}
