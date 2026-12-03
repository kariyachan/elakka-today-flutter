// Applies Elakka Today's settings to the android/ and web/ folders that `flutter create`
// generates. Safe to run more than once. Usage (from the project folder):
//   node tool/configure_platforms.mjs
//
// - Play Store application ID io.github.kariyachan.elakkatoday (can't change after the first upload)
// - Internet permission (release builds don't get it by default), app name, link handling
// - Core library desugaring (required by flutter_local_notifications)
// - Release signing from android/key.properties (kept out of git)
// - Web page title, description and manifest

import { existsSync, readFileSync, writeFileSync } from 'node:fs';

const APP_ID = 'io.github.kariyachan.elakkatoday';
const APP_NAME = 'Elakka Today';
const DESCRIPTION = 'Published small cardamom e-auction prices from the Spices Board of India: today, auctioneers, value estimate and price alerts.';
const notes = [];

function patch(file, fn) {
  if (!existsSync(file)) {
    notes.push(`skipped ${file} (not found; run flutter create first)`);
    return;
  }
  const before = readFileSync(file, 'utf8');
  const after = fn(before);
  if (after !== before) {
    writeFileSync(file, after);
    notes.push(`updated ${file}`);
  } else {
    notes.push(`already set ${file}`);
  }
}

function must(cond, message) {
  if (!cond) notes.push(`CHECK BY HAND: ${message}`);
}

// --- android/app/build.gradle.kts -------------------------------------------------
const gradle = existsSync('android/app/build.gradle.kts') ? 'android/app/build.gradle.kts' : 'android/app/build.gradle';
patch(gradle, (s) => {
  const kts = gradle.endsWith('.kts');
  if (!kts) {
    notes.push('CHECK BY HAND: Groovy build.gradle found; this script only edits build.gradle.kts. Apply the same settings manually.');
    return s;
  }
  s = s.replace(/applicationId = "[^"]*"/, `applicationId = "${APP_ID}"`);
  must(s.includes(`applicationId = "${APP_ID}"`), `set applicationId = "${APP_ID}" in ${gradle}`);

  if (!s.includes('isCoreLibraryDesugaringEnabled')) {
    s = s.replace(/compileOptions \{/, 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true');
  }
  must(s.includes('isCoreLibraryDesugaringEnabled = true'), `add isCoreLibraryDesugaringEnabled = true inside compileOptions in ${gradle}`);

  if (!s.includes('desugar_jdk_libs')) {
    s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n';
  }

  if (!s.includes('keystoreProperties')) {
    s =
      'import java.io.FileInputStream\nimport java.util.Properties\n\n' +
      s.replace(
        /android \{/,
        [
          '// Release signing: android/key.properties (not in git). See README "Release to Play Store".',
          'val keystoreProperties = Properties()',
          'val keystorePropertiesFile = rootProject.file("key.properties")',
          'if (keystorePropertiesFile.exists()) {',
          '    keystoreProperties.load(FileInputStream(keystorePropertiesFile))',
          '}',
          '',
          'android {',
          '    signingConfigs {',
          '        create("release") {',
          '            keyAlias = keystoreProperties["keyAlias"] as String?',
          '            keyPassword = keystoreProperties["keyPassword"] as String?',
          '            storeFile = (keystoreProperties["storeFile"] as String?)?.let { file(it) }',
          '            storePassword = keystoreProperties["storePassword"] as String?',
          '        }',
          '    }',
        ].join('\n'),
      );
    s = s.replace(
      /signingConfig = signingConfigs\.getByName\("debug"\)/,
      'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")',
    );
  }
  must(s.includes('signingConfigs.getByName("release")'), `point the release buildType at signingConfigs.getByName("release") in ${gradle}`);
  return s;
});

// --- AndroidManifest.xml -------------------------------------------------------------
patch('android/app/src/main/AndroidManifest.xml', (s) => {
  if (!s.includes('android.permission.INTERNET')) {
    s = s.replace(/<manifest([^>]*)>/, '<manifest$1>\n    <uses-permission android:name="android.permission.INTERNET" />');
  }
  s = s.replace(/android:label="[^"]*"/, `android:label="${APP_NAME}"`);
  if (!s.includes('android:scheme="https"')) {
    const intent = '        <intent>\n            <action android:name="android.intent.action.VIEW" />\n            <data android:scheme="https" />\n        </intent>\n';
    s = s.includes('<queries>') ? s.replace('<queries>', `<queries>\n${intent}`) : s.replace('</manifest>', `    <queries>\n${intent}    </queries>\n</manifest>`);
  }
  return s;
});

// --- web ------------------------------------------------------------------------------
patch('web/index.html', (s) =>
  s
    .replace(/<title>[^<]*<\/title>/, `<title>${APP_NAME} · Cardamom auction prices</title>`)
    .replace(/<meta name="description" content="[^"]*">/, `<meta name="description" content="${DESCRIPTION}">`)
    .replace(/<meta name="apple-mobile-web-app-title" content="[^"]*">/, `<meta name="apple-mobile-web-app-title" content="${APP_NAME}">`),
);
patch('web/manifest.json', (s) => {
  const m = JSON.parse(s);
  Object.assign(m, { name: `${APP_NAME} – Cardamom auction prices`, short_name: APP_NAME, description: DESCRIPTION, background_color: '#FBFBFC', theme_color: '#2F6B3A' });
  return `${JSON.stringify(m, null, 4)}\n`;
});

console.log(notes.join('\n'));
