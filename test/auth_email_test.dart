import 'dart:async';

import 'package:english_learning_app/screens/auth_screen.dart';
import 'package:english_learning_app/services/firebase_service.dart';
import 'package:english_learning_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Host with a stand-in home page under the auth screen, like the real
/// onboarding/home route the auth screen is pushed over.
Widget _host(Widget child) {
  return MaterialApp(
    locale: const Locale('ar'),
    theme: buildAppTheme(dark: false, fontScale: 1.0),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => child)),
            child: const Text('الصفحة الرئيسية'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _openAuth(WidgetTester tester, Widget auth) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_host(auth));
  await tester.tap(find.text('الصفحة الرئيسية'));
  await tester.pumpAndSettle();
  expect(find.text('المتابعة بجوجل'), findsOneWidget);
}

Future<void> _enterCredentialsAndSubmit(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'البريد الإلكتروني'),
    'karim@example.com',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'كلمة المرور'),
    'secret123',
  );
  await tester.ensureVisible(
    find.widgetWithText(ElevatedButton, 'تسجيل الدخول'),
  );
  await tester.tap(find.widgetWithText(ElevatedButton, 'تسجيل الدخول'));
  await tester.pump();
}

void main() {
  testWidgets(
    'email sign-in success lands on home exactly once (no black screen)',
    (tester) async {
      // Reproduces Karim's 1.6.5 report: Firebase emits the signed-in
      // session on authChanges while the sign-in future is still in
      // flight, then the future completes with success. Both paths
      // used to pop, and the second pop removed the home route,
      // leaving a black screen until the app restarted.
      final controller = StreamController<AppAuthState>.broadcast();
      var signedIn = false;
      await _openAuth(
        tester,
        AuthScreen(
          signIn: (email, password) async {
            signedIn = true;
            controller.add(const AppAuthState(email: 'karim@example.com'));
            // Let the listener run (and close the screen) before the
            // sign-in future completes, as on a real device.
            await Future<void>.delayed(Duration.zero);
            return const AuthResult(success: true);
          },
          authChanges: controller.stream,
          isSignedIn: () => signedIn,
        ),
      );
      await _enterCredentialsAndSubmit(tester);
      await tester.pumpAndSettle();
      // Auth screen is gone and the home page underneath survived.
      expect(find.text('المتابعة بجوجل'), findsNothing);
      expect(find.text('الصفحة الرئيسية'), findsOneWidget);
      await controller.close();
    },
  );

  testWidgets('email sign-in success without a session event still '
      'closes to home', (tester) async {
    await _openAuth(
      tester,
      AuthScreen(
        signIn: (email, password) async => const AuthResult(success: true),
        authChanges: const Stream.empty(),
        isSignedIn: () => true,
      ),
    );
    await _enterCredentialsAndSubmit(tester);
    await tester.pumpAndSettle();
    expect(find.text('المتابعة بجوجل'), findsNothing);
    expect(find.text('الصفحة الرئيسية'), findsOneWidget);
  });

  testWidgets('email sign-in failure stays with an honest error', (
    tester,
  ) async {
    await _openAuth(
      tester,
      AuthScreen(
        signIn: (email, password) async => const AuthResult(
          success: false,
          errorAr: 'الإيميل أو كلمة المرور غير صحيحة.',
        ),
        authChanges: const Stream.empty(),
        isSignedIn: () => false,
      ),
    );
    await _enterCredentialsAndSubmit(tester);
    await tester.pumpAndSettle();
    expect(find.text('الإيميل أو كلمة المرور غير صحيحة.'), findsOneWidget);
    expect(find.text('المتابعة بجوجل'), findsOneWidget);
  });

  testWidgets('email sign-in shows loading, then times out with a '
      'message instead of hanging', (tester) async {
    final never = Completer<AuthResult>();
    await _openAuth(
      tester,
      AuthScreen(
        signIn: (email, password) => never.future,
        authChanges: const Stream.empty(),
        isSignedIn: () => false,
        signInTimeout: const Duration(seconds: 10),
      ),
    );
    await _enterCredentialsAndSubmit(tester);
    expect(find.text('جارٍ تسجيل الدخول…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
    expect(find.text('جارٍ تسجيل الدخول…'), findsNothing);
    expect(find.textContaining('انتهت مهلة تسجيل الدخول'), findsOneWidget);
    expect(find.text('المتابعة بجوجل'), findsOneWidget);
  });
}
