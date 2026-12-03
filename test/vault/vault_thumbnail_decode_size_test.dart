import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/vault_thumbnail_widget.dart';

void main() {
  group('coverDecodeSize (vault grid thumbnails decode at tile size)', () {
    const tile = Size(160, 200); // portrait grid tile
    const dpr = 3.0;

    test('a portrait photo is bounded by width and still covers the tile', () {
      final size = coverDecodeSize(tile, const Size(3000, 4000), dpr);
      expect(size, (width: 480, height: null));
      // Decoded 480 x 640 px covers the 480 x 600 px tile without upscaling.
      expect(480 * 4000 / 3000, greaterThanOrEqualTo(tile.height * dpr));
    });

    test('a landscape passport scan is bounded by height, not width', () {
      final size = coverDecodeSize(tile, const Size(4000, 2800), dpr);
      expect(size, (width: null, height: 600));
      // Decoded ~857 x 600 px still covers the 480 px wide tile.
      expect(600 * 4000 / 2800, greaterThanOrEqualTo(tile.width * dpr));
    });

    test('an image with the tile aspect ratio is bounded by width', () {
      expect(coverDecodeSize(tile, const Size(800, 1000), dpr), (
        width: 480,
        height: null,
      ));
    });

    test('unknown or unbounded sizes leave the decode size alone', () {
      const none = (width: null, height: null);
      expect(coverDecodeSize(Size.zero, const Size(10, 10), dpr), none);
      expect(coverDecodeSize(tile, Size.zero, dpr), none);
      expect(
        coverDecodeSize(
          const Size(double.infinity, 200),
          const Size(10, 10),
          dpr,
        ),
        none,
      );
    });
  });
}
