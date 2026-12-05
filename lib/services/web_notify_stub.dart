// Browser notifications are web-only; Android uses flutter_local_notifications, and tests
// have neither.

bool get webNotifySupported => false;

/// 'granted' | 'denied' | 'default' | 'unsupported'
String webNotifyPermission() => 'unsupported';

Future<String> webNotifyRequest() async => 'unsupported';

bool webNotifyShow(String title, String body) => false;
