import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/screens/exams_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('IELTS/TOEFL layout locked for non-Pro, tap opens paywall', (
    tester,
  ) async {
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => AppBloc(),
        child: const MaterialApp(home: ExamsScreen()),
      ),
    );
    await tester.pump();
    // Tabs, course card, info in reference order.
    expect(find.text('IELTS'), findsWidgets);
    expect(find.text('TOEFL'), findsOneWidget);
    expect(find.text('دورة IELTS الكاملة'), findsOneWidget);
    expect(find.textContaining('12 درسًا'), findsWidgets);
    expect(find.textContaining('المدة:'), findsOneWidget);
    expect(find.textContaining('الدرجة:'), findsOneWidget);
    expect(find.textContaining('النتيجة:'), findsOneWidget);
    expect(find.textContaining('الصلاحية:'), findsOneWidget);
    expect(find.byIcon(Icons.lock), findsWidgets);

    // Sections then numbered path.
    for (
      var i = 0;
      i < 8 && find.text('مسار التعلم خطوة بخطوة').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView), const Offset(0, -450));
      await tester.pump();
    }
    expect(find.text('مسار التعلم خطوة بخطوة'), findsOneWidget);
    expect(find.textContaining('الدرس 1:'), findsOneWidget);

    // Locked lesson opens Pro paywall, not the lesson.
    await tester.tap(find.textContaining('الدرس 1:'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('اشتراك برو'), findsWidgets);
    expect(find.textContaining('تدريب الدرس'), findsNothing);
  });

  testWidgets('TOEFL tab switches course', (tester) async {
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => AppBloc(),
        child: const MaterialApp(home: ExamsScreen()),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('TOEFL'));
    await tester.pump();
    expect(find.text('دورة TOEFL iBT الكاملة'), findsOneWidget);
  });
}
