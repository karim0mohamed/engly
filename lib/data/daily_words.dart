import '../models/models.dart';
import 'content_lessons.dart';

/// Every vocabulary word in the app (from topic lessons), de-duplicated.
List<WordItem> get kAllWords {
  final seen = <String>{};
  final words = <WordItem>[];
  for (final topic in kTopicLessons) {
    for (final word in topic.words) {
      if (seen.add(word.en.toLowerCase())) words.add(word);
    }
  }
  return words;
}

/// Word levels for «كلماتي اليومية». The app's 12 topic lessons are
/// grouped by everyday difficulty: concrete daily topics first
/// (beginner), then situational topics (intermediate), then abstract /
/// specialised topics (advanced). Counts always come from real content.
const Map<String, List<String>> kWordLevelTopics = {
  'beginner': [
    'topic01', // التعارف
    'topic12', // العائلة والبيت
    'topic05', // التسوق
    'topic04', // الدراسة
    'topic09', // الطقس والفصول
    'topic11', // الرياضة
  ],
  'intermediate': [
    'topic02', // السفر
    'topic03', // العمل
    'topic10', // التكنولوجيا والإنترنت
  ],
  'advanced': [
    'topic06', // الصحة
    'topic07', // الصحة واللياقة
    'topic08', // التسوق الإلكتروني
  ],
};

const List<String> kWordLevels = ['beginner', 'intermediate', 'advanced'];

String normalizeWordLevel(String? level) =>
    kWordLevels.contains(level) ? level! : 'beginner';

List<TopicLesson> topicsForLevel(String level) {
  final ids = kWordLevelTopics[normalizeWordLevel(level)] ?? const [];
  return [
    for (final id in ids) ...kTopicLessons.where((topic) => topic.id == id),
  ];
}

/// De-duplicated words of one level, in topic order.
List<WordItem> wordsForLevel(String level) {
  final seen = <String>{};
  final words = <WordItem>[];
  for (final topic in topicsForLevel(level)) {
    for (final word in topic.words) {
      if (seen.add(word.en.toLowerCase())) words.add(word);
    }
  }
  return words;
}

/// Deterministic daily set from the chosen level: same words all day,
/// new set tomorrow. Words already saved still appear (the hub shows
/// real progress), so the set is stable within the day.
List<WordItem> dailyWords([DateTime? now, int count = 5, String? level]) {
  final all = level == null ? kAllWords : wordsForLevel(level);
  if (all.isEmpty) return const [];
  final day = now ?? DateTime.now();
  final dayIndex = DateTime(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime(day.year)).inDays;
  final start = (dayIndex * count) % all.length;
  final n = count < all.length ? count : all.length;
  return [for (var i = 0; i < n; i++) all[(start + i) % all.length]];
}

/// The single highlighted word of the day (first of today's set).
WordItem? wordOfDay([DateTime? now, String? level]) {
  final words = dailyWords(now, 5, level);
  return words.isEmpty ? null : words.first;
}

WordItem? wordByEn(String en) {
  for (final word in kAllWords) {
    if (word.en.toLowerCase() == en.toLowerCase()) return word;
  }
  return null;
}
