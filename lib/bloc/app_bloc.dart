import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../services/local_store.dart';

import '../services/progress_merge.dart';
import '../services/firebase_service.dart';
import '../services/subscription_logic.dart';

const Object _unset = Object();

sealed class AppEvent {}

class AppStarted extends AppEvent {}

class OnboardingCompleted extends AppEvent {
  final String level;
  final String goal;
  final String? guestName;
  OnboardingCompleted(this.level, this.goal, {this.guestName});
}

/// Welcome flow version. Bumped when the first-run flow gains a step the
/// user must see once (v2: sign-in vs guest choice + guest name), so an
/// update shows it exactly once instead of skipping it because an old
/// version already set `onboarded`.
const int kWelcomeFlowVersion = 2;

class LessonCompleted extends AppEvent {
  final String lessonId;
  LessonCompleted(this.lessonId);
}

class LessonOpened extends AppEvent {
  final String lessonId;
  LessonOpened(this.lessonId);
}

class FavoriteLessonToggled extends AppEvent {
  final String lessonId;
  FavoriteLessonToggled(this.lessonId);
}

class FavoritePhraseToggled extends AppEvent {
  final String phraseId;
  FavoritePhraseToggled(this.phraseId);
}

/// Save/remove a daily word in "كلماتي الجديدة".
class SavedWordToggled extends AppEvent {
  final String wordEn;
  SavedWordToggled(this.wordEn);
}

/// Flashcard verdict: known (أعرفها) or still learning (لسه بتعلمها).
/// Either way the word is kept in "كلماتي الجديدة".
class WordMarked extends AppEvent {
  final String wordEn;
  final bool known;
  WordMarked(this.wordEn, {required this.known});
}

class QuizFinished extends AppEvent {
  final String category;
  final int correct;
  final int total;
  QuizFinished(this.category, this.correct, this.total);
}

class DarkModeChanged extends AppEvent {
  final bool dark;
  DarkModeChanged(this.dark);
}

class TtsSpeedChanged extends AppEvent {
  final int speed; // 0 slow, 1 normal, 2 fast
  TtsSpeedChanged(this.speed);
}

class FontScaleChanged extends AppEvent {
  final double scale;
  FontScaleChanged(this.scale);
}

class ReminderChanged extends AppEvent {
  final bool enabled;
  ReminderChanged(this.enabled);
}

class LevelChanged extends AppEvent {
  final String level;
  LevelChanged(this.level);
}

class GoalChanged extends AppEvent {
  final String goal;
  GoalChanged(this.goal);
}

class SignOutRequested extends AppEvent {}

/// Account (or guest data) permanently deleted: wipe every local key
/// and reset to the welcome flow, as a fresh install.
class AccountDeleted extends AppEvent {}

/// Dictation lesson finished (correct of total); unlocks next at >=70%.
class DictationLessonCompleted extends AppEvent {
  final String lessonKey;
  final int correct;
  final int total;
  DictationLessonCompleted(this.lessonKey, this.correct, this.total);
}

/// A dictation mistake (hard=true) or a corrected hard word.
class HardWordMarked extends AppEvent {
  final String wordEn;
  final bool hard;
  HardWordMarked(this.wordEn, {required this.hard});
}

/// A quiz stage finished; unlocks the next stage at >=60% correct.
class StageCompleted extends AppEvent {
  final int stage; // 1-based
  final int correct;
  final int total;
  StageCompleted(this.stage, this.correct, this.total);
}

/// Edited profile (name, date of birth, level, goal, daily goal).
/// Saved locally always; also to Firestore when signed in.
class ProfileUpdated extends AppEvent {
  final String name;
  final DateTime? dateOfBirth;
  final String level;
  final String goal;
  final int dailyGoalMinutes;
  ProfileUpdated({
    required this.name,
    this.dateOfBirth,
    required this.level,
    required this.goal,
    required this.dailyGoalMinutes,
  });
}

/// Subscription state refreshed (sign-in sync or code activation).
class SubscriptionUpdated extends AppEvent {
  final SubscriptionInfo info;
  SubscriptionUpdated(this.info);
}

class _AuthStateChanged extends AppEvent {
  final String? email;
  final String? accountName;
  final String? photoUrl;
  _AuthStateChanged(this.email, this.accountName, this.photoUrl);
}

