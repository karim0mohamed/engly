import 'dart:io';

import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/data/daily_words.dart';
import 'package:english_learning_app/screens/daily_words_hub_screen.dart';
import 'package:english_learning_app/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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

  testWidgets('capture daily words hub screenshots', (tester) async {
    tester.view.physicalSize = const Size(840, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final bloc = AppBloc();
    // Seed some saved/learning words so counts are real and non-zero.
    for (final word in wordsForLevel('beginner').take(12)) {
      bloc.add(SavedWordToggled(word.en));
    }
    for (final word in wordsForLevel('beginner').skip(12).take(5)) {
      bloc.add(WordMarked(word.en, known: false));
    }

    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(dark: false, fontScale: 1),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: DailyWordsHubScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(DailyWordsHubScreen),
      matchesGoldenFile('screenshots/qa-28-daily-words-hub-top.png'),
    );

    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -650));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(DailyWordsHubScreen),
      matchesGoldenFile('screenshots/qa-29-daily-words-hub-topics.png'),
    );
  });
}
