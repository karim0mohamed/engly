import 'dart:async';
import 'dart:io';

import 'package:english_learning_app/services/firebase_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('timeout gives a slow-connection message', () {
    expect(
      FirebaseService.networkErrorAr(TimeoutException('slow')),
      contains('بطيء'),
    );
  });

  test('DNS failure is named precisely', () {
    expect(
      FirebaseService.networkErrorAr(
        const SocketException('Failed host lookup: example.firebaseapp.com'),
      ),
      contains('DNS'),
    );
  });

  test('TLS handshake failure points at device date/time', () {
    expect(
      FirebaseService.networkErrorAr(const HandshakeException('bad cert')),
      contains('تاريخ ووقت'),
    );
  });

  test('missing plugin is named as a device problem with a code', () {
    final msg = FirebaseService.networkErrorAr(
      MissingPluginException('No implementation found for method launch'),
    );
    expect(msg, contains('على هذا الجهاز'));
    expect(msg, contains('MissingPluginException'));
    expect(msg, isNot(contains('تحقق من الإنترنت')));
  });

  test('unknown errors carry a diagnostic code', () {
    final msg = FirebaseService.networkErrorAr(StateError('boom'));
    expect(msg, contains('رمز التشخيص'));
  });
}
