import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/api_service.dart';
import '../data/models.dart';
import '../providers/providers.dart';
import '../widgets/server_tile.dart';
import '../widgets/work_card.dart';
import 'episode_screen.dart';

class DetailsScreen extends ConsumerStatefulWidget {
  const DetailsScreen({super.key, required this.id, this.kind});

  final int id;

  /// 'movie', 'series', or null to try both (a movie and a series can share an ID).
  final String? kind;

  @override
  ConsumerState<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends ConsumerState<DetailsScreen> {
  int _selected = 0;

  Future<void> _open(String url) async {
    var ok = false;
    try {
      final uri = Uri.tryParse(url);
      ok = uri != null &&
          await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تعذّر فتح الرابط')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final arg = (widget.id, widget.kind);
    final async = ref.watch(workDetailsProvider(arg));

    return Scaffold(
      appBar: AppBar(title: const Text('التفاصيل')),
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
                  onPressed: () => ref.invalidate(workDetailsProvider(arg)),
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          ),
        ),
        data: _buildContent,
      ),
    );
  }

  Widget _buildContent(List<Work> works) {
    final theme = Theme.of(context);
    final w = works[_selected.clamp(0, works.length - 1)];
    final trailer = w.trailer;
    final description = w.description;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (works.length > 1) ...[
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < works.length; i++)
                ChoiceChip(
                  label: Text('${works[i].typeLabel} - ${works[i].title}'),
                  selected: works[i] == w,
                  onSelected: (_) => setState(() => _selected = i),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        if (w.poster != null)
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 170,
                height: 250,
                child: PosterImage(url: w.poster),
              ),
            ),
          ),
        const SizedBox(height: 16),
        Text(
          w.title,
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(label: Text(w.typeLabel)),
            if (w.year != null) Chip(label: Text(w.year!)),
            if (w.rating != null)
              Chip(label: Text('★ ${w.rating!.toStringAsFixed(1)}')),
            if (w.runtime != null) Chip(label: Text('${w.runtime} د')),
          ],
        ),
        if (w.genres.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(w.genres.join(' • '), style: theme.textTheme.bodyMedium),
        ],
        if (description != null) ...[
          const SizedBox(height: 16),
          Text(description, style: theme.textTheme.bodyLarge),
        ],
        if (trailer != null) ...[
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => _open(trailer),
              icon: const Icon(Icons.play_circle_outline),
              label: const Text('مشاهدة التريلر'),
            ),
          ),
        ],
        const SizedBox(height: 24),
        if (w.isMovie)
          ..._servers(w.servers, w.title)
        else
          ..._seasons(w.seasons),
      ],
    );
  }

  List<Widget> _servers(List<ServerLink> servers, String title) {
    return [
      Text('السيرفرات (${servers.length})',
          style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      if (servers.isEmpty) const Text('لا توجد سيرفرات'),
      for (final s in servers) ServerTile(server: s, title: title),
    ];
  }

  List<Widget> _seasons(List<Season> seasons) {
    return [
      Text('المواسم (${seasons.length})',
          style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      if (seasons.isEmpty) const Text('لا توجد مواسم'),
      for (final s in seasons)
        Card(
          child: ExpansionTile(
            title: Text(s.name),
            subtitle: Text('${s.episodesCount} حلقة'),
            children: [
              for (var i = 0; i < s.episodes.length; i++)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.play_arrow_outlined),
                  title: Text(s.episodes[i].label),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => EpisodeScreen(
                        episodeId: s.episodes[i].id,
                        episodes: s.episodes,
                        index: i,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
    ];
  }
}
