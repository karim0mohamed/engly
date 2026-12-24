import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/screens/profile_screen.dart';
import 'package:english_learning_app/services/local_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// Profile editing (Karim's report: after Google sign-in he could not
/// edit his data). The edit screen must exist, save locally for every
/// account type, and survive a restart.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final backing = <String, Object?>{};

  setUp(() {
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

  test('profile edit persists and survives a simulated restart', () async {
    final bloc = AppBloc()..add(AppStarted());
    await bloc.stream.firstWhere((s) => s.loaded);
    bloc.add(
      ProfileUpdated(
        name: 'كريم محمد',
        dateOfBirth: DateTime(2000, 5, 10),
        level: 'intermediate',
        goal: 'ielts',
        dailyGoalMinutes: 20,
      ),
    );
    await bloc.stream.firstWhere((s) => s.dailyGoalMinutes == 20);
    expect(bloc.state.displayName, 'كريم محمد');
    expect(bloc.state.level, 'intermediate');
    expect(backing['profileName'], 'كريم محمد');
    expect(backing['dateOfBirth'], '2000-05-10');
    expect(backing['dailyGoalMinutes'], 20);
    await bloc.close();

    LocalStore.instance.resetForTest();
    final bloc2 = AppBloc()..add(AppStarted());
    await bloc2.stream.firstWhere((s) => s.loaded);
    expect(bloc2.state.displayName, 'كريم محمد');
    expect(bloc2.state.dateOfBirth, DateTime(2000, 5, 10));
    expect(bloc2.state.level, 'intermediate');
    expect(bloc2.state.goal, 'ielts');
    expect(bloc2.state.dailyGoalMinutes, 20);
    await bloc2.close();
  });

  testWidgets('profile shows edit button and edit screen fields', (
    tester,
  ) async {
    final bloc = AppBloc();
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('تعديل بياناتي'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(find.text('تعديل بياناتي'), findsOneWidget);
    await tester.tap(find.text('تعديل بياناتي'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('تعديل البروفايل'), findsOneWidget);
    expect(find.text('الاسم'), findsOneWidget);
    expect(find.text('تاريخ الميلاد'), findsOneWidget);
    expect(find.text('الهدف اليومي'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('حفظ البيانات'), findsOneWidget);
  });

  testWidgets(
    'profile has no progress/achievements sections (approved clean design)',
    (tester) async {
      final bloc = AppBloc();
      await tester.pumpWidget(
        BlocProvider.value(
          value: bloc,
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pump();
      // Scroll to the very bottom of the profile.
      await tester.scrollUntilVisible(
        find.text('حذف بياناتي نهائيًا'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.text('حذف بياناتي نهائيًا'), findsOneWidget);
      expect(find.text('تقدّمي'), findsNothing);
      expect(find.text('إنجازات'), findsNothing);
      expect(find.text('أول درس'), findsNothing);
      // Rest of the profile is untouched.
      expect(find.text('تعديل بياناتي'), findsWidgets);
      expect(find.text('المفضلة'), findsWidgets);
    },
  );
}
