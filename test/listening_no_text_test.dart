import 'package:english_learning_app/data/content_quiz.dart';
import 'package:english_learning_app/screens/listening_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Karim's rule: listening lessons must not show the sentence text
/// before answering. No show/hide button; text only as feedback.
void main() {
  testWidgets('listening hides text until answered', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ListeningScreen()));
    await tester.pump();
    expect(find.text('إظهار النص'), findsNothing);
    expect(find.text('إخفاء النص'), findsNothing);
    final first = kQuizQuestions.firstWhere((q) => q.category == 'listening');
    // The sentence may appear once as an answer option, never as text.
    expect(find.text(first.audioText!), findsOneWidget);
    expect(find.text('نص الجملة:'), findsNothing);

    // Answer (tap first option), then the text appears as feedback.
    await tester.tap(find.text(first.options.first));
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump();
    expect(find.text('نص الجملة:'), findsOneWidget);
    expect(find.text(first.audioText!), findsNWidgets(2));
  });

  testWidgets('listening body renders immediately with banner slot', (
    tester,
  ) async {
    // 1.6.16 regression: Karim saw the listening page blank
    // except its title for seconds while navigating.
    await tester.pumpWidget(const MaterialApp(home: ListeningScreen()));
    await tester.pump();
    expect(find.text('الاستماع والنطق'), findsOneWidget);
    expect(find.text('استمع للجملة ثم اختر ما سمعته'), findsOneWidget);
    expect(find.byType(ListView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
