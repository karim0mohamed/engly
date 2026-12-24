import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/data/daily_words.dart';
import 'package:english_learning_app/screens/daily_words_hub_screen.dart';
import 'package:english_learning_app/screens/home_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('levels cover all 12 topics with real word counts', () {
    final ids = [
      for (final level in kWordLevels)
        ...topicsForLevel(level).map((t) => t.id),
    ];
    expect(ids.toSet().length, 12);
    for (final level in kWordLevels) {
      expect(wordsForLevel(level), isNotEmpty);
      expect(dailyWords(null, 5, level).length, 5);
      for (final word in dailyWords(null, 5, level)) {
        expect(wordsForLevel(level).map((w) => w.en), contains(word.en));
      }
    }
  });

  testWidgets('hub shows session, review, word of day, level, topics', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bloc = AppBloc();
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: const MaterialApp(home: DailyWordsHubScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('كلماتي اليومية'), findsOneWidget);
    expect(find.text('جلسة اليوم'), findsOneWidget);
    expect(find.text('مراجعة الكلمات المحفوظة'), findsOneWidget);
    expect(find.text('كلمة اليوم'), findsOneWidget);
    expect(find.textContaining('مستواك:'), findsOneWidget);
    expect(find.text('ابدأ'), findsOneWidget);

    // Start opens the sequential session, not before.
    await tester.tap(find.text('ابدأ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('الخطوة 1 من 3'), findsOneWidget);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Scroll to topics and switch level tab.
    await tester.scrollUntilVisible(find.text('المواضيع'), 400);
    await tester.pump();
    expect(find.text('مبتدئ'), findsWidgets);
    expect(find.text('متوسط'), findsOneWidget);
    expect(find.text('متقدم'), findsOneWidget);
    expect(find.text('التعارف'), findsOneWidget);
    await tester.tap(find.text('متقدم'));
    await tester.pump();
    expect(find.text('الصحة'), findsOneWidget);

    // Topic opens its words session.
    await tester.scrollUntilVisible(find.text('الصحة'), 300);
    await tester.tap(find.text('الصحة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('الخطوة 1 من 3'), findsOneWidget);
  });

  testWidgets('home words button opens hub, not the session directly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bloc = AppBloc();
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(home: HomeScreen(onGoToTab: (_) {})),
      ),
    );
    await tester.pump();
    for (
      var i = 0;
      i < 10 && find.text('ابدأ تعلّم كلمات اليوم').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -350));
      await tester.pump();
    }
    await tester.ensureVisible(find.text('ابدأ تعلّم كلمات اليوم'));
    await tester.pump();
    await tester.tap(find.text('ابدأ تعلّم كلمات اليوم'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('كلماتي اليومية'), findsOneWidget);
    expect(find.text('جلسة اليوم'), findsOneWidget);
    expect(find.textContaining('الخطوة 1 من 3'), findsNothing);
  });
}
