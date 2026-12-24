import 'package:english_learning_app/services/update_logic.dart';
import 'package:english_learning_app/main.dart';
import 'package:english_learning_app/services/local_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => LocalStore.instance.resetForTest());
  testWidgets('startup with no session and no onboarding opens onboarding', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    // Loading screen first, then it must resolve without any network.
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('جارٍ التحميل…'), findsNothing);
  });

  testWidgets('startup onboarded opens home shell tabs', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'welcomeFlowVersion': 2,
      'guestName': 'سارة',
      'level': 'beginner',
      'goal': 'conversation',
    });
    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('جارٍ التحميل…'), findsNothing);
    expect(find.text('الرئيسية'), findsWidgets);
    expect(find.text('حسابي'), findsWidgets);
    // Walk the tabs.
    await tester.tap(find.text('حسابي').last);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('الدروس').last);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('الرئيسية').last);
    await tester.pump(const Duration(milliseconds: 500));
  });
}
