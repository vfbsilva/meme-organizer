import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart' as uuid;
import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:crypto/crypto.dart';
import 'dart:async';
import 'package:google_mlkit_commons/google_mlkit_commons.dart'
    as mlkit_commons;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart'
    as mlkit;
import 'package:permission_handler/permission_handler.dart';
import '../models/meme.dart';
import '../models/smart_folder.dart';

enum SortMode { dateDesc, dateAsc, captionAZ, manual }

class MemeProvider extends ChangeNotifier {
  final _uuid = uuid.Uuid();
  late final Directory _dir;
  late final File _dbFile;
  late final Directory _thumbDir;
  late final Directory _trashDir;
  late final String _appDirPath;

  List<Meme> _memes = [];
  String _searchQuery = '';
  final Set<String> _activeTags = {};
  SortMode _sortMode = SortMode.dateDesc;
  List<String> _tagOrder = [];
  ThemeMode _themeMode = ThemeMode.system;
  final Set<String> _selectedIds = {};
  List<SmartFolder> _smartFolders = [];
  String? _activeFolderId;
  bool _ocrAvailable = true;

  List<Meme> get memes => _memes;
  Set<String> get selectedIds => Set.unmodifiable(_selectedIds);
  int get selectedCount => _selectedIds.length;
  bool get hasSelection => _selectedIds.isNotEmpty;
  String get searchQuery => _searchQuery;
  Set<String> get activeTags => Set.unmodifiable(_activeTags);
  String? get activeTag => _activeTags.length == 1 ? _activeTags.first : null;
  SortMode get sortMode => _sortMode;
  List<String> get tagOrder => List.unmodifiable(_tagOrder);
  ThemeMode get themeMode => _themeMode;
  List<SmartFolder> get smartFolders => List.unmodifiable(_smartFolders);
  String? get activeFolderId => _activeFolderId;
  bool get ocrAvailable => _ocrAvailable;

  /// Memes that are in the trash (soft-deleted).
  List<Meme> get trashed {
    final list =
        _memes.where((m) => m.isTrashed).toList()
      ..sort((a, b) => (b.deletedAt ?? b.createdAt).compareTo(a.deletedAt ?? a.createdAt));
    return list;
  }

  /// Memes in the trash older than [days] (to be auto-purged on init).
  List<Meme> trashedOlderThan(int days) {
    final cutoff =
        DateTime.now().subtract(Duration(days: days));
    return trashed
        .where((m) => (m.deletedAt ?? m.createdAt).isBefore(cutoff))
        .toList();
  }

  int get totalImageBytes {
    int total = 0;
    for (final m in _memes) {
      if (m.isTrashed) continue;
      final f = File(m.imagePath);
      if (f.existsSync()) total += f.lengthSync();
    }
    return total;
  }