class AppState {
  final bool loaded;
  final bool onboarded;
  final String level;
  final String goal;
  final Set<String> completedLessons;
  final Set<String> favoriteLessons;
  final Set<String> favoritePhrases;
  final Set<String> savedWords;
  final Set<String> learningWords;
  final Map<int, int> stageScores;
  final Map<String, int> dictationScores;
  final Set<String> hardWords;
  final String? lastLessonId;
  final int streakDays;
  final int quizzesTaken;
  final int quizCorrect;
  final int quizTotal;
  final bool darkMode;
  final int ttsSpeed;
  final double fontScale;
  final bool reminderEnabled;
  final String? userEmail;
  final String? accountName;
  final String? photoUrl;
  final String? guestName;
  final DateTime? dateOfBirth;
  final int dailyGoalMinutes;
  final String subscriptionPlan;
  final String? subscriptionPackage;
  final DateTime? subscriptionStartedAt;
  final DateTime? subscriptionExpiresAt;
  final List<ActivationRecord> subscriptionHistory;

  const AppState({
    this.loaded = false,
    this.onboarded = false,
    this.level = 'beginner',
    this.goal = 'conversation',
    this.completedLessons = const {},
    this.favoriteLessons = const {},
    this.favoritePhrases = const {},
    this.savedWords = const {},
    this.learningWords = const {},
    this.stageScores = const {},
    this.dictationScores = const {},
    this.hardWords = const {},
    this.lastLessonId,
    this.streakDays = 0,
    this.quizzesTaken = 0,
    this.quizCorrect = 0,
    this.quizTotal = 0,
    this.darkMode = false,
    this.ttsSpeed = 1,
    this.fontScale = 1.0,
    this.reminderEnabled = true,
    this.userEmail,
    this.accountName,
    this.photoUrl,
    this.guestName,
    this.dateOfBirth,
    this.dailyGoalMinutes = 10,
    this.subscriptionPlan = 'free',
    this.subscriptionPackage,
    this.subscriptionStartedAt,
    this.subscriptionExpiresAt,
    this.subscriptionHistory = const [],
  });

  bool get isSignedIn => userEmail != null;

  /// Name used in greetings: the account name (or email prefix) when
  /// signed in, otherwise the name the guest typed. Never hard-coded.
  String? get displayName {
    if (isSignedIn) {
      final name = accountName?.trim();
      if (name != null && name.isNotEmpty) return name;
      final prefix = userEmail!.split('@').first.trim();
      return prefix.isEmpty ? null : prefix;
    }
    final guest = guestName?.trim();
    return (guest == null || guest.isEmpty) ? null : guest;
  }

  bool get isPro =>
      subscriptionPlan == 'pro' &&
      (subscriptionExpiresAt == null ||
          subscriptionExpiresAt!.isAfter(DateTime.now()));

  double get quizAccuracy => quizTotal == 0 ? 0 : quizCorrect / quizTotal;

  /// Motivation points shown on the profile.
  /// Highest unlocked quiz stage (1-based). Stage 1 always open;
  /// each next stage opens when the previous scores >=60% (6/10).
  int get unlockedStage {
    var stage = 1;
    while ((stageScores[stage] ?? 0) >= 6) {
      stage++;
    }
    return stage;
  }

  int get points =>
      completedLessons.length * 10 + quizCorrect * 2 + streakDays * 5;

