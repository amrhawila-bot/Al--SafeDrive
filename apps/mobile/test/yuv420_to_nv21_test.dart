import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/domain/yuv420_to_nv21.dart';

void main() {
  group('yuv420ToNv21', () {
    test('tightly packed planes convert with V before U', () {
      final out = yuv420ToNv21(
        width: 4,
        height: 2,
        yPlane: Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]),
        uPlane: Uint8List.fromList([10, 11]),
        vPlane: Uint8List.fromList([20, 21]),
        yRowStride: 4,
        uRowStride: 2,
        vRowStride: 2,
      );
      expect(out, [1, 2, 3, 4, 5, 6, 7, 8, 20, 10, 21, 11]);
    });

    test('row padding is skipped, never read as pixels', () {
      // 720x480-style frame scaled down: rows padded with 0xEE.
      final out = yuv420ToNv21(
        width: 4,
        height: 4,
        yPlane: Uint8List.fromList([
          1, 2, 3, 4, 0xEE, 0xEE, //
          5, 6, 7, 8, 0xEE, 0xEE,
          9, 10, 11, 12, 0xEE, 0xEE,
          13, 14, 15, 16, 0xEE, 0xEE,
        ]),
        uPlane: Uint8List.fromList([10, 11, 0xEE, 12, 13, 0xEE]),
        vPlane: Uint8List.fromList([20, 21, 0xEE, 22, 23, 0xEE]),
        yRowStride: 6,
        uRowStride: 3,
        vRowStride: 3,
      );
      expect(out, [
        1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, //
        20, 10, 21, 11, 22, 12, 23, 13,
      ]);
    });

    test('semi-planar chroma (pixelStride 2, Samsung style)', () {
      // U and V are offset views into one interleaved VU buffer:
      // V at even offsets, U at odd offsets.
      final vu = Uint8List.fromList([20, 10, 21, 11, 22, 12, 23, 13]);
      final out = yuv420ToNv21(
        width: 4,
        height: 4,
        yPlane: Uint8List.fromList(List.generate(16, (i) => i + 1)),
        uPlane: Uint8List.sublistView(vu, 1),
        vPlane: Uint8List.sublistView(vu, 0),
        yRowStride: 4,
        uRowStride: 4,
        vRowStride: 4,
        uPixelStride: 2,
        vPixelStride: 2,
      );
      expect(out.sublist(16), [20, 10, 21, 11, 22, 12, 23, 13]);
    });

    test('output size for 720x480 is width*height*3/2', () {
      const w = 720, h = 480;
      final out = yuv420ToNv21(
        width: w,
        height: h,
        yPlane: Uint8List(w * h),
        uPlane: Uint8List((w ~/ 2) * (h ~/ 2)),
        vPlane: Uint8List((w ~/ 2) * (h ~/ 2)),
        yRowStride: w,
        uRowStride: w ~/ 2,
        vRowStride: w ~/ 2,
      );
      expect(out.length, w * h * 3 ~/ 2);
    });

    test('undersized plane throws instead of corrupting', () {
      expect(
        () => yuv420ToNv21(
          width: 4,
          height: 4,
          yPlane: Uint8List(4),
          uPlane: Uint8List(4),
          vPlane: Uint8List(4),
          yRowStride: 4,
          uRowStride: 2,
          vRowStride: 2,
        ),
        throwsArgumentError,
      );
    });
  });
}
