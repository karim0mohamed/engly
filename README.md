# Engly — learn English in Arabic

Engly is a Flutter app that teaches English to Arabic speakers. It is a
complete learning product rather than a demo: structured lessons, a phrasebook
with pronunciation, listening and dictation practice, quizzes, daily words, a
referral program and a Pro tier — with an offline-first data model and optional
Firebase accounts.

<p>
  <img src="test/screenshots/01-home.png" width="230" alt="Home screen">
  <img src="test/screenshots/02-lessons.png" width="230" alt="Lessons">
  <img src="test/screenshots/03-phrases.png" width="230" alt="Phrasebook">
  <img src="test/screenshots/04-quiz.png" width="230" alt="Quiz">
</p>
<p>
  <img src="test/screenshots/qa-04-exams-ielts-toefl.png" width="230" alt="IELTS and TOEFL courses">
  <img src="test/screenshots/qa-32-referral.png" width="230" alt="Referral program">
  <img src="test/screenshots/qa-10-topic-lesson-detail.png" width="230" alt="Lesson detail">
  <img src="test/screenshots/qa-13-quiz-question-feedback.png" width="230" alt="Quiz feedback">
</p>

## What it does

- **Structured content.** 24 grammar lessons (A1–B1) and 12 topic lessons, each
  with a rule, example sentences and practice questions.
- **Phrasebook.** 400 everyday phrases in 12 categories — greetings,
  restaurant, travel, work, study, emergency, health, shopping, directions,
  hotel, phone and feelings — with text-to-speech at three speeds.
- **Practice.** Listening and dictation exercises, and 200 multiple-choice quiz
  questions (placement, grammar, vocabulary, phrases, listening) with Arabic
  explanations and staged progress.
- **Daily words.** Five new words a day with pronunciation, saved to a personal
  list.
- **IELTS and TOEFL.** A course section with the exam layout, timing and
  section breakdown; Pro accounts open the lessons.
- **Referral program.** Invite a friend, both get three days of Pro. The app
  tracks the code, the invites and the reward, and blocks self-referral.
- **Accounts.** Guest mode works with no account at all; email/password sign-up
  with email verification, Google sign-in, password reset and full account
  deletion are there when the user wants them.
- **Sync that tolerates bad networks.** Progress, favourites and quiz results
  sync through Cloud Firestore and merge with the local copy, so the app keeps
  working offline and reconciles later.
- **Monetization.** AdMob banner, interstitial and rewarded ads, gated so they
  never interrupt a lesson, with Unity Ads as a fallback provider. Pro accounts
  see no ads at all. Activation is by one-time code — no in-app purchase.
- **Remote control.** A forced-update gate and the support links are read from
  Firestore, so they can change without shipping a new build.

## Tech

- **Flutter / Dart** for the whole UI and app logic.
- **flutter_bloc** for state management.
- **Firebase**: Authentication, Cloud Firestore, Cloud Messaging and App Check
  (Play Integrity).
- **google_mobile_ads** for AdMob, plus the **Unity Ads** Android SDK
  (`com.unity3d.ads:unity-ads`) reached through a small Kotlin bridge.
- **flutter_tts** for pronunciation.
- **Kotlin** native code for the Unity bridge, the share sheet, link opening
  and a small durable key-value store behind `shared_preferences`.
- **Material** with a custom flat green theme, Arabic RTL layout and the Cairo
  font.

## Project layout

```
lib/
  main.dart                  app entry point and navigation shell
  bloc/app_bloc.dart         app state, persistence, sync
  config/                    ad, identity, support and update configuration
  data/                      bundled lessons, phrases, quiz and word content
  models/models.dart         data models
  screens/                   one file per screen
  services/                  Firebase, ads, TTS, storage, update, referral
  theme/app_theme.dart       colours and typography
  widgets/                   shared widgets
android/app/src/main/kotlin/ native Android bridges (Unity Ads, storage, links)
test/                        unit, widget and golden-screenshot tests
```

## Running it

```bash
flutter pub get
cp .env.example .env        # optional: your own ad IDs, or keep the test ones
flutter run --dart-define-from-file=.env
```

The app runs in guest mode immediately. To enable accounts and sync you need
your own Firebase project and a `google-services.json` — the full sequence,
including every value you have to supply, is in [SETUP.md](SETUP.md).

## Tests

38 test files cover the logic (ad gating, progress merge, referral rules,
forced-update logic, subscription codes), the screens, and golden screenshots
that render each screen to `test/screenshots/`.

```bash
flutter test
```

## Author

Karim Mohamed — Flutter developer
[linkedin.com/in/karimgoba](https://www.linkedin.com/in/karimgoba)
