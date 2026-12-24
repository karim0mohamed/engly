import 'package:english_learning_app/screens/auth_screen.dart';
import 'package:english_learning_app/services/firebase_service.dart';
import 'package:english_learning_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('sign-up asks name, date of birth, confirm password; '
      'mismatch is rejected and valid data is passed through', (tester) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    String? sentName;
    DateTime? sentDob;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        theme: buildAppTheme(dark: false, fontScale: 1.0),
        home: AuthScreen(
          signUp:
              (email, password, {fullName, dateOfBirth, referralCode}) async {
                sentName = fullName;
                sentDob = dateOfBirth;
                return const AuthResult(success: true);
              },
          authChanges: const Stream.empty(),
          isSignedIn: () => false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Switch to sign-up.
    await tester.tap(find.text('حساب جديد'));
    await tester.pumpAndSettle();
    expect(find.text('الاسم الكامل'), findsOneWidget);
    expect(find.text('تاريخ الميلاد'), findsOneWidget);
    expect(find.text('تأكيد كلمة المرور'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'الاسم الكامل'),
      'سارة محمد',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'البريد الإلكتروني'),
      'sara@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'كلمة المرور'),
      'pass1234',
    );
    // Mismatched confirmation must be rejected in Arabic.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'تأكيد كلمة المرور'),
      'pass9999',
    );
    await tester.ensureVisible(find.text('إنشاء الحساب'));
    await tester.tap(find.text('إنشاء الحساب'));
    await tester.pumpAndSettle();
    expect(find.textContaining('غير متطابقتين'), findsOneWidget);
    expect(sentName, isNull);

    // Fix confirmation; missing date of birth must also block.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'تأكيد كلمة المرور'),
      'pass1234',
    );
    await tester.tap(find.text('إنشاء الحساب'));
    await tester.pumpAndSettle();
    expect(find.text('اختر تاريخ ميلادك'), findsWidgets);
    expect(sentName, isNull);

    // Pick a date of birth.
    await tester.ensureVisible(find.text('اختر تاريخ ميلادك').first);
    await tester.tap(find.text('اختر تاريخ ميلادك').first);
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(DatePickerDialog),
            matching: find.byType(TextButton),
          )
          .last,
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('إنشاء الحساب'));
    await tester.tap(find.text('إنشاء الحساب'));
    await tester.pumpAndSettle();
    expect(sentName, 'سارة محمد');
    expect(sentDob, isNotNull);
  });
}