  static String _fmtBytes(int b) {
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String get totalSizeLabel => _fmtBytes(totalImageBytes);

  /// The currently active smart folder (if any).
  SmartFolder? get activeFolder {
    if (_activeFolderId == null) return null;
    final f =
        _smartFolders.where((f) => f.id == _activeFolderId).toList();
    return f.isEmpty ? null : f.first;
  }

  /// Number of memes matching the active folder (live count).
  int activeFolderCount() {
    final folder = activeFolder;
    if (folder == null) return 0;
    return _memes.where((m) => !m.isTrashed && folder.matches(memeTags: m.tags)).length;
  }

  List<Meme> get filtered {
    // Live folder: only show memes of the active smart folder (excludes trash)
    final folder = activeFolder;
    var result = folder == null
        ? _memes.where((m) => !m.isTrashed).toList()
        : _memes
              .where((m) => !m.isTrashed && folder.matches(memeTags: m.tags))
              .toList();
    // Multi-tag: meme needs ALL active tags (AND)
    if (_activeTags.isNotEmpty) {
      result = result
          .where((m) => _activeTags.every((t) => m.tags.contains(t)))
          .toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      result = result.where((m) =>
          m.caption.toLowerCase().contains(q) ||
          m.tags.any((t) => t.toLowerCase().contains(q)) ||
          m.ocrText.toLowerCase().contains(q)).toList();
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
          ..sort((a, b) =>
              a.caption.toLowerCase().compareTo(b.caption.toLowerCase()));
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
      if (m.isTrashed) continue;
      set.addAll(m.tags);
    }
    final ordered = <String>[];
    for (final t in _tagOrder) {
      if (set.contains(t)) ordered.add(t);
    }
    for (final t in set) {
      if (!_tagOrder.contains(t)) ordered.add(t);
    }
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

  // Keep manual order even after exiting reorder mode
  void finishManualReorder() {
    // Just notify — the order is already saved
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
    final oldIdx = _memes.indexWhere((m) => m.id == oldId && !m.isTrashed);
    final newIdx = _memes.indexWhere((m) => m.id == newId && !m.isTrashed);
    if (oldIdx == -1 || newIdx == -1) return;
    final item = _memes.removeAt(oldIdx);
    _memes.insert(newIdx > oldIdx ? newIdx - 1 : newIdx, item);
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

  Future<void> init({String? appDirPath}) async {
    final appDir = appDirPath != null
        ? Directory(appDirPath)
        : await getApplicationDocumentsDirectory();
    _appDirPath = appDir.path;
    _dir = Directory('${appDir.path}/memes');
    if (!_dir.existsSync()) {
      _dir.createSync(recursive: true);
    }
    _thumbDir = Directory('${_dir.path}/thumbs');
    if (!_thumbDir.existsSync()) {
      _thumbDir.createSync(recursive: true);
    }
    _trashDir = Directory('${_dir.path}/.trash');
    if (!_trashDir.existsSync()) {
      _trashDir.createSync(recursive: true);
    }
    _dbFile = File('${appDir.path}/memes.json');
    if (_dbFile.existsSync()) {
      _memes = Meme.decodeList(_dbFile.readAsStringSync());
    }
    _loadTagOrder();
    _loadThemeMode();
    _loadSmartFolders();
    // Auto-purge trash older than 30 days
    for (final m in trashedOlderThan(30)) {
      // The trashed file lives under .trash/ (basename preserved)
      final base = m.imagePath.substring(m.imagePath.lastIndexOf('/') + 1);
      final trashFile = File('${_trashDir.path}/$base');
      if (trashFile.existsSync()) trashFile.deleteSync();
      _memes.removeWhere((x) => x.id == m.id);
    }
    // Generate thumbnails for existing memes that don't have one
    for (final m in _memes) {
      if (!m.isTrashed && !File(m.thumbPath).existsSync()) {
        _generateThumbnail(m.imagePath, m.id);
      }
    }
    // Auto reclassify: drop memes-importados + apply theme tags from OCR
    reclassifyAll();
    notifyListeners();
  }

  void _loadThemeMode() {
    final themeFile = File('${_dir.path}/theme_mode.json');
    if (themeFile.existsSync()) {
      final val = themeFile.readAsStringSync().trim();
      switch (val) {
        case 'dark':
          _themeMode = ThemeMode.dark;
          break;
        case 'light':
          _themeMode = ThemeMode.light;
          break;
        case 'system':
        default:
          _themeMode = ThemeMode.system;
          break;
      }
    }
  }

  void toggleThemeMode() {
    // Cycle: system → dark → light → system
    switch (_themeMode) {
      case ThemeMode.system:
        _themeMode = ThemeMode.dark;
        break;
      case ThemeMode.dark:
        _themeMode = ThemeMode.light;
        break;
      default:
        _themeMode = ThemeMode.system;
        break;
    }
    _persistTheme();
    notifyListeners();
  }

  Future<void> _persistTheme() async {
    final f = File('${_dir.path}/theme_mode.json');
    final val = switch (_themeMode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      _ => 'system',
    };
    await f.writeAsString(val, flush: true);
  }

  Future<void> _persist() async {
    if (!_dir.existsSync()) _dir.createSync(recursive: true);
    await _dbFile.writeAsString(Meme.encodeList(_memes), flush: true);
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

  /// Generate a 400px thumbnail from the original image
  void _generateThumbnail(String imagePath, String memeId) {
    try {
      final file = File(imagePath);
      if (!file.existsSync()) return;
      final data = img.decodeImage(file.readAsBytesSync());
      if (data == null) return;
      final thumb = img.copyResize(data, width: 400);
      final ext = p.extension(imagePath).replaceFirst('.', '');
      final safeExt = (ext == 'png' || ext == 'webp') ? ext : 'jpg';
      final out = File('${_thumbDir.path}/${memeId}_400.$safeExt');
      out.writeAsBytesSync(img.encodeJpg(thumb, quality: 80));
    } catch (_) {
      // Non-fatal: feed falls back to original image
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
    // Generate thumbnail
    _generateThumbnail(dest.path, id);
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
    // Run OCR in the background (does not block import).
    _runOcr(id, dest.path);
    return dest.path;
  }

  /// Pull a JSON list of {path, tag} from a file in the app's documents dir
  /// and import every image that exists. Used by `importFromGallery`.
  /// Returns (imported, skipped).
  Future<({int imported, int skipped})> importFromGallery() async {
    // Request runtime storage permission (Android 13+). If the user denies,
    // the external paths won't be readable and everything will be skipped.
    if (defaultTargetPlatform == TargetPlatform.android) {
      final status = await Permission.photos.request();
      if (status.isDenied || status.isPermanentlyDenied) {
        return (imported: 0, skipped: 0);
      }
    }
    final reqPath = File(
        '${_appDirPath}/gallery_import.json');
    if (!reqPath.existsSync()) return (imported: 0, skipped: 0);
    final List raw;
    try {
      raw = jsonDecode(reqPath.readAsStringSync()) as List;
    } catch (_) {
      return (imported: 0, skipped: 0);
    }
    // Index existing images by MD5 so we don't re-import duplicates.
    final seen = <String, bool>{};
    for (final m in _memes) {
      if (m.isTrashed) continue;
      final f = File(m.imagePath);
      if (!f.existsSync()) continue;
      try {
        seen[md5.convert(f.readAsBytesSync()).toString()] = true;
      } catch (_) {}
    }
    var imported = 0;
    var skipped = 0;
    for (final item in raw) {
      if (item is! Map) continue;
      final path = item['path'] as String? ?? '';
      final tag = (item['tag'] as String?) ?? '';
      final src = File(path);
      if (path.isEmpty || !src.existsSync()) {
        skipped++;
        continue;
      }
      try {
        final hash = md5.convert(src.readAsBytesSync()).toString();
        if (seen.containsKey(hash)) {
          skipped++;
          continue;
        }
        seen[hash] = true;
        final tags = tag.isEmpty ? const <String>[] : [tag];
        final caption = p.basename(path);
        // addMeme copies the file and (best-effort) generates a thumbnail.
        // _generateThumbnail already no-ops on GIF (the image: ^4.3.0
        // decoder cannot read them), so GIFs import fine without a thumb.
        await addMeme(sourceImage: path, caption: caption, tags: tags);
        imported++;
      } catch (_) {
        skipped++;
      }
    }
    // Clean up the request file so a re-tap doesn't re-import.
    try {
      reqPath.deleteSync();
    } catch (_) {}
    return (imported: imported, skipped: skipped);
  }

  /// Re-classify every non-trashed meme: drop the `memes-importados` tag and
  /// re-apply `_classifyByOcr` to the existing `ocrText`. Returns how many
  /// memes were updated.
  Future<int> reclassifyAll() async {
    var updated = 0;
    for (var i = 0; i < _memes.length; i++) {
      final m = _memes[i];
      if (m.isTrashed) continue;
      final cleaned = m.tags.where((t) => t.toLowerCase() != 'memes-importados').toList();
      final themeTags = m.ocrText.isNotEmpty ? _classifyByOcr(m.ocrText) : const <String>[];
      final merged = <String>{...cleaned, ...themeTags}.toList();
      if (merged.length != m.tags.length || merged.toSet().difference(m.tags.toSet()).isNotEmpty || m.tags.toSet().difference(merged.toSet()).isNotEmpty) {
        _memes[i] = m.copyWith(tags: merged);
        updated++;
      }
    }
    if (updated > 0) {
      await _persist();
      notifyListeners();
    }
    return updated;
  }

  /// Run on-device text recognition on [imagePath] and store the result in
  /// the meme's ocrText. Runs fully offline (google_mlkit). After OCR, also
  /// auto-classifies the meme into theme tags based on keyword matching.
  Future<void> _runOcr(String id, String imagePath) async {
    if (!_ocrAvailable) return;
    final file = File(imagePath);
    if (!file.existsSync()) return;
    try {
      final recognizer = mlkit.TextRecognizer();
      try {
        final input = mlkit_commons.InputImage.fromFile(file);
        final text = await recognizer.processImage(input);
        // Keep the first ~2000 chars to bound storage.
        final ocr = text.text.trim().substring(0,
            text.text.trim().length.clamp(0, 2000));
        final themeTags = _classifyByOcr(ocr);
        final idx = _memes.indexWhere((m) => m.id == id);
        if (idx != -1) {
          final m = _memes[idx];
          // Merge theme tags into existing tags (dedup, keep source tags).
          final newTags = <String>{...m.tags, ...themeTags}
              .where((t) => t.toLowerCase() != 'memes-importados')
              .toList();
          _memes[idx] = m.copyWith(ocrText: ocr, tags: newTags);
          await _persist();
          notifyListeners();
        }
      } finally {
        await recognizer.close();
      }
    } catch (e) {
      // OCR is best-effort: mark unavailable so we stop retrying.
      _ocrAvailable = false;
      notifyListeners();
    }
  }

  /// Keyword-based theme classifier. Returns theme tags found in [ocrText].
  /// Simple, deterministic, fully offline. Extensible: add entries to the map.
  List<String> _classifyByOcr(String ocrText) {
    if (ocrText.isEmpty) return const [];
    final lower = ocrText.toLowerCase();
    final themes = <String, List<String>>{
      'politica': [
        'política', 'politica', 'voto', 'eleição', 'eleicao', 'governo',
        'presidente', 'senador', 'deputado', 'camara', 'senado', 'marcha',
        'protesto', 'oposição', 'oposicao', 'progressista', 'conservador',
        'liberal', 'esquerda', 'direita', 'brasil', 'congresso', 'impeachment',
        'moro', 'lula', 'bolsonaro', 'tucano', 'pt ', 'psol',
      ],
      'religiao': [
        'religião', 'religiao', 'deus', 'jesus', 'bíblia', 'biblia', 'igreja',
        'evangélico', 'evangelico', 'católico', 'catolico', 'pastor', 'talmud',
        'corão', 'corao', 'alcorão', 'alcorao', 'fé', 'fe ', 'adoração',
        'adoracao', 'palestina', 'israel', 'cristão', 'cristao', 'nacionalista',
        'mordom', 'zohar', 'inferno', 'céu', 'ceu ', 'anjo',
      ],
      'esporte': [
        'esporte', 'futebol', 'gol', 'jogo', 'campeonato', 'brasil time',
        'palmeiras', 'corinthians', 'flamengo', 'grêmio', 'gremio',
        'internacional', 'são paulo', 'sao paulo', 'fluminense', 'vasco',
        'atletico', 'atletico mineiro', 'coritiba', 'crimson', 'nba',
        'premier league', 'champions', 'liga', 'craque', 'placar',
      ],
      'tech': [
        'nvidia', 'ai ', 'artificial intelligence', 'inteligência artificial',
        'inteligencia artificial', 'llm', 'openai', 'chatgpt', 'gpu',
        'compute', 'nerv', 'neural', 'machine learning', 'deep learning',
        'transformer', 'token', 'prompt', 'coding', 'programação',
        'programacao', 'dev', 'api', 'kernel', 'linux', 'windows',
        'macos', 'android', 'ios', 'gpu', '4070', 'ram', 'cpu',
      ],
      'humor': [
        'meme', 'zueira', 'piada', 'engraçado', 'engracado', 'riso',
        'kkkk', 'rsrs', 'haha', 'lol', 'brincadeira', 'cafon', 'zoeira',
        'troll', 'sarcasmo', 'ironia', 'sarcastic', 'funny', 'joke',
      ],
      'trabalho': [
        'trabalho', 'emprego', 'clt', 'carteira assinada', 'salário',
        'salario', 'funcionário', 'funcionario', 'patrão', 'patrao',
        'empresa', 'corporação', 'corporacao', 'start', 'uber', '99',
        'freela', 'remoto', 'home office', 'reunião', 'reuniao',
      ],
      'gore': [
        'gore', 'sangue', 'morte', 'morte ', 'cadáver', 'cadaver',
        'corpo', 'ferida', 'hospitals', 'ambulância', 'ambulancia',
        'acidente', 'batida', 'crime', 'polícia', 'policia', 'prisão',
        'prisao', 'preso', 'assalto', 'bandido',
      ],
      'viagem': [
        'viagem', 'feriado', 'litoral', 'praia', 'areia', 'mar ', 'maré',
        'mare ', 'aeroporto', 'voo', 'passageiro', 'hotel', 'pousada',
        'férias', 'ferias', 'balneário', 'balneario', 'beach',
      ],
      'brasil': [
        'brasil', 'brasileiro', 'carnaval', 'são jorge', 'sao jorge',
        'mãe de jorge', 'gremista', 'gremio', 'caxias', 'pelotas',
        'rs ', 'rs.', 'portugal', 'gávea', 'gavea', 'fla',
      ],
    };
    final found = <String>[];
    for (final entry in themes.entries) {
      if (entry.value.any((kw) => lower.contains(kw))) {
        found.add(entry.key);
      }
    }
    return found;
  }

  Future<void> updateMeme(String id,
      {String? caption,
      List<String>? tags,
      bool? favorite,
      String? ocrText}) async {
    _updateMemeSync(
        id,
        caption: caption,
        tags: tags,
        favorite: favorite,
        ocrText: ocrText);
    await _persist();
  }

  void _updateMemeSync(String id,
      {String? caption,
      List<String>? tags,
      bool? favorite,
      String? ocrText}) {
    final idx = _memes.indexWhere((m) => m.id == id);
    if (idx == -1) return;
    _memes[idx] = _memes[idx].copyWith(
      caption: caption,
      tags: tags,
      favorite: favorite,
      ocrText: ocrText,
    );
    notifyListeners();
  }

  /// Move meme to the trash (soft delete). Returns the moved meme for the
  /// snackbar / undo. The image file is relocated under `.trash/`.
  Future<Meme?> moveToTrash(String id) async {
    final idx = _memes.indexWhere((m) => m.id == id);
    if (idx == -1) return null;
    final meme = _memes[idx];
    final now = DateTime.now();
    final file = File(meme.imagePath);
    final base = p.basename(meme.imagePath);
    final dest = File('${_trashDir.path}/$base');
    if (file.existsSync()) {
      try {
        file.renameSync(dest.path);
      } catch (_) {
        // Cross-device rename can fail; fall back to copy+delete
        file.copySync(dest.path);
        file.deleteSync();
      }
    }
    _memes[idx] = meme.copyWith(deletedAt: now);
    await _persist();
    notifyListeners();
    return _memes[idx];
  }

  /// Restore a trashed meme back to the collection (moves file out of trash).
  Future<void> restoreMeme(Meme meme) async {
    final idx = _memes.indexWhere((m) => m.id == meme.id);
    if (idx == -1) return;
    final base = p.basename(meme.imagePath);
    final trashFile = File('${_trashDir.path}/$base');
    final dest = File(meme.imagePath);
    if (trashFile.existsSync() && !dest.existsSync()) {
      try {
        trashFile.renameSync(dest.path);
      } catch (_) {
        trashFile.copySync(dest.path);
        trashFile.deleteSync();
      }
    }
    _memes[idx] = meme.copyWith(clearDeletedAt: true);
    await _persist();
    notifyListeners();
  }

  /// Permanently delete a trashed meme (file + record).
  Future<void> deletePermanently(String id) async {
    final idx = _memes.indexWhere((m) => m.id == id);
    if (idx == -1) return;
    final meme = _memes[idx];
    final base = p.basename(meme.imagePath);
    final trashFile = File('${_trashDir.path}/$base');
    if (trashFile.existsSync()) trashFile.deleteSync();
    _memes.removeAt(idx);
    await _persist();
    notifyListeners();
  }

  /// Permanently delete every meme in the trash.
  Future<void> emptyTrash() async {
    for (final m in trashed) {
      final base = p.basename(m.imagePath);
      final trashFile = File('${_trashDir.path}/$base');
      if (trashFile.existsSync()) trashFile.deleteSync();
    }
    _memes.removeWhere((m) => m.isTrashed);
    await _persist();
    notifyListeners();
  }

  Future<void> toggleFavorite(String id) async {
    final fav = _memes.firstWhere((m) => m.id == id).favorite;
    _updateMemeSync(id, favorite: !fav);
    await _persist();
  }

  void setSearchQuery(String q) {
    _searchQuery = q;
    notifyListeners();
  }

  /// Toggle a tag in the multi-select filter
  void toggleTag(String tag) {
    if (_activeTags.contains(tag)) {
      _activeTags.remove(tag);
    } else {
      _activeTags.add(tag);
    }
    notifyListeners();
  }

  /// Set a single active tag (replaces all)
  void setActiveTag(String? tag) {
    _activeTags.clear();
    if (tag != null) _activeTags.add(tag);
    notifyListeners();
  }

  /// Clear all tag filters
  void clearTags() {
    _activeTags.clear();
    notifyListeners();
  }

  bool isTagActive(String tag) => _activeTags.contains(tag);

  // ── Selection (multi-select) ─────────────────────────────────────────
  bool isSelected(String id) => _selectedIds.contains(id);

  void toggleSelection(String id) {
    if (_selectedIds.contains(id)) {
      _selectedIds.remove(id);
    } else {
      _selectedIds.add(id);
    }
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedIds.isEmpty) return;
    _selectedIds.clear();
    notifyListeners();
  }

  void selectAllVisible(List<Meme> visible) {
    _selectedIds.clear();
    _selectedIds.addAll(visible.map((m) => m.id));
    notifyListeners();
  }

  /// Move all selected memes to the trash.
  Future<List<Meme>> deleteSelected() async {
    if (_selectedIds.isEmpty) return [];
    final moved = <Meme>[];
    final toMove = _memes
        .where((m) => _selectedIds.contains(m.id) && !m.isTrashed)
        .map((m) => m.id)
        .toList();
    for (final id in toMove) {
      final m = await moveToTrash(id);
      if (m != null) moved.add(m);
    }
    _selectedIds.clear();
    return moved;
  }

  /// Toggle favorite on all selected memes.
  Future<void> toggleFavoriteSelected() async {
    if (_selectedIds.isEmpty) return;
    final anyNotFav = _memes
        .any((m) => _selectedIds.contains(m.id) && !m.favorite);
    for (var i = 0; i < _memes.length; i++) {
      if (_selectedIds.contains(_memes[i].id)) {
        _memes[i] = _memes[i].copyWith(favorite: anyNotFav);
      }
    }
    await _persist();
    notifyListeners();
  }

  /// Add a tag to all selected memes.
  void addTagToSelected(String tag) {
    if (_selectedIds.isEmpty) return;
    for (var i = 0; i < _memes.length; i++) {
      if (_selectedIds.contains(_memes[i].id) &&
          !_memes[i].tags.contains(tag)) {
        _memes[i] = _memes[i].copyWith(tags: [..._memes[i].tags, tag]);
      }
    }
    _persist();
    notifyListeners();
  }

  /// Remove a tag from all selected memes.
  void removeTagFromSelected(String tag) {
    if (_selectedIds.isEmpty) return;
    for (var i = 0; i < _memes.length; i++) {
      if (_selectedIds.contains(_memes[i].id) &&
          _memes[i].tags.contains(tag)) {
        final newTags = List<String>.from(_memes[i].tags)..remove(tag);
        _memes[i] = _memes[i].copyWith(tags: newTags);
      }
    }
    _persist();
    notifyListeners();
  }

  /// Remove a tag from ALL memes (not just selected).
  Future<void> removeTagFromAll(String tag) async {
    for (var i = 0; i < _memes.length; i++) {
      if (_memes[i].tags.contains(tag)) {
        final newTags = List<String>.from(_memes[i].tags)..remove(tag);
        _memes[i] = _memes[i].copyWith(tags: newTags);
      }
    }
    // Also remove from active filter if it's there
    _activeTags.remove(tag);
    await _persist();
    notifyListeners();
  }

  /// Count how many memes have a given tag (excludes trash).
  int countMemesWithTag(String tag) {
    int count = 0;
    for (final m in _memes) {
      if (!m.isTrashed && m.tags.contains(tag)) count++;
    }
    return count;
  }

  // ── Smart folders ─────────────────────────────────────────────────────

  void _loadSmartFolders() {
    final f = File('${_appDirPath}/smart_folders.json');
    if (f.existsSync()) {
      _smartFolders = SmartFolder.decodeList(f.readAsStringSync());
    } else {
      _smartFolders = [];
    }
    _foldersFile = f;
  }

  late final File _foldersFile;

  void _persistSmartFolders() {
    _foldersFile.writeAsStringSync(SmartFolder.encodeList(_smartFolders));
  }

  Future<void> addSmartFolder({
    required String name,
    required List<String> tags,
  }) async {
    final folder = SmartFolder(
      id: _uuid.v4(),
      name: name,
      tags: tags,
      createdAt: DateTime.now(),
    );
    _smartFolders.add(folder);
    _persistSmartFolders();
    notifyListeners();
  }

  Future<void> renameSmartFolder(String id, String name) async {
    final idx = _smartFolders.indexWhere((f) => f.id == id);
    if (idx == -1) return;
    _smartFolders[idx] = SmartFolder(
      id: id,
      name: name,
      tags: _smartFolders[idx].tags,
      createdAt: _smartFolders[idx].createdAt,
    );
    _persistSmartFolders();
    notifyListeners();
  }

  Future<void> deleteSmartFolder(String id) async {
    _smartFolders.removeWhere((f) => f.id == id);
    if (_activeFolderId == id) _activeFolderId = null;
    _persistSmartFolders();
    notifyListeners();
  }

  /// Enter or leave a smart folder (toggles filter to that folder).
  void openFolder(String? id) {
    if (_activeFolderId == id) {
      // Tapping the active folder again closes it.
      _activeFolderId = null;
    } else {
      _activeFolderId = id;
    }
    notifyListeners();
  }

  // ── Duplicates ────────────────────────────────────────────────────────

  /// Find groups of duplicate images (by MD5 hash of the file).
  /// Returns only groups with 2+ members.
  Future<List<DuplicateGroup>> findDuplicates() async {
    final byHash = <String, List<Meme>>{};
    for (final m in _memes) {
      if (m.isTrashed) continue;
      final file = File(m.imagePath);
      if (!file.existsSync()) continue;
      try {
        final bytes = file.readAsBytesSync();
        final hash = md5.convert(bytes).toString();
        (byHash[hash] ??= []).add(m);
      } catch (_) {}
    }
    final groups = <DuplicateGroup>[];
    for (final entries in byHash.values) {
      if (entries.length > 1) {
        entries.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        groups.add(DuplicateGroup(entries));
      }
    }
    return groups;
  }
}

/// A group of memes whose image files share the same MD5 hash.
/// First item is the "original" (oldest createdAt), the rest are dupes.
class DuplicateGroup {
  final List<Meme> members;
  DuplicateGroup(this.members);
  Meme get original => members.first;
  List<Meme> get extras => members.sublist(1);
}