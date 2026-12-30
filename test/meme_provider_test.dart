import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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

    test('deleteMeme remove do provider e retorna o meme', () async {
      final img = await _createTestPng(tmpDir, 'del.png');
      await provider.addMeme(sourceImage: img);
      final id = provider.memes.single.id;
      expect(provider.memes, hasLength(1));

      final deleted = await provider.deleteMeme(id);
      expect(deleted, isNotNull);
      expect(deleted!.id, id);
      expect(provider.memes, isEmpty);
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
      expect(provider.memes, hasLength(1));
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

    test('AND filter: filtered retorna apenas memes com TODAS as tags', () async {
      final img = await _createTestPng(tmpDir, 'and.png');
      await provider.addMeme(sourceImage: img, tags: ['cd', 'ti']); // m1
      await provider.addMeme(sourceImage: img, tags: ['cd']);       // m2
      await provider.addMeme(sourceImage: img, tags: ['ti']);       // m3

      provider.toggleTag('cd');
      provider.toggleTag('ti');
      expect(provider.filtered, hasLength(1));
      expect(provider.filtered.single.tags, ['cd', 'ti']);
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
  });
}