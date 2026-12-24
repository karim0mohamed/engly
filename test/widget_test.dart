import 'package:english_learning_app/services/update_logic.dart';
import 'package:english_learning_app/main.dart';
import 'package:english_learning_app/services/local_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => LocalStore.instance.resetForTest());
  testWidgets('App starts and shows the onboarding or home shell', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      EnglishApp(updateChecker: () async => UpdateSettings.fallback),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
