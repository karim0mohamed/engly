import 'dart:io';

import 'package:english_learning_app/config/update_config.dart';
import 'package:english_learning_app/main.dart';
import 'package:english_learning_app/screens/update_screen.dart';
import 'package:english_learning_app/services/update_logic.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

UpdateSettings settings({int min = 0, int latest = 0}) => UpdateSettings(
  minVersionCode: min,
  latestVersionCode: latest,
  downloadUrl: 'https://example.com/app.apk',
  message: 'حدّث التطبيق عشان تكمل.',
);

Widget wrap(Widget child) => MaterialApp(
  locale: const Locale('ar'),
  home: Directionality(textDirection: TextDirection.rtl, child: child),
);

void main() {
  group('update decision', () {
    test('below minimum is forced, below latest optional, else none', () {
      expect(
        settings(min: 22, latest: 22).decisionFor(21),
        UpdateDecision.forced,
      );
      expect(
        settings(min: 21, latest: 22).decisionFor(21),
        UpdateDecision.optional,
      );
      expect(
        settings(min: 21, latest: 21).decisionFor(21),
        UpdateDecision.none,
      );
      expect(
        settings(min: 20, latest: 20).decisionFor(21),
        UpdateDecision.none,
      );
    });

    test('fallback never locks the current version', () {
      expect(
        UpdateSettings.fallback.decisionFor(UpdateConfig.currentVersionCode),
        UpdateDecision.none,
      );
      expect(UpdateSettings.fromMap(null).minVersionCode, 0);
      expect(UpdateSettings.fromMap({'minVersionCode': -5}).minVersionCode, 0);
      expect(UpdateSettings.fromMap({'minVersionCode': 'x'}).minVersionCode, 0);
    });

    test('parses remote settings', () {
      final s = UpdateSettings.fromMap({
        'minVersionCode': 21,
        'latestVersionCode': 23,
        'downloadUrl': ' https://example.com/a.apk ',
        'message': 'رسالة',
      });
      expect(s.minVersionCode, 21);
      expect(s.latestVersionCode, 23);
      expect(s.downloadUrl, 'https://example.com/a.apk');
      expect(s.message, 'رسالة');
    });

    test('current version code matches pubspec', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final match = RegExp(
        r'^version:\s*([\d.]+)\+(\d+)',
        multiLine: true,
      ).firstMatch(pubspec);
      expect(match, isNotNull);
      expect(match!.group(1), UpdateConfig.currentVersionName);
      expect(int.parse(match.group(2)!), UpdateConfig.currentVersionCode);
    });
  });

  group('update gate', () {
    testWidgets('forced: app sections are unreachable', (tester) async {
      await tester.pumpWidget(
        wrap(
          UpdateGate(
            checker: () async =>
                settings(min: UpdateConfig.currentVersionCode + 1),
            child: const Scaffold(body: Text('الرئيسية')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ForcedUpdateScreen), findsOneWidget);
      expect(find.text('في تحديث جديد'), findsOneWidget);
      expect(find.text('حدّث الآن'), findsOneWidget);
      expect(find.text('الرئيسية'), findsNothing);
      // No skip / later affordance on the forced screen.
      expect(find.text('بعدين'), findsNothing);
      expect(find.byIcon(Icons.close), findsNothing);
    });

    testWidgets('optional: dismissible notice, app still opens', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          UpdateGate(
            checker: () async => settings(
              min: UpdateConfig.currentVersionCode,
              latest: UpdateConfig.currentVersionCode + 1,
            ),
            child: const Scaffold(body: Text('الرئيسية')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('في تحديث جديد'), findsOneWidget);
      await tester.tap(find.text('بعدين'));
      await tester.pumpAndSettle();
      expect(find.text('الرئيسية'), findsOneWidget);
    });

    testWidgets('up to date: no notice, app opens', (tester) async {
      await tester.pumpWidget(
        wrap(
          UpdateGate(
            checker: () async => settings(
              min: UpdateConfig.currentVersionCode,
              latest: UpdateConfig.currentVersionCode,
            ),
            child: const Scaffold(body: Text('الرئيسية')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('الرئيسية'), findsOneWidget);
      expect(find.byType(ForcedUpdateScreen), findsNothing);
    });

    testWidgets('check failure opens app (offline first time)', (tester) async {
      await tester.pumpWidget(
        wrap(
          UpdateGate(
            checker: () async => throw Exception('offline'),
            child: const Scaffold(body: Text('الرئيسية')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('الرئيسية'), findsOneWidget);
    });
  });
}