  AppState copyWith({
    bool? loaded,
    bool? onboarded,
    String? level,
    String? goal,
    Set<String>? completedLessons,
    Set<String>? favoriteLessons,
    Set<String>? favoritePhrases,
    Set<String>? savedWords,
    Set<String>? learningWords,
    Map<int, int>? stageScores,
    Map<String, int>? dictationScores,
    Set<String>? hardWords,
    Object? lastLessonId = _unset,
    int? streakDays,
    int? quizzesTaken,
    int? quizCorrect,
    int? quizTotal,
    bool? darkMode,
    int? ttsSpeed,
    double? fontScale,
    bool? reminderEnabled,
    Object? userEmail = _unset,
    Object? accountName = _unset,
    Object? photoUrl = _unset,
    Object? guestName = _unset,
    Object? dateOfBirth = _unset,
    int? dailyGoalMinutes,
    String? subscriptionPlan,
    Object? subscriptionPackage = _unset,
    Object? subscriptionStartedAt = _unset,
    Object? subscriptionExpiresAt = _unset,
    List<ActivationRecord>? subscriptionHistory,
  }) {
    return AppState(
      loaded: loaded ?? this.loaded,
      onboarded: onboarded ?? this.onboarded,
      level: level ?? this.level,
      goal: goal ?? this.goal,
      completedLessons: completedLessons ?? this.completedLessons,
      favoriteLessons: favoriteLessons ?? this.favoriteLessons,
      favoritePhrases: favoritePhrases ?? this.favoritePhrases,
      savedWords: savedWords ?? this.savedWords,
      learningWords: learningWords ?? this.learningWords,
      stageScores: stageScores ?? this.stageScores,
      dictationScores: dictationScores ?? this.dictationScores,
      hardWords: hardWords ?? this.hardWords,
      lastLessonId: identical(lastLessonId, _unset)
          ? this.lastLessonId
          : lastLessonId as String?,
      streakDays: streakDays ?? this.streakDays,
      quizzesTaken: quizzesTaken ?? this.quizzesTaken,
      quizCorrect: quizCorrect ?? this.quizCorrect,
      quizTotal: quizTotal ?? this.quizTotal,
      darkMode: darkMode ?? this.darkMode,
      ttsSpeed: ttsSpeed ?? this.ttsSpeed,
      fontScale: fontScale ?? this.fontScale,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      userEmail: identical(userEmail, _unset)
          ? this.userEmail
          : userEmail as String?,
      accountName: identical(accountName, _unset)
          ? this.accountName
          : accountName as String?,
      photoUrl: identical(photoUrl, _unset)
          ? this.photoUrl
          : photoUrl as String?,
      guestName: identical(guestName, _unset)
          ? this.guestName
          : guestName as String?,
      dateOfBirth: identical(dateOfBirth, _unset)
          ? this.dateOfBirth
          : dateOfBirth as DateTime?,
      dailyGoalMinutes: dailyGoalMinutes ?? this.dailyGoalMinutes,
      subscriptionPlan: subscriptionPlan ?? this.subscriptionPlan,
      subscriptionPackage: identical(subscriptionPackage, _unset)
          ? this.subscriptionPackage
          : subscriptionPackage as String?,
      subscriptionStartedAt: identical(subscriptionStartedAt, _unset)
          ? this.subscriptionStartedAt
          : subscriptionStartedAt as DateTime?,
      subscriptionExpiresAt: identical(subscriptionExpiresAt, _unset)
          ? this.subscriptionExpiresAt
          : subscriptionExpiresAt as DateTime?,
      subscriptionHistory: subscriptionHistory ?? this.subscriptionHistory,
    );
  }
}

class AppBloc extends Bloc<AppEvent, AppState> {
  StreamSubscription<dynamic>? _authSubscription;

  AppBloc() : super(const AppState()) {
    _authSubscription = FirebaseService.instance.authChanges.listen((auth) {
      add(_AuthStateChanged(auth.email, auth.displayName, auth.photoUrl));
    });
    on<_AuthStateChanged>(_onAuthStateChanged);
    on<SignOutRequested>(_onSignOut);
    on<AccountDeleted>(_onAccountDeleted);
    on<ProfileUpdated>(_onProfileUpdated);
    on<SubscriptionUpdated>((event, emit) {
      final info = event.info;
      emit(
        state.copyWith(
          subscriptionPlan: info.isPro ? 'pro' : info.plan,
          subscriptionPackage: info.package,
          subscriptionStartedAt: info.startedAt,
          subscriptionExpiresAt: info.expiresAt,
          subscriptionHistory: info.history,
        ),
      );
    });
    on<AppStarted>(_onStarted);
    on<OnboardingCompleted>(_onOnboardingCompleted);
    on<LessonCompleted>(_onLessonCompleted);
    on<LessonOpened>(_onLessonOpened);
    on<FavoriteLessonToggled>(_onFavoriteLessonToggled);
    on<FavoritePhraseToggled>(_onFavoritePhraseToggled);
    on<SavedWordToggled>(_onSavedWordToggled);
    on<WordMarked>(_onWordMarked);
    on<StageCompleted>(_onStageCompleted);
    on<DictationLessonCompleted>(_onDictationLessonCompleted);
    on<HardWordMarked>(_onHardWordMarked);
    on<QuizFinished>(_onQuizFinished);
    on<DarkModeChanged>((e, emit) async {
      // Dark mode removed (1.6.17): always light, even if an
      // older version saved darkMode=true on this device.
      emit(state.copyWith(darkMode: false));
      await _saveBool('darkMode', false);
    });
    on<TtsSpeedChanged>((e, emit) async {
      emit(state.copyWith(ttsSpeed: e.speed));
      final prefs = LocalStore.instance;
      await prefs.ensureLoaded();
      await prefs.setInt('ttsSpeed', e.speed);
    });
    on<FontScaleChanged>((e, emit) async {
      emit(state.copyWith(fontScale: e.scale));
      final prefs = LocalStore.instance;
      await prefs.ensureLoaded();
      await prefs.setDouble('fontScale', e.scale);
    });
    on<ReminderChanged>((e, emit) async {
      emit(state.copyWith(reminderEnabled: e.enabled));
      await _saveBool('reminder', e.enabled);
    });
    on<LevelChanged>((e, emit) async {
      emit(state.copyWith(level: e.level));
      final prefs = LocalStore.instance;
      await prefs.ensureLoaded();
      await prefs.setString('level', e.level);
      unawaited(_pushProgressSoon());
    });
    on<GoalChanged>((e, emit) async {
      emit(state.copyWith(goal: e.goal));
      final prefs = LocalStore.instance;
      await prefs.ensureLoaded();
      await prefs.setString('goal', e.goal);
    });
  }

