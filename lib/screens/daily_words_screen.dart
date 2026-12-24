import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_bloc.dart';
import '../data/content_lessons.dart';
import '../data/daily_words.dart';
import '../models/models.dart';
import '../services/ads_service.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'profile_screen.dart';

/// Sequential daily-words experience, like professional apps: one word
/// and one step per screen — present (flip card) → listen (choose) →
/// write (type) → next word → final result. Progress bar throughout,
/// smooth flat motion (no gradient/blur). Every word is kept in
/// "كلماتي الجديدة".
class DailyWordsScreen extends StatefulWidget {
  /// Words for this session. Null = today's set for the chosen level.
  final List<WordItem>? words;
  final String title;
  final String summaryTitle;

  const DailyWordsScreen({
    super.key,
    this.words,
    this.title = 'تعلّم كلمات جديدة',
    this.summaryTitle = 'أحسنت! خلصت كلمات اليوم',
  });

  @override
  State<DailyWordsScreen> createState() => _DailyWordsScreenState();
}

class _DailyWordsScreenState extends State<DailyWordsScreen> {
  late final List<WordItem> _words;
  int _index = 0;
  int _step = 0; // 0 present, 1 listen, 2 write
  bool _flipped = false;
  int? _listenSelected;
  final _writeController = TextEditingController();
  bool? _writeCorrect;
  int _listenScore = 0;
  int _writeScore = 0;
  final Set<String> _known = {};
  final Set<String> _learning = {};

  @override
  void initState() {
    super.initState();
    _words =
        widget.words ??
        dailyWords(null, 5, context.read<AppBloc>().state.level);
  }

  @override
  void dispose() {
    _writeController.dispose();
    super.dispose();
  }

  WordItem get _word => _words[_index];
  bool get _finished => _index >= _words.length;
  int get _totalSteps => _words.length * 3;
  int get _doneSteps => _finished ? _totalSteps : _index * 3 + _step;

  String? _exampleFor(WordItem word) {
    for (final topic in kTopicLessons) {
      for (final sentence in topic.sentences) {
        if (sentence.en.toLowerCase().contains(word.en.toLowerCase())) {
          return '${sentence.en}\n${sentence.ar}';
        }
      }
    }
    return null;
  }

  void _mark(bool known) {
    final key = _word.en.toLowerCase();
    context.read<AppBloc>().add(WordMarked(_word.en, known: known));
    setState(() {
      if (known) {
        _known.add(key);
        _learning.remove(key);
      } else {
        _learning.add(key);
        _known.remove(key);
      }
      _step = 1;
      _flipped = false;
    });
  }

