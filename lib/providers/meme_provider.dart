import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart' as uuid;
import 'package:archive/archive_io.dart';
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
  static const MethodChannel _fileChannel =
      MethodChannel('com.vfbsilva.meme_organizer/file_reader');
  late final Directory _dir;
  late final File _dbFile;
  late final Directory _thumbDir;
  late final Directory _trashDir;
  late final String _appDirPath;

  List<Meme> _memes = [];
  String _searchQuery = '';
  final Set<String> _activeTags = {};
  SortMode _sortMode = SortMode.dateDesc;
  bool _recentOnly = false;
  List<String> _tagOrder = [];
  ThemeMode _themeMode = ThemeMode.system;
  final Set<String> _selectedIds = {};
  List<SmartFolder> _smartFolders = [];
  String? _activeFolderId;
  static const List<({String dir, String tag, bool recursive})>
      _defaultMemeFolders = [
    (dir: '/storage/emulated/0/Pictures/MemeImport', tag: '', recursive: true),
    (dir: '/storage/emulated/0/Pictures/Reddit', tag: 'reddit', recursive: true),
    (dir: '/storage/emulated/0/Pictures/WhatsApp',
        tag: 'whatsapp',
        recursive: true),
    (dir: '/storage/emulated/0/Pictures/Threads',
        tag: 'threads',
        recursive: true),
    (dir: '/storage/emulated/0/Pictures/Instagram',
        tag: 'instagram',
        recursive: true),
    (dir: '/storage/emulated/0/DCIM/Facebook',
        tag: 'facebook',
        recursive: true),
    (dir: '/storage/emulated/0/Download/X', tag: 'x', recursive: true),
    (dir: '/storage/emulated/0/Pictures', tag: '', recursive: false),
  ];
  static const Set<String> _imageExts = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.gif',
    '.bmp',
  };
  bool _ocrAvailable = true;
  List<Meme>? _filteredCache;
  List<String>? _allTagsCache;
  int? _totalImageBytesCache;
  Map<String, int>? _tagCountsCache;
  final Set<String> _existingThumbs = {};
  bool _disposed = false;
  mlkit.TextRecognizer? _ocrRecognizer;
  final List<({String id, String imagePath})> _ocrQueue = [];
  bool _ocrProcessing = false;

  /// Keyword → theme-tag map for OCR auto-classification.
  static const Map<String, List<String>> _ocrThemes = {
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
      'macos', 'android', 'ios', '4070', 'ram', 'cpu',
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
  void _invalidateFilterCache() => _filteredCache = null;
  void _invalidateMemesCache() {
    _filteredCache = null;
    _allTagsCache = null;
    _totalImageBytesCache = null;
    _tagCountsCache = null;
  }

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

  /// Count of non-trashed memes whose image file no longer exists on disk.
  int get missingFileCount {
    var n = 0;
    for (final m in _memes) {
      if (m.isTrashed) continue;
      if (!File(m.imagePath).existsSync()) n++;
    }
    return n;
  }

  /// Remove all memes whose image file no longer exists.
  Future<int> removeMissingFiles() async {
    final before = _memes.length;
    final toRemove = <Meme>[];
    for (final m in _memes) {
      if (m.isTrashed) continue;
      if (!File(m.imagePath).existsSync()) toRemove.add(m);
    }
    for (final m in toRemove) {
      final idx = _memes.indexWhere((x) => x.id == m.id);
      if (idx != -1) _memes.removeAt(idx);
      final thumb = File(m.thumbPath);
      if (thumb.existsSync()) thumb.deleteSync();
      _existingThumbs.remove(m.id);
    }
    _invalidateMemesCache();
    await _persist();
    notifyListeners();
    return toRemove.length;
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
    final cached = _totalImageBytesCache;
    if (cached != null) return cached;
    int total = 0;
    for (final m in _memes) {
      if (m.isTrashed) continue;
      final f = File(m.imagePath);
      if (f.existsSync()) total += f.lengthSync();
    }
    return _totalImageBytesCache = total;
  }

  static String _fmtBytes(int b) {
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String get totalSizeLabel => _fmtBytes(totalImageBytes);

  bool hasThumb(Meme m) => _existingThumbs.contains(m.id);
  String displayPathFor(Meme m) =>
      _existingThumbs.contains(m.id) ? m.thumbPath : m.imagePath;
  String trashedImagePath(Meme m) => '${_trashDir.path}/${p.basename(m.imagePath)}';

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
    final cached = _filteredCache;
    if (cached != null) return cached;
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
          .where((m) => _activeTags.any((t) => m.tags.contains(t)))
          .toList();
    }
    // Recentes: só memes dos últimos 7 dias
    if (_recentOnly) {
      final cutoff = DateTime.now().subtract(const Duration(days: 7));
      result = result.where((m) => m.createdAt.isAfter(cutoff)).toList();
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
        result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case SortMode.dateAsc:
        result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        break;
      case SortMode.captionAZ:
        result.sort((a, b) =>
            a.caption.toLowerCase().compareTo(b.caption.toLowerCase()));
        break;
      case SortMode.manual:
        result.sort((a, b) {
          final aO = a.manualOrder ?? 0;
          final bO = b.manualOrder ?? 0;
          if (aO == bO) return b.createdAt.compareTo(a.createdAt);
          return aO.compareTo(bO);
        });
        break;
    }
    return _filteredCache = List.unmodifiable(result);
  }

  List<String> get allTags {
    final cached = _allTagsCache;
    if (cached != null) return cached;
    final set = <String>{};
    for (final m in _memes) {
      if (m.isTrashed) continue;
      set.addAll(m.tags);
    }
    final orderSet = _tagOrder.toSet();
    final ordered = <String>[];
    for (final t in _tagOrder) {
      if (set.contains(t)) ordered.add(t);
    }
    for (final t in set) {
      if (!orderSet.contains(t)) ordered.add(t);
    }
    final unsorted = ordered
        .where((t) => !orderSet.contains(t))
        .toList()
      ..sort();
    final result = <String>[];
    for (final t in ordered) {
      if (orderSet.contains(t)) result.add(t);
    }
    result.addAll(unsorted);
    return _allTagsCache = List.unmodifiable(result);
  }

  /// Remove all memes from the app WITHOUT deleting files on the phone.
  /// Useful for re-import with corrected tags.
  Future<void> clearAllMemes() async {
    _memes.clear();
    _tagOrder.clear();
    _invalidateMemesCache();
    _invalidateFilterCache();
    _allTagsCache = null;
    await _persist();
    notifyListeners();
  }

  /// Remove memes that have ONLY the "importados" tag (no other tags).
  /// Does NOT delete files on the phone. Returns count of removed memes.
  Future<int> removeOnlyImportados() async {
    final before = _memes.length;
    _memes.removeWhere((m) => m.tags.length == 1 && m.tags.first == 'importados');
    _invalidateMemesCache();
    _invalidateFilterCache();
    _allTagsCache = null;
    await _persist();
    notifyListeners();
    return before - _memes.length;
  }

  /// Remove memes by a list of file basenames (e.g. "FB_IMG_123.jpg").
  /// Does NOT delete files on the phone — only removes DB entries.
  /// Returns count of removed memes.
  Future<int> removeByBasenames(List<String> basenames) async {
    final before = _memes.length;
    final set = basenames.toSet();
    _memes.removeWhere((m) => set.contains(p.basename(m.imagePath)));
    _invalidateMemesCache();
    _invalidateFilterCache();
    _allTagsCache = null;
    await _persist();
    notifyListeners();
    return before - _memes.length;
  }

  /// Remove memes matching a predicate. Does NOT delete files.
  void removeWhere(bool Function(Meme) test) {
    _memes.removeWhere(test);
    _invalidateMemesCache();
    _invalidateFilterCache();
    _allTagsCache = null;
  }

  /// Persist current state to disk.
  Future<void> persist() async {
    await _persist();
    notifyListeners();
  }

  void setSortMode(SortMode mode) {
    _sortMode = mode;
    _invalidateFilterCache();
    if (mode == SortMode.manual && _memes.isNotEmpty) {
      _applyManualOrder();
      _invalidateMemesCache();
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
    final exportData = <Map<String, dynamic>>[];
    final files = <({String srcPath, String relPath})>[];
    for (final meme in _memes) {
      final srcPath = meme.imagePath;
      final relPath = 'images/${p.basename(srcPath)}';
      if (File(srcPath).existsSync()) {
        files.add((srcPath: srcPath, relPath: relPath));
      }
      exportData.add({
        ...meme.toJson(),
        'imagePath': relPath,
      });
    }
    final dbBytes = utf8.encode(jsonEncode(exportData));
    final tagOrderBytes = utf8.encode(jsonEncode(_tagOrder));

    // Zip the whole export off the UI thread (no temp copies of images).
    final outputPath = exportPath;
    await Isolate.run(() => _exportArchiveWorker(
        outputPath, files, dbBytes, tagOrderBytes));
    return outputPath;
  }

  Future<void> importArchive(String zipPath) async {
    final tmpDir = Directory('${_dir.path}/meme_import_tmp');
    if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
    tmpDir.createSync(recursive: true);

    // Extract the zip off the UI thread.
    await Isolate.run(() => _importArchiveWorker(zipPath, tmpDir.path));

    final memesFile = File('${tmpDir.path}/memes.json');
    if (!memesFile.existsSync()) {
      tmpDir.deleteSync(recursive: true);
      throw Exception('Arquivo memes.json não encontrado no zip');
    }
    final list = (jsonDecode(memesFile.readAsStringSync()) as List)
        .map((m) => m as Map<String, dynamic>)
        .toList();

    final importedThumbs = <String>[];
    for (final item in list) {
      final imgRel = item['imagePath'] as String? ?? '';
      final imgFile = File('${tmpDir.path}/$imgRel');
      if (imgFile.existsSync()) {
        final ext = p.extension(imgRel);
        final id = item['id'] as String;
        final newName = '$id$ext';
        final destPath = '${_dir.path}/$newName';
        imgFile.copySync(destPath);
        item['imagePath'] = destPath;
        if (ext.toLowerCase() != '.gif') {
          importedThumbs.add('$id|$destPath');
        }
      }
      _memes.add(Meme.fromJson(item));
    }

    final tagOrderFile = File('${tmpDir.path}/tag_order.json');
    if (tagOrderFile.existsSync()) {
      final raw = tagOrderFile.readAsStringSync().trim();
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _tagOrder = decoded.map((e) => e as String).toList();
        }
      } catch (_) {
        // Legacy CSV format.
        _tagOrder = raw.split(',').where((t) => t.isNotEmpty).toList();
      }
    }

    _persist();
    tmpDir.deleteSync(recursive: true);
    _invalidateMemesCache();
    for (final entry in importedThumbs) {
      final parts = entry.split('|');
      unawaited(_generateThumbnail(parts[1], parts[0]));
    }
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
    _invalidateMemesCache();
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
    _invalidateMemesCache();
    _persist();
    notifyListeners();
  }

  void reorderTags(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _tagOrder.length) return;
    final tag = _tagOrder[oldIndex];
    _tagOrder.removeAt(oldIndex);
    final insertIndex =
        (newIndex > oldIndex ? newIndex - 1 : newIndex).clamp(0, _tagOrder.length);
    _tagOrder.insert(insertIndex, tag);
    _invalidateMemesCache();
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
    _invalidateMemesCache();
  }

  Future<void> init({String? appDirPath}) async {
    final appDir = appDirPath != null
        ? Directory(appDirPath)
        : await getApplicationDocumentsDirectory();
    _appDirPath = appDir.path;
    debugPrint('[init] appDirPath: $_appDirPath');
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
    
    // AUTO-REIMPORT: If gallery_import.json exists and memes.json is empty/missing, reimport
    final reqPath = File('${appDir.path}/gallery_import.json');
    if (reqPath.existsSync() && _memes.isEmpty) {
      debugPrint('[init] Auto-reimport triggered');
      try {
        final data = jsonDecode(reqPath.readAsStringSync());
        final reqItems = data.cast<Map<String, dynamic>>();
        final validItems = <({String sourceImage, String caption, List<String> tags})>[];
        for (final r in reqItems) {
          final path = r['path'] as String?;
          if (path == null) continue;
          final file = File(path);
          if (!file.existsSync()) continue;
          final tag = r['tag'] as String? ?? '';
          final tags = tag.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
          validItems.add((sourceImage: path, caption: p.basename(path), tags: tags));
        }
        if (validItems.isNotEmpty) {
          await addMemesBatch(validItems);
        }
        reqPath.deleteSync();
        debugPrint('[init] Auto-reimport complete: ${validItems.length} items');
      } catch (e) {
        debugPrint('[init] Auto-reimport error: $e');
      }
    }
    
    // Auto-purge trash older than 30 days
    for (final m in trashedOlderThan(30)) {
      // The trashed file lives under .trash/ (basename preserved)
      final base = m.imagePath.substring(m.imagePath.lastIndexOf('/') + 1);
      final trashFile = File('${_trashDir.path}/$base');
      if (trashFile.existsSync()) trashFile.deleteSync();
      final thumb = File(m.thumbPath);
      if (thumb.existsSync()) thumb.deleteSync();
      _existingThumbs.remove(m.id);
      _memes.removeWhere((x) => x.id == m.id);
    }
    // Generate thumbnails for existing memes that don't have one.
    _existingThumbs.clear();
    unawaited(_ensureThumbnails());
    // Auto reclassify: drop memes-importados + apply theme tags from OCR
    reclassifyAll();
    _invalidateMemesCache();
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

  /// Write [content] to [target] atomically: temp file + rename.
  Future<void> _atomicWrite(File target, String content) async {
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsString(content, flush: true);
    await tmp.rename(target.path);
  }

  Future<void> _persist() async {
    if (!_dir.existsSync()) _dir.createSync(recursive: true);
    await _atomicWrite(_dbFile, Meme.encodeList(_memes));
    final tagOrderFile = File('${_dir.path}/tag_order.json');
    await _atomicWrite(tagOrderFile, jsonEncode(_tagOrder));
  }

  Future<void> persistTagOrder() async {
    final tagOrderFile = File('${_dir.path}/tag_order.json');
    await _atomicWrite(tagOrderFile, jsonEncode(_tagOrder));
  }

  void _loadTagOrder() {
    final tagOrderFile = File('${_dir.path}/tag_order.json');
    if (!tagOrderFile.existsSync()) return;
    final raw = tagOrderFile.readAsStringSync().trim();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _tagOrder = decoded.map((e) => e as String).toList();
        return;
      }
    } catch (_) {
      // Fall through to legacy CSV.
    }
    _tagOrder = raw.split(',').where((t) => t.isNotEmpty).toList();
  }

  /// Generate a 400px thumbnail from the original image (off the main isolate).
  /// GIFs are skipped (the image: decoder cannot read them).
  Future<void> _generateThumbnail(String imagePath, String memeId) async {
    try {
      final ext = p.extension(imagePath).replaceFirst('.', '').toLowerCase();
      if (ext == 'gif') return;
      if (!File(imagePath).existsSync()) return;
      final safeExt = (ext == 'png' || ext == 'webp') ? ext : 'jpg';
      final isPng = safeExt == 'png';
      final outPath = '${_thumbDir.path}/${memeId}_400.$safeExt';
      final ok = await Isolate.run(
          () => _generateThumbnailWorker(imagePath, outPath, isPng));
      if (ok != true) return;
      _existingThumbs.add(memeId);
      if (_disposed) return;
      try {
        _invalidateFilterCache();
        notifyListeners();
      } catch (_) {}
    } catch (e) {
      debugPrint('[thumb] failed for $imagePath: $e');
    }
  }

  /// Generate all missing thumbnails after init.
  Future<void> _ensureThumbnails() async {
    // Map existing old-format thumbs (named by basename) to meme UUIDs
    final oldThumbNames = <String, String>{}; // basename -> thumbPath
    try {
      if (_thumbDir.existsSync()) {
        for (final f in _thumbDir.listSync()) {
          if (!f.existsSync() || f is! File) continue;
          final name = p.basename(f.path);
          // Old format: {basenameWithoutExtension}_400.{ext}
          final oldId = name.replaceAll(RegExp(r'_400\.\w+$'), '');
          if (oldId != name) oldThumbNames[oldId] = f.path;
        }
      }
    } catch (_) {}

    final toGenerate = <({String imagePath, String id})>[];
    var mapped = 0;
    for (final m in _memes) {
      if (m.isTrashed) continue;
      if (File(m.thumbPath).existsSync()) {
        _existingThumbs.add(m.id);
      } else {
        // Try to find an old-format thumb for this meme
        final baseName = p.basenameWithoutExtension(m.imagePath);
        final oldPath = oldThumbNames[baseName];
        if (oldPath != null && File(oldPath).existsSync()) {
          // Copy the old thumb to the new UUID-based path
          try {
            File(oldPath).copySync(m.thumbPath);
            _existingThumbs.add(m.id);
            mapped++;
            continue;
          } catch (_) {}
        }
        if (p.extension(m.imagePath).toLowerCase() != '.gif') {
          toGenerate.add((imagePath: m.imagePath, id: m.id));
        }
      }
    }
    if (toGenerate.isEmpty) return;
    try {
      _thumbDir.createSync(recursive: true);
    } catch (e) {
      debugPrint('[thumb] failed to create thumbDir ${_thumbDir.path}: $e');
      return;
    }
    final list = List.of(toGenerate);
    unawaited((() async {
      for (final item in list) {
        if (_disposed) return;
        await _generateThumbnail(item.imagePath, item.id);
      }
    })());
  }

  @override
  void dispose() {
    _disposed = true;
    final recognizer = _ocrRecognizer;
    _ocrRecognizer = null;
    if (recognizer != null) {
      unawaited(recognizer.close().catchError((_) {}));
    }
    super.dispose();
  }

  /// Read EXIF UserComment from an image file. Returns null if absent.
  String? _readExifUserComment(String filePath) {
    try {
      final imgData = img.decodeImage(File(filePath).readAsBytesSync());
      if (imgData == null) return null;
      final exif = imgData.exif;
      if (exif == null) return null;
      final ifd = exif.imageIfd;
      if (!ifd.hasUserComment) return null;
      return ifd.userComment?.trim();
    } catch (_) {
      return null;
    }
  }

  /// Read XMP dc:subject from an image file. Returns list of tags or null.
  /// XMP is stored as embedded XML in the file (between <?xpacket and ?>).
  /// Format: <dc:subject><rdf:Bag><rdf:li>tag1</rdf:li>...</rdf:Bag></dc:subject>
  List<String>? _readXmpSubject(String filePath) {
    try {
      final bytes = File(filePath).readAsBytesSync();
      final str = String.fromCharCodes(
          bytes, 0, bytes.length > 100000 ? 100000 : bytes.length);
      // XMP block spans from <?xpacket begin to ?> (after "xpacket end")
      final xmpStart = str.indexOf('<?xpacket');
      if (xmpStart == -1) return null;
      final xpacketEnd = str.indexOf('xpacket end');
      if (xpacketEnd == -1) return null;
      final xmpEnd = str.indexOf('?>', xpacketEnd);
      if (xmpEnd == -1) return null;
      final xmp = str.substring(xmpStart, xmpEnd + 2);
      // Parse <rdf:li>tag</rdf:li> inside dc:subject
      final subjectBlock = xmp.indexOf('<dc:subject');
      if (subjectBlock == -1) return null;
      final bagStart = xmp.indexOf('<rdf:Bag>', subjectBlock);
      final bagEnd = xmp.indexOf('</rdf:Bag>', bagStart);
      if (bagStart == -1 || bagEnd == -1) return null;
      final bag = xmp.substring(bagStart, bagEnd);
      final liMatches = RegExp(r'<rdf:li>([^<]+)</rdf:li>').allMatches(bag);
      if (liMatches.isEmpty) return null;
      final tags = <String>[];
      for (final m in liMatches) {
        final tag = m.group(1)?.trim().toLowerCase();
        if (tag != null && tag.isNotEmpty) {
          tags.add(tag);
        }
      }
      return tags.isEmpty ? null : tags;
    } catch (_) {
      return null;
    }
  }

  /// Read tags from image metadata (EXIF UserComment first, then XMP dc:subject).
  /// UserComment format: "tag1,tag2,tag3" (comma-separated, lowercase).
  List<String> _readMetadataTags(String filePath) {
    // Try EXIF UserComment first
    final userComment = _readExifUserComment(filePath);
    if (userComment != null && userComment.isNotEmpty) {
      final tags = userComment
          .split(',')
          .map((t) => t.trim().toLowerCase())
          .where((t) => t.isNotEmpty)
          .toList();
      if (tags.isNotEmpty) return tags;
    }
    // Try XMP dc:subject
    final xmpTags = _readXmpSubject(filePath);
    if (xmpTags != null && xmpTags.isNotEmpty) return xmpTags;
    return const [];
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
    // Read metadata tags if none provided
    var finalTags = tags;
    if (finalTags.isEmpty) {
      finalTags = _readMetadataTags(sourceImage);
    }
    // Generate thumbnail (awaited so unit tests don't race dispose)
    await _generateThumbnail(dest.path, id);
    final meme = Meme(
      id: id,
      imagePath: dest.path,
      caption: caption,
      tags: finalTags,
      createdAt: DateTime.now(),
    );
    _memes.insert(0, meme);
    await _persist();
    _invalidateMemesCache();
    notifyListeners();
    // Run OCR in the background (does not block import).
    _enqueueOcr(id, dest.path);
    return dest.path;
  }

  /// Add multiple memes in one go: copies each file, creates the Meme
  /// records, and does a single persist + notify. Returns the list of
  /// destination file paths.
  Future<List<String>> addMemesBatch(
      List<({String sourceImage, String caption, List<String> tags})> items) async {
    final paths = <String>[];
    for (final item in items) {
      final id = _uuid.v4();
      final ext = item.sourceImage.split('.').last.toLowerCase();
      final extSafe = ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp']
              .contains(ext)
          ? ext
          : 'jpg';
      // Use the original path (don't copy the file)
      final destPath = item.sourceImage;
      paths.add(destPath);
      // Read metadata tags if none provided
      var finalTags = item.tags;
      if (finalTags.isEmpty) {
        finalTags = _readMetadataTags(item.sourceImage);
      }
      _memes.insert(0, Meme(
        id: id,
        imagePath: destPath,
        caption: item.caption,
        tags: finalTags,
        createdAt: DateTime.now(),
      ));
    }
    if (paths.isEmpty) return paths;
    _invalidateMemesCache();
    await _persist();
    notifyListeners();
    for (final path in paths) {
      final id = p.basenameWithoutExtension(path);
      unawaited(_generateThumbnail(path, id));
      _enqueueOcr(id, path);
    }
    return paths;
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
    final reqPath = File('${_appDirPath}/gallery_import.json');
    // Fallback: also check /sdcard/ for the JSON (useful for ADB-assisted
    // import on release builds where run-as is unavailable).
    if (!reqPath.existsSync()) {
      bool copied = false;
      // Try multiple source locations
      final sources = [
        '/sdcard/gallery_import.json',
        '/sdcard/Pictures/Memes/gallery_import.json',
        '/sdcard/Android/data/com.vfbsilva.meme_organizer/files/gallery_import.json',
      ];
      for (final src in sources) {
        if (copied) break;
        final sdPath = File(src);
        if (!sdPath.existsSync()) continue;
        // 1. Direct read
        try {
          reqPath.writeAsStringSync(sdPath.readAsStringSync());
          copied = true;
        } catch (e) {
        }
        // 2. Platform channel
        if (!copied) {
          try {
            final content = await _fileChannel.invokeMethod<String>('readFile', {
              'path': src
            });
            if (content != null && content.isNotEmpty) {
              reqPath.writeAsStringSync(content);
              copied = true;
            }
          } catch (e) {
          }
        }
        // 3. cat via Process (runs as shell user, may have access)
        if (!copied) {
          try {
            final result = await Process.run('cat', [src]);
            if (result.exitCode == 0) {
              final content = result.stdout as String;
              if (content.isNotEmpty) {
                reqPath.writeAsStringSync(content);
                copied = true;
              }
            }
          } catch (e) {
          }
        }
      }
      if (!copied) {
        return (imported: 0, skipped: 0);
      }
    }
    if (!reqPath.existsSync()) return (imported: 0, skipped: 0);
    final List raw;
    try {
      raw = jsonDecode(reqPath.readAsStringSync()) as List;
    } catch (e) {
      return (imported: 0, skipped: 0);
    }
    // Index existing images: size pre-filter + MD5 (streaming) for dup check.
    final existingSizes = <int>{};
    for (final m in _memes) {
      if (m.isTrashed) continue;
      final f = File(m.imagePath);
      if (!f.existsSync()) continue;
      try {
        existingSizes.add(f.lengthSync());
      } catch (_) {}
    }
    final seen = <String, bool>{};
    for (final m in _memes) {
      if (m.isTrashed) continue;
      final f = File(m.imagePath);
      if (!f.existsSync()) continue;
      try {
        final hash = await _hashFileStreaming(f.path);
        seen[hash] = true;
      } catch (_) {}
    }
    var imported = 0;
    var skipped = 0;
    final validItems = <({String sourceImage, String caption, List<String> tags})>[];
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
        final size = src.lengthSync();
        if (!existingSizes.contains(size)) {
          // No file with the same size exists — cannot be a duplicate.
          existingSizes.add(size);
          var tags = tag.isEmpty ? const <String>[] : tag.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
          if (tags.isEmpty) {
            tags = _readMetadataTags(path);
          }
          final caption = p.basename(path);
          validItems.add(
              (sourceImage: path, caption: caption, tags: tags));
          imported++;
          continue;
        }
        final hash = await _hashFileStreaming(src.path);
        if (seen.containsKey(hash)) {
          skipped++;
          continue;
        }
        seen[hash] = true;
        var tags2 = tag.isEmpty ? const <String>[] : tag.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
        if (tags2.isEmpty) {
          tags2 = _readMetadataTags(path);
        }
        final caption = p.basename(path);
        validItems.add(
            (sourceImage: path, caption: caption, tags: tags2));
        imported++;
      } catch (_) {
        skipped++;
      }
    }
    if (validItems.isNotEmpty) {
      await addMemesBatch(validItems);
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
      final oldSet = m.tags.toSet();
      final newSet = merged.toSet();
      if (newSet.length != oldSet.length || !oldSet.containsAll(newSet)) {
        _memes[i] = m.copyWith(tags: merged);
        updated++;
      }
    }
    if (updated > 0) {
      await _persist();
      _invalidateMemesCache();
      notifyListeners();
    }
    return updated;
  }

  /// Run on-device text recognition on [imagePath] and store the result in
  /// the meme's ocrText. Runs fully offline (google_mlkit). After OCR, also
  /// auto-classifies the meme into theme tags based on keyword matching.
  void _enqueueOcr(String id, String imagePath) {
    if (!_ocrAvailable) return;
    _ocrQueue.add((id: id, imagePath: imagePath));
    unawaited(_processOcrQueue());
  }

  Future<void> _processOcrQueue() async {
    if (_ocrProcessing) return;
    _ocrProcessing = true;
    var updated = false;
    try {
      while (_ocrQueue.isNotEmpty && _ocrAvailable && !_disposed) {
        final item = _ocrQueue.removeAt(0);
        final file = File(item.imagePath);
        if (!file.existsSync()) continue;
        _ocrRecognizer ??= mlkit.TextRecognizer();
        final input = mlkit_commons.InputImage.fromFile(file);
        final text = await _ocrRecognizer!.processImage(input);
        // Keep the first ~2000 chars to bound storage.
        final ocr = text.text.trim().substring(
            0, text.text.trim().length.clamp(0, 2000));
        final themeTags = _classifyByOcr(ocr);
        final idx = _memes.indexWhere((m) => m.id == item.id);
        if (idx != -1) {
          final m = _memes[idx];
          // Merge theme tags into existing tags (dedup, keep source tags).
          final newTags = <String>{...m.tags, ...themeTags}
              .where((t) => t.toLowerCase() != 'memes-importados')
              .toList();
          _memes[idx] = m.copyWith(ocrText: ocr, tags: newTags);
          updated = true;
        }
      }
      if (updated && !_disposed) {
        _invalidateMemesCache();
        await _persist();
        notifyListeners();
      }
    } catch (e) {
      // OCR is best-effort: mark unavailable so we stop retrying.
      _ocrAvailable = false;
      final recognizer = _ocrRecognizer;
      _ocrRecognizer = null;
      if (recognizer != null) {
        try {
          await recognizer.close();
        } catch (_) {}
      }
      _ocrQueue.clear();
      if (!_disposed) notifyListeners();
    } finally {
      _ocrProcessing = false;
    }
  }

  /// Keyword-based theme classifier. Returns theme tags found in [ocrText].
  /// Simple, deterministic, fully offline. Extensible: add entries to `_ocrThemes`.
  List<String> _classifyByOcr(String ocrText) {
    if (ocrText.isEmpty) return const [];
    final lower = ocrText.toLowerCase();
    final found = <String>[];
    for (final entry in _ocrThemes.entries) {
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
    _invalidateMemesCache();
    notifyListeners();
  }

  /// Move meme to the trash (soft delete). Returns the moved meme for the
  /// snackbar / undo. **Does NOT move the image file** — the file stays in
  /// its original location on the phone. Only the app's DB marks it as deleted.
  Future<Meme?> moveToTrash(String id) async {
    final idx = _memes.indexWhere((m) => m.id == id);
    if (idx == -1) return null;
    final meme = _memes[idx];
    final now = DateTime.now();
    // NOTE: we intentionally do NOT move/delete the image file.
    // The file stays on the phone; only the app DB marks it as deleted.
    _memes[idx] = meme.copyWith(deletedAt: now);
    _existingThumbs.remove(id);
    await _persist();
    _invalidateMemesCache();
    notifyListeners();
    return _memes[idx];
  }

  /// Restore a trashed meme back to the collection.
  /// Since the file was never moved, this just clears the deleted flag in DB.
  Future<void> restoreMeme(Meme meme) async {
    final idx = _memes.indexWhere((m) => m.id == meme.id);
    if (idx == -1) return;
    _memes[idx] = meme.copyWith(clearDeletedAt: true);
    if (File(meme.thumbPath).existsSync()) _existingThumbs.add(meme.id);
    await _persist();
    _invalidateMemesCache();
    notifyListeners();
  }

  /// Permanently delete a trashed meme from the app DB.
  /// Does NOT delete the image file on the phone.
  Future<void> deletePermanently(String id) async {
    final idx = _memes.indexWhere((m) => m.id == id);
    if (idx == -1) return;
    final thumb = File(_memes[idx].thumbPath);
    if (thumb.existsSync()) thumb.deleteSync();
    _existingThumbs.remove(id);
    _memes.removeAt(idx);
    await _persist();
    _invalidateMemesCache();
    notifyListeners();
  }

  /// Permanently delete every meme in the trash from the app DB.
  /// Does NOT delete image files on the phone.
  Future<void> emptyTrash() async {
    final trashIds = trashed.map((m) => m.id).toSet();
    for (final m in trashed) {
      final thumb = File(m.thumbPath);
      if (thumb.existsSync()) thumb.deleteSync();
    }
    _memes.removeWhere((m) => m.isTrashed);
    _existingThumbs.removeWhere((id) => trashIds.contains(id));
    await _persist();
    _invalidateMemesCache();
    notifyListeners();
  }

  Future<void> toggleFavorite(String id) async {
    final fav = _memes.firstWhere((m) => m.id == id).favorite;
    _updateMemeSync(id, favorite: !fav);
    await _persist();
  }

  void setSearchQuery(String q) {
    _searchQuery = q;
    _invalidateFilterCache();
    notifyListeners();
  }

  /// Toggle a tag in the multi-select filter
  void toggleTag(String tag) {
    if (_activeTags.contains(tag)) {
      _activeTags.remove(tag);
    } else {
      _activeTags.add(tag);
    }
    _invalidateFilterCache();
    notifyListeners();
  }

  /// Set a single active tag (replaces all)
  void setActiveTag(String? tag) {
    _activeTags.clear();
    if (tag != null) _activeTags.add(tag);
    _invalidateFilterCache();
    notifyListeners();
  }

  /// Clear all tag filters
  void clearTags() {
    _activeTags.clear();
    _recentOnly = false;
    _invalidateFilterCache();
    notifyListeners();
  }

  bool isTagActive(String tag) => _activeTags.contains(tag);

  // ── Recent filter ────────────────────────────────────────────────────
  bool get recentOnly => _recentOnly;

  void toggleRecentOnly() {
    _recentOnly = !_recentOnly;
    _invalidateFilterCache();
    notifyListeners();
  }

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

  /// Move all selected memes to the trash in a single batch.
  /// Does NOT move or delete image files — only sets the deleted flag in DB.
  Future<List<Meme>> deleteSelected() async {
    if (_selectedIds.isEmpty) return [];
    final moved = <Meme>[];
    final now = DateTime.now();
    for (var i = 0; i < _memes.length; i++) {
      final m = _memes[i];
      if (!_selectedIds.contains(m.id) || m.isTrashed) continue;
      // NOTE: we intentionally do NOT move/delete the image file.
      // The file stays on the phone; only the app DB marks it as deleted.
      _memes[i] = m.copyWith(deletedAt: now);
      _existingThumbs.remove(m.id);
      moved.add(_memes[i]);
    }
    _selectedIds.clear();
    _invalidateMemesCache();
    await _persist();
    notifyListeners();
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
    _invalidateMemesCache();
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
    _invalidateMemesCache();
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
    _invalidateMemesCache();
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
    _invalidateMemesCache();
    notifyListeners();
  }

  /// Count how many memes have a given tag (excludes trash).
  int countMemesWithTag(String tag) {
    final cache = _tagCountsCache;
    if (cache != null) return cache[tag] ?? 0;
    final counts = <String, int>{};
    for (final m in _memes) {
      if (m.isTrashed) continue;
      for (final t in m.tags) {
        counts[t] = (counts[t] ?? 0) + 1;
      }
    }
    _tagCountsCache = counts;
    return counts[tag] ?? 0;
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

  Future<void> _persistSmartFolders() async {
    await _atomicWrite(_foldersFile, SmartFolder.encodeList(_smartFolders));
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
    await _persistSmartFolders();
    _invalidateFilterCache();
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
    await _persistSmartFolders();
    _invalidateFilterCache();
    notifyListeners();
  }

  Future<void> deleteSmartFolder(String id) async {
    _smartFolders.removeWhere((f) => f.id == id);
    if (_activeFolderId == id) _activeFolderId = null;
    await _persistSmartFolders();
    _invalidateFilterCache();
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
    _invalidateFilterCache();
    notifyListeners();
  }

  // ── Duplicates ────────────────────────────────────────────────────────

  /// Find groups of duplicate images (by MD5 hash of the file).
  /// Returns only groups with 2+ members.
  Future<List<DuplicateGroup>> findDuplicates() async {
    // Size pre-filter: only files sharing a size can be duplicates.
    final bySize = <int, List<({String id, String path})>>{};
    for (final m in _memes) {
      if (m.isTrashed) continue;
      final file = File(m.imagePath);
      if (!file.existsSync()) continue;
      int size;
      try {
        size = file.lengthSync();
      } catch (_) {
        continue;
      }
      (bySize[size] ??= []).add((id: m.id, path: m.imagePath));
    }
    final candidates = bySize.entries
        .where((e) => e.value.length >= 2)
        .expand((e) => e.value)
        .toList();
    if (candidates.isEmpty) return const [];

    final hashById = await Isolate.run(() => _hashFilesBySizeWorker(candidates));

    final byHash = <String, List<Meme>>{};
    for (final entry in candidates) {
      final hash = hashById[entry.id];
      if (hash == null) continue;
      final meme = _memes.where((m) => m.id == entry.id).toList();
      if (meme.isEmpty) continue;
      (byHash[hash] ??= []).add(meme.first);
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

/// Decodes, resizes and encodes a thumbnail. Runs inside [Isolate.run]
/// (top-level so it's picklable). Returns true only if a file was written.
bool _generateThumbnailWorker(String imagePath, String outPath, bool isPng) {
  try {
    final data = img.decodeImage(File(imagePath).readAsBytesSync());
    if (data == null) return false;
    final thumb = img.copyResize(data, width: 400);
    final bytes = isPng ? img.encodePng(thumb) : img.encodeJpg(thumb, quality: 80);
    final f = File(outPath);
    f.writeAsBytesSync(bytes);
    // Verify the file was actually written
    if (!f.existsSync()) return false;
    return true;
  } catch (e) {
    return false;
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

/// Streams MD5 over each file (no full-file load). Runs inside [Isolate.run].
Future<Map<String, String>> _hashFilesBySizeWorker(
    List<({String id, String path})> entries) async {
  final result = <String, String>{};
  for (final e in entries) {
    try {
      final digest = await md5.bind(File(e.path).openRead()).first;
      result[e.id] = digest.toString();
    } catch (_) {}
  }
  return result;
}

/// MD5 of [path] via streaming (crypto's `md5.bind`), off the UI thread.
Future<String> _hashFileStreaming(String path) =>
    Isolate.run(() async => (await md5.bind(File(path).openRead()).first).toString());

/// Zips the given files + JSON payloads into [outputPath] inside the isolate.
void _exportArchiveWorker(
    String outputPath,
    List<({String srcPath, String relPath})> files,
    List<int> dbBytes,
    List<int> tagOrderBytes) {
  final encoder = ZipFileEncoder();
  encoder.create(outputPath);
  for (final f in files) {
    final src = File(f.srcPath);
    if (src.existsSync()) {
      encoder.addFile(src, f.relPath);
    }
  }
  encoder.addArchiveFile(ArchiveFile('memes.json', dbBytes.length, dbBytes));
  encoder.addArchiveFile(
      ArchiveFile('tag_order.json', tagOrderBytes.length, tagOrderBytes));
  encoder.close();
}

/// Extracts [zipPath] into [destDir] inside the isolate (streaming).
void _importArchiveWorker(String zipPath, String destDir) {
  final dir = Directory(destDir);
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  dir.createSync(recursive: true);
  final input = InputFileStream(zipPath);
  try {
    final archive = ZipDecoder().decodeBuffer(input);
    for (final file in archive) {
      final filePath = '${dir.path}/${file.name}';
      if (file.isFile) {
        final parent = Directory(p.dirname(filePath));
        if (!parent.existsSync()) parent.createSync(recursive: true);
        final content = file.content;
        if (content is List<int>) {
          File(filePath).writeAsBytesSync(content);
        }
      }
    }
  } finally {
    input.closeSync();
  }
}
// EXTENSION: Auto-import helper (temporary, remove after use)
extension AutoImportHelper on MemeProvider {
  /// Clear all memes and re-import from the JSON file
  Future<void> autoReimport() async {
    // 1. Clear all
    await clearAllMemes();
    
    // 2. Read the gallery_import.json
    final reqPath = File('${_dir.path}/../../gallery_import.json');
    if (!reqPath.existsSync()) return;
    
    final data = jsonDecode(reqPath.readAsStringSync());
    final reqItems = data.cast<Map<String, dynamic>>();
    
    // 3. Add all with original paths
    final validItems = <({String sourceImage, String caption, List<String> tags})>[];
    for (final r in reqItems) {
      final path = r['path'] as String?;
      if (path == null) continue;
      final file = File(path);
      if (!file.existsSync()) continue;
      final tag = r['tag'] as String? ?? '';
      final tags = tag.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
      validItems.add((sourceImage: path, caption: p.basename(path), tags: tags));
    }
    
    if (validItems.isNotEmpty) {
      await addMemesBatch(validItems);
    }
  }
}
