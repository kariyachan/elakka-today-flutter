import '../config.dart';
import '../data/models.dart';
import '../i18n/i18n.dart';
import 'analytics.dart';
import 'format.dart';

// Plain-text price summary for WhatsApp. Facts only, with the source and a "not live
// bidding" note, in the current app language. Matches the website's src/lib/share.ts.

const _maxNames = 2;

String _arrow(double change) => change > 0 ? '▲' : (change < 0 ? '▼' : '•');

String buildPriceSummary(LatestComparison comparison, List<AuctionRecord> sessions, {String url = AppConfig.siteUrl}) {
  final latest = comparison.latest;
  final lines = <String>['🌿 ${t('share.title', {'date': formatDate(latest.key)})}'];

  var avgLine = t('share.avg', {'price': formatPrice(latest.avg)});
  final previous = comparison.previous;
  if (previous != null && comparison.change != null && comparison.changePct != null) {
    avgLine += ' ${t('share.change', {
      'arrow': _arrow(comparison.change!),
      'amount': formatPrice(comparison.change!.abs()),
      'pct': '${comparison.changePct!.abs().toStringAsFixed(2)}%',
      'date': formatDate(previous.key),
    })}';
  }
  lines.add(avgLine);

  if (latest.max != null || latest.min != null) {
    lines.add(t('share.range', {'high': formatPrice(latest.max, decimals: false), 'low': formatPrice(latest.min, decimals: false)}));
  }

  final names = sessions.map((s) => s.auctioneer).toSet().toList();
  final auctions = tn('common.auctions', latest.sessions);
  lines.add(names.isNotEmpty && names.length <= _maxNames ? '$auctions · ${names.join(', ')}' : auctions);

  lines
    ..add(t('share.note'))
    ..add(url);
  return lines.join('\n');
}

/// WhatsApp "click to chat" link with the text filled in.
Uri whatsAppLink(String text) => Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
