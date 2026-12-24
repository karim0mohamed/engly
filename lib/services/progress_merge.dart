/// Pure progress snapshot + merge logic (unit-testable, no I/O).
class ProgressSnapshot {
  final Set<String> completedLessons;
  final Set<String> favoriteLessons;
  final Set<String> favoritePhrases;
  final Set<String> savedWords;
  final Map<int, int> stageScores;
  final Map<String, int> dictationScores;
  final Set<String> hardWords;
  final int streakDays;
  final String? lastActiveDay; // yyyy-M-d
  final String? lastLessonId;
  final bool darkMode;
  final double speechRate;

  const ProgressSnapshot({
    this.completedLessons = const {},
    this.favoriteLessons = const {},
    this.favoritePhrases = const {},
    this.savedWords = const {},
    this.stageScores = const {},
    this.dictationScores = const {},
    this.hardWords = const {},
    this.streakDays = 0,
    this.lastActiveDay,
    this.lastLessonId,
    this.darkMode = false,
    this.speechRate = 0.45,
  });

  Map<String, dynamic> toRow(String userId) => {
    'user_id': userId,
    'completed_lessons': completedLessons.toList(),
    'favorite_lessons': favoriteLessons.toList(),
    'favorite_phrases': favoritePhrases.toList(),
    'streak_days': streakDays,
    'last_active_day': lastActiveDay,
    'last_lesson_id': lastLessonId,
    'dark_mode': darkMode,
    'speech_rate': speechRate,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  };

  factory ProgressSnapshot.fromRow(Map<String, dynamic> row) {
    Set<String> readSet(String key) =>
        ((row[key] as List?) ?? const []).map((e) => e.toString()).toSet();
    return ProgressSnapshot(
      completedLessons: readSet('completed_lessons'),
      favoriteLessons: readSet('favorite_lessons'),
      favoritePhrases: readSet('favorite_phrases'),
      savedWords: readSet('saved_words'),
      stageScores: {
        for (final item in readSet('stage_scores'))
          if (item.contains(':'))
            int.tryParse(item.split(':').first) ?? 0:
                int.tryParse(item.split(':').last) ?? 0,
      },
      dictationScores: {
        for (final item in readSet('dictation_scores'))
          if (item.contains(':'))
            item.split(':').first: int.tryParse(item.split(':').last) ?? 0,
      },
      hardWords: readSet('hard_words'),
      streakDays: (row['streak_days'] as num?)?.toInt() ?? 0,
      lastActiveDay: row['last_active_day']?.toString(),
      lastLessonId: row['last_lesson_id']?.toString(),
      darkMode: row['dark_mode'] as bool? ?? false,
      speechRate: (row['speech_rate'] as num?)?.toDouble() ?? 0.45,
    );
  }
}

/// Merge local and cloud progress without losing anything:
/// union of completed/favorites, highest streak, latest activity day.
ProgressSnapshot mergeProgress(ProgressSnapshot local, ProgressSnapshot cloud) {
  final localDay = _parseDay(local.lastActiveDay);
  final cloudDay = _parseDay(cloud.lastActiveDay);
  final cloudIsNewer =
      cloudDay != null && (localDay == null || cloudDay.isAfter(localDay));
  return ProgressSnapshot(
    completedLessons: {...local.completedLessons, ...cloud.completedLessons},
    favoriteLessons: {...local.favoriteLessons, ...cloud.favoriteLessons},
    favoritePhrases: {...local.favoritePhrases, ...cloud.favoritePhrases},
    savedWords: {...local.savedWords, ...cloud.savedWords},
    stageScores: {
      for (final stage in {
        ...local.stageScores.keys,
        ...cloud.stageScores.keys,
      })
        stage: (local.stageScores[stage] ?? 0) > (cloud.stageScores[stage] ?? 0)
            ? local.stageScores[stage]!
            : cloud.stageScores[stage]!,
    },
    dictationScores: {
      for (final key in {
        ...local.dictationScores.keys,
        ...cloud.dictationScores.keys,
      })
        key:
            (local.dictationScores[key] ?? 0) >
                (cloud.dictationScores[key] ?? 0)
            ? local.dictationScores[key]!
            : cloud.dictationScores[key]!,
    },
    hardWords: {...local.hardWords, ...cloud.hardWords},
    streakDays: local.streakDays > cloud.streakDays
        ? local.streakDays
        : cloud.streakDays,
    lastActiveDay: cloudIsNewer ? cloud.lastActiveDay : local.lastActiveDay,
    lastLessonId: cloudIsNewer
        ? (cloud.lastLessonId ?? local.lastLessonId)
        : (local.lastLessonId ?? cloud.lastLessonId),
    // Device preferences stay local.
    darkMode: local.darkMode,
    speechRate: local.speechRate,
  );
}

DateTime? _parseDay(String? value) {
  if (value == null || value.isEmpty) return null;
  return DateTime.tryParse(value);
}
