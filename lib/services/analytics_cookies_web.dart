import 'package:web/web.dart' as web;

/// Remove the Google Analytics cookies (`_ga`, `_ga_<id>`) after statistics are turned off.
/// They are set on the site's domain and its parent domains, so expire them on each.
void clearAnalyticsCookies() {
  final names = web.document.cookie
      .split(';')
      .map((c) => c.split('=').first.trim())
      .where((n) => n == '_ga' || n.startsWith('_ga_') || n == '_gid');
  final parts = web.window.location.hostname.split('.');
  final domains = <String>['', for (var i = 0; i < parts.length - 1; i++) parts.sublist(i).join('.')];
  for (final name in names) {
    for (final domain in domains) {
      final scope = domain.isEmpty ? '' : '; domain=.$domain';
      web.document.cookie = '$name=; expires=Thu, 01 Jan 1970 00:00:00 GMT; path=/$scope';
    }
  }
}
