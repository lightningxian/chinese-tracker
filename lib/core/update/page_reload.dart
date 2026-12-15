// Owner 2026-12-15 (in-app update): reloads the web page; nothing on phones.
export 'page_reload_stub.dart'
    if (dart.library.js_interop) 'page_reload_web.dart';
