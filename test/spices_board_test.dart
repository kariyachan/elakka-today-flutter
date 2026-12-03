import 'package:elakka_today/data/models.dart';
import 'package:elakka_today/data/repository.dart';
import 'package:elakka_today/logic/spices_board.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Same markup as the Spices Board's daily-price page on 01-12-2026.
const _page = '''
<div class="tabstable"> <h2>Daily Auction Price of Small Cardamom </h2><br />
<table width="100%" border="0" cellpadding="0" cellspacing="0">
<tr> <td colspan="8" align="center"><strong>Daily Auction Price of Small Cardamom</strong></td> </tr>
<tr> <td width="8%" align="center"><strong>Sno</strong></td> <td width="11%" align="center"><strong>Date of Auction</strong></td>
<td width="15%" align="center"><strong>Auctioneer</strong></td> <td width="10%" align="center"><strong>No.of Lots</strong></td>
<td width="20%" align="center"><strong>Total Qty Arrived (Kgs)</strong></td> <td width="13%" align="center"><strong>Qty Sold (Kgs)</strong></td>
<td width="11%" align="center"><strong>MaxPrice (Rs./Kg)</strong></td> <td width="11%" align="center"><strong>MinPrice (Rs./Kg)</strong></td>
<td width="12%" align="center"><strong>Avg.Price (Rs./Kg)</strong></td> </tr>
<tr> <td align="center">1</td> <td align="center">01-Dec-2026</td> <td>Header Systems (India) Limited, Nedumkandam</td>
<td align="center">245</td> <td align="center">75190</td> <td align="center">69288.5</td> <td align="center">3309.00</td>
<td align="center">2582.00</td> <td align="center">2878.51</td> </tr>
<tr> <td align="center">2</td> <td align="center">01-Dec-2026</td> <td>Bad   Row &amp; Co</td>
<td align="center">10</td> <td align="center">100</td> <td align="center">500</td> <td align="center">3000</td>
<td align="center">2000</td> <td align="center">2500</td> </tr>
</table>
''';

void main() {
  test('reads and validates the latest-price table', () {
    final rows = parseLatestPage(_page);
    expect(rows.length, 1); // the second row sold more than arrived, so it's dropped
    final r = rows.single;
    expect(r.date, '2026-12-01');
    expect(r.auctioneer, 'Header Systems (India) Limited, Nedumkandam');
    expect(r.avg, 2878.51);
    expect(r.min, 2582);
    expect(r.max, 3309);
    expect(r.sold, 69288.5);
    expect(r.isUnpublished, isTrue);
  });

  test('cleans numbers and dates like the website', () {
    expect(parseSourceDate('01-Dec-2026'), '2026-12-01');
    expect(parseSourceDate('1-dec-2026'), '2026-12-01');
    expect(parseSourceDate('Sno'), isNull);
    expect(parseSourceNumber('3169.59.00').value, 3169.59);
    expect(parseSourceNumber('1,05,313.2').value, 105313.2);
    expect(parseSourceNumber('').value, isNull);
  });

  test('a changed page layout is reported, not silently empty', () {
    expect(() => parseLatestPage('<html>maintenance</html>'), throwsFormatException);
  });

  test('only results the website has not published are added', () {
    final latest = parseLatestPage(_page);
    expect(unpublished(latest, const []), hasLength(1));
    const published = AuctionRecord(id: '5971', date: '2026-12-01', auctioneer: 'Header Systems (India) Limited, Nedumkandam', lots: 245, sold: 69288.5, avg: 2878.51);
    expect(unpublished(latest, [published]), isEmpty);
  });

  test('the repository stamps a first-seen time and keeps it between checks', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var calls = 0;
    final repo = AuctionRepository(prefs, client: MockClient((req) async {
      calls++;
      return http.Response(_page, 200);
    }));
    final first = await repo.fetchUnpublished(const []);
    expect(first.single.seenAt, isNotNull);
    final again = await repo.fetchUnpublished(const []); // within the 10-minute gap: no new request
    expect(calls, 1);
    expect(again.single.avg, 2878.51);
    final forced = await repo.fetchUnpublished(const [], force: true);
    expect(calls, 2);
    expect(forced.single.seenAt, first.single.seenAt);
  });
}
