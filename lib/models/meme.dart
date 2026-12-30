import 'dart:convert';
import 'package:path/path.dart' as p;

class Meme {
  final String id;
  final String imagePath;
  final String caption;
  final List<String> tags;
  final DateTime createdAt;
  final bool favorite;
  final int? manualOrder;

  /// Text recognized from the image (OCR). Set automatically on import.
  final String ocrText;

  /// Set when the meme is moved to the trash (soft delete).
  /// When non-null the meme is in the trash; the image file is
  /// relocated under `.trash/` with the same basename.
  final DateTime? deletedAt;

  /// Path to the 400px thumbnail (derived from imagePath)
  String get thumbPath {
    final dir = p.dirname(imagePath);
    final thumbDir = '$dir/thumbs';
    final name = p.basename(imagePath);
    final id = p.basenameWithoutExtension(name);
    final ext = p.extension(imagePath).replaceFirst('.', '');
    final safeExt = (ext == 'png' || ext == 'webp') ? ext : 'jpg';
    return '$thumbDir/${id}_400.$safeExt';
  }

  /// True if the meme is in the trash (soft-deleted).
  bool get isTrashed => deletedAt != null;

  const Meme({
    required this.id,
    required this.imagePath,
    this.caption = '',
    this.tags = const [],
    required this.createdAt,
    this.favorite = false,
    this.manualOrder,
    this.ocrText = '',
    this.deletedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'imagePath': imagePath,
        'caption': caption,
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
        'favorite': favorite,
        'manualOrder': manualOrder,
        'ocrText': ocrText,
        'deletedAt': deletedAt?.toIso8601String(),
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
        ocrText: json['ocrText'] as String? ?? '',
        deletedAt: json['deletedAt'] == null
            ? null
            : DateTime.parse(json['deletedAt'] as String),
      );

  Meme copyWith({
    String? caption,
    List<String>? tags,
    bool? favorite,
    int? manualOrder,
    String? ocrText,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) =>
      Meme(
        id: id,
        imagePath: imagePath,
        caption: caption ?? this.caption,
        tags: tags ?? this.tags,
        createdAt: createdAt,
        favorite: favorite ?? this.favorite,
        manualOrder: manualOrder ?? this.manualOrder,
        ocrText: ocrText ?? this.ocrText,
        deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      );

  static String encodeList(List<Meme> memes) =>
      jsonEncode(memes.map((m) => m.toJson()).toList());

  static List<Meme> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => Meme.fromJson(e as Map<String, dynamic>)).toList();
  }
}
