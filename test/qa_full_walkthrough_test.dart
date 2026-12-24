import 'package:english_learning_app/services/update_logic.dart';

// QA walkthrough: exercises every screen/function of the app in widget
// tests and captures golden screenshots to test/screenshots/qa-*.png.
// Run with --update-goldens to regenerate the screenshots.
// Firebase is intentionally NOT initialized here, so the app runs in
// guest/offline mode exactly as it would with no network/service.
import 'dart:io';

import 'package:english_learning_app/services/local_store.dart';

import 'dart:ui' as ui;

import 'package:english_learning_app/data/content_lessons.dart';
import 'package:english_learning_app/data/content_phrases.dart';
import 'package:english_learning_app/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'flutter_fonts.dart';

final ttsCalls = <MethodCall>[];

Future<void> loadFonts() async {
  for (final family in [
    'Roboto',
    'Ahem',
    'sans-serif',
    'Noto Sans Arabic',
    'Cairo',
  ]) {
    final loader = FontLoader(family);
    for (final path in [
      'assets/fonts/Cairo-Regular.ttf',
      'assets/fonts/Cairo-Bold.ttf',
    ]) {
      final bytes = await File(path).readAsBytes();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
  final icons = FontLoader('MaterialIcons');
  final iconBytes = await File(
    materialIconsPath(),
  ).readAsBytes();
  icons.addFont(Future.value(ByteData.view(iconBytes.buffer)));
  await icons.load();
}

void setupView(WidgetTester tester, {Size size = const Size(840, 1800)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
}

Future<void> shot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'exception before $name');
  await expectLater(
    find.byType(EnglishApp),
    matchesGoldenFile('screenshots/$name.png'),
  );
}

/// Saves a screenshot without golden comparison (for screens whose
/// content is randomized, e.g. shuffled quiz questions).
Future<void> captureShot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'exception before $name');
  final element = find.byType(EnglishApp).evaluate().first;
  await tester.runAsync(() async {
    final image = await captureImage(element);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('test/screenshots/$name.png')
        .writeAsBytes(data!.buffer.asUint8List());
  });
}

Future<void> tapText(
  WidgetTester tester,
  String text, {
  bool last = false,
}) async {
  final finder = last ? find.text(text).last : find.text(text).first;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  expect(
    tester.takeException(),
    isNull,
    reason: 'exception after tapping $text',
  );
}

Future<void> goBack(WidgetTester tester) async {
  // material_ui's back button is not the framework BackButton type that
  // tester.pageBack() looks for; tap the AppBar's leading IconButton.
  final back = find.byType(AppBar).evaluate().isNotEmpty
      ? find
            .descendant(
              of: find.byType(AppBar).last,
              matching: find.byType(IconButton),
            )
            .first
      // Custom green header (Pro pages): white circular back button.
      : find.byIcon(Icons.arrow_forward_ios).last;
  await tester.tap(back);
  await tester.pumpAndSettle();
}

Future<void> scrollToText(WidgetTester tester, String text) async {
  // Manual scrolling: scrollUntilVisible is brittle when the target is
  // above the current offset or several scrollables are in the tree.
  for (final delta in [-350.0, 350.0]) {
    for (var i = 0; i < 12; i++) {
      if (find.text(text).evaluate().isNotEmpty) {
        await tester.ensureVisible(find.text(text).first);
        await tester.pumpAndSettle();
        return;
      }
      await tester.drag(find.byType(ListView).first, Offset(0, delta));
      await tester.pumpAndSettle();
    }
  }
  fail('scrollToText: "$text" never appeared');
}

void seedGuest([Map<String, Object> extra = const {}]) {
  SharedPreferences.setMockInitialValues({
    'onboarded': true,
    'welcomeFlowVersion': 2,
    'guestName': 'سارة',
    'level': 'beginner',
    'goal': 'conversation',
    ...extra,
  });
}