  @override
  Future<void> close() async {
    await _authSubscription?.cancel();
    return super.close();
  }

  Future<void> _saveBool(String key, bool value) async {
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    await prefs.setBool(key, value);
  }

  Future<void> _saveList(String key, Set<String> value) async {
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    await prefs.setStringList(key, value.toList());
  }

  Future<void> _touchStreak(LocalStore prefs) async {
    final today = DateTime.now();
    final todayKey = '${today.year}-${today.month}-${today.day}';
    final last = prefs.getString('lastActiveDay');
    if (last == todayKey) return;
    final yesterday = today.subtract(const Duration(days: 1));
    final yesterdayKey =
        '${yesterday.year}-${yesterday.month}-${yesterday.day}';
    var streak = prefs.getInt('streakDays') ?? 0;
    streak = (last == yesterdayKey) ? streak + 1 : 1;
    await prefs.setInt('streakDays', streak);
    await prefs.setString('lastActiveDay', todayKey);
  }

  Future<void> _onStarted(AppStarted event, Emitter<AppState> emit) async {
    try {
      await _loadInitialState(emit);
    } catch (_) {
      // Never leave the app on the loading screen.
      if (!state.loaded) {
        emit(const AppState(loaded: true, onboarded: false));
      }
    }
  }

  Future<void> _loadInitialState(Emitter<AppState> emit) async {
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded().timeout(const Duration(seconds: 5));
    await _touchStreak(prefs);
    emit(
      AppState(
        loaded: true,
        onboarded:
            (prefs.getBool('onboarded') ?? false) &&
            (prefs.getInt('welcomeFlowVersion') ?? 0) >= kWelcomeFlowVersion,
        level: prefs.getString('level') ?? 'beginner',
        goal: prefs.getString('goal') ?? 'conversation',
        completedLessons: (prefs.getStringList('completedLessons') ?? [])
            .toSet(),
        favoriteLessons: (prefs.getStringList('favoriteLessons') ?? []).toSet(),
        favoritePhrases: (prefs.getStringList('favoritePhrases') ?? []).toSet(),
        savedWords: (prefs.getStringList('savedWords') ?? []).toSet(),
        learningWords: (prefs.getStringList('learningWords') ?? []).toSet(),
        stageScores: {
          for (final item in prefs.getStringList('stageScores') ?? [])
            if (item.contains(':'))
              int.tryParse(item.split(':').first) ?? 0:
                  int.tryParse(item.split(':').last) ?? 0,
        },
        dictationScores: {
          for (final item in prefs.getStringList('dictationScores') ?? [])
            if (item.contains(':'))
              item.split(':').first: int.tryParse(item.split(':').last) ?? 0,
        },
        hardWords: (prefs.getStringList('hardWords') ?? []).toSet(),
        lastLessonId: prefs.getString('lastLessonId'),
        streakDays: prefs.getInt('streakDays') ?? 1,
        quizzesTaken: prefs.getInt('quizzesTaken') ?? 0,
        quizCorrect: prefs.getInt('quizCorrect') ?? 0,
        quizTotal: prefs.getInt('quizTotal') ?? 0,
        darkMode: false, // light only since 1.6.17; saved value ignored
        ttsSpeed: prefs.getInt('ttsSpeed') ?? 1,
        fontScale: prefs.getDouble('fontScale') ?? 1.0,
        reminderEnabled: prefs.getBool('reminder') ?? true,
        userEmail: FirebaseService.instance.currentEmail,
        accountName:
            FirebaseService.instance.currentDisplayName ??
            prefs.getString('profileName'),
        photoUrl: FirebaseService.instance.currentPhotoUrl,
        guestName: prefs.getString('guestName'),
        dateOfBirth: DateTime.tryParse(prefs.getString('dateOfBirth') ?? ''),
        dailyGoalMinutes: prefs.getInt('dailyGoalMinutes') ?? 10,
      ),
    );
    if (FirebaseService.instance.isSignedIn) {
      await _syncOnSignIn(emit);
    }
  }

