import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_bloc.dart';
import '../data/content_quiz.dart';
import '../data/quiz_stages.dart';
import '../models/models.dart';
import '../services/ads_service.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';
import '../widgets/celebration.dart';
import '../widgets/common.dart';
import '../widgets/ad_banner.dart';

class QuizHubScreen extends StatelessWidget {
  final bool bannerActive;
  const QuizHubScreen({super.key, this.bannerActive = true});

  void _openStage(BuildContext context, int stage) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => QuizRunnerScreen(
          title: 'المرحلة $stage',
          category: 'stage$stage',
          questions: stageQuestions(stage),
          stage: stage,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    final unlocked = state.isPro
        ? kStageCount
        : state.unlockedStage.clamp(1, kStageCount);
    final doneStages = state.stageScores.entries
        .where((e) => e.value >= kStagePassScore)
        .length;
    final currentStage = doneStages >= kStageCount ? kStageCount : unlocked;
    return Scaffold(
      body: PageWithBanner(
        active: bannerActive,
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
                        Icon(Icons.quiz, color: AppColors.white, size: 30),
                        SizedBox(width: 10),
                        Text(
                          'الاختبارات',
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$kStageCount مرحلة • ${kQuizQuestions.length} سؤالًا • اجتز $kStagePassScore من $kQuestionsPerStage لفتح المرحلة التالية',
                      style: const TextStyle(color: AppColors.white),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _headerStat(
                          Icons.emoji_events,
                          '$doneStages/$kStageCount',
                          'مراحل منجزة',
                        ),
                        const SizedBox(width: 12),
                        _headerStat(
                          Icons.check_circle,
                          '${state.quizCorrect}',
                          'إجابات صحيحة',
                        ),
                        const SizedBox(width: 12),
                        _headerStat(
                          Icons.lock_open,
                          '$unlocked',
                          'آخر مرحلة مفتوحة',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.green,
                    child: Icon(Icons.play_arrow, color: AppColors.white),
                  ),
                  title: Text(
                    doneStages >= kStageCount
                        ? 'أنجزت كل المراحل! العب أي مرحلة تاني'
                        : 'تابع: المرحلة $currentStage',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    state.stageScores[currentStage] == null
                        ? '$kQuestionsPerStage أسئلة جديدة'
                        : 'أفضل نتيجة: ${state.stageScores[currentStage]} من $kQuestionsPerStage',
                  ),
                  trailing: const Icon(Icons.arrow_back_ios, size: 16),
                  onTap: () => _openStage(context, currentStage),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'اختبار اليوم',
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '10 أسئلة منوعة من كل الأقسام، تتجدد كل يوم',
                      style: TextStyle(color: AppColors.white),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.white,
                        foregroundColor: AppColors.greenDark,
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => QuizRunnerScreen(
                            title: 'اختبار اليوم',
                            category: 'daily',
                            questions: dailyQuizQuestions(),
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.today),
                      label: const Text('ابدأ اختبار اليوم'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              for (
                var groupStart = 1;
                groupStart <= kStageCount;
                groupStart += 20
              ) ...[
                SectionTitle(
                  title:
                      'المراحل $groupStart-${(groupStart + 19).clamp(1, kStageCount)}',
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.92,
                  children: [
                    for (
                      var stage = groupStart;
                      stage <= (groupStart + 19).clamp(1, kStageCount);
                      stage++
                    )
                      _stageTile(context, state, stage, unlocked),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerStat(IconData icon, String value, String label) {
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

  Widget _stageTile(
    BuildContext context,
    AppState state,
    int stage,
    int unlocked,
  ) {
    final score = state.stageScores[stage];
    final passed = (score ?? 0) >= kStagePassScore;
    final isUnlocked = stage <= unlocked;
    final isCurrent = stage == unlocked && !passed;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: isUnlocked
          ? () => _openStage(context, stage)
          : () => ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'المرحلة $stage مقفلة. اجتز المرحلة ${stage - 1} بـ$kStagePassScore إجابات صحيحة على الأقل لفتحها.',
                ),
              ),
            ),
      child: Container(
        decoration: BoxDecoration(
          color: passed || isCurrent
              ? AppColors.green
              : isUnlocked
              ? AppColors.greenLight
              : AppColors.border,
          borderRadius: BorderRadius.circular(16),
          border: isCurrent
              ? Border.all(color: AppColors.greenDark, width: 2.5)
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              passed
                  ? Icons.check_circle
                  : isUnlocked
                  ? Icons.play_circle
                  : Icons.lock,
              color: passed || isCurrent ? AppColors.white : AppColors.muted,
              size: 26,
            ),
            const SizedBox(height: 4),
            Text(
              '$stage',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: passed || isCurrent
                    ? AppColors.white
                    : AppColors.greenDark,
              ),
            ),
            Text(
              passed
                  ? '$score/$kQuestionsPerStage'
                  : isCurrent
                  ? 'الحالية'
                  : isUnlocked
                  ? 'مفتوحة'
                  : 'مقفلة',
              style: TextStyle(
                fontSize: 11,
                color: passed || isCurrent ? AppColors.white : AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class QuizRunnerScreen extends StatefulWidget {
  final String title;
  final String category;
  final List<QuizQuestion> questions;

  /// 1-based stage number when launched from the stages grid.
  final int? stage;
  const QuizRunnerScreen({
    super.key,
    required this.title,
    required this.category,
    required this.questions,
    this.stage,
  });

  @override
  State<QuizRunnerScreen> createState() => _QuizRunnerScreenState();
}

class _QuizRunnerScreenState extends State<QuizRunnerScreen> {
  int _index = 0;
  int? _selected;
  final List<int?> _answers = [];

  QuizQuestion get _q => widget.questions[_index];

  void _next() {
    _answers.add(_selected);
    if (_index + 1 >= widget.questions.length) {
      final correct = [
        for (var i = 0; i < widget.questions.length; i++)
          if (_answers[i] == widget.questions[i].correctIndex) i,
      ].length;
      context.read<AppBloc>().add(
        QuizFinished(widget.category, correct, widget.questions.length),
      );
      if (widget.stage != null) {
        context.read<AppBloc>().add(
          StageCompleted(widget.stage!, correct, widget.questions.length),
        );
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => QuizResultScreen(
            title: widget.title,
            questions: widget.questions,
            answers: _answers,
          ),
        ),
      );
      return;
    }
    setState(() {
      _index++;
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Text('السؤال ${_index + 1} من ${widget.questions.length}'),
              const Spacer(),
              Text(
                '${((_index + 1) / widget.questions.length * 100).round()}%',
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (_index + 1) / widget.questions.length,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.greenLight,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'اختر الإجابة الصحيحة',
                  style: TextStyle(
                    color: AppColors.greenDark,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                EnglishText(
                  _q.question,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (_q.audioText != null) ...[
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () => TtsService.instance.speak(_q.audioText!),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('استمع للجملة'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < _q.options.length; i++) ...[
            _option(i),
            const SizedBox(height: 10),
          ],
          if (_selected != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.greenLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _selected == _q.correctIndex
                    ? 'إجابة صحيحة. ${_q.explanationAr}'
                    : 'الإجابة الصحيحة: ${_q.options[_q.correctIndex]}. ${_q.explanationAr}',
                style: const TextStyle(color: AppColors.ink),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _next,
              child: Text(
                _index + 1 >= widget.questions.length ? 'النتيجة' : 'التالي',
              ),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'اختر إجابة للمتابعة — باقي ${widget.questions.length - _index} ${widget.questions.length - _index == 1 ? 'سؤال' : 'أسئلة'}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _option(int i) {
    Color? bg;
    Color? fg;
    if (_selected != null && _selected! >= 0) {
      if (i == _q.correctIndex) {
        bg = AppColors.green;
        fg = AppColors.white;
      } else if (i == _selected) {
        bg = AppColors.danger;
        fg = AppColors.white;
      }
    }
    final letters = ['A', 'B', 'C', 'D'];
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        minimumSize: const Size.fromHeight(54),
      ),
      onPressed: _selected == null
          ? () => setState(() => _selected = i)
          : () {},
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: bg != null
                ? AppColors.white
                : AppColors.greenLight,
            child: Text(
              letters[i],
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: bg != null ? AppColors.greenDark : AppColors.green,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(_q.options[i], textAlign: TextAlign.left),
            ),
          ),
          if (_selected != null && i == _q.correctIndex)
            const Icon(Icons.check_circle),
        ],
      ),
    );
  }
}

class QuizResultScreen extends StatefulWidget {
  final String title;
  final List<QuizQuestion> questions;
  final List<int?> answers;
  const QuizResultScreen({
    super.key,
    required this.title,
    required this.questions,
    required this.answers,
  });

  @override
  State<QuizResultScreen> createState() => _QuizResultScreenState();
}

class _QuizResultScreenState extends State<QuizResultScreen> {
  @override
  void initState() {
    super.initState();
    // Let the user see their result first; the gate decides whether an
    // interstitial may appear at all (never for Pro, capped frequency).
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        AdsService.instance.maybeShowInterstitial(
          isPro: context.read<AppBloc>().state.isPro,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final questions = widget.questions;
    final answers = widget.answers;
    final correct = [
      for (var i = 0; i < questions.length; i++)
        if (answers[i] == questions[i].correctIndex) i,
    ].length;
    final percent = (correct / questions.length * 100).round();
    return Scaffold(
      appBar: AppBar(title: Text('نتيجة $title')),
      body: PageWithBanner(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.green,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.emoji_events,
                    size: 48,
                    color: AppColors.white,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$correct من ${questions.length}',
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'نتيجتك $percent%',
                    style: const TextStyle(color: AppColors.white),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    percent >= 60
                        ? encouragementFor(correct)
                        : 'محاولة جيدة! راجع الإجابات وحاول مرة أخرى، هتقدر.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionTitle(title: 'مراجعة الإجابات'),
            const SizedBox(height: 8),
            for (var i = 0; i < questions.length; i++) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            answers[i] == questions[i].correctIndex
                                ? Icons.check_circle
                                : Icons.cancel,
                            color: answers[i] == questions[i].correctIndex
                                ? AppColors.green
                                : AppColors.danger,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: EnglishText(
                              questions[i].question,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'الإجابة الصحيحة: ${questions[i].options[questions[i].correctIndex]}',
                        style: const TextStyle(
                          color: AppColors.greenDark,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(questions[i].explanationAr),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('عودة للاختبارات'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
