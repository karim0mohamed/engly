import 'dart:io';

import 'package:english_learning_app/config/app_identity.dart';
import 'package:english_learning_app/services/referral_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('display name is Engly everywhere it is shown', () {
    expect(AppIdentity.name, 'Engly');
    expect(referralShareTextAr('ABCD-1234'), contains('Engly'));

    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android:label="Engly"'));
    // Package identity is unchanged so updates install over old versions.
    expect(manifest, isNot(contains('android:label="تعلّم الإنجليزية"')));
  });
}
