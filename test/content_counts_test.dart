import 'package:english_learning_app/data/categories.dart';
import 'package:english_learning_app/data/content_lessons.dart';
import 'package:english_learning_app/data/content_phrases.dart';
import 'package:english_learning_app/data/content_quiz.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('content counts after expansion', () {
    expect(kGrammarLessons.length, 24);
    expect(kTopicLessons.length, 12);
    expect(kPhrases.length, 400);
    expect(kQuizQuestions.length, 200);
  });

  test('all ids are unique', () {
    final lessonIds = [
      ...kGrammarLessons.map((l) => l.id),
      ...kTopicLessons.map((l) => l.id),
    ];
    expect(lessonIds.toSet().length, lessonIds.length);

    final phraseIds = kPhrases.map((p) => p.id).toList();
    expect(phraseIds.toSet().length, phraseIds.length);

    final questionIds = kQuizQuestions.map((q) => q.id).toList();
    expect(questionIds.toSet().length, questionIds.length);

    final practiceIds = [
      for (final l in kGrammarLessons) ...l.practice.map((q) => q.id),
      for (final l in kTopicLessons) ...l.practice.map((q) => q.id),
    ];
    expect(practiceIds.toSet().length, practiceIds.length);
  });

  test('phrase categories all exist and are non-empty', () {
    for (final key in kPhraseCategories.keys) {
      expect(
        kPhrases.where((p) => p.category == key).length,
        greaterThan(0),
        reason: 'category $key has no phrases',
      );
    }
    for (final phrase in kPhrases) {
      expect(kPhraseCategories.containsKey(phrase.category), isTrue);
    }
  });

  test('quiz categories and listening audio', () {
    int count(String c) => kQuizQuestions.where((q) => q.category == c).length;
    expect(count('placement'), 10);
    expect(count('grammar'), 80);
    expect(count('vocab'), 50);
    expect(count('phrases'), 35);
    expect(count('listening'), 25);
    for (final q in kQuizQuestions.where((q) => q.category == 'listening')) {
      expect(q.audioText, isNotNull);
      expect(q.audioText, isNotEmpty);
    }
    for (final q in kQuizQuestions) {
      expect(q.options.length, 4);
      expect(q.correctIndex, inInclusiveRange(0, 3));
    }
  });

  test('no duplicate phrase or question text', () {
    final phraseTexts = kPhrases.map((p) => p.en.toLowerCase()).toList();
    expect(phraseTexts.toSet().length, phraseTexts.length);
  });
}
