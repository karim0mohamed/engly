import 'package:english_learning_app/services/update_logic.dart';

import 'dart:io';

import 'package:english_learning_app/services/local_store.dart';

import 'package:english_learning_app/main.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'flutter_fonts.dart';

Future<void> _loadFonts() async {
  for (final (family, path) in [
    ('Cairo', 'assets/fonts/Cairo-Regular.ttf'),
    ('Cairo', 'assets/fonts/Cairo-Bold.ttf'),
  ]) {
    final bytes = File(path).readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      Future.value(
        ByteData.view(
          File(
            materialIconsPath(),
          ).readAsBytesSync().buffer,
        ),
      ),
    );
  await icons.load();
}

void main() {
  setUp(() => LocalStore.instance.resetForTest());
  setUpAll(_loadFonts);

  testWidgets('capture welcome flow screenshots', (tester) async {
    tester.view.physicalSize = const Size(840, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(EnglishApp),
      matchesGoldenFile('screenshots/07-welcome.png'),
    );

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
    }
    await expectLater(
      find.byType(EnglishApp),
      matchesGoldenFile('screenshots/08-account-choice.png'),
    );

    await tester.enterText(find.byType(TextFormField), 'سارة');
    await tester.tap(find.text('المتابعة كضيف'));
    await tester.pumpAndSettle();
    expect(find.text('أهلًا يا سارة'), findsOneWidget);
    await expectLater(
      find.byType(EnglishApp),
      matchesGoldenFile('screenshots/09-home-guest.png'),
    );
  });
}
