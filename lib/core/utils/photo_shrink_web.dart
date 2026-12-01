// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
// Same browser API as file_download_web.dart.

import 'dart:async';
import 'dart:html' as html;
import 'dart:math' as math;
import 'dart:typed_data';

/// Draws the photo on a canvas at most [maxSide] px on its longest side and
/// saves it as JPEG. The browser applies the phone's rotation (EXIF) when it
/// draws. Any problem, or no gain, gives the original bytes back.
Future<Uint8List> shrinkPhoto(Uint8List bytes, {int maxSide = 1600, double quality = 0.82}) async {
  final url = html.Url.createObjectUrlFromBlob(html.Blob([bytes]));
  try {
    final img = html.ImageElement(src: url);
    await img.onLoad.first.timeout(const Duration(seconds: 20));
    final w = img.naturalWidth;
    final h = img.naturalHeight;
    if (w <= 0 || h <= 0) return bytes;
    final longest = math.max(w, h);
    // Already small: keep it as it is.
    if (longest <= maxSide && bytes.length <= 1024 * 1024) return bytes;
    final scale = longest > maxSide ? maxSide / longest : 1.0;
    final cw = (w * scale).round();
    final ch = (h * scale).round();
    final canvas = html.CanvasElement(width: cw, height: ch);
    canvas.context2D.drawImageScaled(img, 0, 0, cw, ch);
    final blob = await canvas.toBlob('image/jpeg', quality);
    final reader = html.FileReader()..readAsArrayBuffer(blob);
    await reader.onLoad.first;
    final result = reader.result;
    final out = result is ByteBuffer
        ? result.asUint8List()
        : result is Uint8List
            ? result
            : null;
    if (out == null || out.isEmpty || out.length >= bytes.length) return bytes;
    return out;
  } catch (_) {
    return bytes;
  } finally {
    html.Url.revokeObjectUrl(url);
  }
}
