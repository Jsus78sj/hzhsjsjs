// Data models mirroring the JSON returned by the DFKZ API.
// All parsing is defensive: missing or oddly-typed fields never throw.

String? _str(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

int? _int(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('$v');
}

double? _double(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse('$v');
}

List<String> _strList(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList() : const <String>[];

List<Map<String, dynamic>> _mapList(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : const <Map<String, dynamic>>[];

class ServerLink {
  const ServerLink({required this.name, required this.url, this.quality});

  final String name;
  final String url;
  final String? quality;

  factory ServerLink.fromJson(Map<String, dynamic> j) => ServerLink(
        name: _str(j['name']) ?? 'سيرفر',
        url: _str(j['url']) ?? '',
        quality: _str(j['quality']),
      );
}

class Episode {
  const Episode({
    required this.id,
    required this.label,
    this.season,
    this.servers = const [],
  });

  final int id;
  final String label;
  final int? season;
  final List<ServerLink> servers;

  factory Episode.fromJson(Map<String, dynamic> j) => Episode(
        id: _int(j['id']) ?? 0,
        label: _str(j['label']) ?? '',
        season: _int(j['season']),
        servers: _mapList(j['servers']).map(ServerLink.fromJson).toList(),
      );
}

class Season {
  const Season({
    required this.id,
    required this.name,
    required this.episodesCount,
    this.episodes = const [],
  });

  final int id;
  final String name;
  final int episodesCount;
  final List<Episode> episodes;

  factory Season.fromJson(Map<String, dynamic> j) {
    final episodes = _mapList(j['episodes']).map(Episode.fromJson).toList();
    return Season(
      id: _int(j['id']) ?? 0,
      name: _str(j['name']) ?? 'موسم',
      episodesCount: _int(j['episodes_count']) ?? episodes.length,
      episodes: episodes,
    );
  }
}

class Work {
  const Work({
    required this.id,
    required this.type,
    required this.title,
    this.year,
    this.rating,
    this.runtime,
    this.genres = const [],
    this.description,
    this.trailer,
    this.poster,
    this.servers = const [],
    this.seasons = const [],
  });

  final int id;

  /// 'movie' or 'series'
  final String type;
  final String title;
  final String? year;
  final double? rating;
  final int? runtime;
  final List<String> genres;
  final String? description;
  final String? trailer;
  final String? poster;
  final List<ServerLink> servers;
  final List<Season> seasons;

  bool get isMovie => type == 'movie';
  String get typeLabel => isMovie ? 'فيلم' : 'مسلسل';

  factory Work.fromJson(Map<String, dynamic> j) {
    final rating = j['rating'];
    // The poster field name is not documented in the original tool,
    // so a few likely keys are tried.
    String? poster;
    for (final k in const ['poster', 'image', 'poster_url', 'cover', 'thumbnail']) {
      poster = _str(j[k]);
      if (poster != null) break;
    }
    return Work(
      id: _int(j['id']) ?? 0,
      type: _str(j['type']) == 'movie' ? 'movie' : 'series',
      title: _str(j['title']) ?? '',
      year: _str(j['year']),
      rating: rating is Map ? _double(rating['tmdb']) : null,
      runtime: _int(j['runtime']),
      genres: _strList(j['genres']),
      description: _str(j['description']),
      trailer: _str(j['trailer']),
      poster: poster,
      servers: _mapList(j['servers']).map(ServerLink.fromJson).toList(),
      seasons: _mapList(j['seasons']).map(Season.fromJson).toList(),
    );
  }
}

class SearchPage {
  const SearchPage({required this.items, this.total});

  final List<Work> items;
  final int? total;
}
