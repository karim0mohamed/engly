import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/data/daily_words.dart';
import 'package:english_learning_app/screens/daily_words_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('sequential steps: present -> listen -> write -> next word', (
    tester,
  ) async {
    final bloc = AppBloc();
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: const MaterialApp(home: DailyWordsScreen()),
      ),
    );
    await tester.pump();
    final first = dailyWords(null, 5, 'beginner').first;
    final second = dailyWords(null, 5, 'beginner')[1];

    // Step 1 present: flip reveals meaning, no writing field yet.
    expect(find.textContaining('الخطوة 1 من 3'), findsOneWidget);
    expect(find.text(first.en), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('اقلب البطاقة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(first.ar), findsOneWidget);

    // Mark known -> step 2 listen for same word.
    await tester.tap(find.text('أعرفها'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('الخطوة 2 من 3'), findsOneWidget);
    expect(find.text('اسمع الكلمة واختر ما سمعته'), findsOneWidget);
    expect(bloc.state.savedWords, contains(first.en.toLowerCase()));
    await tester.tap(find.text(first.en).last);
    await tester.pump();
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pump();
    expect(find.textContaining('إجابة صحيحة'), findsOneWidget);

    // Step 3 write same word.
    await tester.tap(find.text('التالي: اكتب الكلمة'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('الخطوة 3 من 3'), findsOneWidget);
    await tester.enterText(find.byType(TextField), first.en);
    await tester.tap(find.text('تحقق'));
    await tester.pump();
    expect(find.textContaining('إجابة صحيحة'), findsOneWidget);

    // Next word back to step 1.
    await tester.tap(find.text('الكلمة التالية'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('الكلمة 2 من'), findsOneWidget);
    expect(find.textContaining('الخطوة 1 من 3'), findsOneWidget);
    expect(find.text(second.en), findsOneWidget);
  });
}
