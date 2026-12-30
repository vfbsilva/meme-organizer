import 'package:flutter_test/flutter_test.dart';
import 'package:meme_organizer/models/meme.dart';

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
  });
}
