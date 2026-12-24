import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/data/content_lessons.dart';
import 'package:english_learning_app/data/content_quiz.dart';
import 'package:english_learning_app/screens/lessons_screen.dart';
import 'package:english_learning_app/screens/quiz_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Karim's rule: nobody completes a lesson or quiz without answering
/// every question. Complete button disabled with remaining count;
/// quizzes have no skip.
void main() {
  testWidgets('lesson complete disabled until practice answered', (
    tester,
  ) async {
    final bloc = AppBloc();
    final topic = kTopicLessons.first;
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(home: TopicLessonScreen(topic: topic)),
      ),
    );
    await tester.pump();
    // Scroll to the bottom where practice + complete button live.
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -700));
      await tester.pump();
    }
    expect(find.textContaining('حل كل أسئلة التدريب أولًا'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'أكملت الدرس'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('quiz has no skip and asks to answer', (tester) async {
    final bloc = AppBloc();
    final questions = kQuizQuestions.take(3).toList();
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          home: QuizRunnerScreen(
            title: 'اختبار',
            category: 'grammar',
            questions: questions,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('تخطي السؤال'), findsNothing);
    expect(find.textContaining('اختر إجابة للمتابعة'), findsOneWidget);
    expect(find.text('التالي'), findsNothing);
  });
}
