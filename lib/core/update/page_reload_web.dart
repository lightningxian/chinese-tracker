import 'package:web/web.dart' as web;

/// Loads the newest web app (index.html and flutter_bootstrap.js are served
/// with no-cache, so a reload fetches the new build).
void reloadAppPage() => web.window.location.reload();
