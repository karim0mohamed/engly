import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/data/content_quiz.dart';
import 'package:english_learning_app/data/quiz_stages.dart';
import 'package:english_learning_app/screens/quiz_screen.dart';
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

  test('200 questions distributed over 20 stages of 10', () {
    expect(kQuizQuestions.length, 200);
    expect(kStageCount, 20);
    final ids = <String>{};
    for (var stage = 1; stage <= kStageCount; stage++) {
      final questions = stageQuestions(stage);
      expect(questions.length, 10, reason: 'stage $stage');
      ids.addAll(questions.map((q) => q.id));
    }
    expect(ids.length, 200);
    expect(dailyQuizQuestions(DateTime(2026, 12, 23)).length, 10);
  });

  test('stage unlocks next at >=6 and persists across restart', () async {
    final bloc = AppBloc()..add(AppStarted());
    await bloc.stream.firstWhere((s) => s.loaded);
    expect(bloc.state.unlockedStage, 1);
    bloc.add(StageCompleted(1, 5, 10));
    await bloc.stream.firstWhere((s) => s.stageScores[1] == 5);
    expect(bloc.state.unlockedStage, 1);
    bloc.add(StageCompleted(1, 8, 10));
    await bloc.stream.firstWhere((s) => s.stageScores[1] == 8);
    expect(bloc.state.unlockedStage, 2);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(backing['stageScores'], contains('1:8'));

    LocalStore.instance.resetForTest();
    final bloc2 = AppBloc()..add(AppStarted());
    await bloc2.stream.firstWhere((s) => s.loaded);
    expect(bloc2.state.stageScores[1], 8);
    expect(bloc2.state.unlockedStage, 2);
  });

  testWidgets('quiz hub shows header, continue, daily and locked stages', (
    tester,
  ) async {
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => AppBloc(),
        child: const MaterialApp(home: QuizHubScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('الاختبارات'), findsOneWidget);
    expect(find.textContaining('20 مرحلة'), findsOneWidget);
    expect(find.textContaining('200 سؤالًا'), findsOneWidget);
    expect(find.text('تابع: المرحلة 1'), findsOneWidget);
    expect(find.text('اختبار اليوم'), findsOneWidget);
    for (
      var i = 0;
      i < 6 && find.text('المراحل 1-20').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump();
    }
    expect(find.text('المراحل 1-20'), findsOneWidget);
    for (var i = 0; i < 6 && find.byIcon(Icons.lock).evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump();
    }
    expect(find.byIcon(Icons.lock), findsWidgets);
    expect(find.text('الحالية'), findsOneWidget);
  });
}