  Future<void> _onOnboardingCompleted(
    OnboardingCompleted event,
    Emitter<AppState> emit,
  ) async {
    final guestName = event.guestName?.trim();
    // Persist first, emit second: if the process dies right after the
    // user finishes the welcome flow, the next launch must not repeat
    // it (Karim's report: onboarding restarted on every launch).
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    await prefs.setBool('onboarded', true);
    await prefs.setInt('welcomeFlowVersion', kWelcomeFlowVersion);
    await prefs.setString('level', event.level);
    await prefs.setString('goal', event.goal);
    if (guestName != null && guestName.isNotEmpty) {
      await prefs.setString('guestName', guestName);
    }
    emit(
      state.copyWith(
        onboarded: true,
        level: event.level,
        goal: event.goal,
        guestName: (guestName == null || guestName.isEmpty)
            ? state.guestName
            : guestName,
      ),
    );
  }

  Future<void> _onLessonCompleted(
    LessonCompleted event,
    Emitter<AppState> emit,
  ) async {
    final updated = {...state.completedLessons, event.lessonId};
    emit(state.copyWith(completedLessons: updated));
    await _saveList('completedLessons', updated);
    await _pushProgressSoon();
  }

  Future<void> _onLessonOpened(
    LessonOpened event,
    Emitter<AppState> emit,
  ) async {
    emit(state.copyWith(lastLessonId: event.lessonId));
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    await prefs.setString('lastLessonId', event.lessonId);
    await _pushProgressSoon();
  }

  Future<void> _onFavoriteLessonToggled(
    FavoriteLessonToggled event,
    Emitter<AppState> emit,
  ) async {
    final updated = {...state.favoriteLessons};
    updated.contains(event.lessonId)
        ? updated.remove(event.lessonId)
        : updated.add(event.lessonId);
    emit(state.copyWith(favoriteLessons: updated));
    await _saveList('favoriteLessons', updated);
    await _pushProgressSoon();
  }

  Future<void> _onFavoritePhraseToggled(
    FavoritePhraseToggled event,
    Emitter<AppState> emit,
  ) async {
    final updated = {...state.favoritePhrases};
    updated.contains(event.phraseId)
        ? updated.remove(event.phraseId)
        : updated.add(event.phraseId);
    emit(state.copyWith(favoritePhrases: updated));
    await _saveList('favoritePhrases', updated);
    await _pushProgressSoon();
  }

  Future<void> _onSavedWordToggled(
    SavedWordToggled event,
    Emitter<AppState> emit,
  ) async {
    final key = event.wordEn.toLowerCase();
    final updated = {...state.savedWords};
    updated.contains(key) ? updated.remove(key) : updated.add(key);
    emit(state.copyWith(savedWords: updated));
    await _saveList('savedWords', updated);
    await _pushProgressSoon();
  }

  Future<void> _onWordMarked(WordMarked event, Emitter<AppState> emit) async {
    final key = event.wordEn.toLowerCase();
    final saved = {...state.savedWords, key};
    final learning = {...state.learningWords};
    if (event.known) {
      learning.remove(key);
    } else {
      learning.add(key);
    }
    emit(state.copyWith(savedWords: saved, learningWords: learning));
    await _saveList('savedWords', saved);
    await _saveList('learningWords', learning);
    await _pushProgressSoon();
  }

  Future<void> _onStageCompleted(
    StageCompleted event,
    Emitter<AppState> emit,
  ) async {
    final best = state.stageScores[event.stage] ?? 0;
    if (event.correct <= best) return;
    final updated = {...state.stageScores, event.stage: event.correct};
    emit(state.copyWith(stageScores: updated));
    await _saveList('stageScores', {
      for (final e in updated.entries) '${e.key}:${e.value}',
    });
    await _pushProgressSoon();
  }

