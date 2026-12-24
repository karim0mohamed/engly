import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/services/local_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regression test for Karim's report: every launch restarted the
/// welcome flow. Onboarding completion, guest choice and guest name
/// must persist durably and be read back on the next launch, even
/// when the shared_preferences plugin path fails (no mock handler is
/// registered for it here, exactly the device failure class).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Native backing store, as Android SharedPreferences would hold it.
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

  test('onboarding + guest name survive a simulated restart', () async {
    // First launch: complete onboarding as guest with a name.
    final bloc = AppBloc()..add(AppStarted());
    await bloc.stream.firstWhere((s) => s.loaded);
    expect(bloc.state.onboarded, isFalse);
    bloc.add(
      OnboardingCompleted('beginner', 'conversation', guestName: 'سارة'),
    );
    await bloc.stream.firstWhere((s) => s.onboarded);
    await bloc.close();

    // Values really landed in the backing store.
    expect(backing['onboarded'], isTrue);
    expect(backing['welcomeFlowVersion'], kWelcomeFlowVersion);
    expect(backing['guestName'], 'سارة');

    // Simulated restart: forget all in-memory state, read back fresh.
    LocalStore.instance.resetForTest();
    final bloc2 = AppBloc()..add(AppStarted());
    final state = await bloc2.stream.firstWhere((s) => s.loaded);
    expect(state.onboarded, isTrue, reason: 'welcome flow must not repeat');
    expect(state.guestName, 'سارة');
    expect(state.level, 'beginner');
    expect(state.goal, 'conversation');
    await bloc2.close();
  });

  test('progress and settings survive a simulated restart', () async {
    final store = LocalStore.instance;
    await store.ensureLoaded();
    await store.setStringList('completedLessons', ['g1', 'g2']);
    await store.setInt('streakDays', 4);
    await store.setBool('darkMode', true);

    LocalStore.instance.resetForTest();
    final store2 = LocalStore.instance;
    await store2.ensureLoaded();
    expect(store2.getStringList('completedLessons'), ['g1', 'g2']);
    expect(store2.getInt('streakDays'), 4);
    expect(store2.getBool('darkMode'), isTrue);
  });
}
