import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart' as uuid;
import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import '../models/meme.dart';

enum SortMode { dateDesc, dateAsc, captionAZ, manual }

class MemeProvider extends ChangeNotifier {
  final _uuid = uuid.Uuid();
  late final Directory _dir;
  late final File _dbFile;

  List<Meme> _memes = [];
  String _searchQuery = '';
  String? _activeTag;
  SortMode _sortMode = SortMode.dateDesc;
  List<String> _tagOrder = [];
  ThemeMode _themeMode = ThemeMode.light;

  List<Meme> get memes => _memes;
  String get searchQuery => _searchQuery;
  String? get activeTag => _activeTag;
  SortMode get sortMode => _sortMode;
  List<String> get tagOrder => List.unmodifiable(_tagOrder);
  ThemeMode get themeMode => _themeMode;

  List<Meme> get filtered {
    var result = _memes;
    if (_activeTag != null) {
      result = result.where((m) => m.tags.contains(_activeTag)).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      result = result.where((m) =>
          m.caption.toLowerCase().contains(q) ||
          m.tags.any((t) => t.toLowerCase().contains(q))).toList();
    }
    switch (_sortMode) {
      case SortMode.dateDesc:
        return result
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case SortMode.dateAsc:
        return result
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      case SortMode.captionAZ:
        return result
            .toList()
          ..sort((a, b) => a.caption.toLowerCase().compareTo(b.caption.toLowerCase()));
      case SortMode.manual:
        return result
            .toList()
          ..sort((a, b) {
            final aO = a.manualOrder ?? 0;
            final bO = b.manualOrder ?? 0;
            if (aO == bO) return b.createdAt.compareTo(a.createdAt);
            return aO.compareTo(bO);
          });
    }
  }

  List<String> get allTags {
    final set = <String>{};
    for (final m in _memes) {
      set.addAll(m.tags);
    }
    // Manter ordem personalizada; tags novas vão ao fim em ordem alfabética
    final ordered = <String>[];
    for (final t in _tagOrder) {
      if (set.contains(t)) ordered.add(t);
    }
    for (final t in set) {
      if (!_tagOrder.contains(t)) {
        ordered.add(t);
      }
    }
    // Tags não ordenadas: alfabética
    final unsorted = ordered
        .where((t) => !_tagOrder.contains(t))
        .toList()
      ..sort();
    final result = <String>[];
    for (final t in ordered) {
      if (_tagOrder.contains(t)) result.add(t);
    }
    result.addAll(unsorted);
    return result;
  }

  void setSortMode(SortMode mode) {
    _sortMode = mode;
    if (mode == SortMode.manual && _memes.isNotEmpty) {
      _applyManualOrder();
    }
    _persist();
    notifyListeners();
  }

  String get exportPath => '${_dir.path}/memes_export.zip';

  Future<String> exportArchive() async {
    final outDir = Directory('${_dir.path}/meme_export_tmp');
    if (outDir.existsSync()) outDir.deleteSync(recursive: true);
    outDir.createSync(recursive: true);

    final imgDir = Directory('${outDir.path}/images');
    imgDir.createSync(recursive: true);

    final exportData = <Map<String, dynamic>>[];
    for (final meme in _memes) {
      final srcFile = File(meme.imagePath);
      final relPath = 'images/${p.basename(meme.imagePath)}';
      if (srcFile.existsSync()) {
        srcFile.copySync('${imgDir.path}/${p.basename(meme.imagePath)}');
      }
      exportData.add({
        ...meme.toJson(),
        'imagePath': relPath,
      });
    }
    File('${outDir.path}/memes.json')
        .writeAsStringSync(jsonEncode(exportData));
    File('${outDir.path}/tag_order.json')
        .writeAsStringSync(jsonEncode(_tagOrder));

    final archive = Archive();
    for (final f in outDir.listSync(recursive: true)) {
      if (f is File) {
        final rel = f.path.replaceFirst('${outDir.path}/', '');
        final data = f.readAsBytesSync();
        final af = ArchiveFile(rel, data.length, data);
        archive.addFile(af);
      }
    }
    final encoded = ZipEncoder().encode(archive);
    if (encoded != null) {
      File(exportPath).writeAsBytesSync(encoded);
    }
    outDir.deleteSync(recursive: true);
    return exportPath;
  }

