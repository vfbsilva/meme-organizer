import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_organizer/models/meme.dart';
import 'package:meme_organizer/providers/meme_provider.dart';

/// Cria um meme de teste direto na lista interna (via addMeme com imagem fake).
/// Como addMeme copia o arquivo, usamos um PNG mínimo.
Future<String> _createTestPng(Directory dir, String name) async {
  final f = File('${dir.path}/$name');
  // 1x1 PNG (minimum valid)
  f.writeAsBytesSync([
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // signature
    0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, // IHDR
    0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
    0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, // IDAT
    0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
    0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, // IEND
    0x42, 0x60, 0x82,
  ]);
  return f.path;
}

void main() {
  late Directory tmpDir;
  late MemeProvider provider;

  setUp(() async {
    tmpDir = await Directory.systemTemp.createTemp('meme_prov_');
    provider = MemeProvider();
    await provider.init(appDirPath: tmpDir.path);
    // init() chama _persistTheme() (async) — aguarda o flush do microtask
    await Future<void>.delayed(Duration.zero);
  });

  tearDown(() async {
    if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
  });

  // ---------- CRUD ----------

  group('CRUD', () {
    test('addMeme adiciona e persiste em disco', () async {
      final img = await _createTestPng(tmpDir, 'test1.png');
      await provider.addMeme(sourceImage: img, caption: 'Test', tags: ['tag1']);
      expect(provider.memes, hasLength(1));
      expect(provider.memes.single.caption, 'Test');
      expect(provider.memes.single.tags, ['tag1']);

      final dbFile = File('${tmpDir.path}/memes.json');
      expect(dbFile.existsSync(), isTrue);
    });

    test('moveToTrash move para a lixeira e restaura', () async {
      final img = await _createTestPng(tmpDir, 'del.png');
      await provider.addMeme(sourceImage: img, caption: 'a excluir');
      final id = provider.memes.single.id;
      expect(provider.memes, hasLength(1));
      expect(provider.filtered, hasLength(1));

      final deleted = await provider.moveToTrash(id);
      expect(deleted, isNotNull);
      expect(deleted!.id, id);
      // filtered now excludes trashed
      expect(provider.filtered, isEmpty);
      // but the record is still in memes (trashed)
      expect(provider.memes, hasLength(1));
      expect(provider.memes.single.isTrashed, isTrue);
      expect(provider.trashed, hasLength(1));

      // Restore
      await provider.restoreMeme(deleted);
      expect(provider.memes.single.isTrashed, isFalse);
      expect(provider.filtered, hasLength(1));
      expect(provider.trashed, isEmpty);
    });

    test('deletePermanently remove o registro e o arquivo', () async {
      final img = await _createTestPng(tmpDir, 'perm.png');
      await provider.addMeme(sourceImage: img);
      final id = provider.memes.single.id;
      await provider.moveToTrash(id);
      expect(provider.trashed, hasLength(1));

      await provider.deletePermanently(id);
      expect(provider.memes, isEmpty);
      expect(provider.trashed, isEmpty);
    });

    test('emptyTrash esvazia tudo', () async {
      final img = await _createTestPng(tmpDir, 'et.png');
      await provider.addMeme(sourceImage: img);
      await provider.addMeme(sourceImage: img);
      await provider.addMeme(sourceImage: img);
      final ids = provider.memes.map((m) => m.id).toList();
      for (final id in ids) {
        await provider.moveToTrash(id);
      }
      expect(provider.trashed, hasLength(3));
      await provider.emptyTrash();
      expect(provider.memes, isEmpty);
      expect(provider.trashed, isEmpty);
    });

    test('updateMeme altera caption e favorite', () async {
      final img = await _createTestPng(tmpDir, 'upd.png');
      await provider.addMeme(sourceImage: img, caption: 'before');
      final id = provider.memes.single.id;

      await provider.updateMeme(id, caption: 'after', favorite: true);
      expect(provider.memes.single.caption, 'after');
      expect(provider.memes.single.favorite, isTrue);
    });

    test('updateMeme com tags substitui a lista', () async {
      final img = await _createTestPng(tmpDir, 'tags.png');
      await provider.addMeme(sourceImage: img, tags: ['a', 'b']);
      final id = provider.memes.single.id;

      await provider.updateMeme(id, tags: ['c']);
      expect(provider.memes.single.tags, ['c']);
    });

    test('toggleFavorite alterna', () async {
      final img = await _createTestPng(tmpDir, 'fav.png');
      await provider.addMeme(sourceImage: img);
      final id = provider.memes.single.id;
      expect(provider.memes.single.favorite, isFalse);

      await provider.toggleFavorite(id);
      expect(provider.memes.single.favorite, isTrue);

      await provider.toggleFavorite(id);
      expect(provider.memes.single.favorite, isFalse);
    });

    test('init recupera dados de disco (2º provider)', () async {
      final img = await _createTestPng(tmpDir, 'persist.png');
      await provider.addMeme(sourceImage: img, caption: 'saved', tags: ['x']);

      final provider2 = MemeProvider();
      await provider2.init(appDirPath: tmpDir.path);
      expect(provider2.memes, hasLength(1));
      expect(provider2.memes.single.caption, 'saved');
      expect(provider2.memes.single.tags, ['x']);
    });
  });

  // ---------- Multi-select ----------

  group('Multi-select', () {
    test('toggleSelection adiciona e remove', () async {
      final img1 = await _createTestPng(tmpDir, 's1.png');
      final img2 = await _createTestPng(tmpDir, 's2.png');
      await provider.addMeme(sourceImage: img1);
      await provider.addMeme(sourceImage: img2);

      final ids = provider.memes.map((m) => m.id).toList();

      provider.toggleSelection(ids[0]);
      expect(provider.selectedIds, {ids[0]});

      provider.toggleSelection(ids[1]);
      expect(provider.selectedIds, {ids[0], ids[1]});

      provider.toggleSelection(ids[0]);
      expect(provider.selectedIds, {ids[1]});
    });

    test('selectAllVisible seleciona todos visíveis', () async {
      final img = await _createTestPng(tmpDir, 'sel.png');
      await provider.addMeme(sourceImage: img);
      await provider.addMeme(sourceImage: img);

      provider.selectAllVisible(provider.memes);
      expect(provider.selectedCount, 2);
    });

    test('clearSelection limpa', () async {
      final img = await _createTestPng(tmpDir, 'clr.png');
      await provider.addMeme(sourceImage: img);
      final id = provider.memes.single.id;

      provider.toggleSelection(id);
      expect(provider.hasSelection, isTrue);

      provider.clearSelection();
      expect(provider.hasSelection, isFalse);
    });

    test('deleteSelected remove todos os selecionados', () async {
      final img = await _createTestPng(tmpDir, 'batch.png');
      final ids = <String>[];
      for (var i = 0; i < 3; i++) {
        await provider.addMeme(sourceImage: img);
        ids.add(provider.memes.first.id);
      }
      provider.toggleSelection(ids[0]);
      provider.toggleSelection(ids[2]);

      final deleted = await provider.deleteSelected();
      expect(deleted, hasLength(2));
      // Memes moved to trash stay in _memes (as trashed); only
      // non-trashed (filtered) drops to 1.
      expect(provider.filtered, hasLength(1));
      expect(provider.trashed, hasLength(2));
      expect(provider.hasSelection, isFalse);
    });

    test('toggleFavoriteSelected alterna favorito em lote', () async {
      final img = await _createTestPng(tmpDir, 'batchfav.png');
      await provider.addMeme(sourceImage: img);
      await provider.addMeme(sourceImage: img);

      provider.selectAllVisible(provider.memes);
      await provider.toggleFavoriteSelected();
      expect(provider.memes.every((m) => m.favorite), isTrue);

      await provider.toggleFavoriteSelected();
      expect(provider.memes.every((m) => !m.favorite), isTrue);
    });
  });

  // ---------- Tags / filtros ----------

  group('Tags', () {
    test('toggleTag ativa e desativa filtro', () async {
      final img = await _createTestPng(tmpDir, 't1.png');
      await provider.addMeme(sourceImage: img, tags: ['cd', 'ti']);

      provider.toggleTag('cd');
      expect(provider.activeTags, {'cd'});
      expect(provider.isTagActive('cd'), isTrue);

      provider.toggleTag('cd');
      expect(provider.activeTags, isEmpty);
      expect(provider.isTagActive('cd'), isFalse);
    });

    test('OR filter: filtered retorna memes com QUALQUER das tags ativas', () async {
      final img = await _createTestPng(tmpDir, 'and.png');
      await provider.addMeme(sourceImage: img, tags: ['cd', 'ti']); // m1
      await provider.addMeme(sourceImage: img, tags: ['cd']);       // m2
      await provider.addMeme(sourceImage: img, tags: ['ti']);       // m3

      provider.toggleTag('cd');
      provider.toggleTag('ti');
      // OR: m1 (cd+ti), m2 (cd), m3 (ti) → todos
      expect(provider.filtered, hasLength(3));
    });

    test('OR filter: tag única filtra apenas quem tem aquela tag', () async {
      final img = await _createTestPng(tmpDir, 'orf.png');
      await provider.addMeme(sourceImage: img, tags: ['cd', 'ti']); // m1
      await provider.addMeme(sourceImage: img, tags: ['cd']);       // m2
      await provider.addMeme(sourceImage: img, tags: ['ti']);       // m3
      await provider.addMeme(sourceImage: img, tags: ['outro']);    // m4

      provider.toggleTag('cd');
      // OR com 1 tag = quem tem 'cd': m1, m2
      expect(provider.filtered, hasLength(2));
      expect(provider.filtered.map((m) => m.tags).every((t) => t.contains('cd')), isTrue);
    });

    test('countMemesWithTag conta corretamente', () async {
      final img = await _createTestPng(tmpDir, 'cnt.png');
      await provider.addMeme(sourceImage: img, tags: ['cd', 'ti']);
      await provider.addMeme(sourceImage: img, tags: ['cd']);
      await provider.addMeme(sourceImage: img, tags: ['ti']);

      expect(provider.countMemesWithTag('cd'), 2);
      expect(provider.countMemesWithTag('ti'), 2);
      expect(provider.countMemesWithTag('xyz'), 0);
    });

    test('removeTagFromAll remove de todos + limpa filtro', () async {
      final img = await _createTestPng(tmpDir, 'rta.png');
      await provider.addMeme(sourceImage: img, tags: ['cd', 'ti']);
      await provider.addMeme(sourceImage: img, tags: ['cd']);
      await provider.addMeme(sourceImage: img, tags: ['outro']);

      provider.toggleTag('cd');
      expect(provider.activeTags, {'cd'});

      await provider.removeTagFromAll('cd');
      expect(provider.memes[2].tags, ['ti']); // 3º adicionado = index 2
      expect(provider.memes[1].tags, isEmpty); // 2º adicionado = index 1
      expect(provider.memes[0].tags, ['outro']); // 1º adicionado = index 0
      expect(provider.activeTags, isEmpty);
    });

    test('allTags lista únicas ordenadas', () async {
      final img = await _createTestPng(tmpDir, 'at.png');
      await provider.addMeme(sourceImage: img, tags: ['zeta', 'alpha']);
      await provider.addMeme(sourceImage: img, tags: ['alpha']);

      expect(provider.allTags, ['alpha', 'zeta']);
    });
  });

  // ---------- Theme mode ----------

  group('Theme mode', () {
    test('inicia como system (default)', () {
      expect(provider.themeMode, ThemeMode.system);
    });

    test('ciclo: system → dark → light → system', () {
      expect(provider.themeMode, ThemeMode.system);

      provider.toggleThemeMode();
      expect(provider.themeMode, ThemeMode.dark);

      provider.toggleThemeMode();
      expect(provider.themeMode, ThemeMode.light);

      provider.toggleThemeMode();
      expect(provider.themeMode, ThemeMode.system);
    });

    test('persiste tema em disco (2º provider lê o valor)', () async {
      provider.toggleThemeMode(); // dark
      provider.toggleThemeMode(); // light
      // _persistTheme é async fire-and-forget — aguarda o flush
      await Future<void>.delayed(const Duration(milliseconds: 200));

      final p2 = MemeProvider();
      await p2.init(appDirPath: tmpDir.path);
      expect(p2.themeMode, ThemeMode.light);
    });
  });

  // ---------- Search ----------

  group('Search', () {
    test('searchQuery filtra por caption (case-insensitive)', () async {
      final img = await _createTestPng(tmpDir, 'search.png');
      await provider.addMeme(sourceImage: img, caption: 'Meme da Tarde');
      await provider.addMeme(sourceImage: img, caption: 'Outro meme');

      provider.setSearchQuery('tarde');
      expect(provider.filtered, hasLength(1));
      expect(provider.filtered.single.caption, 'Meme da Tarde');

      provider.setSearchQuery('');
      expect(provider.filtered, hasLength(2));
    });

    test('searchQuery também busca em tags', () async {
      final img = await _createTestPng(tmpDir, 'searchtag.png');
      await provider.addMeme(sourceImage: img, caption: '', tags: ['gato']);
      await provider.addMeme(sourceImage: img, caption: 'cachorro', tags: []);

      provider.setSearchQuery('gato');
      expect(provider.filtered, hasLength(1));
    });

    test('searchQuery também busca em ocrText', () async {
      final img = await _createTestPng(tmpDir, 'ocr.png');
      await provider.addMeme(sourceImage: img, caption: '');
      final id = provider.memes.single.id;
      // Simulate OCR text being set (the real path is async/MLKit)
      await provider.updateMeme(id, ocrText: 'gato miao ocr');
      provider.setSearchQuery('miao');
      expect(provider.filtered, hasLength(1));
      provider.setSearchQuery('');
    });
    test('OR filter: 3 tags ativas, 2 memes com tag compartilhada', () async {
      final img = await _createTestPng(tmpDir, 'shared.png');
      // a e b têm 'comum'; c só 'c'
      await provider.addMeme(sourceImage: img, tags: ['comum', 'a']);
      await provider.addMeme(sourceImage: img, tags: ['comum', 'b']);
      await provider.addMeme(sourceImage: img, tags: ['c']);
      final a = provider.memes[2];
      final b = provider.memes[1];

      // Todas as 3 ativas → todos entram
      provider.toggleTag('comum');
      provider.toggleTag('a');
      provider.toggleTag('c');
      expect(provider.filtered, hasLength(3));

      // Só 'comum' → só a e b
      provider.toggleTag('a');   // desativa
      provider.toggleTag('c');   // desativa
      expect(provider.filtered, hasLength(2));
      final ids = provider.filtered.map((m) => m.id).toSet();
      expect(ids, {a.id, b.id});
    });

    test('OR filter: tag que não existe em nenhum meme retorna vazio', () async {
      final img = await _createTestPng(tmpDir, 'notag.png');
      await provider.addMeme(sourceImage: img, tags: ['x']);

      provider.toggleTag('nao-existe');
      expect(provider.filtered, isEmpty);
    });

    test('clearActiveTag limpa todos os filtros de tag', () async {
      final img = await _createTestPng(tmpDir, 'clr.png');
      await provider.addMeme(sourceImage: img, tags: ['a']);
      await provider.addMeme(sourceImage: img, tags: ['b']);

      provider.toggleTag('a');
      expect(provider.filtered, hasLength(1));
      provider.toggleTag('b');
      expect(provider.filtered, hasLength(2));

      provider.clearTags();
      expect(provider.filtered, hasLength(2));
    });

    test('searchQuery com busca vazia mostra todos', () async {
      final img = await _createTestPng(tmpDir, 'srch.png');
      await provider.addMeme(sourceImage: img, caption: 'aaaa');
      await provider.addMeme(sourceImage: img, caption: 'bbbb');

      provider.setSearchQuery('');
      expect(provider.filtered, hasLength(2));
    });

    test('searchQuery busca em caption E tags E ocrText', () async {
      final img = await _createTestPng(tmpDir, 'srch2.png');
      await provider.addMeme(sourceImage: img, caption: 'sol');
      await provider.addMeme(sourceImage: img, caption: '', tags: ['lua']);
      await provider.addMeme(sourceImage: img, caption: 'chuva');
      // _memes[0]=chuva, [1]=lua, [2]=sol
      final mSol = provider.memes[2];
      final mLua = provider.memes[1];

      // Busca por tag
      provider.setSearchQuery('lua');
      expect(provider.filtered, hasLength(1));
      expect(provider.filtered.single.id, mLua.id);

      // Busca por caption
      provider.setSearchQuery('sol');
      expect(provider.filtered, hasLength(1));
      expect(provider.filtered.single.id, mSol.id);

      // Busca por OCR
      await provider.addMeme(sourceImage: img, caption: '');
      final m3 = provider.memes[0];
      await provider.updateMeme(m3.id, ocrText: 'texto-ocr-unico');
      provider.setSearchQuery('texto-ocr-unico');
      expect(provider.filtered, hasLength(1));
      expect(provider.filtered.single.id, m3.id);

      provider.setSearchQuery('');
    });
  });

  // ---------- Recentes ----------

  group('Recentes (últimos 7 dias)', () {
    test('toggleRecentOnly filtra apenas memes recentes', () async {
      final img = await _createTestPng(tmpDir, 'recent.png');
      await provider.addMeme(sourceImage: img, caption: 'recente');
      await provider.addMeme(sourceImage: img, caption: 'outro');

      // Sem filtro: todos aparecem
      expect(provider.recentOnly, isFalse);
      expect(provider.filtered, hasLength(2));

      // Com filtro: só recentes
      provider.toggleRecentOnly();
      expect(provider.recentOnly, isTrue);
      expect(provider.filtered, isNotEmpty);
      for (final m in provider.filtered) {
        expect(m.createdAt.isAfter(DateTime.now().subtract(const Duration(days: 7))), isTrue);
      }

      // Desliga: todos voltam
      provider.toggleRecentOnly();
      expect(provider.filtered, hasLength(2));
    });

    test('recentOnly + tag filter combinam (AND)', () async {
      final img = await _createTestPng(tmpDir, 'recent_tag.png');
      await provider.addMeme(sourceImage: img, caption: 'a', tags: ['x']);
      await provider.addMeme(sourceImage: img, caption: 'b', tags: ['y']);

      provider.toggleTag('x');
      expect(provider.filtered, hasLength(1));

      provider.toggleRecentOnly();
      // 'x' é recente e tem tag → ainda aparece
      expect(provider.filtered, hasLength(1));
      expect(provider.filtered.single.caption, 'a');

      provider.clearTags();
      expect(provider.filtered, hasLength(2));
      expect(provider.recentOnly, isFalse);
    });

    test('clearTags desliga recentOnly', () async {
      final img = await _createTestPng(tmpDir, 'recent_clear.png');
      await provider.addMeme(sourceImage: img, caption: 'a');

      provider.toggleRecentOnly();
      expect(provider.recentOnly, isTrue);

      provider.toggleTag('qualquer');
      provider.clearTags();
      expect(provider.recentOnly, isFalse);
      expect(provider.filtered, hasLength(1));
    });
  });

  // ---------- Trash ----------

  group('Trash', () {
    test('moveToTrash é soft-delete: arquivo fica no celular, DB marca deletedAt', () async {
      final img = await _createTestPng(tmpDir, 'tr1.png');
      await provider.addMeme(sourceImage: img, caption: 'lixo');
      final id = provider.memes.single.id;
      final originalPath = provider.memes.single.imagePath;
      expect(File(originalPath).existsSync(), isTrue);

      final deleted = await provider.moveToTrash(id);
      // Soft-delete: arquivo NÃO é movido nem apagado — só o DB muda.
      expect(File(originalPath).existsSync(), isTrue);
      expect(deleted!.deletedAt, isNotNull);
      expect(provider.trashed, hasLength(1));

      await provider.restoreMeme(deleted);
      expect(File(originalPath).existsSync(), isTrue);
      expect(provider.trashed, isEmpty);
      expect(provider.filtered, hasLength(1));
    });

    test('filtered exclui lixeira; trashed lista apenas lixeira', () async {
      final img = await _createTestPng(tmpDir, 'tr2.png');
      await provider.addMeme(sourceImage: img);
      await provider.addMeme(sourceImage: img);
      final ids = provider.memes.map((m) => m.id).toList();
      await provider.moveToTrash(ids[0]);

      expect(provider.filtered, hasLength(1));
      expect(provider.trashed, hasLength(1));
      expect(provider.filtered.single.id, ids[1]);
    });

    test('init auto-purga lixeira com mais de 30 dias', () async {
      final img = await _createTestPng(tmpDir, 'tr3.png');
      await provider.addMeme(sourceImage: img);
      final id = provider.memes.single.id;
      await provider.moveToTrash(id);
      // Force deletedAt to 40 days ago by rewriting memes.json
      final db = File('${tmpDir.path}/memes.json');
      final memes = Meme.decodeList(db.readAsStringSync());
      memes[0] = memes[0].copyWith(
          deletedAt: DateTime.now().subtract(const Duration(days: 40)));
      db.writeAsStringSync(Meme.encodeList(memes));

      final p2 = MemeProvider();
      await p2.init(appDirPath: tmpDir.path);
      // The old trashed meme should have been purged (record + file)
      expect(p2.memes, isEmpty);
      expect(p2.trashed, isEmpty);
    });
  });

  // ---------- Smart folders ----------

  group('Smart folders', () {
    test('addSmartFolder cria e persiste', () async {
      await provider.addSmartFolder(name: 'Favoritos CD', tags: ['cd']);
      expect(provider.smartFolders, hasLength(1));
      expect(provider.smartFolders.single.name, 'Favoritos CD');
      expect(provider.smartFolders.single.tags, ['cd']);

      final f = File('${tmpDir.path}/smart_folders.json');
      expect(f.existsSync(), isTrue);
    });

    test('openFolder filtra por tags AND', () async {
      final img = await _createTestPng(tmpDir, 'sf1.png');
      await provider.addMeme(sourceImage: img, tags: ['cd', 'ti']); // matches
      await provider.addMeme(sourceImage: img, tags: ['cd']); // partial
      await provider.addMeme(sourceImage: img, tags: ['ti']); // partial

      await provider.addSmartFolder(name: 'CD+TI', tags: ['cd', 'ti']);
      final folder = provider.smartFolders.single;
      provider.openFolder(folder.id);

      expect(provider.activeFolderId, folder.id);
      expect(provider.filtered, hasLength(1));
      expect(provider.filtered.single.tags, ['cd', 'ti']);
      expect(provider.activeFolderCount(), 1);

      // Close folder again
      provider.openFolder(folder.id);
      expect(provider.activeFolderId, isNull);
      expect(provider.filtered, hasLength(3));
    });

    test('deleteSmartFolder limpa activeFolderId se for a ativa', () async {
      await provider.addSmartFolder(name: 'X', tags: ['a']);
      final folder = provider.smartFolders.single;
      provider.openFolder(folder.id);
      expect(provider.activeFolderId, folder.id);

      await provider.deleteSmartFolder(folder.id);
      expect(provider.smartFolders, isEmpty);
      expect(provider.activeFolderId, isNull);
    });

    test('renameSmartFolder altera o nome', () async {
      await provider.addSmartFolder(name: 'Antigo', tags: ['a']);
      final id = provider.smartFolders.single.id;
      await provider.renameSmartFolder(id, 'Novo');
      expect(provider.smartFolders.single.name, 'Novo');
    });

    test('init carrega smart folders de disco (2º provider)', () async {
      await provider.addSmartFolder(name: 'Persist', tags: ['z']);
      final p2 = MemeProvider();
      await p2.init(appDirPath: tmpDir.path);
      expect(p2.smartFolders, hasLength(1));
      expect(p2.smartFolders.single.name, 'Persist');
      expect(p2.smartFolders.single.tags, ['z']);
    });
  });

  // ---------- Duplicates ----------

  group('Duplicates', () {
    // Helper: write a PNG whose bytes vary with [seed] (unique hash).
    Future<String> makePng(Directory dir, String name,
        {bool duplicateOf = false, String dupName = ''}) async {
      final f = File('${dir.path}/$name');
      // Base 1x1 PNG, but tweak a byte per call so hashes differ.
      final bytes = <int>[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
        0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
        0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41,
        0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
        0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44,
        0xAE, 0x42, 0x60, 0x82,
      ];
      if (duplicateOf) {
        // Copy the exact bytes of another file → identical hash.
        final src = File('${dir.path}/$dupName');
        src.copySync(f.path);
      } else {
        // Vary a byte deterministically per name so each unique name
        // produces a distinct hash, while duplicateOf copies stay identical.
        var seed = 0;
        for (final c in name.codeUnits) {
          seed = (seed + c) & 0xFF;
        }
        bytes[55] = seed == 0 ? 1 : seed;
        f.writeAsBytesSync(bytes);
      }
      return f.path;
    }

    test('findDuplicates agrupa arquivos idênticos por hash', () async {
      // First image (unique)
      final a = await makePng(tmpDir, 'dupa.png');
      await provider.addMeme(sourceImage: a);
      // Identical copy of the first image
      final b = await makePng(tmpDir, 'dupb.png', duplicateOf: true,
          dupName: 'dupa.png');
      await provider.addMeme(sourceImage: b);
      // A third, different image
      final c = await makePng(tmpDir, 'dupc.png');
      await provider.addMeme(sourceImage: c);

      final groups = await provider.findDuplicates();
      expect(groups, hasLength(1));
      expect(groups.single.members, hasLength(2));
      expect(groups.single.extras, hasLength(1));
    });

    test('findDuplicates ignora lixeira', () async {
      final a = await makePng(tmpDir, 'dt1.png');
      await provider.addMeme(sourceImage: a);
      final b = await makePng(tmpDir, 'dt2.png',
          duplicateOf: true, dupName: 'dt1.png');
      await provider.addMeme(sourceImage: b);
      final ids = provider.memes.map((m) => m.id).toList();
      await provider.moveToTrash(ids[0]);

      final groups = await provider.findDuplicates();
      // Only one non-trashed copy remains → no group
      expect(groups, isEmpty);
    });

    test('findDuplicates com coleção vazia retorna vazio', () async {
      final groups = await provider.findDuplicates();
      expect(groups, isEmpty);
    });
  });

  group('Reclassificar por tema (OCR)', () {
    test('reclassifyAll remove memes-importados e aplica tags de tema', () async {
      // Add a meme with the memes-importados tag
      final src = await _createTestPng(tmpDir, 'reclass.png');
      await provider.addMeme(sourceImage: src, tags: ['memes-importados']);
      // Manually set ocrText (bypass OCR which needs a real recognizer)
      final id = provider.memes.first.id;
      await provider.updateMeme(id, ocrText: 'O VOTO MAIS CARO É O VOTO DO EVANGÉLICO. POLÍTICA E RELIGIÃO.');

      final updated = await provider.reclassifyAll();
      expect(updated, greaterThan(0));

      final meme = provider.memes.firstWhere((m) => m.id == id);
      expect(meme.tags, isNot(contains('memes-importados')));
      expect(meme.tags, contains('politica'));
      expect(meme.tags, contains('religiao'));
    });

    test('reclassifyAll com memes sem ocrText só remove a tag genérica', () async {
      final src = await _createTestPng(tmpDir, 'reclass2.png');
      await provider.addMeme(sourceImage: src, tags: ['memes-importados']);
      final id = provider.memes.first.id;
      // ocrText is empty (OCR not run yet)

      final updated = await provider.reclassifyAll();
      expect(updated, greaterThan(0));

      final meme = provider.memes.firstWhere((m) => m.id == id);
      expect(meme.tags, isNot(contains('memes-importados')));
      // No theme tags added (empty OCR)
      expect(meme.tags.where((t) => t != 'memes-importados'), isEmpty);
    });

    test('reclassifyAll é idempotente (2ª chamada não muda nada)', () async {
      final src = await _createTestPng(tmpDir, 'reclass3.png');
      await provider.addMeme(sourceImage: src, tags: ['memes-importados']);
      final id = provider.memes.first.id;
      await provider.updateMeme(id, ocrText: 'FUTEBOL BRASILEIRO: O GRIEMISTA É O CAMPEÃO');

      final first = await provider.reclassifyAll();
      expect(first, greaterThan(0));

      // Second run: tags already updated → 0 changes
      final second = await provider.reclassifyAll();
      expect(second, 0);
    });

    test('classificação por tema: keywords corretas', () async {
      final src = await _createTestPng(tmpDir, 'reclass4.png');
      await provider.addMeme(sourceImage: src, tags: ['memes-importados']);
      final id = provider.memes.first.id;
      await provider.updateMeme(id, ocrText: 'NVidia GPU 4070 e o futuro da IA');

      await provider.reclassifyAll();
      final meme = provider.memes.firstWhere((m) => m.id == id);
      expect(meme.tags, contains('tech'));
    });
  });
}