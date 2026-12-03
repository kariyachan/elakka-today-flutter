// Checks that every text key used in lib/ exists in English and Malayalam, without Flutter.
// (test/i18n_test.dart does the same under `flutter test`.)  Usage: node tool/check_keys.mjs
import { readFileSync, readdirSync } from 'node:fs';
import path from 'node:path';

const files = [];
(function walk(dir) {
  for (const e of readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p);
    else if (p.endsWith('.dart') && !p.endsWith('.g.dart')) files.push(p);
  }
})('lib');

function keysOf(file, name) {
  const src = readFileSync(file, 'utf8');
  const start = src.indexOf(`const Map<String, String> ${name} = {`);
  if (start < 0) throw new Error(`${name} not found in ${file}`);
  const end = src.indexOf('\n};', start);
  return new Set([...src.slice(start, end).matchAll(/^ {2}'([^']+)':/gm)].map((m) => m[1]));
}

const en = new Set([...keysOf('lib/i18n/strings.g.dart', 'stringsEn'), ...keysOf('lib/i18n/strings_app.dart', 'appStringsEn')]);
const ml = new Set([...keysOf('lib/i18n/strings.g.dart', 'stringsMl'), ...keysOf('lib/i18n/strings_app.dart', 'appStringsMl')]);

const used = new Set();
for (const f of files) {
  const s = readFileSync(f, 'utf8');
  for (const m of s.matchAll(/\bt\(\s*'([a-zA-Z0-9_.]+)'/g)) used.add(m[1]);
  for (const m of s.matchAll(/\btn\(\s*'([a-zA-Z0-9_.]+)'/g)) used.add(`${m[1]}_one`).add(`${m[1]}_other`);
  for (const m of s.matchAll(/'((?:rates|calc|alert|src|live)\.[a-zA-Z0-9_.]+)'/g)) used.add(m[1]);
}
const missingEn = [...used].filter((k) => !en.has(k));
const missingMl = [...used].filter((k) => !ml.has(k));
console.log(`${used.size} keys used; missing in English: ${JSON.stringify(missingEn)}; missing in Malayalam: ${JSON.stringify(missingMl)}`);
process.exitCode = missingEn.length || missingMl.length ? 1 : 0;
