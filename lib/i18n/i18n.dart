import 'strings.g.dart';
import 'strings_app.dart';

/// App languages. Digits stay in the en-IN style in both; words come from the string tables.
enum Lang { en, ml }

/// The current language, held at module level so plain functions (formatters) can translate.
/// AppState changes it and rebuilds the UI.
class I18n {
  I18n._();
  static Lang lang = Lang.en;

  static Lang parse(String? code) => code == 'ml' ? Lang.ml : Lang.en;
}

final RegExp _placeholder = RegExp(r'\{(\w+)\}');

String _lookup(String key) {
  if (I18n.lang == Lang.ml) {
    final ml = appStringsMl[key] ?? stringsMl[key];
    if (ml != null) return ml;
  }
  return appStringsEn[key] ?? stringsEn[key] ?? key;
}

/// Translate [key] into the current language, filling `{placeholders}` from [vars].
/// Falls back to English, then to the key itself.
String t(String key, [Map<String, Object?> vars = const {}]) {
  final template = _lookup(key);
  if (vars.isEmpty) return template;
  return template.replaceAllMapped(_placeholder, (m) {
    final name = m.group(1)!;
    return vars.containsKey(name) ? '${vars[name]}' : m.group(0)!;
  });
}

/// Count-dependent text: picks `<base>_one` or `<base>_other` and fills `{n}`.
String tn(String base, int n, [Map<String, Object?> vars = const {}]) =>
    t('${base}_${n == 1 ? 'one' : 'other'}', {'n': n, ...vars});
