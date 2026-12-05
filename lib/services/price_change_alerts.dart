import '../data/settings.dart';
import '../logic/analytics.dart';
import '../logic/price_change.dart';
import 'notifications.dart';

// Shared by the open app (web and Android) and the Android background check. The stored
// key (Settings.changeNotified) means each published result notifies once, whichever of
// them sees it first.

typedef ShowNotification = Future<void> Function(String title, String body);

/// If price-change notifications are on and [comparison] holds a result newer than the
/// last one notified or seen, show a notification. Returns true if one was shown.
Future<bool> notifyPriceChange(Settings settings, LatestComparison? comparison, {ShowNotification? show}) async {
  if (!settings.changeAlerts) return false;
  final change = priceChangeOf(comparison);
  if (change == null || !change.isNewerThan(settings.changeNotified)) return false;
  settings.changeNotified = change.key; // before showing, so the other side won't repeat it
  await (show ?? Notifications.showPriceChange)(priceChangeTitle(change), priceChangeBody(change));
  return true;
}

/// Record the result on screen as seen, without a notification: when the notifications are
/// turned on, and when the app opens (the visitor sees the price there).
void markPriceChangeSeen(Settings settings, LatestComparison? comparison) {
  final change = priceChangeOf(comparison);
  if (change != null && change.isNewerThan(settings.changeNotified)) settings.changeNotified = change.key;
}