void main() {
  setUpAll(loadFonts);
  setUp(() {
    LocalStore.instance.resetForTest();
    ttsCalls.clear();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('flutter_tts'), (
      call,
    ) async {
      ttsCalls.add(call);
      return 1;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      return null; // clipboard etc.
    });
  });

  testWidgets('A onboarding -> home, exams, listening', (tester) async {
    setupView(tester);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    expect(find.text('Engly'), findsWidgets);
    await shot(tester, 'qa-01-onboarding');

    await tapText(tester, 'التالي');
    await tapText(tester, 'التالي');
    await tapText(tester, 'التالي');
    expect(find.text('ما مستواك الحالي؟'), findsOneWidget);
    await tapText(tester, 'متوسط');
    await tapText(tester, 'IELTS');
    await shot(tester, 'qa-02-onboarding-choices');
    await tapText(tester, 'التالي');
    // Sign-in vs guest choice; guest must type a name.
    expect(find.text('كيف تريد أن تبدأ؟'), findsOneWidget);
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    await tapText(tester, 'المتابعة كضيف');
    expect(find.text('اكتب اسمك للمتابعة كضيف'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'سارة');
    await tapText(tester, 'المتابعة كضيف');

    // Home (guest) greets by the typed name, never a hard-coded one.
    expect(find.text('أهلًا يا سارة'), findsOneWidget);
    expect(find.text('درس اليوم'), findsOneWidget);
    expect(find.textContaining('أكملت 0 من 36'), findsOneWidget);
    final ctx = tester.element(find.text('درس اليوم'));
    expect(Directionality.of(ctx), TextDirection.rtl);
    await shot(tester, 'qa-03-home');

    // Exams IELTS/TOEFL
    await scrollToText(tester, 'IELTS و TOEFL');
    await tapText(tester, 'IELTS و TOEFL');
    expect(find.text('IELTS'), findsWidgets);
    expect(find.text('دورة IELTS الكاملة'), findsOneWidget);
    await shot(tester, 'qa-04-exams-ielts-toefl');
    await scrollToText(tester, 'أقسام الاختبار');
    await scrollToText(tester, 'مسار التعلم خطوة بخطوة');
    expect(find.text('مسار التعلم خطوة بخطوة'), findsOneWidget);
    // Locked for non-Pro: tapping a lesson opens the paywall.
    await tapText(tester, 'الدرس 1: مقدمة IELTS وخطة المذاكرة');
    expect(find.text('اشتراك برو'), findsWidgets);
    await goBack(tester);
    await goBack(tester);

    // Listening
    await scrollToText(tester, 'الاستماع');
    await tapText(tester, 'الاستماع');
    expect(find.text('الاستماع والنطق'), findsOneWidget);
    expect(find.textContaining('الجملة 1 من 25'), findsOneWidget);
    await shot(tester, 'qa-05-listening');

    // TTS play (normal speed) reaches the platform channel with rate 0.46
    await tapText(tester, 'متوسط');
    final speakCalls = ttsCalls.where((c) => c.method == 'speak').toList();
    expect(speakCalls, isNotEmpty, reason: 'TTS speak not called');
    expect(speakCalls.last.arguments as String, isNotEmpty);
    final rateCalls = ttsCalls.where((c) => c.method == 'setSpeechRate');
    expect(rateCalls.last.arguments, 0.46);

    // Listening text is never shown before answering (Karim's rule)
    expect(find.text('إظهار النص'), findsNothing);
    expect(find.text('نص الجملة:'), findsNothing);
    // Answer first option -> feedback + next
    await tester.ensureVisible(find.byType(OutlinedButton).first);
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('إجابة صحيحة').evaluate().isNotEmpty ||
          find.textContaining('الإجابة الصحيحة:').evaluate().isNotEmpty,
      isTrue,
    );
    await shot(tester, 'qa-06-listening-feedback');
    await tapText(tester, 'التالي');
    expect(find.textContaining('الجملة 2 من 25'), findsOneWidget);
    await goBack(tester);
    expect(tester.takeException(), isNull);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('onboarded'), isTrue);
    expect(prefs.getString('level'), 'intermediate');
    expect(prefs.getString('goal'), 'ielts');
  });

  testWidgets('B lessons: search/filter/detail/favorite/complete/persist', (
    tester,
  ) async {
    setupView(tester);
    seedGuest();
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'الدروس', last: true);
    expect(find.text('فعل الكينونة'), findsOneWidget);
    await shot(tester, 'qa-07-lessons-grammar');

    // Search grammar
    await tester.enterText(find.byType(TextField), 'المضارع');
    await tester.pumpAndSettle();
    expect(find.text('المضارع البسيط'), findsOneWidget);
    expect(find.text('فعل الكينونة'), findsNothing);
    // No results state
    await tester.enterText(find.byType(TextField), 'zzzzqq');
    await tester.pumpAndSettle();
    expect(find.textContaining('لا توجد دروس مطابقة'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    // Approved design: no level filters, no level on cards
    expect(find.text('الكل'), findsNothing);
    for (final level in ['A1', 'A2', 'B1', 'B2']) {
      expect(find.text(level), findsNothing);
    }
    expect(find.text('فعل الكينونة'), findsOneWidget);

    // Grammar detail
    await tapText(tester, 'فعل الكينونة');
    expect(find.text('القاعدة'), findsOneWidget);
    expect(find.text('أمثلة'), findsOneWidget);
    await shot(tester, 'qa-08-grammar-lesson-detail');
    // Favorite toggle on
    await tester.tap(find.byTooltip('المفضلة'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
    // Example TTS button
    ttsCalls.clear();
    await tester.ensureVisible(find.byTooltip('استمع للنطق').first);
    await tester.tap(find.byTooltip('استمع للنطق').first);
    await tester.pumpAndSettle();
    expect(ttsCalls.where((c) => c.method == 'speak'), isNotEmpty);
    // Practice: complete button stays disabled until ALL questions
    // are answered (Karim's rule), then answer every question.
    await scrollToText(tester, 'تدريب سريع');
    await scrollToText(tester, 'أكملت الدرس');
    expect(find.textContaining('حل كل أسئلة التدريب أولًا'), findsOneWidget);
    await scrollToText(tester, 'تدريب سريع');
    for (var qi = 0; qi < kGrammarLessons.first.practice.length; qi++) {
      final q = kGrammarLessons.first.practice[qi];
      // Option texts repeat across questions; tap within this
      // question's card only.
      final card = find.ancestor(
        of: find.text(q.question),
        matching: find.byType(Card),
      );
      final option = find.descendant(
        of: card,
        matching: find.widgetWithText(
          OutlinedButton,
          q.options[q.correctIndex],
        ),
      );
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      await tester.tap(option);
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('حل كل أسئلة التدريب أولًا'), findsNothing);
    expect(find.textContaining('إجابة صحيحة'), findsWidgets);
    // Complete lesson
    await scrollToText(tester, 'أكملت الدرس');
    await tapText(tester, 'أكملت الدرس');
    expect(find.text('أكملت الدرس!'), findsOneWidget);
    await shot(tester, 'qa-26-celebration');
    await tapText(tester, 'يلا نكمل');
    expect(find.text('تم إكمال الدرس'), findsOneWidget);
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('completedLessons'), contains('grammar01'));
    expect(prefs.getStringList('favoriteLessons'), contains('grammar01'));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    await goBack(tester);

    // Topics tab + detail
    await tapText(tester, 'دروس موضوعية');
    final firstTopic = kTopicLessons.first;
    expect(find.text(firstTopic.titleAr), findsOneWidget);
    await shot(tester, 'qa-09-lessons-topics');
    await tapText(tester, firstTopic.titleAr);
    expect(find.text('كلمات جديدة'), findsOneWidget);
    await scrollToText(tester, 'حوار قصير');
    expect(find.text('حوار قصير'), findsOneWidget);
    await shot(tester, 'qa-10-topic-lesson-detail');
    await goBack(tester);

    // Restart widget tree: progress + favorite survive (same prefs store)
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('أكملت 1 من 36'), findsOneWidget);
    await scrollToText(tester, 'استكمل من حيث توقفت');
    expect(find.text('استكمل من حيث توقفت'), findsOneWidget);
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('completedLessons'), contains('grammar01'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('C phrases: search/category/favorite/copy/TTS speeds', (
    tester,
  ) async {
    setupView(tester);
    seedGuest();
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'العبارات', last: true);
    expect(find.text('العبارات الشائعة'), findsOneWidget);
    await shot(tester, 'qa-11-phrases');

    // Search across all phrases (English)
    await tester.enterText(find.byType(TextField), 'Thank you');
    await tester.pumpAndSettle();
    expect(find.textContaining('Thank you'), findsWidgets);
    // No results
    await tester.enterText(find.byType(TextField), 'zzzzqq');
    await tester.pumpAndSettle();
    expect(find.text('لا توجد عبارات مطابقة لبحثك.'), findsOneWidget);

    // Category chip clears the query in state...
    await tester.enterText(find.byType(TextField), 'Thank you');
    await tester.pumpAndSettle();
    await tapText(tester, 'سفر');
    final travelFirst = kPhrases.firstWhere((p) => p.category == 'travel');
    expect(find.text(travelFirst.en), findsWidgets);
    // ...and the visible field text must be cleared too (regression check)
    // 1.6.27: header scrolls with content; scroll back to top first.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await tester.pumpAndSettle();
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(
      editable.controller.text,
      '',
      reason: 'search field still shows old query after category tap',
    );

    // Favorite add then remove
    await tester.tap(find.byTooltip('المفضلة').first);
    await tester.pumpAndSettle();
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('favoritePhrases'), contains(travelFirst.id));
    await tester.tap(find.byTooltip('المفضلة').first);
    await tester.pumpAndSettle();
    prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getStringList('favoritePhrases'),
      isNot(contains(travelFirst.id)),
    );

    // TTS three speeds -> rates 0.32 / 0.46 / 0.62
    for (final (label, rate) in [
      ('بطيء', 0.32),
      ('متوسط', 0.46),
      ('سريع', 0.62),
    ]) {
      ttsCalls.clear();
      await tapText(tester, label);
      final rates = ttsCalls.where((c) => c.method == 'setSpeechRate');
      expect(rates.last.arguments, rate, reason: 'rate for $label');
      final speaks = ttsCalls.where((c) => c.method == 'speak');
      expect(speaks.last.arguments, travelFirst.en);
    }

    // Copy phrase
    await tester.ensureVisible(find.byTooltip('نسخ العبارة').first);
    await tester.tap(find.byTooltip('نسخ العبارة').first);
    await tester.pump();
    expect(find.text('تم نسخ العبارة.'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('D quiz: hub, answer, next x10, result, stats saved', (
    tester,
  ) async {
    setupView(tester);
    seedGuest();
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'الاختبارات', last: true);
    expect(find.text('اختبار اليوم'), findsOneWidget);
    expect(find.textContaining('المراحل 1-20'), findsOneWidget);
    await shot(tester, 'qa-12-quiz-hub');

    await tapText(tester, 'تابع: المرحلة 1');
    expect(find.textContaining('السؤال 1 من 10'), findsOneWidget);
    for (var i = 1; i <= 10; i++) {
      expect(find.textContaining('السؤال $i من 10'), findsOneWidget);
      await tester.ensureVisible(find.byType(OutlinedButton).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(OutlinedButton).first);
      await tester.pumpAndSettle();
      // Instant feedback with explanation
      expect(
        find.textContaining('إجابة صحيحة').evaluate().isNotEmpty ||
            find.textContaining('الإجابة الصحيحة:').evaluate().isNotEmpty,
        isTrue,
        reason: 'no feedback on question $i',
      );
      if (i == 1) await captureShot(tester, 'qa-13-quiz-question-feedback');
      await tapText(tester, i == 10 ? 'النتيجة' : 'التالي');
    }
    expect(find.textContaining('نتيجتك'), findsOneWidget);
    expect(find.text('مراجعة الإجابات'), findsOneWidget);
    await captureShot(tester, 'qa-14-quiz-result');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('quizzesTaken'), 1);
    expect(prefs.getInt('quizTotal'), 10);
    await scrollToText(tester, 'عودة للاختبارات');
    await tapText(tester, 'عودة للاختبارات');
    expect(find.text('اختبار اليوم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('E profile/favorites/settings/dark/paywall/auth/guest', (
    tester,
  ) async {
    setupView(tester);
    seedGuest({
      'favoriteLessons': ['grammar01'],
      'favoritePhrases': ['g01'],
      'completedLessons': ['grammar01'],
    });
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'حسابي', last: true);
    expect(find.text('أنت تتصفح كضيف'), findsOneWidget);
    await shot(tester, 'qa-15-profile-guest');

    // Favorites (seeded) + remove phrase from favorites screen
    await scrollToText(tester, 'المفضلة');
    await tapText(tester, 'المفضلة');
    expect(find.text('دروس محفوظة'), findsOneWidget);
    expect(find.text('عبارات محفوظة'), findsOneWidget);
    await shot(tester, 'qa-16-favorites');
    await scrollToText(tester, 'عبارات محفوظة');
    await tester.ensureVisible(find.byTooltip('المفضلة').first);
    await tester.tap(find.byTooltip('المفضلة').first);
    await tester.pumpAndSettle();
    expect(find.text('عبارات محفوظة'), findsNothing);
    await goBack(tester);

    // Settings: reminder, TTS speed, font scale (no dark mode
    // since 1.6.17 — light only).
    await scrollToText(tester, 'الإعدادات');
    await tapText(tester, 'الإعدادات');
    await shot(tester, 'qa-17-settings');
    expect(find.text('الوضع الليلي'), findsNothing);
    var prefs = await SharedPreferences.getInstance();
    await tester.tap(find.byType(Switch).first); // reminder off
    await tester.pumpAndSettle();
    await tapText(tester, 'سريع');
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('reminder'), isFalse);
    expect(prefs.getInt('ttsSpeed'), 2);
    // RTL slider: dragging left increases the value.
    await tester.drag(find.byType(Slider), const Offset(-120, 0));
    await tester.pumpAndSettle();
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('fontScale'), greaterThan(1.0));
    await goBack(tester);
    await tapText(tester, 'الرئيسية', last: true);
    await shot(tester, 'qa-19-home-dark');
    // back to light for the rest
    await tapText(tester, 'حسابي', last: true);
    await scrollToText(tester, 'الإعدادات');
    await tapText(tester, 'الإعدادات');
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    await goBack(tester);

    // Pro page: all benefits + activation code, no plans, no WhatsApp
    // button, no activation steps (approved design).
    await scrollToText(tester, 'اشتراك Pro');
    await tapText(tester, 'اشتراك Pro');
    expect(find.text('مزايا برو'), findsOneWidget);
    expect(find.text('دورات IELTS و TOEFL كاملة'), findsOneWidget);
    await shot(tester, 'qa-20-paywall-pro');
    await scrollToText(tester, 'عندك كود تفعيل؟');
    expect(
      find.text('الكود صالح لمرة واحدة ويرتبط بحسابك فقط'),
      findsOneWidget,
    );
    expect(find.textContaining('جنيه'), findsNothing);
    await goBack(tester);

    // Auth: validation errors
    await scrollToText(tester, 'تسجيل الدخول / إنشاء حساب');
    await tapText(tester, 'تسجيل الدخول / إنشاء حساب');
    await shot(tester, 'qa-21-auth-login');
    await scrollToText(tester, 'المتابعة كضيف');
    // submit empty (button label duplicates segment; use ElevatedButton)
    await tester.ensureVisible(find.byType(ElevatedButton));
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(find.text('اكتب البريد الإلكتروني'), findsOneWidget);
    expect(find.text('اكتب كلمة المرور'), findsOneWidget);
    await shot(tester, 'qa-22-auth-validation');

    await tester.enterText(find.byType(TextFormField).first, 'not-an-email');
    await tester.enterText(find.byType(TextFormField).at(1), '123');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(find.text('صيغة البريد الإلكتروني غير صحيحة'), findsOneWidget);
    expect(find.text('كلمة المرور 6 أحرف على الأقل'), findsOneWidget);

    // Sign-up: full name, date of birth, email, password + confirmation.
    await tapText(tester, 'حساب جديد');
    expect(find.text('الاسم الكامل'), findsOneWidget);
    expect(find.text('تاريخ الميلاد'), findsOneWidget);
    expect(find.text('تأكيد كلمة المرور'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'سارة محمد');
    await tester.enterText(find.byType(TextFormField).at(1), 'a@b.com');
    await tester.enterText(find.byType(TextFormField).at(2), 'abcdefgh');
    await tester.enterText(find.byType(TextFormField).at(3), 'abcdefgh');
    await tester.ensureVisible(find.byType(ElevatedButton));
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(
      find.text('كلمة المرور يجب أن تحتوي على حروف وأرقام'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'abc123');
    await tester.enterText(find.byType(TextFormField).at(3), 'abc123');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(find.text('كلمة المرور 8 أحرف على الأقل'), findsOneWidget);
    // Mismatched confirmation is rejected.
    await tester.enterText(find.byType(TextFormField).at(2), 'abcd1234');
    await tester.enterText(find.byType(TextFormField).at(3), 'abcd9999');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('غير متطابقتين'), findsOneWidget);
    // Missing date of birth blocks submission.
    await tester.enterText(find.byType(TextFormField).at(3), 'abcd1234');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(find.text('اختر تاريخ ميلادك'), findsWidgets);
    await tester.ensureVisible(find.text('اختر تاريخ ميلادك').first);
    await tester.tap(find.text('اختر تاريخ ميلادك').first);
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(DatePickerDialog),
            matching: find.byType(TextButton),
          )
          .last,
    );
    await tester.pumpAndSettle();

    // Valid input but no real network in tests: graceful Arabic error,
    // no crash, still on auth screen. Init is awaited/retried now, so
    // the old instant "غير متاحة الآن" must not appear.
    await tester.ensureVisible(find.byType(ElevatedButton));
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('غير متاحة الآن'), findsNothing);
    expect(tester.takeException(), isNull);
    await shot(tester, 'qa-23-auth-offline-error');

    // Google button: no instant generic refusal either.
    await tapText(tester, 'المتابعة بجوجل');
    expect(find.textContaining('غير متاحة الآن'), findsNothing);
    expect(tester.takeException(), isNull);

    // 1.6.27: no cancel-waiting button (Karim removed it).
    expect(find.text('إلغاء الانتظار'), findsNothing);
    // Continue as guest returns to profile, content still accessible
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tapText(tester, 'المتابعة كضيف');
    expect(find.text('أنت تتصفح كضيف'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('F small screen + large font: no overflow on main screens', (
    tester,
  ) async {
    setupView(tester, size: const Size(640, 1136)); // 320x568 logical
    seedGuest({'fontScale': 1.3});
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'home overflow');
    for (final tab in ['الدروس', 'العبارات', 'الاختبارات', 'حسابي']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$tab overflow');
    }
    await tester.tap(find.text('الدروس').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('فعل الكينونة').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'lesson overflow');
    await shot(tester, 'qa-24-small-screen-lesson');
  });

  testWidgets('G empty favorites, password visibility, quiz no-skip', (
    tester,
  ) async {
    setupView(tester);
    seedGuest();
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'حسابي', last: true);
    await scrollToText(tester, 'المفضلة');
    await tapText(tester, 'المفضلة');
    expect(find.textContaining('لا توجد عناصر محفوظة بعد'), findsOneWidget);
    await shot(tester, 'qa-25-favorites-empty');
    await goBack(tester);

    // Password visibility toggle
    await scrollToText(tester, 'تسجيل الدخول / إنشاء حساب');
    await tapText(tester, 'تسجيل الدخول / إنشاء حساب');
    await tester.enterText(find.byType(TextFormField).at(1), 'abcd1234');
    var field = tester.widget<TextField>(
      find.descendant(
        of: find.byType(TextFormField).at(1),
        matching: find.byType(TextField),
      ),
    );
    expect(field.obscureText, isTrue);
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pumpAndSettle();
    field = tester.widget<TextField>(
      find.descendant(
        of: find.byType(TextFormField).at(1),
        matching: find.byType(TextField),
      ),
    );
    expect(field.obscureText, isFalse);
    await tapText(tester, 'المتابعة كضيف');

    // Quiz cannot be skipped: must answer to continue (Karim's rule)
    await tapText(tester, 'الاختبارات', last: true);
    await tapText(tester, 'تابع: المرحلة 1');
    expect(find.textContaining('السؤال 1 من 10'), findsOneWidget);
    expect(find.text('تخطي السؤال'), findsNothing);
    expect(find.textContaining('اختر إجابة للمتابعة'), findsOneWidget);
    await tester.ensureVisible(find.byType(OutlinedButton).first);
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pumpAndSettle();
    await tapText(tester, 'التالي');
    expect(find.textContaining('السؤال 2 من 10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
