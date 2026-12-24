import 'dart:io';

import 'package:english_learning_app/screens/update_screen.dart';
import 'package:english_learning_app/services/update_logic.dart';
import 'package:english_learning_app/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'flutter_fonts.dart';

Future<void> loadFonts() async {
  for (final family in ['Roboto', 'Ahem', 'sans-serif', 'Cairo']) {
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
  setUpAll(loadFonts);

  testWidgets('capture forced update screenshot', (tester) async {
    tester.view.physicalSize = const Size(840, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(dark: false, fontScale: 1),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: ForcedUpdateScreen(
            settings: UpdateSettings(
              minVersionCode: 22,
              latestVersionCode: 22,
              downloadUrl: 'https://example.com/app.apk',
              message: 'النسخة الحالية لم تعد مدعومة،\nولازم تحدّث التطبيق عشان تكمّل تعلّمك.',
              latestVersionName: '1.7.0',
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(ForcedUpdateScreen),
      matchesGoldenFile('screenshots/qa-35-forced-update.png'),
    );
  });
}
