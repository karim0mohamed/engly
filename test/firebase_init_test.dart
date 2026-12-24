import 'dart:async';

import 'package:english_learning_app/services/firebase_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regression tests for the device bugs Karim hit: tapping
/// "المتابعة بجوجل" before background init finished, or after it
/// failed, returned a generic refusal instantly. Account actions must
/// wait for init, retry once, and name the real reason on failure.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'slow init: google tap waits for init instead of failing fast',
    () async {
      var initCalls = 0;
      final service = FirebaseService.forTest(
        initializer: (markReady) async {
          initCalls++;
          await Future<void>.delayed(const Duration(milliseconds: 300));
          markReady();
        },
        google: () async => const AuthResult(success: true),
      );
      unawaited(service.init());
      final result = await service.signInWithGoogle();
      expect(initCalls, 1);
      expect(service.isReady, isTrue);
      expect(result.success, isTrue, reason: result.errorAr ?? '');
    },
  );

  test('failed init: account action retries and then succeeds', () async {
    var initCalls = 0;
    final service = FirebaseService.forTest(
      initializer: (markReady) async {
        initCalls++;
        if (initCalls == 1) {
          throw Exception('SocketException: connection failed');
        }
        markReady();
      },
      google: () async => const AuthResult(success: true),
    );
    await service.init(); // first attempt fails in the background
    expect(service.isReady, isFalse);
    expect(service.lastInitError, isNotNull);

    final result = await service.signInWithGoogle();
    expect(initCalls, 2, reason: 'ensureReady must retry a failed init');
    expect(service.isReady, isTrue);
    expect(result.success, isTrue, reason: result.errorAr ?? '');
  });

  test('permanent init failure: precise Arabic reason, not generic', () async {
    final service = FirebaseService.forTest(
      initializer: (markReady) async {
        throw Exception('SocketException: Failed host lookup');
      },
      google: () async => const AuthResult(success: true),
    );
    final result = await service.signIn('a@b.com', 'secret123');
    expect(result.success, isFalse);
    expect(result.errorAr, contains('تحقق من الإنترنت'));
    expect(result.errorAr, isNot(contains('غير متاحة الآن')));
  });

  test('missing google-services config is named honestly', () async {
    final service = FirebaseService.forTest(
      initializer: (markReady) async {
        throw Exception('[core/no-app] No Firebase App has been created');
      },
    );
    final result = await service.signIn('a@b.com', 'secret123');
    expect(result.success, isFalse);
    expect(result.errorAr, contains('غير مفعّلة في هذه النسخة'));
  });

  test('messaging failure never blocks accounts (decoupled init)', () async {
    final service = FirebaseService.forTest(
      initializer: (markReady) async => markReady(),
      google: () async => const AuthResult(success: true),
      messagingInitializer: () async =>
          throw Exception('PlatformException: messaging unavailable'),
    );
    await service.init();
    // Let the isolated messaging init land (and fail).
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(service.isReady, isTrue, reason: 'accounts stay ready');
    expect(service.lastInitError, isNull);
    expect(service.isMessagingReady, isFalse);
    expect(service.lastMessagingError, isNotNull);
    final result = await service.signInWithGoogle();
    expect(result.success, isTrue, reason: result.errorAr ?? '');
  });

  test('ensureReady times out instead of hanging forever', () async {
    final service = FirebaseService.forTest(
      initializer: (markReady) => Completer<void>().future, // never lands
    );
    final ready = await service.ensureReady(
      timeout: const Duration(milliseconds: 300),
    );
    expect(ready, isFalse);
  });
}
