import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_bloc.dart';
import '../data/daily_words.dart';
import '../data/dictation_data.dart';
import '../models/models.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/ad_banner.dart';

/// Dictation hub: header stats, continue card, hard-words card, and
/// level sections with real lesson/word counts and progress.
class DictationScreen extends StatelessWidget {
  const DictationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    final sections = kDictationSections;
    final totalLessons = sections.fold(0, (sum, s) => sum + s.lessonCount);
    final doneLessons = state.dictationScores.entries.where((e) {
      return e.value >= 4; // >=70% of a 5-word lesson (rounded up in UI)
    }).length;
    // First incomplete unlocked lesson, for "continue".
    DictationSection? continueSection;
    var continueLesson = 1;
    outer:
    for (final section in sections) {
      for (var lesson = 1; lesson <= section.lessonCount; lesson++) {
        final score = state.dictationScores[section.lessonKey(lesson)] ?? 0;
        if (!dictationPassed(score, section.lessonWords(lesson).length)) {
          continueSection = section;
          continueLesson = lesson;
          break outer;
        }
      }
    }
    final groups = <String, List<DictationSection>>{};
    for (final section in sections) {
      groups
          .putIfAbsent('${section.groupAr} ${section.levelLabel}', () => [])
          .add(section);
    }
    return Scaffold(
      body: PageWithBanner(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.greenDark,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.hearing, color: AppColors.white, size: 30),
                        SizedBox(width: 10),
                        Text(
                          'الإملاء',
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'اسمع الكلمة واكتبها صح — درّب أذنك وإملاءك معًا',
                      style: TextStyle(color: AppColors.white),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _stat(
                          Icons.emoji_events,
                          '$doneLessons/$totalLessons',
                          'دروس منجزة',
                        ),
                        const SizedBox(width: 12),
                        _stat(
                          Icons.translate,
                          '${kAllWords.length}',
                          'كلمة في التطبيق',
                        ),
                        const SizedBox(width: 12),
                        _stat(
                          Icons.fitness_center,
                          '${state.hardWords.length}',
                          'كلمات صعبة',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (continueSection != null)
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.green,
                      child: Icon(Icons.play_arrow, color: AppColors.white),
                    ),
                    title: const Text(
                      'تابع من حيث توقفت',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${continueSection.titleAr} — الدرس $continueLesson',
                    ),
                    trailing: const Icon(Icons.arrow_back_ios, size: 16),
                    onTap: () =>
                        _openLesson(context, continueSection!, continueLesson),
                  ),
                ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.greenLight,
                    child: Icon(Icons.fitness_center, color: AppColors.green),
                  ),
                  title: const Text(
                    'كلماتك الصعبة',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    state.hardWords.isEmpty
                        ? 'لا توجد كلمات صعبة بعد — أخطاء الكتابة ستظهر هنا للتدرب عليها'
                        : '${state.hardWords.length} كلمة تحتاج تدريبًا إضافيًا',
                  ),
                  trailing: const Icon(Icons.arrow_back_ios, size: 16),
                  onTap: state.hardWords.isEmpty
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => DictationExerciseScreen(
                              title: 'كلماتك الصعبة',
                              lessonKey: 'hard-words',
                              words: [
                                for (final en in state.hardWords)
                                  if (wordByEn(en) != null) wordByEn(en)!,
                              ],
                            ),
                          ),
                        ),
                ),
              ),
              for (final group in groups.entries) ...[
                const SizedBox(height: 20),
                SectionTitle(title: group.key),
                const SizedBox(height: 10),
                for (final section in group.value) ...[
                  _sectionCard(context, state, section),
                  const SizedBox(height: 12),
                ],
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(IconData icon, String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.green),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
                color: AppColors.greenDark,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(
    BuildContext context,
    AppState state,
    DictationSection section,
  ) {
    var done = 0;
    for (var lesson = 1; lesson <= section.lessonCount; lesson++) {
      final score = state.dictationScores[section.lessonKey(lesson)] ?? 0;
      if (dictationPassed(score, section.lessonWords(lesson).length)) done++;
    }
    final progress = section.lessonCount == 0
        ? 0.0
        : done / section.lessonCount;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DictationSectionScreen(section: section),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: AppColors.greenLight,
                    child: Icon(Icons.hearing, color: AppColors.green),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          section.titleAr,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                          ),
                        ),
                        Text(
                          '${section.levelLabel} • ${section.lessonCount} دروس • ${section.words.length} كلمة',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_back_ios, size: 16),
                ],
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 6),
              Text(
                'أنجزت $done من ${section.lessonCount} دروس',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openLesson(BuildContext context, DictationSection section, int lesson) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DictationExerciseScreen(
          title: '${section.titleAr} — الدرس $lesson',
          lessonKey: section.lessonKey(lesson),
          words: section.lessonWords(lesson),
        ),
      ),
    );
  }
}

