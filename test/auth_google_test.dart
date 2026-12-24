import 'dart:async';

import 'package:english_learning_app/screens/auth_screen.dart';
import 'package:english_learning_app/services/firebase_service.dart';
import 'package:english_learning_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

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
            child: const Text('open'),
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
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  expect(find.text('المتابعة بجوجل'), findsOneWidget);
}

void main() {
  testWidgets('google success: session event closes auth screen', (
    tester,
  ) async {
    final controller = StreamController<AppAuthState>.broadcast();
    var signedIn = false;
    await _openAuth(
      tester,
      AuthScreen(
        signInWithGoogle: () async => const AuthResult(success: true),
        authChanges: controller.stream,
        isSignedIn: () => signedIn,
      ),
    );
    await tester.ensureVisible(find.text('المتابعة بجوجل'));
    await tester.tap(find.text('المتابعة بجوجل'));
    await tester.pump();
    // Waiting state with a way out.
    expect(find.text('إلغاء الانتظار'), findsNothing);
    signedIn = true;
    controller.add(const AppAuthState(email: 'a@b.com'));
    await tester.pumpAndSettle();
    expect(find.text('المتابعة بجوجل'), findsNothing);
    expect(find.text('open'), findsOneWidget);
    await controller.close();
  });

  testWidgets('google error event ends loading with Arabic message', (
    tester,
  ) async {
    final controller = StreamController<AppAuthState>.broadcast();
    await _openAuth(
      tester,
      AuthScreen(
        signInWithGoogle: () async => const AuthResult(success: true),
        authChanges: controller.stream,
        isSignedIn: () => false,
      ),
    );
    await tester.ensureVisible(find.text('المتابعة بجوجل'));
    await tester.tap(find.text('المتابعة بجوجل'));
    await tester.pump();
    expect(find.text('إلغاء الانتظار'), findsNothing);
    controller.addError(Exception('exchange failed'));
    await tester.pump();
    expect(find.text('إلغاء الانتظار'), findsNothing);
    expect(
      find.textContaining('تعذّر إكمال تسجيل الدخول بجوجل'),
      findsOneWidget,
    );
    await controller.close();
  });

  testWidgets('google launch failure ends loading immediately', (tester) async {
    await _openAuth(
      tester,
      AuthScreen(
        signInWithGoogle: () async =>
            const AuthResult(success: false, errorAr: 'تعذّر الفتح'),
        authChanges: const Stream.empty(),
        isSignedIn: () => false,
      ),
    );
    await tester.ensureVisible(find.text('المتابعة بجوجل'));
    await tester.tap(find.text('المتابعة بجوجل'));
    await tester.pump();
    expect(find.text('إلغاء الانتظار'), findsNothing);
    expect(find.text('تعذّر الفتح'), findsOneWidget);
    expect(find.text('المتابعة بجوجل'), findsOneWidget);
  });

  testWidgets('google timeout ends loading with Arabic message', (
    tester,
  ) async {
    await _openAuth(
      tester,
      AuthScreen(
        signInWithGoogle: () async => const AuthResult(success: true),
        authChanges: const Stream.empty(),
        isSignedIn: () => false,
        googleTimeout: const Duration(seconds: 30),
      ),
    );
    await tester.ensureVisible(find.text('المتابعة بجوجل'));
    await tester.tap(find.text('المتابعة بجوجل'));
    await tester.pump();
    expect(find.text('إلغاء الانتظار'), findsNothing);
    await tester.pump(const Duration(seconds: 31));
    expect(find.text('إلغاء الانتظار'), findsNothing);
    expect(
      find.textContaining('انتهت مهلة تسجيل الدخول بجوجل'),
      findsOneWidget,
    );
  });

  testWidgets('no cancel-waiting button during google sign-in (1.6.27)',
      (tester) async {
    await _openAuth(
      tester,
      AuthScreen(
        signInWithGoogle: () async => const AuthResult(success: true),
        authChanges: const Stream.empty(),
        isSignedIn: () => false,
      ),
    );
    await tester.ensureVisible(find.text('المتابعة بجوجل'));
    await tester.tap(find.text('المتابعة بجوجل'));
    await tester.pump();
    expect(find.text('إلغاء الانتظار'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsWidgets);
  });
}
