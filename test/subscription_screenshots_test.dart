import 'dart:io';

import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/screens/subscription_screen.dart';
import 'package:english_learning_app/services/firebase_service.dart';
import 'package:english_learning_app/services/local_store.dart';
import 'package:english_learning_app/services/subscription_logic.dart';
import 'package:english_learning_app/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'flutter_fonts.dart';

Future<void> loadFonts() async {
  for (final family in [
    'Roboto',
    'Ahem',
    'sans-serif',
    'Noto Sans Arabic',
    'Cairo',
  ]) {
    final loader = FontLoader(family);
    for (final path in [
      'assets/fonts/Cairo-Regular.ttf',
      'assets/fonts/Cairo-Bold.ttf',
    ]) {
      final bytes = await File(path).readAsBytes();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
  final icons = FontLoader('MaterialIcons');
  final iconBytes = await File(
    materialIconsPath(),
  ).readAsBytes();
  icons.addFont(Future.value(ByteData.view(iconBytes.buffer)));
  await icons.load();
}

void main() {
  setUp(() {
    LocalStore.instance.resetForTest();
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'welcomeFlowVersion': 2,
      'guestName': 'سارة',
    });
  });
  setUpAll(loadFonts);

  testWidgets('capture pro and management screenshots', (tester) async {
    tester.view.physicalSize = const Size(840, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final bloc = AppBloc();
    addTearDown(bloc.close);

    Widget app(Widget home) => BlocProvider.value(
      value: bloc,
      child: MaterialApp(
        theme: buildAppTheme(dark: false, fontScale: 1),
        home: Directionality(textDirection: TextDirection.rtl, child: home),
      ),
    );

    await tester.pumpWidget(app(const ProScreen()));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(ProScreen),
      matchesGoldenFile('screenshots/qa-30-pro-activation.png'),
    );

    bloc.add(
      SubscriptionUpdated(
        SubscriptionInfo(
          plan: 'pro',
          status: 'active',
          package: 'yearly',
          startedAt: DateTime.now().subtract(const Duration(days: 22)),
          expiresAt: DateTime.now().add(const Duration(days: 343)),
          history: [
            ActivationRecord(
              package: 'yearly',
              durationDays: 365,
              activatedAt: DateTime.now().subtract(const Duration(days: 22)),
              expiresAt: DateTime.now().add(const Duration(days: 343)),
            ),
            ActivationRecord(
              package: 'monthly',
              durationDays: 30,
              activatedAt: DateTime.now().subtract(const Duration(days: 52)),
              expiresAt: DateTime.now().subtract(const Duration(days: 22)),
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(app(const SubscriptionManagementScreen()));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(SubscriptionManagementScreen),
      matchesGoldenFile('screenshots/qa-31-subscription-management.png'),
    );
  });
}
