# Build-time values

`firebase.example.json` lists the Firebase values the app reads at build time for anonymous
usage statistics (only sent after the visitor taps "Allow"). Copy it to `firebase.json` in
this folder (ignored by git) and fill it in from the Firebase console:

- **Web app** (Project settings > Your apps > Web app > SDK setup and configuration):
  `apiKey` → `FIREBASE_API_KEY`, `authDomain` → `FIREBASE_AUTH_DOMAIN`, `projectId` →
  `FIREBASE_PROJECT_ID`, `storageBucket` → `FIREBASE_STORAGE_BUCKET`, `messagingSenderId` →
  `FIREBASE_MESSAGING_SENDER_ID`, `appId` → `FIREBASE_WEB_APP_ID`, `measurementId` →
  `FIREBASE_MEASUREMENT_ID`.
- **Android app** (add one with package `io.github.kariyachan.elakkatoday`): its App ID →
  `FIREBASE_ANDROID_APP_ID`. Its API key (in the downloaded `google-services.json`,
  `current_key`) → `FIREBASE_ANDROID_API_KEY`; leave empty to use the web key. You don't need
  to add `google-services.json` to the project.

Leave a value empty to build without statistics for that platform (the app then never asks).

```powershell
flutter build apk --release --dart-define-from-file=dart_defines/firebase.json
flutter build web --release --dart-define-from-file=dart_defines/firebase.json
```

These values end up inside the published app by design (they identify the project; they are
not passwords). Restrict each API key in Google Cloud console > APIs & Services >
Credentials: the web key to your site's domains, the Android key to the package name and
signing certificate.