  Future<void> _onDictationLessonCompleted(
    DictationLessonCompleted event,
    Emitter<AppState> emit,
  ) async {
    final best = state.dictationScores[event.lessonKey] ?? 0;
    if (event.correct <= best) return;
    final updated = {...state.dictationScores, event.lessonKey: event.correct};
    emit(state.copyWith(dictationScores: updated));
    await _saveList('dictationScores', {
      for (final e in updated.entries) '${e.key}:${e.value}',
    });
    await _pushProgressSoon();
  }

  Future<void> _onHardWordMarked(
    HardWordMarked event,
    Emitter<AppState> emit,
  ) async {
    final key = event.wordEn.toLowerCase();
    final updated = {...state.hardWords};
    if (event.hard) {
      updated.add(key);
    } else {
      updated.remove(key);
    }
    emit(state.copyWith(hardWords: updated));
    await _saveList('hardWords', updated);
    await _pushProgressSoon();
  }

  Future<void> _onQuizFinished(
    QuizFinished event,
    Emitter<AppState> emit,
  ) async {
    final taken = state.quizzesTaken + 1;
    final correct = state.quizCorrect + event.correct;
    final total = state.quizTotal + event.total;
    emit(
      state.copyWith(
        quizzesTaken: taken,
        quizCorrect: correct,
        quizTotal: total,
      ),
    );
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    await prefs.setInt('quizzesTaken', taken);
    await prefs.setInt('quizCorrect', correct);
    await prefs.setInt('quizTotal', total);
    await FirebaseService.instance.recordQuizResult(
      category: event.category,
      score: event.correct,
      total: event.total,
    );
  }

  // ---- Firebase sync (fail-safe: guest/offline always works) ----

  ProgressSnapshot _snapshotFromState() {
    return ProgressSnapshot(
      completedLessons: state.completedLessons,
      favoriteLessons: state.favoriteLessons,
      favoritePhrases: state.favoritePhrases,
      savedWords: state.savedWords,
      stageScores: state.stageScores,
      dictationScores: state.dictationScores,
      hardWords: state.hardWords,
      streakDays: state.streakDays,
      lastLessonId: state.lastLessonId,
      darkMode: state.darkMode,
      speechRate: switch (state.ttsSpeed) {
        0 => 0.35,
        2 => 0.6,
        _ => 0.45,
      },
    );
  }

  Future<void> _pushProgressSoon() async {
    if (!FirebaseService.instance.isSignedIn) return;
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    final snapshot = ProgressSnapshot(
      completedLessons: state.completedLessons,
      favoriteLessons: state.favoriteLessons,
      favoritePhrases: state.favoritePhrases,
      savedWords: state.savedWords,
      stageScores: state.stageScores,
      dictationScores: state.dictationScores,
      hardWords: state.hardWords,
      streakDays: state.streakDays,
      lastActiveDay: prefs.getString('lastActiveDay'),
      lastLessonId: state.lastLessonId,
      darkMode: state.darkMode,
      speechRate: _snapshotFromState().speechRate,
    );
    final ok = await FirebaseService.instance.pushProgress(snapshot);
    await prefs.setBool('progressSyncPending', !ok);
  }

  Future<void> _clearLocalProgress(Emitter<AppState> emit) async {
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    for (final key in [
      'completedLessons',
      'favoriteLessons',
      'favoritePhrases',
      'savedWords',
      'learningWords',
      'stageScores',
      'dictationScores',
      'hardWords',
      'lastLessonId',
      'streakDays',
      'lastActiveDay',
      'quizzesTaken',
      'quizCorrect',
      'quizTotal',
      'progressSyncPending',
      'pendingQuizResults',
      'guestName',
    ]) {
      await prefs.remove(key);
    }
    emit(
      state.copyWith(
        completedLessons: const {},
        favoriteLessons: const {},
        favoritePhrases: const {},
        savedWords: const {},
        learningWords: const {},
        stageScores: const {},
        dictationScores: const {},
        hardWords: const {},
        lastLessonId: null,
        streakDays: 0,
        quizzesTaken: 0,
        quizCorrect: 0,
        quizTotal: 0,
        guestName: null,
      ),
    );
  }