/// Lessons grid of one section: locked until previous lesson >=70%.
class DictationSectionScreen extends StatelessWidget {
  final DictationSection section;
  const DictationSectionScreen({super.key, required this.section});

  bool _unlocked(AppState state, int lesson) {
    if (state.isPro) return true; // Pro: all dictation lessons open.
    if (lesson <= 1) return true;
    final prevScore = state.dictationScores[section.lessonKey(lesson - 1)] ?? 0;
    return dictationPassed(prevScore, section.lessonWords(lesson - 1).length);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    return Scaffold(
      appBar: AppBar(title: Text(section.titleAr)),
      body: PageWithBanner(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '${section.levelLabel} • ${section.lessonCount} دروس • ${section.words.length} كلمة. اكتب 70% صحيحة لفتح الدرس التالي.',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.9,
              children: [
                for (var lesson = 1; lesson <= section.lessonCount; lesson++)
                  _lessonTile(context, state, lesson),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _lessonTile(BuildContext context, AppState state, int lesson) {
    final words = section.lessonWords(lesson);
    final score = state.dictationScores[section.lessonKey(lesson)] ?? 0;
    final passed = dictationPassed(score, words.length);
    final unlocked = _unlocked(state, lesson);
    final stars = dictationStars(score, words.length);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: unlocked
          ? () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => DictationExerciseScreen(
                  title: '${section.titleAr} — الدرس $lesson',
                  lessonKey: section.lessonKey(lesson),
                  words: words,
                ),
              ),
            )
          : () => ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'الدرس $lesson مقفل. اكتب 70% صحيحة في الدرس ${lesson - 1} لفتحه.',
                ),
              ),
            ),
      child: Container(
        decoration: BoxDecoration(
          color: passed
              ? AppColors.green
              : unlocked
              ? AppColors.greenLight
              : AppColors.border,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              passed
                  ? Icons.check_circle
                  : unlocked
                  ? Icons.play_circle
                  : Icons.lock,
              color: passed ? AppColors.white : AppColors.muted,
              size: 28,
            ),
            const SizedBox(height: 4),
            Text(
              'الدرس $lesson',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: passed ? AppColors.white : AppColors.greenDark,
              ),
            ),
            Text(
              '${words.length} كلمات',
              style: TextStyle(
                fontSize: 11,
                color: passed ? AppColors.white : AppColors.muted,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  Icon(
                    i < stars ? Icons.star : Icons.star_border,
                    size: 16,
                    color: passed ? AppColors.white : AppColors.green,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Dictation exercise: hear the word, type it. Big sound button, slow
/// playback, meaning, letter hint, attempts, letter boxes, instant
/// correction, hard-word saving and step progress.
class DictationExerciseScreen extends StatefulWidget {
  final String title;
  final String lessonKey;
  final List<WordItem> words;
  const DictationExerciseScreen({
    super.key,
    required this.title,
    required this.lessonKey,
    required this.words,
  });

  @override
  State<DictationExerciseScreen> createState() =>
      _DictationExerciseScreenState();
}

class _DictationExerciseScreenState extends State<DictationExerciseScreen> {
  int _index = 0;
  int _correct = 0;
  int _attempts = 0;
  bool _showMeaning = false;
  int _hints = 0;
  bool? _result;
  final _controller = TextEditingController();

  WordItem get _word => widget.words[_index];
  bool get _finished => _index >= widget.words.length;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _check() {
    if (_result != null) return;
    final answer = _controller.text.trim().toLowerCase();
    if (answer.isEmpty) return;
    _attempts++;
    final correct = answer == _word.en.toLowerCase();
    if (correct) {
      _correct++;
      context.read<AppBloc>().add(HardWordMarked(_word.en, hard: false));
      setState(() => _result = true);
    } else {
      context.read<AppBloc>().add(HardWordMarked(_word.en, hard: true));
      if (_attempts >= 3) {
        setState(() => _result = false);
      } else {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('مش صح، حاول تاني. باقي ${3 - _attempts} محاولات.'),
          ),
        );
      }
    }
  }

  void _next() {
    if (_index + 1 >= widget.words.length) {
      context.read<AppBloc>().add(
        DictationLessonCompleted(
          widget.lessonKey,
          _correct,
          widget.words.length,
        ),
      );
    }
    setState(() {
      _index++;
      _attempts = 0;
      _showMeaning = false;
      _hints = 0;
      _result = null;
      _controller.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _finished ? _summary() : _exercise(),
    );
  }

  Widget _exercise() {
    final state = context.watch<AppBloc>().state;
    final typed = _controller.text.trim();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text(
              'الكلمة ${_index + 1} من ${widget.words.length}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const Spacer(),
            Text('صح: $_correct • محاولات: $_attempts/3'),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: widget.words.isEmpty ? 0 : _index / widget.words.length,
          minHeight: 10,
          borderRadius: BorderRadius.circular(5),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.greenDark,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              const Text(
                'اسمع واكتب الكلمة',
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 18),
              InkWell(
                borderRadius: BorderRadius.circular(50),
                onTap: () =>
                    TtsService.instance.speak(_word.en, speed: state.ttsSpeed),
                child: const CircleAvatar(
                  radius: 44,
                  backgroundColor: AppColors.white,
                  child: Icon(
                    Icons.volume_up,
                    size: 44,
                    color: AppColors.greenDark,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.white,
                      side: const BorderSide(color: AppColors.white),
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: () =>
                        TtsService.instance.speak(_word.en, speed: 0),
                    icon: const Icon(Icons.slow_motion_video),
                    label: const Text('ببطء'),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.white,
                      side: const BorderSide(color: AppColors.white),
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: () =>
                        setState(() => _showMeaning = !_showMeaning),
                    icon: const Icon(Icons.translate),
                    label: Text(_showMeaning ? 'إخفاء المعنى' : 'المعنى'),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.white,
                      side: const BorderSide(color: AppColors.white),
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: _hints >= _word.en.length
                        ? null
                        : () => setState(() => _hints++),
                    icon: const Icon(Icons.lightbulb_outline),
                    label: const Text('تلميح حرف'),
                  ),
                ],
              ),
              if (_showMeaning) ...[
                const SizedBox(height: 12),
                Text(
                  '${_word.ar} • ${_word.pronunciation}',
                  style: const TextStyle(color: AppColors.white, fontSize: 17),
                ),
              ],
              if (_hints > 0) ...[
                const SizedBox(height: 12),
                EnglishText(
                  '${_word.en.substring(0, _hints)}${'_ ' * (_word.en.length - _hints)}',
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        // Letter boxes reflecting what was typed.
        Directionality(
          textDirection: TextDirection.ltr,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            children: [
              for (var i = 0; i < _word.en.length; i++)
                Container(
                  width: 36,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.greenLight,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.green),
                  ),
                  child: Text(
                    i < typed.length ? typed[i] : '',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.greenDark,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _controller,
          enabled: _result == null,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          decoration: const InputDecoration(
            labelText: 'اكتب الكلمة التي سمعتها',
            prefixIcon: Icon(Icons.keyboard),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _check(),
        ),
        const SizedBox(height: 16),
        if (_result == null)
          ElevatedButton.icon(
            onPressed: _check,
            icon: const Icon(Icons.check),
            label: const Text('تحقق'),
          )
        else ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.greenLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _result!
                  ? 'إجابة صحيحة! ${_word.en} يعني ${_word.ar}.'
                  : 'الإجابة الصحيحة: ${_word.en} (${_word.ar}) — اتحفظت في كلماتك الصعبة للتدرب عليها.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.greenDark,
              ),
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: _next,
            child: Text(
              _index + 1 >= widget.words.length ? 'النتيجة' : 'الكلمة التالية',
            ),
          ),
        ],
      ],
    );
  }

  Widget _summary() {
    final stars = dictationStars(_correct, widget.words.length);
    final passed = dictationPassed(_correct, widget.words.length);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.green,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              const Icon(Icons.emoji_events, color: AppColors.white, size: 52),
              const SizedBox(height: 10),
              Text(
                passed
                    ? 'أحسنت! اجتزت الدرس'
                    : 'خلصت الدرس، حاول تاني لاجتيازه',
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    Icon(
                      i < stars ? Icons.star : Icons.star_border,
                      color: AppColors.white,
                      size: 34,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'كتبت $_correct من ${widget.words.length} صحيحة',
                style: const TextStyle(color: AppColors.white, fontSize: 17),
              ),
              Text(
                passed
                    ? 'الدرس التالي اتفتح.'
                    : 'اكتب 70% صحيحة لفتح الدرس التالي.',
                style: const TextStyle(color: AppColors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('عودة للإملاء'),
        ),
      ],
    );
  }
}
