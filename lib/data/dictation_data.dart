import '../models/models.dart';
import 'daily_words.dart';

/// Dictation sections built only from the app's existing vocabulary.
/// Counts shown in the UI are computed from these lists, never invented.
class DictationSection {
  final String id;
  final String titleAr;
  final String levelLabel; // A1-A2 / B1-B2
  final String groupAr;
  final List<WordItem> words;
  const DictationSection({
    required this.id,
    required this.titleAr,
    required this.levelLabel,
    required this.groupAr,
    required this.words,
  });

  static const int wordsPerLesson = 5;
  int get lessonCount => (words.length / wordsPerLesson).ceil();

  List<WordItem> lessonWords(int lesson) {
    final start = (lesson - 1) * wordsPerLesson;
    if (start >= words.length) return const [];
    final end = (start + wordsPerLesson).clamp(0, words.length);
    return words.sublist(start, end);
  }

  String lessonKey(int lesson) => '$id-$lesson';
}

List<DictationSection> get kDictationSections {
  final all = kAllWords;
  final short = all.where((w) => w.en.length <= 4).toList();
  final medium = all
      .where((w) => w.en.length >= 5 && w.en.length <= 7)
      .toList();
  final long = all.where((w) => w.en.length >= 8).toList();
  final half = all.length ~/ 2;
  return [
    DictationSection(
      id: 'short',
      titleAr: 'كلمات قصيرة',
      levelLabel: 'A1-A2',
      groupAr: 'للمبتدئين',
      words: short,
    ),
    DictationSection(
      id: 'daily',
      titleAr: 'كلمات يومية',
      levelLabel: 'A1-A2',
      groupAr: 'للمبتدئين',
      words: all.take(half).toList(),
    ),
    DictationSection(
      id: 'beginner1',
      titleAr: 'مفردات مبتدئ 1',
      levelLabel: 'A1-A2',
      groupAr: 'للمبتدئين',
      words: medium.take(medium.length ~/ 2).toList(),
    ),
    DictationSection(
      id: 'beginner2',
      titleAr: 'مفردات مبتدئ 2',
      levelLabel: 'A1-A2',
      groupAr: 'للمبتدئين',
      words: medium.skip(medium.length ~/ 2).toList(),
    ),
    DictationSection(
      id: 'hard',
      titleAr: 'كلمات صعبة',
      levelLabel: 'B1-B2',
      groupAr: 'المستوى المتوسط',
      words: long,
    ),
    DictationSection(
      id: 'advanced',
      titleAr: 'مفردات متقدمة',
      levelLabel: 'B1-B2',
      groupAr: 'المستوى المتوسط',
      words: all.skip(half).toList(),
    ),
  ].where((s) => s.words.isNotEmpty).toList();
}

/// Stars for a lesson score: 3 at >=90%, 2 at >=70%, 1 at >=50%.
int dictationStars(int correct, int total) {
  if (total == 0) return 0;
  final ratio = correct / total;
  if (ratio >= 0.9) return 3;
  if (ratio >= 0.7) return 2;
  if (ratio >= 0.5) return 1;
  return 0;
}

bool dictationPassed(int correct, int total) =>
    total > 0 && correct / total >= 0.7;
