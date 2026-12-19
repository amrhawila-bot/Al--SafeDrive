import 'dart:typed_data';

/// Converts an Android YUV_420_888 frame (three planes: Y, U, V)
/// to NV21, the single-plane format ML Kit accepts on Android.
///
/// NV21 layout: all Y samples (row-major, tightly packed), then
/// interleaved V,U pairs at half resolution in each dimension.
///
/// The source planes may have row padding ([yRowStride] etc. larger
/// than the visible width) and interleaved chroma samples
/// ([uPixelStride]/[vPixelStride] == 2 on many Samsung devices,
/// where U and V planes are views into one semi-planar buffer).
/// Both are honoured here; bytes outside the visible image are
/// never read as pixels.
///
/// Throws [ArgumentError] if a plane is too small for the declared
/// dimensions/strides, so a malformed frame fails loudly in tests
/// instead of silently producing a corrupt image.
Uint8List yuv420ToNv21({
  required int width,
  required int height,
  required Uint8List yPlane,
  required Uint8List uPlane,
  required Uint8List vPlane,
  required int yRowStride,
  required int uRowStride,
  required int vRowStride,
  int yPixelStride = 1,
  int uPixelStride = 1,
  int vPixelStride = 1,
}) {
  if (width <= 0 || height <= 0) {
    throw ArgumentError('width/height must be positive: ${width}x$height');
  }
  final chromaWidth = (width + 1) ~/ 2;
  final chromaHeight = (height + 1) ~/ 2;

  void checkPlane(String name, Uint8List plane, int rows, int cols,
      int rowStride, int pixelStride) {
    if (rowStride <= 0 || pixelStride <= 0) {
      throw ArgumentError('$name stride must be positive');
    }
    final needed = (rows - 1) * rowStride + (cols - 1) * pixelStride + 1;
    if (plane.length < needed) {
      throw ArgumentError(
          '$name plane too small: ${plane.length} bytes, need $needed');
    }
  }

  checkPlane('Y', yPlane, height, width, yRowStride, yPixelStride);
  checkPlane('U', uPlane, chromaHeight, chromaWidth, uRowStride, uPixelStride);
  checkPlane('V', vPlane, chromaHeight, chromaWidth, vRowStride, vPixelStride);

  final out = Uint8List(width * height + chromaWidth * chromaHeight * 2);
  var o = 0;
  for (var row = 0; row < height; row++) {
    final base = row * yRowStride;
    if (yPixelStride == 1) {
      out.setRange(o, o + width, yPlane, base);
      o += width;
    } else {
      for (var col = 0; col < width; col++) {
        out[o++] = yPlane[base + col * yPixelStride];
      }
    }
  }
  for (var row = 0; row < chromaHeight; row++) {
    final uBase = row * uRowStride;
    final vBase = row * vRowStride;
    for (var col = 0; col < chromaWidth; col++) {
      // NV21 chroma order is V first, then U.
      out[o++] = vPlane[vBase + col * vPixelStride];
      out[o++] = uPlane[uBase + col * uPixelStride];
    }
  }
  return out;
}