  Future<void> importArchive(String zipPath) async {
    final zip = ZipDecoder().decodeBytes(File(zipPath).readAsBytesSync());
    final tmpDir = Directory('${_dir.path}/meme_import_tmp');
    if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
    tmpDir.createSync(recursive: true);

    for (final file in zip) {
      final filePath = '${tmpDir.path}/${file.name}';
      if (file.isFile) {
        final parentDir = Directory(p.dirname(filePath));
        if (!parentDir.existsSync()) parentDir.createSync(recursive: true);
        final content = file.content;
        if (content is List<int>) {
          File(filePath).writeAsBytesSync(content);
        }
      }
    }

    final memesFile = File('${tmpDir.path}/memes.json');
    if (!memesFile.existsSync()) {
      tmpDir.deleteSync(recursive: true);
      throw Exception('Arquivo memes.json não encontrado no zip');
    }
    final list = (jsonDecode(memesFile.readAsStringSync()) as List)
        .map((m) => m as Map<String, dynamic>)
        .toList();

    for (final item in list) {
      final imgRel = item['imagePath'] as String? ?? '';
      final imgFile = File('${tmpDir.path}/$imgRel');
      if (imgFile.existsSync()) {
        final newName = 'img_${item['id'] as String}';
        imgFile.copySync('${_dir.path}/$newName');
        item['imagePath'] = '${_dir.path}/$newName';
      }
      _memes.add(Meme.fromJson(item));
    }

    final tagOrderFile = File('${tmpDir.path}/tag_order.json');
    if (tagOrderFile.existsSync()) {
      _tagOrder = (jsonDecode(tagOrderFile.readAsStringSync()) as List)
          .map((e) => e as String)
          .toList();
    }

    _persist();
    tmpDir.deleteSync(recursive: true);
    notifyListeners();
  }

  void _applyManualOrder() {
    // Ordenar por data desc e atribuir manualOrder sequencial
    final sorted = _memes.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    for (int i = 0; i < sorted.length; i++) {
      if (sorted[i].manualOrder != i) {
        sorted[i] = sorted[i].copyWith(manualOrder: i);
      }
    }
    _memes = sorted;
  }

  void initManualReorder() {
    if (_memes.isEmpty) return;
    _applyManualOrder();
    _sortMode = SortMode.manual;
    _persist();
    notifyListeners();
  }

  void reorderMeme(String oldId, String newId) {
    final oldIdx = _memes.indexWhere((m) => m.id == oldId);
    final newIdx = _memes.indexWhere((m) => m.id == newId);
    if (oldIdx == -1 || newIdx == -1) return;
    final item = _memes.removeAt(oldIdx);
    _memes.insert(newIdx > oldIdx ? newIdx - 1 : newIdx, item);
    // Reindexar todos
    for (int i = 0; i < _memes.length; i++) {
      if (_memes[i].manualOrder != i) {
        _memes[i] = _memes[i].copyWith(manualOrder: i);
      }
    }
    _persist();
    notifyListeners();
  }

