import 'archive.dart';

/// Local fallback entry for an in-progress archive.
class OnDeckEntry {
  /// Creates an On Deck entry.
  const OnDeckEntry({
    required this.archiveId,
    required this.title,
    required this.currentPage,
    required this.totalPages,
    required this.updatedAt,
  });

  /// Deserializes an entry from persisted JSON.
  factory OnDeckEntry.fromJson(Map<String, dynamic> json) {
    return OnDeckEntry(
      archiveId: json['archiveId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      currentPage: _parseInt(json['currentPage']) ?? 1,
      totalPages: _parseInt(json['totalPages']) ?? 1,
      updatedAt: _parseInt(json['updatedAt']) ?? 0,
    );
  }

  /// Creates an entry from an archive returned by LANraragi.
  factory OnDeckEntry.fromArchive(Archive archive) {
    final totalPages = archive.pageCount ?? 1;
    final currentPage = archive.progress?.clamp(1, totalPages) ?? 1;
    return OnDeckEntry(
      archiveId: archive.id,
      title: archive.title,
      currentPage: currentPage,
      totalPages: totalPages,
      updatedAt: archive.lastReadTime ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// Archive identifier.
  final String archiveId;

  /// Archive title.
  final String title;

  /// Last read page.
  final int currentPage;

  /// Total number of pages.
  final int totalPages;

  /// Last update timestamp in milliseconds.
  final int updatedAt;

  /// Returns whether the entry is already complete.
  bool get isCompleted => totalPages > 0 && currentPage >= totalPages;

  /// Serializes the entry for persistence.
  Map<String, dynamic> toJson() => {
        'archiveId': archiveId,
        'title': title,
        'currentPage': currentPage,
        'totalPages': totalPages,
        'updatedAt': updatedAt,
      };

  static int? _parseInt(Object? value) {
    if (value is int) {
      return value;
    }
    return int.tryParse(value?.toString() ?? '');
  }
}
