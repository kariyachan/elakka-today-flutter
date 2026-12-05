# Elakka Today – Flutter app (Android + web)

Published small cardamom e-auction prices from the Spices Board of India, as an Android app
(Play Store) and a web app. This is the Flutter version of the React website in
[`../elakka-today`](../elakka-today).

**First release (core):** Simple and Detailed "Today" views, each auctioneer's Low / Avg / High,
selling-value calculator (value at lowest, average and highest prices), price alerts with
**Android background notifications**, the Spices Board's live auction stream, WhatsApp share,
English / Malayalam, light / dark theme, offline copy of the last prices.
Results table, history and auctioneer comparison charts come in a later release.

## How it gets its data

The app does not scrape the Spices Board itself. The website repo's GitHub Actions workflow
fetches the results and publishes them at:

- `https://kariyachan.github.io/elakka-today/data/auctions.json` (all results, ~400 KB)
- `https://kariyachan.github.io/elakka-today/data/status.json` (tiny; checked every 5 minutes while the app is open)
- `https://kariyachan.github.io/elakka-today/live.html` (live stream player page used in a WebView)

So **the website must stay deployed** for the app to get new prices. Override the address at
build time with `--dart-define=SITE_URL=https://…/` if it moves.

## 1. One-time setup (your PC)

1. Install **Flutter (stable)**: <https://docs.flutter.dev/get-started/install/windows/mobile>.
   This project needs Flutter 3.47 or newer (`flutter --version`).
2. Install **Android Studio** and, in its SDK Manager, the latest Android SDK, *Android SDK
   Command-line Tools* and *Android SDK Platform-Tools*.
3. Accept licences and check everything is green:
   ```
   flutter doctor --android-licenses
   flutter doctor
   ```
   (On a company PC, Geojit IT may need to approve these installs.)

## 2. Generate the platform folders (once)

From this folder:

```
flutter create . --org io.github.kariyachan --project-name elakka_today --platforms android,web
node tool/configure_platforms.mjs
flutter pub get
dart run flutter_launcher_icons
```

`flutter create` adds `android/` and `web/` and leaves `lib/` alone. The configure script then
sets the Play Store ID **`io.github.kariyachan.elakkatoday`** (cannot be changed after the first
upload), the internet permission, app name, the desugaring setting the notifications plugin
needs, release signing and the web title. It prints anything it couldn't do automatically.

## 3. Run and test

```
flutter test                 # unit tests (formatting, figures, calculator, alerts, text keys)
flutter analyze
flutter run -d chrome        # web
flutter run                  # Android phone (USB debugging) or emulator
```

After editing the website's `src/i18n/en.ts` or `ml.ts`, regenerate the shared text:

```
node tool/gen_strings.mjs ../elakka-today/src/i18n
node tool/check_keys.mjs
```

## 4. Release to the Play Store

1. **Create an upload key** (keep it and its passwords safe; losing it blocks updates):
   ```
   keytool -genkey -v -keystore %USERPROFILE%\elakka-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Create `android/key.properties` (already in `.gitignore`; never commit it):
   ```
   storePassword=<from step 1>
   keyPassword=<from step 1>
   keyAlias=upload
   storeFile=C:/Users/<you>/elakka-upload.jks
   ```
3. Raise `version:` in `pubspec.yaml` for every upload (e.g. `1.0.1+2`; the number after `+`
   must always go up), then build:
   ```
   flutter build appbundle --release
   ```
   Upload `build/app/outputs/bundle/release/app-release.aab` in Play Console.
4. **Play Console** (one-time developer registration fee, US $25):
   - Create the app: name *Elakka Today*, free, default language English (India); add Malayalam.
   - Enable *Play App Signing* (default).
   - **Privacy policy URL:** `https://kariyachan.github.io/elakka-today/privacy.html`
   - **Data safety:** the app collects and shares **no user data** (settings stay on the device;
     it only downloads public price files over HTTPS).
   - **Content rating** questionnaire: reference/news app, no user content.
   - **Financial features declaration:** shows commodity price information only; no banking,
     loans, trading or payments. Have this answer checked (see below).
   - Start with **Internal testing**, then Closed testing; new personal developer accounts must run a
     closed test (Google currently requires 12+ testers for 14 days) before Production.
   - Notifications permission: the app asks only when the user taps "Turn on notifications".

## 5. Web app

The web app is served by Firebase Hosting at `https://elakka-today.web.app/`. Deploy it by hand:

```powershell
flutter build web --release --base-href / --dart-define-from-file=dart_defines/firebase.json
```

```powershell
firebase deploy --only hosting
```

or let `.github/workflows/firebase-hosting.yml` deploy on every push once its repository variables
and secret are set (see the comments in that file). `.github/workflows/web.yml` only checks each
push and pull request (`flutter analyze`, `flutter test` and a release web build); it deploys
nothing. On the web, price alerts show inside the page (no background notifications).

## Before publishing: compliance

This app publishes market price information and was built by a Geojit employee. Before release,
please get **Geojit Compliance** to review: publishing a public app/listing in your name, the
wording (facts only, "not live bidding", estimates are not guaranteed values, no buy/sell advice),
showing the live auction stream, and the Play Store financial-features answer. Also have a native
speaker review the Malayalam text.

## Project layout

```
lib/
  main.dart                 app start, theme, language
  config.dart               website URL, live channels, intervals
  i18n/                     t()/tn(); strings.g.dart is generated from the website
  data/                     file formats, download + offline cache, settings
  logic/                    figures (ported from the website), calculator, alerts, share text, formatting
  services/                 Android notifications and background alert checks
  state/app_state.dart      loading, refresh, settings, alert state
  ui/                       home, simple + detailed views, cards, live player (WebView / iframe), about
tool/                       text generator, key check, platform configuration
test/                       unit tests
```
