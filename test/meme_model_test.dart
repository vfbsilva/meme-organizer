import 'package:flutter_test/flutter_test.dart';
import 'package:meme_organizer/models/meme.dart';
import 'package:meme_organizer/models/smart_folder.dart';

void main() {
  group('Meme model', () {
    test('fromJson → toJson roundtrip', () {
      final json = {
        'id': 'abc-123',
        'imagePath': '/storage/emulated/0/Pictures/test.png',
        'caption': 'Meme de teste',
        'tags': ['a', 'b'],
        'createdAt': '2024-01-01T00:00:00.000Z',
        'favorite': true,
        'manualOrder': null,
      };
      final meme = Meme.fromJson(json);
      expect(meme.id, 'abc-123');
      expect(meme.imagePath, '/storage/emulated/0/Pictures/test.png');
      expect(meme.caption, 'Meme de teste');
      expect(meme.tags, ['a', 'b']);
      expect(meme.favorite, isTrue);

      final out = meme.toJson();
      expect(out['id'], 'abc-123');
      expect(out['tags'], ['a', 'b']);
      expect(out['favorite'], true);
    });

    test('fromJson com campos ausentes usa defaults', () {
      final meme = Meme.fromJson({
        'id': 'x',
        'imagePath': '/a.png',
        'createdAt': '2024-01-01T00:00:00.000Z',
      });
      expect(meme.caption, '');
      expect(meme.tags, isEmpty);
      expect(meme.favorite, isFalse);
    });

    test('copyWith preserva campos não alterados', () {
      final original = Meme(
        id: '1',
        imagePath: '/a.png',
        caption: 'orig',
        tags: ['x', 'y'],
        createdAt: DateTime(2024),
      );
      final updated = original.copyWith(caption: 'novo', favorite: true);
      expect(updated.id, original.id);
      expect(updated.imagePath, original.imagePath);
      expect(updated.tags, ['x', 'y']);
      expect(updated.caption, 'novo');
      expect(updated.favorite, isTrue);
    });

    test('copyWith com tags null preserva original', () {
      final original = Meme(
        id: '1',
        imagePath: '/a.png',
        caption: 'orig',
        tags: ['keep'],
        createdAt: DateTime(2024),
      );
      final updated = original.copyWith(caption: 'changed');
      expect(updated.tags, ['keep']);
    });

    test('thumbPath gera caminho derivado de imagePath', () {
      final meme = Meme(
        id: 'm1',
        imagePath: '/data/memes/abc123.jpg',
        caption: '',
        tags: [],
        createdAt: DateTime(2024),
      );
      expect(meme.thumbPath, '/data/memes/thumbs/abc123_400.jpg');

      final png = Meme(
        id: 'm2',
        imagePath: '/data/memes/def456.png',
        caption: '',
        tags: [],
        createdAt: DateTime(2024),
      );
      expect(png.thumbPath, '/data/memes/thumbs/def456_400.png');
    });

    test('encodeList / decodeList roundtrip', () {
      final memes = [
        Meme(id: 'a', imagePath: '/a.jpg', caption: 'first', tags: ['x'],
            createdAt: DateTime(2024, 1, 1), favorite: true),
        Meme(id: 'b', imagePath: '/b.png', caption: 'second', tags: [],
            createdAt: DateTime(2024, 2, 1)),
      ];
      final encoded = Meme.encodeList(memes);
      final decoded = Meme.decodeList(encoded);
      expect(decoded, hasLength(2));
      expect(decoded[0].id, 'a');
      expect(decoded[0].caption, 'first');
      expect(decoded[0].favorite, isTrue);
      expect(decoded[1].id, 'b');
    });

    test('decodeList com null/empty retorna lista vazia', () {
      expect(Meme.decodeList(null), isEmpty);
      expect(Meme.decodeList(''), isEmpty);
    });

    test('ocrText e deletedAt roundtrip', () {
      final meme = Meme(
        id: 'ocr1',
        imagePath: '/a.png',
        caption: 'com texto',
        tags: [],
        createdAt: DateTime(2024, 3, 1),
        ocrText: 'texto reconhecido pelo mlkit',
      );
      expect(meme.isTrashed, isFalse);
      expect(meme.deletedAt, isNull);

      final out = Meme.decodeList(Meme.encodeList([meme])).single;
      expect(out.ocrText, 'texto reconhecido pelo mlkit');
      expect(out.deletedAt, isNull);

      final trashed = meme.copyWith(deletedAt: DateTime(2024, 3, 2));
      expect(trashed.isTrashed, isTrue);
      expect(trashed.deletedAt, DateTime(2024, 3, 2));
      final restored = trashed.copyWith(clearDeletedAt: true);
      expect(restored.isTrashed, isFalse);
      expect(restored.deletedAt, isNull);
    });

    test('isTrashed reflete deletedAt', () {
      final clean = Meme(id: 'c', imagePath: '/c.png',
          createdAt: DateTime(2024));
      expect(clean.isTrashed, isFalse);
      final trashed = clean.copyWith(deletedAt: DateTime(2024, 1, 15));
      expect(trashed.isTrashed, isTrue);
    });
  });

  group('SmartFolder model', () {
    test('matches usa AND (todas as tags precisam estar)', () {
      final folder = SmartFolder(
        id: 'f1',
        name: 'CD+TI',
        tags: ['cd', 'ti'],
        createdAt: DateTime(2024),
      );
      expect(folder.matches(memeTags: ['cd', 'ti']), isTrue);
      expect(folder.matches(memeTags: ['cd', 'ti', 'extra']), isTrue);
      expect(folder.matches(memeTags: ['cd']), isFalse);
      expect(folder.matches(memeTags: []), isFalse);
    });

    test('matches com tags vazias casa com tudo', () {
      final folder = SmartFolder(
          id: 'f2', name: 'Tudo', tags: [], createdAt: DateTime(2024));
      expect(folder.matches(memeTags: ['x']), isTrue);
      expect(folder.matches(memeTags: []), isTrue);
    });

    test('encodeList / decodeList roundtrip', () {
      final folders = [
        SmartFolder(
            id: 'a',
            name: 'Pasta A',
            tags: ['x', 'y'],
            createdAt: DateTime(2024, 1, 1, 10)),
        SmartFolder(
            id: 'b', name: 'Pasta B', tags: [], createdAt: DateTime(2024, 2, 1)),
      ];
      final decoded = SmartFolder.decodeList(SmartFolder.encodeList(folders));
      expect(decoded, hasLength(2));
      expect(decoded[0].id, 'a');
      expect(decoded[0].name, 'Pasta A');
      expect(decoded[0].tags, ['x', 'y']);
      expect(decoded[1].tags, isEmpty);
    });

    test('decodeList com null/empty retorna lista vazia', () {
      expect(SmartFolder.decodeList(null), isEmpty);
      expect(SmartFolder.decodeList(''), isEmpty);
    });
  });
}