  void _nextWord() {
    final finishing = _index + 1 >= _words.length;
    setState(() {
      _index++;
      _step = 0;
      _flipped = false;
      _listenSelected = null;
      _writeController.clear();
      _writeCorrect = null;
    });
    if (finishing) {
      // Natural transition: session summary is on screen first,
      // then the gated interstitial may appear (never for Pro).
      final isPro = context.read<AppBloc>().state.isPro;
      Future<void>.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          AdsService.instance.maybeShowInterstitial(isPro: isPro);
        }
      });
    }
  }

  void _restart() {
    setState(() {
      _index = 0;
      _step = 0;
      _flipped = false;
      _listenSelected = null;
      _writeController.clear();
      _writeCorrect = null;
      _listenScore = 0;
      _writeScore = 0;
      _known.clear();
      _learning.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'كلماتي الجديدة',
            icon: const Icon(Icons.bookmark, color: AppColors.green),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const MyWordsScreen())),
          ),
        ],
      ),
      body: _finished ? _summary() : _stepPage(),
    );
  }

  Widget _progressHeader() {
    const stepNames = ['تعرّف على الكلمة', 'استمع واختر', 'اكتب الكلمة'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'الكلمة ${_index + 1} من ${_words.length}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const Spacer(),
            Text(
              'الخطوة ${_step + 1} من 3: ${stepNames[_step]}',
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: _totalSteps == 0 ? 0 : _doneSteps / _totalSteps,
          minHeight: 10,
          borderRadius: BorderRadius.circular(5),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _stepPage() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.06, 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey('$_index-$_step'),
        child: switch (_step) {
          1 => _listenStep(),
          2 => _writeStep(),
          _ => _presentStep(),
        },
      ),
    );
  }

  // ---- Step 1: present / flip card ----
  Widget _presentStep() {
    final state = context.watch<AppBloc>().state;
    final saved = state.savedWords.contains(_word.en.toLowerCase());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _progressHeader(),
        GestureDetector(
          onTap: () => setState(() => _flipped = !_flipped),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: _flipped ? 1 : 0),
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeInOut,
            builder: (context, t, _) {
              final showBack = t > 0.5;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateY(t * math.pi),
                child: showBack
                    ? Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.rotationY(math.pi),
                        child: _cardBack(),
                      )
                    : _cardFront(),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 52)),
              onPressed: () =>
                  TtsService.instance.speak(_word.en, speed: state.ttsSpeed),
              icon: const Icon(Icons.volume_up),
              label: const Text('اسمع النطق'),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => setState(() => _flipped = !_flipped),
              icon: const Icon(Icons.flip),
              label: Text(_flipped ? 'ارجع للكلمة' : 'اقلب البطاقة'),
            ),
            const SizedBox(width: 10),
            IconButton(
              tooltip: saved ? 'محفوظة في كلماتي' : 'حفظ في كلماتي',
              icon: Icon(
                saved ? Icons.bookmark : Icons.bookmark_border,
                color: AppColors.green,
              ),
              onPressed: () =>
                  context.read<AppBloc>().add(SavedWordToggled(_word.en)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: AppColors.white,
                  minimumSize: const Size.fromHeight(54),
                ),
                onPressed: () => _mark(true),
                icon: const Icon(Icons.check_circle),
                label: const Text('أعرفها'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                ),
                onPressed: () => _mark(false),
                icon: const Icon(Icons.school),
                label: const Text('لسه بتعلمها'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'اضغط البطاقة لقلبها ورؤية المعنى والمثال، ثم اختر أعرفها أو لسه بتعلمها للانتقال لخطوة الاستماع.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted),
        ),
      ],
    );
  }

  Widget _cardShell({required Color color, required Widget child}) {
    return Container(
      height: 320,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Center(child: child),
    );
  }

  Widget _cardFront() {
    return _cardShell(
      color: AppColors.greenDark,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.translate, color: AppColors.white, size: 40),
          const SizedBox(height: 16),
          EnglishText(
            _word.en,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 40,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _word.pronunciation,
            style: const TextStyle(color: AppColors.white, fontSize: 18),
          ),
          const SizedBox(height: 20),
          const Text(
            'اضغط لقلب البطاقة',
            style: TextStyle(color: AppColors.white),
          ),
        ],
      ),
    );
  }

  Widget _cardBack() {
    final example = _exampleFor(_word);
    return _cardShell(
      color: AppColors.greenLight,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EnglishText(
            _word.en,
            style: const TextStyle(
              color: AppColors.greenDark,
              fontSize: 30,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _word.ar,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: AppColors.ink,
            ),
          ),
          Text(
            _word.pronunciation,
            style: const TextStyle(color: AppColors.muted, fontSize: 16),
          ),
          if (example != null) ...[
            const SizedBox(height: 18),
            const Text(
              'مثال:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.greenDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              example,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, height: 1.5),
            ),
          ],
        ],
      ),
    );
  }

  // ---- Step 2: listen and choose ----
  List<WordItem> _listenOptions() {
    final all = kAllWords;
    final start = (_index * 7 + 3) % all.length;
    final options = <WordItem>[_word];
    for (var i = 0; options.length < 4 && i < all.length; i++) {
      final candidate = all[(start + i) % all.length];
      if (candidate.en.toLowerCase() != _word.en.toLowerCase()) {
        options.add(candidate);
      }
    }
    options.sort(
      (a, b) => (a.en.hashCode + _index).compareTo(b.en.hashCode + _index),
    );
    return options;
  }

  Widget _listenStep() {
    final state = context.watch<AppBloc>().state;
    final options = _listenOptions();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _progressHeader(),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.greenDark,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              const Icon(Icons.headphones, color: AppColors.white, size: 44),
              const SizedBox(height: 12),
              const Text(
                'اسمع الكلمة واختر ما سمعته',
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.white,
                  foregroundColor: AppColors.greenDark,
                  minimumSize: const Size(0, 52),
                ),
                onPressed: () =>
                    TtsService.instance.speak(_word.en, speed: state.ttsSpeed),
                icon: const Icon(Icons.play_arrow),
                label: const Text('اسمع الكلمة'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < options.length; i++) ...[
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              backgroundColor: _listenSelected == null
                  ? null
                  : options[i].en == _word.en
                  ? AppColors.green
                  : i == _listenSelected
                  ? AppColors.danger
                  : null,
              foregroundColor:
                  _listenSelected != null &&
                      (options[i].en == _word.en || i == _listenSelected)
                  ? AppColors.white
                  : null,
            ),
            onPressed: _listenSelected == null
                ? () {
                    final correct = options[i].en == _word.en;
                    setState(() {
                      _listenSelected = i;
                      if (correct) _listenScore++;
                    });
                  }
                : () {},
            child: EnglishText(
              options[i].en,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (_listenSelected != null) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.greenLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              options[_listenSelected!].en == _word.en
                  ? 'إجابة صحيحة! ${_word.en} يعني ${_word.ar}.'
                  : 'الإجابة الصحيحة: ${_word.en} (${_word.ar})',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.greenDark,
              ),
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: () => setState(() => _step = 2),
            child: const Text('التالي: اكتب الكلمة'),
          ),
        ],
      ],
    );
  }

  // ---- Step 3: write the word ----
  String _masked(String word) {
    if (word.length <= 2) return '${word[0]} _';
    return '${word[0]} ${'_ ' * (word.length - 2)}${word[word.length - 1]}';
  }

  Widget _writeStep() {
    final state = context.watch<AppBloc>().state;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _progressHeader(),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.greenDark,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              const Icon(Icons.edit, color: AppColors.white, size: 36),
              const SizedBox(height: 12),
              Text(
                _word.ar,
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                _word.pronunciation,
                style: const TextStyle(color: AppColors.white, fontSize: 17),
              ),
              const SizedBox(height: 12),
              EnglishText(
                _masked(_word.en),
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () =>
                    TtsService.instance.speak(_word.en, speed: state.ttsSpeed),
                icon: const Icon(Icons.volume_up, color: AppColors.white),
                label: const Text(
                  'اسمع النطق',
                  style: TextStyle(color: AppColors.white),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _writeController,
          enabled: _writeCorrect == null,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          decoration: const InputDecoration(
            labelText: 'اكتب الكلمة بالإنجليزية',
            prefixIcon: Icon(Icons.keyboard),
          ),
          onSubmitted: (_) => _checkWriting(),
        ),
        const SizedBox(height: 16),
        if (_writeCorrect == null)
          ElevatedButton.icon(
            onPressed: _checkWriting,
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
              _writeCorrect!
                  ? 'إجابة صحيحة! أحسنت.'
                  : 'الإجابة الصحيحة: ${_word.en} (${_word.ar})',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.greenDark,
              ),
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: _nextWord,
            child: Text(
              _index + 1 >= _words.length ? 'النتيجة' : 'الكلمة التالية',
            ),
          ),
        ],
      ],
    );
  }

  void _checkWriting() {
    if (_writeCorrect != null) return;
    final answer = _writeController.text.trim().toLowerCase();
    if (answer.isEmpty) return;
    final correct = answer == _word.en.toLowerCase();
    setState(() {
      _writeCorrect = correct;
      if (correct) _writeScore++;
    });
  }

  // ---- Final result ----
  Widget _summary() {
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
                widget.summaryTitle,
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'أعرفها: ${_known.length} • لسه بتعلمها: ${_learning.length}',
                style: const TextStyle(color: AppColors.white, fontSize: 17),
              ),
              Text(
                'الاستماع: $_listenScore من ${_words.length} • الكتابة: $_writeScore من ${_words.length}',
                style: const TextStyle(color: AppColors.white, fontSize: 17),
              ),
              const SizedBox(height: 6),
              const Text(
                'كلها محفوظة في «كلماتي الجديدة» للمراجعة.',
                style: TextStyle(color: AppColors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const MyWordsScreen())),
          icon: const Icon(Icons.bookmark),
          label: const Text('افتح كلماتي الجديدة'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _restart,
          icon: const Icon(Icons.replay),
          label: const Text('العبها تاني'),
        ),
      ],
    );
  }
}
