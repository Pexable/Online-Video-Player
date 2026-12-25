enum BookmarkStatus { active, expired, needsRelink }

class VideoBookmark {
  VideoBookmark({required this.id, required this.title, required this.pageUrl, this.thumbnailUrl,
      this.streamUrl, this.lastFetchedAt, this.status = BookmarkStatus.active, this.headers = const {}});
  final String id;
  String title, pageUrl;
  String? thumbnailUrl, streamUrl;
  DateTime? lastFetchedAt;
  BookmarkStatus status;
  Map<String, String> headers;

  Map<String, dynamic> toMap() => {
        'id': id, 'title': title, 'pageUrl': pageUrl, 'thumbnailUrl': thumbnailUrl,
        'streamUrl': streamUrl, 'lastFetchedAt': lastFetchedAt?.toIso8601String(),
        'status': status.name, 'headers': headers,
      };

  factory VideoBookmark.fromMap(Map m) => VideoBookmark(
        id: m['id'], title: m['title'], pageUrl: m['pageUrl'], thumbnailUrl: m['thumbnailUrl'],
        streamUrl: m['streamUrl'], lastFetchedAt: DateTime.tryParse(m['lastFetchedAt'] ?? ''),
        status: BookmarkStatus.values.byName(m['status'] ?? 'active'),
        headers: Map<String, String>.from(m['headers'] ?? {}),
      );
}