  Future<void> _syncOnSignIn(Emitter<AppState> emit) async {
    final service = FirebaseService.instance;
    if (!service.isSignedIn) return;
    // Isolation: if local progress belongs to a different account, drop it
    // instead of merging it into this account.
    final prefs0 = LocalStore.instance;
    await prefs0.ensureLoaded();
    final owner = prefs0.getString('progressOwnerEmail');
    final email = service.currentEmail;
    if (owner != null && email != null && owner != email) {
      await _clearLocalProgress(emit);
    }
    if (email != null) {
      await prefs0.setString('progressOwnerEmail', email);
    }
    await service.ensureProfile(level: state.level, goal: state.goal);
    final profile = await service.fetchProfile();
    if (profile != null) {
      final cloudName = (profile['displayName'] as String?)?.trim();
      final cloudDob = DateTime.tryParse(
        (profile['dateOfBirth'] as String?) ?? '',
      );
      final cloudLevel = profile['level'] as String?;
      final cloudGoal = profile['goal'] as String?;
      final cloudDaily = (profile['dailyGoalMinutes'] as num?)?.toInt();
      emit(
        state.copyWith(
          accountName: (cloudName == null || cloudName.isEmpty)
              ? state.accountName
              : cloudName,
          dateOfBirth: cloudDob ?? state.dateOfBirth,
          level: cloudLevel ?? state.level,
          goal: cloudGoal ?? state.goal,
          dailyGoalMinutes: cloudDaily ?? state.dailyGoalMinutes,
        ),
      );
      final prefs = LocalStore.instance;
      await prefs.ensureLoaded();
      if (cloudName != null && cloudName.isNotEmpty) {
        await prefs.setString('profileName', cloudName);
      }
      if (cloudDob != null) {
        await prefs.setString(
          'dateOfBirth',
          cloudDob.toIso8601String().split('T').first,
        );
      }
      if (cloudDaily != null) {
        await prefs.setInt('dailyGoalMinutes', cloudDaily);
      }
    }
    final cloud = await service.fetchCloudProgress();
    if (cloud != null) {
      final merged = mergeProgress(_snapshotFromState(), cloud);
      emit(
        state.copyWith(
          completedLessons: merged.completedLessons,
          favoriteLessons: merged.favoriteLessons,
          favoritePhrases: merged.favoritePhrases,
          savedWords: merged.savedWords,
          stageScores: merged.stageScores,
          dictationScores: merged.dictationScores,
          hardWords: merged.hardWords,
          streakDays: merged.streakDays,
          lastLessonId: merged.lastLessonId,
        ),
      );
      await _saveList('completedLessons', merged.completedLessons);
      await _saveList('favoriteLessons', merged.favoriteLessons);
      await _saveList('favoritePhrases', merged.favoritePhrases);
      await _saveList('savedWords', merged.savedWords);
      await _saveList('stageScores', {
        for (final e in merged.stageScores.entries) '${e.key}:${e.value}',
      });
      await _saveList('dictationScores', {
        for (final e in merged.dictationScores.entries) '${e.key}:${e.value}',
      });
      await _saveList('hardWords', merged.hardWords);
      final prefs = LocalStore.instance;
      await prefs.ensureLoaded();
      await prefs.setInt('streakDays', merged.streakDays);
      if (merged.lastLessonId != null) {
        await prefs.setString('lastLessonId', merged.lastLessonId!);
      }
    }
    await _pushProgressSoon();
    await service.flushPendingQuizResults();
    // Referral reward (3 Pro days to both sides) lands here: after
    // email confirmation + sign-in, never in guest mode. Idempotent,
    // so calling it on every sign-in sync is safe.
    await service.claimReferralRewardIfAny();
    final subscription = await service.fetchSubscription();
    emit(
      state.copyWith(
        subscriptionPlan: subscription.plan,
        subscriptionPackage: subscription.package,
        subscriptionStartedAt: subscription.startedAt,
        subscriptionExpiresAt: subscription.expiresAt,
        subscriptionHistory: subscription.history,
      ),
    );
  }

