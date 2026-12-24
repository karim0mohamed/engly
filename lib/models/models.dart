class ExampleSentence {
  final String en;
  final String ar;
  const ExampleSentence({required this.en, required this.ar});
}

class WordItem {
  final String en;
  final String ar;
  final String pronunciation;
  const WordItem({
    required this.en,
    required this.ar,
    required this.pronunciation,
  });
}

class DialogueLine {
  final String speaker;
  final String en;
  final String ar;
  const DialogueLine({
    required this.speaker,
    required this.en,
    required this.ar,
  });
}

class QuizQuestion {
  final String id;
  final String category;
  final String level;
  final String type; // mcq | fill | order | listening
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanationAr;
  final String? audioText;

  const QuizQuestion({
    required this.id,
    required this.category,
    required this.level,
    required this.type,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanationAr,
    this.audioText,
  });
}

class GrammarLesson {
  final String id;
  final String titleAr;
  final String titleEn;
  final String level;
  final int minutes;
  final String explanationAr;
  final String rule;
  final List<ExampleSentence> examples;
  final List<QuizQuestion> practice;

  const GrammarLesson({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.level,
    required this.minutes,
    required this.explanationAr,
    required this.rule,
    required this.examples,
    required this.practice,
  });
}

class TopicLesson {
  final String id;
  final String titleAr;
  final String titleEn;
  final List<WordItem> words;
  final List<ExampleSentence> sentences;
  final List<DialogueLine> dialogue;
  final List<QuizQuestion> practice;

  const TopicLesson({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.words,
    required this.sentences,
    required this.dialogue,
    required this.practice,
  });
}

class Phrase {
  final String id;
  final String category;
  final String en;
  final String ar;
  final String pronunciation;

  const Phrase({
    required this.id,
    required this.category,
    required this.en,
    required this.ar,
    required this.pronunciation,
  });
}
