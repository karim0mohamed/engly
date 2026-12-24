# Setup — from clone to a running app

Follow the steps in order. Steps 1–3 get the code running with local data only
(guest mode). Steps 4–7 add accounts, sync and notifications. Steps 8–9 are
about ads. Step 10 is release signing.

## 1. Install the tools

- Flutter stable — the project needs Dart 3.14 or newer (`environment.sdk` in
  `pubspec.yaml`).
- JDK 17.
- Android SDK (the compile/target SDK versions come from your Flutter
  installation) and either an emulator or a device with USB debugging.

Check with `flutter doctor` — it should report no Android toolchain errors.

## 2. Clone the project

```bash
git clone https://github.com/karim0mohamed/engly.git
cd engly
```

## 3. Install the Dart packages

```bash
flutter pub get
```

At this point `flutter run` works: the app opens in guest mode, saves progress
on the device, and every lesson, phrase and quiz is bundled in the app. Firebase
is optional — without a config the app stays offline and never crashes.

## 4. Create your Firebase project

1. Open <https://console.firebase.google.com> and create a project.
2. In the project, click **Add app → Android**.
3. Use the package name `com.karim.english_learning_app` (it must match
   `applicationId` in `android/app/build.gradle.kts`; change both together if
   you rename it).
4. For Google sign-in, add your signing SHA-1:

   ```bash
   keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey \
     -storepass android -keypass android
   ```

## 5. Download `google-services.json`

Download the `google-services.json` Firebase offers you and put it at:

```
android/app/google-services.json
```

That path is gitignored — your config never gets committed. For reference,
`android/app/google-services.json.example` shows the shape of the file. The
Gradle `com.google.gms.google-services` plugin reads this file at build time,
so an Android build without it fails; that is the only file you must supply.

## 6. Turn on the Firebase services the app uses

In the Firebase console:

1. **Authentication → Sign-in method**: enable **Email/Password** and
   **Google**.
2. **Firestore Database**: create a database.
3. **Cloud Messaging**: nothing to configure for basic notifications.

The app talks to these Firestore collections: `users`, `quizResults`,
`subscriptions`, `activationCodes`, `referralCodes`, `referrals`,
`referralStats`, `referralDevices`, `appConfig` (`appConfig/support` and
`appConfig/update` are public-read documents). Security rules are **not**
included in this repository — write rules that let each user read and write
only their own documents before you go live.

## 7. Run the app

```bash
flutter run
```

Sign-up, Google sign-in, sync and notifications now work.

## 8. Configure ads (optional)

The project ships with Google's official **test** ad units, so ads already work
out of the box and never earn or cost anything. To use your own:

```bash
cp .env.example .env
```

Then fill in `.env`:

| Value | Where to get it |
| --- | --- |
| `ADMOB_BANNER_ID`, `ADMOB_INTERSTITIAL_ID`, `ADMOB_REWARDED_ID` | AdMob → Apps → your app → Ad units |
| `UNITY_ENABLED`, `UNITY_GAME_ID`, `UNITY_*_PLACEMENT` | Unity Ads dashboard (optional fallback provider) |
| `ADS_ENABLED` | `false` turns every ad off for a build |

`.env` is gitignored. Run with the file loaded:

```bash
flutter run --dart-define-from-file=.env
```

## 9. Set your AdMob App ID

`android/app/src/main/AndroidManifest.xml` contains
`com.google.android.gms.ads.APPLICATION_ID`. It ships with Google's sample App
ID. Replace it with the App ID from AdMob → App settings (`ca-app-pub-XXXX~YYYY`).

## 10. Build a release

```bash
flutter build apk --release --dart-define-from-file=.env
# or, for Google Play:
flutter build appbundle --release --dart-define-from-file=.env
```

Release builds are signed with the debug key so `flutter run --release` works
out of the box. Before publishing, create a keystore and point
`android/app/build.gradle.kts` at it through a `key.properties` file
(gitignored):

```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA \
  -keysize 2048 -validity 10000 -alias upload
```

## 11. Run the tests

```bash
flutter test
```

The suite includes unit tests for the logic, widget tests for the screens and
golden screenshot tests that write the images in `test/screenshots/`.
