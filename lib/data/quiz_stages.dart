import '../models/models.dart';
import 'content_quiz.dart';

/// Quiz stages: the app's 200 questions distributed over 20 stages of
/// 10, ordered by level then category so difficulty grows gradually.
const int kQuestionsPerStage = 10;
const int kStagePassScore = 6; // unlock next stage at >=6/10

List<QuizQuestion> get _orderedQuestions {
  const levelOrder = {'A1': 0, 'A2': 1, 'B1': 2, 'B2': 3};
  const categoryOrder = {
    'placement': 0,
    'grammar': 1,
    'vocab': 2,
    'phrases': 3,
    'listening': 4,
  };
  final questions = [...kQuizQuestions];
  questions.sort((a, b) {
    final byLevel = (levelOrder[a.level] ?? 9).compareTo(
      levelOrder[b.level] ?? 9,
    );
    if (byLevel != 0) return byLevel;
    return (categoryOrder[a.category] ?? 9).compareTo(
      categoryOrder[b.category] ?? 9,
    );
  });
  return questions;
}

int get kStageCount => (_orderedQuestions.length / kQuestionsPerStage).ceil();

/// Questions of a 1-based stage.
List<QuizQuestion> stageQuestions(int stage) {
  final all = _orderedQuestions;
  final start = (stage - 1) * kQuestionsPerStage;
  if (start >= all.length) return const [];
  final end = (start + kQuestionsPerStage).clamp(0, all.length);
  return all.sublist(start, end);
}

/// Deterministic mixed daily quiz (10 questions, rotates daily).
List<QuizQuestion> dailyQuizQuestions([DateTime? now]) {
  final all = _orderedQuestions;
  if (all.isEmpty) return const [];
  final day = now ?? DateTime.now();
  final dayIndex = DateTime(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime(day.year)).inDays;
  // Stride through the bank so categories/levels mix.
  return [
    for (var i = 0; i < kQuestionsPerStage; i++)
      all[(dayIndex * 13 + i * 19) % all.length],
  ];
}
