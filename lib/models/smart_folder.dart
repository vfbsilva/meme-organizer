import 'dart:convert';

/// A saved filter: a folder that auto-updates as the collection changes.
/// Matches memes that have ALL the given tags (AND semantics), same as
/// the multi-tag filter in the feed.
class SmartFolder {
  final String id;
  final String name;
  final List<String> tags;
  final DateTime createdAt;

  const SmartFolder({
    required this.id,
    required this.name,
    required this.tags,
    required this.createdAt,
  });

  bool matches({required List<String> memeTags}) {
    if (tags.isEmpty) return true;
    return tags.every((t) => memeTags.contains(t));
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
      };

  factory SmartFolder.fromJson(Map<String, dynamic> json) => SmartFolder(
        id: json['id'] as String,
        name: json['name'] as String,
        tags: (json['tags'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            [],
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  static List<SmartFolder> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => SmartFolder.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static String encodeList(List<SmartFolder> folders) =>
      jsonEncode(folders.map((f) => f.toJson()).toList());
}
