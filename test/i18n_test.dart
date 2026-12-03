import 'dart:io';

import 'package:elakka_today/i18n/i18n.dart';
import 'package:elakka_today/i18n/strings.g.dart';
import 'package:elakka_today/i18n/strings_app.dart';
import 'package:flutter_test/flutter_test.dart';

Set<String> placeholders(String s) => RegExp(r'\{(\w+)\}').allMatches(s).map((m) => m.group(1)!).toSet();

void main() {
  tearDown(() => I18n.lang = Lang.en);

  test('every text key used in lib/ exists in English and Malayalam', () {
    final used = <String>{};
    final call = RegExp(r"\bt\(\s*'([a-zA-Z0-9_.]+)'|\btn\(\s*'([a-zA-Z0-9_.]+)'|key: '([a-z]+\.[a-zA-Z0-9_.]+)'|'((?:rates|calc|alert|src|live)\.[a-zA-Z0-9_.]+)'");
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))) {
      for (final m in call.allMatches(f.readAsStringSync())) {
        final key = m.group(1) ?? m.group(2) ?? m.group(3) ?? m.group(4);
        if (key == null) continue;
        if (m.group(2) != null) {
          used.addAll(['${key}_one', '${key}_other']);
        } else {
          used.add(key);
        }
      }
    }
    final en = {...stringsEn, ...appStringsEn};
    final ml = {...stringsMl, ...appStringsMl};
    expect(used.where((k) => !en.containsKey(k)), isEmpty, reason: 'missing in English');
    expect(used.where((k) => !ml.containsKey(k)), isEmpty, reason: 'missing in Malayalam');
  });

  test('Malayalam uses the same placeholders as English', () {
    final en = {...stringsEn, ...appStringsEn};
    final ml = {...stringsMl, ...appStringsMl};
    for (final k in en.keys) {
      if (ml[k] == null) continue;
      expect(placeholders(ml[k]!), placeholders(en[k]!), reason: k);
    }
  });

  test('fills placeholders and falls back to English', () {
    expect(t('simple.sessionAvg', {'price': '₹2,873'}), 'Average ₹2,873');
    I18n.lang = Lang.ml;
    expect(t('simple.sessionAvg', {'price': '₹2,873'}), 'ശരാശരി ₹2,873');
    expect(tn('common.auctions', 1), isNot(contains('{n}')));
    expect(t('no.such.key'), 'no.such.key');
  });
}