  void reorderTags(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _tagOrder.length) return;
    final tag = _tagOrder[oldIndex];
    _tagOrder.removeAt(oldIndex);
    _tagOrder.insert(newIndex > oldIndex ? newIndex - 1 : newIndex, tag);
    notifyListeners();
  }

  void initReorderMode() {
    // Garantir que _tagOrder tenha todas as tags atuais
    final currentTags = <String>{};
    for (final m in _memes) {
      currentTags.addAll(m.tags);
    }
    final updated = <String>[];
    for (final t in _tagOrder) {
      if (currentTags.contains(t)) updated.add(t);
    }
    for (final t in currentTags) {
      if (!_tagOrder.contains(t)) updated.add(t);
    }
    _tagOrder = updated;
  }

  int tagCount(String tag) =>
      _memes.where((m) => m.tags.contains(tag)).length;

  Future<void> init() async {
    final appDir = await getApplicationDocumentsDirectory();
    _dir = Directory('${appDir.path}/memes');
    if (!_dir.existsSync()) {
      _dir.createSync(recursive: true);
    }
    _dbFile = File('${appDir.path}/memes.json');
    if (_dbFile.existsSync()) {
      _memes = Meme.decodeList(_dbFile.readAsStringSync());
    }
    _loadTagOrder();
    _loadThemeMode();
    notifyListeners();
  }

  void _loadThemeMode() {
    final themeFile = File('${_dir.path}/theme_mode.json');
    if (themeFile.existsSync()) {
      _themeMode = themeFile.readAsStringSync().trim() == 'dark'
          ? ThemeMode.dark
          : ThemeMode.light;
    }
  }

  void toggleThemeMode() {
    _themeMode = _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    _persistTheme();
    notifyListeners();
  }

  Future<void> _persistTheme() async {
    final f = File('${_dir.path}/theme_mode.json');
    await f.writeAsString(_themeMode == ThemeMode.dark ? 'dark' : 'light',
        flush: true);
  }

  Future<void> _persist() async {
    await _dbFile.writeAsString(Meme.encodeList(_memes), flush: true);
    // Persistir ordem de tags
    final tagOrderFile = File('${_dir.path}/tag_order.json');
    await tagOrderFile.writeAsString(_tagOrder.join(','), flush: true);
  }

  Future<void> persistTagOrder() async {
    final tagOrderFile = File('${_dir.path}/tag_order.json');
    await tagOrderFile.writeAsString(_tagOrder.join(','), flush: true);
  }

  void _loadTagOrder() {
    final tagOrderFile = File('${_dir.path}/tag_order.json');
    if (tagOrderFile.existsSync()) {
      _tagOrder = tagOrderFile
          .readAsStringSync()
          .split(',')
          .where((t) => t.isNotEmpty)
          .toList();
    }
  }

  Future<String> addMeme({
    required String sourceImage,
    String caption = '',
    List<String> tags = const [],
  }) async {
    final id = _uuid.v4();
    final ext = sourceImage.split('.').last.toLowerCase();
    final extSafe = ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp']
            .contains(ext)
        ? ext
        : 'jpg';
    final dest = File('${_dir.path}/$id.$extSafe');
    final src = File(sourceImage);
    if (src.existsSync()) {
      await src.copy(dest.path);
    }
    final meme = Meme(
      id: id,
      imagePath: dest.path,
      caption: caption,
      tags: tags,
      createdAt: DateTime.now(),
    );
    _memes.insert(0, meme);
    await _persist();
    notifyListeners();
    return dest.path;
  }

  Future<void> updateMeme(String id,
      {String? caption, List<String>? tags, bool? favorite}) async {
    final idx = _memes.indexWhere((m) => m.id == id);
    if (idx == -1) return;
    _memes[idx] = _memes[idx].copyWith(
      caption: caption,
      tags: tags,
      favorite: favorite,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> deleteMeme(String id) async {
    final idx = _memes.indexWhere((m) => m.id == id);
    if (idx == -1) return;
    final file = File(_memes[idx].imagePath);
    if (file.existsSync()) file.deleteSync();
    _memes.removeAt(idx);
    await _persist();
    notifyListeners();
  }

  void toggleFavorite(String id) =>
      updateMeme(id, favorite: !_memes.firstWhere((m) => m.id == id).favorite);

  void setSearchQuery(String q) {
    _searchQuery = q;
    notifyListeners();
  }

  void setActiveTag(String? tag) {
    _activeTag = tag;
    notifyListeners();
  }
}