/// App-wide settings. The site URL can be overridden at build time, e.g.
/// `flutter build web --dart-define=SITE_URL=https://example.org/elakka-today/`.
class AppConfig {
  AppConfig._();

  /// The Elakka Today website, which publishes the price data (refreshed by its GitHub
  /// Actions workflow from the Spices Board) and hosts the live-stream player page.
  static const String siteUrl = String.fromEnvironment('SITE_URL', defaultValue: 'https://kariyachan.github.io/elakka-today/');

  static Uri dataFile(String name) => Uri.parse('${siteUrl}data/$name');

  /// Privacy policy (public/privacy.html in the website repo); covers the apps too.
  static Uri get privacyPolicy => Uri.parse('${siteUrl}privacy.html');

  /// Live auction player page (public/live.html in the website repo). [centre] is the centre
  /// picked last time, which the page opens on.
  static Uri livePlayer({required String lang, required bool dark, String? centre}) => Uri.parse(
      '${siteUrl}live.html?lang=$lang&theme=${dark ? 'dark' : 'light'}${centre == null ? '' : '&centre=$centre'}');

  /// Centre ids the player page uses.
  static const List<String> liveCentres = ['bodi', 'puttady'];

  /// The centre the player opens on until the viewer picks one.
  static const String defaultLiveCentre = 'puttady';

  /// The Spices Board's official live e-auction channels (listed on its website).
  static const List<({String key, String url})> liveChannels = [
    (key: 'live.bodi', url: 'https://www.youtube.com/c/SpicesBoardIndiaMarketingBodieauction/streams'),
    (key: 'live.puttady', url: 'https://www.youtube.com/@sbeauctionputtady/streams'),
  ];

  static const String sourceUrl = 'https://www.indianspices.com/marketing/price/domestic/daily-price-small.html';

  /// The Spices Board's small page listing only the latest results (~125 KB). The Android
  /// app reads it directly when the website's published data is older than [staleAfter].
  static final Uri spicesBoardLatest = Uri.parse('https://www.indianspices.com/marketing/price/domestic/daily-price.html');
  static const Duration staleAfter = Duration(minutes: 15);

  /// Don't read the Spices Board page more often than this from one device.
  static const Duration directMinGap = Duration(minutes: 10);

  /// How often an open app checks the small status file for newly published results.
  static const Duration pollInterval = Duration(minutes: 5);

  /// Android background check for price alerts (WorkManager's minimum is 15 minutes).
  static const Duration backgroundInterval = Duration(minutes: 30);

  static const String appVersion = '1.0.0';
}
