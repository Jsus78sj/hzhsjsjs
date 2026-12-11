import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api_service.dart';
import '../data/models.dart';
import '../providers/providers.dart';
import '../widgets/server_tile.dart';

/// Shows one episode and its servers.
///
/// When opened from a season, pass [episodes] and [index] to enable the
/// previous / next buttons. When opened by a bare ID, leave them out.
class EpisodeScreen extends ConsumerStatefulWidget {
  const EpisodeScreen({
    super.key,
    required this.episodeId,
    this.episodes = const [],
    this.index,
  });

  final int episodeId;
  final List<Episode> episodes;
  final int? index;

  @override
  ConsumerState<EpisodeScreen> createState() => _EpisodeScreenState();
}

class _EpisodeScreenState extends ConsumerState<EpisodeScreen> {
  late int _id = widget.episodeId;
  late int? _index = widget.index;

  void _go(int newIndex) {
    setState(() {
      _index = newIndex;
      _id = widget.episodes[newIndex].id;
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(episodeProvider(_id));
    final index = _index;
    final hasNav = index != null && widget.episodes.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('الحلقة')),
      bottomNavigationBar: hasNav
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: index! > 0 ? () => _go(index - 1) : null,
                        icon: const Icon(Icons.skip_previous),
                        label: const Text('السابقة'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: index! < widget.episodes.length - 1
                            ? () => _go(index + 1)
                            : null,
                        icon: const Icon(Icons.skip_next),
                        label: const Text('التالية'),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48),
                const SizedBox(height: 12),
                Text(e is ApiException ? e.message : '$e',
                    textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton.tonal(
                  onPressed: () => ref.invalidate(episodeProvider(_id)),
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          ),
        ),
        data: (ep) {
          final theme = Theme.of(context);
          final season = ep.season;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                ep.label.isEmpty ? 'حلقة ${ep.id}' : ep.label,
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (season != null) Chip(label: Text('الموسم $season')),
                  Chip(label: Text('المعرّف ${ep.id}')),
                ],
              ),
              const SizedBox(height: 24),
              Text('السيرفرات (${ep.servers.length})',
                  style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              if (ep.servers.isEmpty) const Text('لا توجد سيرفرات'),
              for (final s in ep.servers)
                ServerTile(
                  server: s,
                  title: ep.label.isEmpty ? null : ep.label,
                ),
            ],
          );
        },
      ),
    );
  }
}
