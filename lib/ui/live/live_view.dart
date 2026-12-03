// Platform view for the live player page: WebView on Android, iframe on the web.
export 'live_view_stub.dart' if (dart.library.js_interop) 'live_view_web.dart' if (dart.library.io) 'live_view_mobile.dart';
