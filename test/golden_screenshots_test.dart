import 'package:english_learning_app/services/update_logic.dart';

import 'dart:io';

import 'package:english_learning_app/services/local_store.dart';

import 'package:english_learning_app/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'flutter_fonts.dart';

Future<void> loadFonts() async {
  final roboto = FontLoader('Roboto');
  for (final path in [
    'assets/fonts/Cairo-Regular.ttf',
    'assets/fonts/Cairo-Bold.ttf',
  ]) {
    final bytes = await File(path).readAsBytes();
    roboto.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await roboto.load();

  for (final family in ['Ahem', 'sans-serif', 'Noto Sans Arabic', 'Cairo']) {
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

void main() {
  setUp(() => LocalStore.instance.resetForTest());
  setUpAll(loadFonts);

  testWidgets('capture app screenshots', (tester) async {
    tester.view.physicalSize = const Size(840, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'welcomeFlowVersion': 2,
      'guestName': 'سارة',
      'level': 'beginner',
      'goal': 'conversation',
    });

    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(EnglishApp),
      matchesGoldenFile('screenshots/01-home.png'),
    );

    for (final (label, file) in [
      ('الدروس', 'screenshots/02-lessons.png'),
      ('العبارات', 'screenshots/03-phrases.png'),
      ('الاختبارات', 'screenshots/04-quiz.png'),
      ('حسابي', 'screenshots/05-profile.png'),
    ]) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      await expectLater(find.byType(EnglishApp), matchesGoldenFile(file));
    }

    // Auth screen (guest -> sign in).
    await tester.tap(find.text('تسجيل الدخول / إنشاء حساب'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(EnglishApp),
      matchesGoldenFile('screenshots/06-auth.png'),
    );
  });
}