  Future<void> _onAuthStateChanged(
    _AuthStateChanged event,
    Emitter<AppState> emit,
  ) async {
    if (event.email == state.userEmail && event.email != null) {
      // Token refresh / profile edit: refresh name and photo only.
      if (event.accountName != state.accountName ||
          event.photoUrl != state.photoUrl) {
        emit(
          state.copyWith(
            accountName: event.accountName ?? state.accountName,
            photoUrl: event.photoUrl,
          ),
        );
      }
      return;
    }
    emit(
      state.copyWith(
        userEmail: event.email,
        accountName: event.accountName,
        photoUrl: event.photoUrl,
        subscriptionPlan: event.email == null ? 'free' : state.subscriptionPlan,
        subscriptionPackage: event.email == null
            ? null
            : state.subscriptionPackage,
        subscriptionStartedAt: event.email == null
            ? null
            : state.subscriptionStartedAt,
        subscriptionExpiresAt: event.email == null
            ? null
            : state.subscriptionExpiresAt,
        subscriptionHistory: event.email == null
            ? const []
            : state.subscriptionHistory,
      ),
    );
    if (event.email != null && state.loaded) {
      await _syncOnSignIn(emit);
    }
  }

  Future<void> _onProfileUpdated(
    ProfileUpdated event,
    Emitter<AppState> emit,
  ) async {
    final name = event.name.trim();
    // Persist locally first (works for guest, Google and email alike,
    // and survives restart even offline), then sync to Firestore.
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    await prefs.setString('profileName', name);
    await prefs.setString('level', event.level);
    await prefs.setString('goal', event.goal);
    await prefs.setInt('dailyGoalMinutes', event.dailyGoalMinutes);
    if (event.dateOfBirth != null) {
      await prefs.setString(
        'dateOfBirth',
        event.dateOfBirth!.toIso8601String().split('T').first,
      );
    }
    if (!state.isSignedIn) {
      await prefs.setString('guestName', name);
    }
    emit(
      state.copyWith(
        accountName: state.isSignedIn ? name : state.accountName,
        guestName: state.isSignedIn ? state.guestName : name,
        dateOfBirth: event.dateOfBirth ?? state.dateOfBirth,
        level: event.level,
        goal: event.goal,
        dailyGoalMinutes: event.dailyGoalMinutes,
      ),
    );
    if (FirebaseService.instance.isSignedIn) {
      await FirebaseService.instance.updateProfile(
        displayName: name,
        dateOfBirth: event.dateOfBirth,
        level: event.level,
        goal: event.goal,
        dailyGoalMinutes: event.dailyGoalMinutes,
      );
    }
  }

  Future<void> _onAccountDeleted(
    AccountDeleted event,
    Emitter<AppState> emit,
  ) async {
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    for (final key in [
      'onboarded',
      'welcomeFlowVersion',
      'level',
      'goal',
      'guestName',
      'profileName',
      'dateOfBirth',
      'dailyGoalMinutes',
      'completedLessons',
      'favoriteLessons',
      'favoritePhrases',
      'savedWords',
      'learningWords',
      'stageScores',
      'dictationScores',
      'hardWords',
      'lastLessonId',
      'streakDays',
      'lastActiveDay',
      'quizzesTaken',
      'quizCorrect',
      'quizTotal',
      'progressSyncPending',
      'pendingQuizResults',
      'progressOwnerEmail',
      'pendingProfileEmail',
      'pendingProfileName',
      'pendingProfileDob',
      'darkMode',
      'ttsSpeed',
      'fontScale',
      'reminder',
    ]) {
      await prefs.remove(key);
    }
    emit(const AppState(loaded: true));
  }

  Future<void> _onSignOut(
    SignOutRequested event,
    Emitter<AppState> emit,
  ) async {
    final service = FirebaseService.instance;
    // Final sync before clearing anything locally.
    var synced = true;
    if (service.isSignedIn) {
      await _pushProgressSoon();
      await service.flushPendingQuizResults();
      final prefs = LocalStore.instance;
      await prefs.ensureLoaded();
      synced =
          !(prefs.getBool('progressSyncPending') ?? false) &&
          !(await service.hasPendingQuizResults());
    }
    await service.signOut();
    if (synced) {
      // Progress is safely in the account; wipe the local copy so another
      // user on this device never inherits or merges it.
      await _clearLocalProgress(emit);
      final prefs = LocalStore.instance;
      await prefs.ensureLoaded();
      await prefs.remove('progressOwnerEmail');
    }
    // If the final sync failed, local data stays but remains tagged with
    // its owner email, and _syncOnSignIn drops it for a different account.
    emit(
      state.copyWith(
        userEmail: null,
        accountName: null,
        photoUrl: null,
        subscriptionPlan: 'free',
        subscriptionPackage: null,
        subscriptionStartedAt: null,
        subscriptionExpiresAt: null,
        subscriptionHistory: const [],
      ),
    );
  }
}
