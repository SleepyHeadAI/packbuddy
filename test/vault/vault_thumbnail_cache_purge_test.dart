import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/vault_thumbnail_widget.dart';

import '../support/unwrapped_source.dart';

Uint8List _plaintext(int length) =>
    Uint8List.fromList(List.generate(length, (i) => i % 250 + 1));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(VaultThumbnailCache.purge);

  group('VaultThumbnailCache.purge (vault lock wipes decrypted bytes)', () {
    test('zeroes every cached buffer and empties the cache', () {
      final first = _plaintext(64);
      final second = _plaintext(128);
      final generation = VaultThumbnailCache.generation;
      VaultThumbnailCache.set('a', (
        bytes: first,
        size: null,
      ), generation: generation);
      VaultThumbnailCache.set('b', (
        bytes: second,
        size: null,
      ), generation: generation);
      expect(VaultThumbnailCache.length, 2);

      VaultThumbnailCache.purge();

      expect(first.every((b) => b == 0), isTrue);
      expect(second.every((b) => b == 0), isTrue);
      expect(VaultThumbnailCache.length, 0);
      expect(VaultThumbnailCache.get('a'), isNull);
      expect(VaultThumbnailCache.get('b'), isNull);
    });

    test('a load that started before the lock cannot refill the cache', () {
      final generation = VaultThumbnailCache.generation;
      VaultThumbnailCache.purge(); // vault locked while the tile was decrypting
      final stale = _plaintext(32);

      final cached = VaultThumbnailCache.set('late', (
        bytes: stale,
        size: null,
      ), generation: generation);

      expect(cached, isFalse);
      expect(stale.every((b) => b == 0), isTrue);
      expect(VaultThumbnailCache.get('late'), isNull);
    });

    testWidgets('evicts the decoded thumbnails from the Flutter ImageCache', (
      tester,
    ) async {
      final imageCache = PaintingBinding.instance.imageCache;
      final provider = VaultThumbnailCache.provider(
        'doc',
        _plaintext(16),
        width: 96,
      );
      final key = await provider.obtainKey(ImageConfiguration.empty);
      final image = (await tester.runAsync(() => createTestImage()))!;
      imageCache.putIfAbsent(
        key,
        () => OneFrameImageStreamCompleter(
          SynchronousFuture(ImageInfo(image: image)),
        ),
      );
      expect(imageCache.containsKey(key), isTrue);

      VaultThumbnailCache.purge();
      await tester.pump();

      expect(imageCache.containsKey(key), isFalse);
    });
  });

  test('every vault lock path purges the thumbnail cache', () {
    final source = readUnwrappedSource(
      'lib/features/vault/presentation/controllers/vault_controller.dart',
    );
    for (final method in [
      'void lockVault() {',
      'Future<void> removePin() async {',
      'void resetState() {',
    ]) {
      final body = source.substring(source.indexOf(method));
      expect(
        body.substring(0, body.indexOf('}')),
        contains('VaultThumbnailCache.purge();'),
        reason: '$method must wipe decrypted thumbnails',
      );
    }
  });
}
