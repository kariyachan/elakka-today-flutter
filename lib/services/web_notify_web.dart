import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

// Browser notifications (the Notification API) for the web app. They show while the app is
// open in a tab, including a background or minimised one. There is no push server, so
// nothing arrives once the tab is closed.

bool get webNotifySupported => globalContext.has('Notification');

/// 'granted' | 'denied' | 'default' | 'unsupported'
String webNotifyPermission() => webNotifySupported ? web.Notification.permission : 'unsupported';

/// Ask for permission. Browsers allow this only straight after a click or tap.
Future<String> webNotifyRequest() async {
  if (!webNotifySupported) return 'unsupported';
  final result = await web.Notification.requestPermission().toDart;
  return result.toDart;
}

/// Show a notification, replacing the previous price notification (same tag).
/// Returns false if it couldn't be shown: no permission, or a browser that only allows
/// notifications from a service worker (Chrome on Android).
bool webNotifyShow(String title, String body) {
  if (webNotifyPermission() != 'granted') return false;
  try {
    web.Notification(title, web.NotificationOptions(body: body, icon: 'icons/Icon-192.png', tag: 'elakka-price-change'));
    return true;
  } on Object {
    return false;
  }
}
