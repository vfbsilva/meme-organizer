import 'dart:convert';

class Meme {
  final String id;
  final String imagePath;
  final String caption;
  final List<String> tags;
  final DateTime createdAt;
  final bool favorite;
  final int? manualOrder;

  const Meme({
    required this.id,
    required this.imagePath,
    this.caption = '',
    this.tags = const [],
    required this.createdAt,
    this.favorite = false,
    this.manualOrder,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'imagePath': imagePath,
        'caption': caption,
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
        'favorite': favorite,
        'manualOrder': manualOrder,
      };

  factory Meme.fromJson(Map<String, dynamic> json) => Meme(
        id: json['id'] as String,
        imagePath: json['imagePath'] as String,
        caption: json['caption'] as String? ?? '',
        tags: (json['tags'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            [],
        createdAt: DateTime.parse(json['createdAt'] as String),
        favorite: json['favorite'] as bool? ?? false,
        manualOrder: json['manualOrder'] as int?,
      );

  Meme copyWith({
    String? caption,
    List<String>? tags,
    bool? favorite,
    int? manualOrder,
  }) =>
      Meme(
        id: id,
        imagePath: imagePath,
        caption: caption ?? this.caption,
        tags: tags ?? this.tags,
        createdAt: createdAt,
        favorite: favorite ?? this.favorite,
        manualOrder: manualOrder ?? this.manualOrder,
      );

  static String encodeList(List<Meme> memes) =>
      jsonEncode(memes.map((m) => m.toJson()).toList());

  static List<Meme> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => Meme.fromJson(e as Map<String, dynamic>)).toList();
  }
}
