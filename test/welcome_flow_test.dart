import 'package:english_learning_app/services/update_logic.dart';
import 'package:material_ui/material_ui.dart';
import 'package:english_learning_app/services/local_store.dart';
import 'package:english_learning_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _toAccountPage(WidgetTester tester) async {
  await tester.pumpWidget(
    EnglishApp(updateChecker: () async => UpdateSettings.fallback),
  );
  await tester.pumpAndSettle();
  // Three intro pages, then level/goal, then the account choice.
  for (var i = 0; i < 4; i++) {
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
  }
  expect(find.text('كيف تريد أن تبدأ؟'), findsOneWidget);
}

void main() {
  setUp(() => LocalStore.instance.resetForTest());
  testWidgets('first open shows welcome, guest name drives greeting', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    expect(find.text('قواعد مبسطة'), findsOneWidget);
    expect(find.text('التالي'), findsOneWidget);

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
    }
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(find.text('المتابعة كضيف'), findsOneWidget);

    // Guest name is required.
    await tester.tap(find.text('المتابعة كضيف'));
    await tester.pumpAndSettle();
    expect(find.text('اكتب اسمك للمتابعة كضيف'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'ليلى');
    await tester.tap(find.text('المتابعة كضيف'));
    await tester.pumpAndSettle();
    expect(find.text('أهلًا يا ليلى'), findsOneWidget);
    expect(find.text('أهلًا يا كريم'), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('guestName'), 'ليلى');
    expect(prefs.getInt('welcomeFlowVersion'), 2);
  });

  testWidgets('sign-in choice opens the auth screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _toAccountPage(tester);
    await tester.tap(find.text('تسجيل الدخول'));
    await tester.pumpAndSettle();
    expect(find.text('حسابك يحفظ تقدمك'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('المتابعة بجوجل'), findsOneWidget);
  });

  testWidgets('old onboarded install sees the new welcome once', (
    tester,
  ) async {
    // 1.3.1 state: onboarded set by an old version, no welcome version,
    // no guest name. The app must not skip straight to home.
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'level': 'beginner',
      'goal': 'conversation',
    });
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    expect(find.text('قواعد مبسطة'), findsOneWidget);
  });

  testWidgets('completed welcome is not shown again', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'welcomeFlowVersion': 2,
      'guestName': 'عمر',
      'level': 'beginner',
      'goal': 'conversation',
    });
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();
    expect(find.text('أهلًا يا عمر'), findsOneWidget);
    expect(find.text('قواعد مبسطة'), findsNothing);
  });
}
