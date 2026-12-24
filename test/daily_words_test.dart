import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/data/daily_words.dart';
import 'package:english_learning_app/screens/home_screen.dart';
import 'package:english_learning_app/screens/profile_screen.dart';
import 'package:english_learning_app/services/local_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

  test('daily words are deterministic and rotate', () {
    final a = dailyWords(DateTime(2026, 12, 23));
    final b = dailyWords(DateTime(2026, 12, 23, 23));
    final c = dailyWords(DateTime(2026, 12, 24));
    expect(a.length, 5);
    expect(a.map((w) => w.en), b.map((w) => w.en));
    expect(a.map((w) => w.en), isNot(c.map((w) => w.en)));
  });

  test('saved word persists across restart and deletes', () async {
    final bloc = AppBloc()..add(AppStarted());
    await bloc.stream.firstWhere((s) => s.loaded);
    final word = dailyWords().first;
    bloc.add(SavedWordToggled(word.en));
    await bloc.stream.firstWhere((s) => s.savedWords.isNotEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(backing['savedWords'], contains(word.en.toLowerCase()));

    LocalStore.instance.resetForTest();
    final bloc2 = AppBloc()..add(AppStarted());
    await bloc2.stream.firstWhere((s) => s.loaded);
    expect(bloc2.state.savedWords, contains(word.en.toLowerCase()));
    bloc2.add(SavedWordToggled(word.en));
    await bloc2.stream.firstWhere((s) => s.savedWords.isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(backing['savedWords'], isEmpty);
  });

  testWidgets('home has no title cube, has daily words card', (tester) async {
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => AppBloc(),
        child: MaterialApp(home: HomeScreen(onGoToTab: (_) {})),
      ),
    );
    await tester.pump();
    expect(find.text('خطوة بخطوة نحو الإتقان'), findsNothing);
    for (
      var i = 0;
      i < 8 && find.text('تعلّم كلمات جديدة').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView), const Offset(0, -350));
      await tester.pump();
    }
    expect(find.text('تعلّم كلمات جديدة'), findsOneWidget);
    // Approved design: no English word visible on the home card.
    for (final word in dailyWords()) {
      expect(find.text(word.en), findsNothing);
    }
    expect(find.text('تقدّم اليوم'), findsOneWidget);
    expect(find.text('0 / 5'), findsOneWidget);
    expect(find.text('ابدأ تعلّم كلمات اليوم'), findsOneWidget);
    expect(find.text('كلماتي الجديدة'), findsOneWidget);
  });

  testWidgets('my words screen lists and deletes saved words', (tester) async {
    final bloc = AppBloc();
    final word = dailyWords().first;
    bloc.add(SavedWordToggled(word.en));
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: const MaterialApp(home: MyWordsScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(word.en), findsOneWidget);
    await tester.tap(find.byTooltip('حذف الكلمة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(word.en), findsNothing);
    expect(find.textContaining('لا توجد كلمات محفوظة'), findsOneWidget);
  });
}
