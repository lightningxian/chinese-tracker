// Owner 2026-12-01: makes a photo smaller before it is uploaded (longest
// side [maxSide] px, JPEG). On the web the browser does the work; elsewhere
// the photo is returned unchanged. Returns the same object when nothing was
// gained, so callers can tell with `identical`.
export 'photo_shrink_stub.dart' if (dart.library.html) 'photo_shrink_web.dart';
