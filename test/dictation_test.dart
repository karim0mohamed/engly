import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/data/dictation_data.dart';
import 'package:english_learning_app/screens/dictation_screen.dart';
import 'package:english_learning_app/services/local_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final backing = <String, Object?>{};

  setUp(() {
    backing.clear();
    LocalStore.instance.resetForTest();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.karim.englishlearningapp/storage'),
          (call) async {
            switch (call.method) {
              case 'getAll':
                return Map<String, Object?>.from(backing);
              case 'set':
                final args = call.arguments as Map;
                backing[args['key'] as String] = args['value'];
                return true;
              case 'remove':
                backing.remove((call.arguments as Map)['key']);
                return true;
              default:
                return null;
            }
          },
        );
  });

  test('sections built from real words with real counts', () {
    final sections = kDictationSections;
    expect(sections.length, greaterThanOrEqualTo(5));
    for (final section in sections) {
      expect(section.words, isNotEmpty);
      expect(section.lessonCount, (section.words.length / 5).ceil());
    }
    expect(dictationStars(5, 5), 3);
    expect(dictationStars(4, 5), 2);
    expect(dictationPassed(4, 5), isTrue);
    expect(dictationPassed(3, 5), isFalse);
  });

  test('dictation progress and hard words persist across restart', () async {
    final bloc = AppBloc()..add(AppStarted());
    await bloc.stream.firstWhere((s) => s.loaded);
    bloc.add(DictationLessonCompleted('short-1', 4, 5));
    bloc.add(HardWordMarked('summer', hard: true));
    await bloc.stream.firstWhere((s) => s.hardWords.contains('summer'));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(backing['dictationScores'], contains('short-1:4'));
    expect(backing['hardWords'], contains('summer'));

    LocalStore.instance.resetForTest();
    final bloc2 = AppBloc()..add(AppStarted());
    await bloc2.stream.firstWhere((s) => s.loaded);
    expect(bloc2.state.dictationScores['short-1'], 4);
    expect(bloc2.state.hardWords, contains('summer'));
  });

  testWidgets('dictation hub, section locks and exercise flow', (tester) async {
    final bloc = AppBloc();
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: const MaterialApp(home: DictationScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('الإملاء'), findsOneWidget);
    expect(find.text('تابع من حيث توقفت'), findsOneWidget);
    expect(find.text('كلماتك الصعبة'), findsOneWidget);
    for (var i = 0; i < 6 && find.text('كلمات قصيرة').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump();
    }
    expect(find.text('كلمات قصيرة'), findsOneWidget);
    await tester.tap(find.text('كلمات قصيرة'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('الدرس 1'), findsOneWidget);
    expect(find.byIcon(Icons.lock), findsWidgets);

    // Open lesson 1 and answer first word correctly.
    final section = kDictationSections.first;
    final word = section.lessonWords(1).first;
    await tester.tap(find.text('الدرس 1'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('اسمع واكتب الكلمة'), findsOneWidget);
    expect(find.text('ببطء'), findsOneWidget);
    expect(find.text('تلميح حرف'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'wrongword');
    await tester.tap(find.text('تحقق'));
    await tester.pump();
    expect(bloc.state.hardWords, contains(word.en.toLowerCase()));
    await tester.enterText(find.byType(TextField), word.en);
    await tester.tap(find.text('تحقق'));
    await tester.pump();
    expect(find.textContaining('إجابة صحيحة'), findsOneWidget);
    expect(bloc.state.hardWords, isNot(contains(word.en.toLowerCase())));
  });
}
