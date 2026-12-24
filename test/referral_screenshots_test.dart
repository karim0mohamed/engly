import 'dart:io';

import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/screens/referral_screen.dart';
import 'package:english_learning_app/services/local_store.dart';
import 'package:english_learning_app/services/referral_logic.dart';
import 'package:english_learning_app/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'flutter_fonts.dart';

class _FakeBloc extends AppBloc {
  _FakeBloc(this._state);
  final AppState _state;
  @override
  AppState get state => _state;
}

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

  testWidgets('capture referral and guest screenshots', (tester) async {
    tester.view.physicalSize = const Size(840, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    Widget app(AppState state, Widget home) => BlocProvider<AppBloc>.value(
      value: _FakeBloc(state),
      child: MaterialApp(
        theme: buildAppTheme(dark: false, fontScale: 1),
        home: Directionality(textDirection: TextDirection.rtl, child: home),
      ),
    );

    final overview = ReferralOverview(
      code: 'K7X4-9P2M',
      successfulCount: 2,
      friends: [
        ReferralFriend(
          name: 'أحمد محمود',
          rewarded: true,
          createdAt: DateTime(2026, 12, 20),
        ),
        ReferralFriend(
          name: 'سارة علي',
          rewarded: true,
          createdAt: DateTime(2026, 12, 21),
        ),
        ReferralFriend(
          name: 'محمد حسن',
          rewarded: false,
          createdAt: DateTime(2026, 12, 22),
        ),
      ],
    );

    await tester.pumpWidget(
      app(
        const AppState(
          loaded: true,
          onboarded: true,
          userEmail: 'karim@example.com',
          accountName: 'كريم',
        ),
        ReferralScreen(loader: () async => overview),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(ReferralScreen),
      matchesGoldenFile('screenshots/qa-32-referral.png'),
    );

    await tester.scrollUntilVisible(find.text('نظام آمن وعادل'), 300);
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(
      find.byType(ReferralScreen),
      matchesGoldenFile('screenshots/qa-33-referral-friends.png'),
    );

    await tester.pumpWidget(
      app(
        const AppState(loaded: true, onboarded: true, guestName: 'سارة'),
        ReferralScreen(loader: () async => overview),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(ReferralScreen),
      matchesGoldenFile('screenshots/qa-34-referral-guest.png'),
    );
  });
}
