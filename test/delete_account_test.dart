import 'dart:io';
import 'dart:ui' as ui;

import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/screens/profile_screen.dart';
import 'package:english_learning_app/theme/app_theme.dart';
import 'package:english_learning_app/services/local_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'flutter_fonts.dart';

/// Permanent account deletion (Karim's request): the profile must show
/// the approved design, expose a clear delete option with an explicit
/// irreversible confirmation, and wiping must clear local data and
/// return to the welcome flow.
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
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  final backing = <String, Object?>{};

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backing.clear();
    LocalStore.instance.resetForTest();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.karim.englishlearningapp/storage'),
          (call) async {
            switch (call.method) {
              case 'getAll':
                return Map<String, Object?>.from(backing);
              case 'set':
                final args = call.arguments as Map;
                backing[args['key'] as String] = args['value'];
                return true;
              case 'remove':
                final args = call.arguments as Map;
                backing.remove(args['key']);
                return true;
              default:
                return null;
            }
          },
        );
  });

  test('AccountDeleted wipes local data and resets to welcome', () async {
    backing.addAll({
      'onboarded': true,
      'welcomeFlowVersion': 2,
      'guestName': 'كريم',
      'profileName': 'كريم محمد',
      'completedLessons': ['grammar01'],
      'savedWords': ['hello'],
      'progressOwnerEmail': 'a@b.com',
      'darkMode': true,
    });
    final bloc = AppBloc()..add(AppStarted());
    await bloc.stream.firstWhere((s) => s.loaded);
    expect(bloc.state.onboarded, isTrue);
    expect(bloc.state.completedLessons, isNotEmpty);

    bloc.add(AccountDeleted());
    await bloc.stream.firstWhere((s) => !s.onboarded);
    expect(bloc.state.displayName, isNull);
    expect(bloc.state.completedLessons, isEmpty);
    expect(bloc.state.savedWords, isEmpty);
    expect(bloc.state.darkMode, isFalse);
    expect(backing, isEmpty);
    await bloc.close();
  });

  testWidgets('profile shows approved design and delete confirmation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    backing.addAll({
      'onboarded': true,
      'welcomeFlowVersion': 2,
      'guestName': 'karim mohamed',
    });
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'welcomeFlowVersion': 2,
      'guestName': 'karim mohamed',
    });
    final bloc = AppBloc()..add(AppStarted());
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          theme: buildAppTheme(dark: false, fontScale: 1),
          locale: const Locale('ar'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: ProfileScreen(),
          ),
        ),
      ),
    );
    for (var i = 0; i < 20 && !bloc.state.loaded; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(bloc.state.loaded, isTrue);
    expect(find.text('حسابي'), findsOneWidget);
    expect(find.text('karim mohamed'), findsOneWidget);
    expect(find.text('الخطة المجانية'), findsOneWidget);
    expect(find.text('نقطة'), findsOneWidget);
    expect(find.text('أيام متتالية'), findsOneWidget);
    expect(find.text('درسًا منجزًا'), findsOneWidget);
    expect(find.text('المستوى'), findsOneWidget);
    expect(find.text('الهدف اليومي'), findsOneWidget);
    expect(find.text('تعديل بياناتي'), findsOneWidget);

    for (
      var i = 0;
      i < 10 && find.text('حذف بياناتي نهائيًا').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.ensureVisible(find.text('حذف بياناتي نهائيًا'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('حذف بياناتي نهائيًا'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('حذف بياناتي نهائيًا؟'), findsOneWidget);
    expect(find.textContaining('لا يمكن التراجع'), findsWidgets);
    expect(find.text('حذف نهائيًا'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    // Screenshot of the delete confirmation dialog.
    final element = find.byType(MaterialApp).evaluate().first;
    await tester.runAsync(() async {
      final image = await captureImage(element);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('test/screenshots/qa-27-delete-account.png')
          .writeAsBytes(data!.buffer.asUint8List());
    });

    // Cancel keeps everything.
    await tester.tap(find.widgetWithText(TextButton, 'إلغاء'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('حذف بياناتي نهائيًا؟'), findsNothing);
    expect(bloc.state.onboarded, isTrue);

    // Confirm wipes and returns to welcome state.
    await tester.tap(find.text('حذف بياناتي نهائيًا'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('حذف نهائيًا'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(bloc.state.onboarded, isFalse);
    expect(backing.containsKey('guestName'), isFalse);
    // Let the confirmation SnackBar expire.
    await tester.pump(const Duration(seconds: 5));
  });
}
