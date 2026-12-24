import 'package:material_ui/material_ui.dart';

import '../data/content_quiz.dart';
import '../models/models.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/ad_banner.dart';

/// Listening practice: hear a sentence (TTS), then choose what you heard.
/// The written text is never shown before answering (Karim's rule:
/// it is a listening lesson); it appears only as feedback afterwards.
class ListeningScreen extends StatefulWidget {
  const ListeningScreen({super.key});

  @override
  State<ListeningScreen> createState() => _ListeningScreenState();
}

class _ListeningScreenState extends State<ListeningScreen> {
  late final List<QuizQuestion> _questions;
  int _index = 0;
  int? _selected;
  int _score = 0;

  @override
  void initState() {
    super.initState();
    _questions = kQuizQuestions
        .where((q) => q.category == 'listening')
        .toList();
  }

  QuizQuestion get _q => _questions[_index];

  void _next() {
    if (_index + 1 >= _questions.length) {
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('انتهى تمرين الاستماع'),
          content: Text(
            'نتيجتك: $_score من ${_questions.length}. واصل التدريب لتقوية مهارة السمع.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                setState(() {
                  _index = 0;
                  _selected = null;
                  _score = 0;
                });
              },
              child: const Text('إعادة'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pop();
              },
              child: const Text('إنهاء'),
            ),
          ],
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
      appBar: AppBar(title: const Text('الاستماع والنطق')),
      body: PageWithBanner(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'الجملة ${_index + 1} من ${_questions.length}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text('${((_index + 1) / _questions.length * 100).round()}%'),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (_index + 1) / _questions.length,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.greenLight,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.headphones,
                    size: 48,
                    color: AppColors.green,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'استمع للجملة ثم اختر ما سمعته',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Wrap (not Row): the three play buttons overflowed by
                  // ~9px even at a standard 420dp width.
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _playButton('بطيء', 0),
                      _playButton('متوسط', 1),
                      _playButton('سريع', 2),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _q.question,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selected == _q.correctIndex
                          ? 'إجابة صحيحة. ${_q.explanationAr}'
                          : 'الإجابة الصحيحة: ${_q.options[_q.correctIndex]}. ${_q.explanationAr}',
                      style: const TextStyle(color: AppColors.ink),
                    ),
                    if (_q.audioText != null) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'نص الجملة:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.greenDark,
                        ),
                      ),
                      EnglishText(
                        _q.audioText!,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.greenDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _next, child: const Text('التالي')),
            ],
          ],
        ),
      ),
    );
  }

  Widget _playButton(String label, int speed) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
      onPressed: () {
        final text = _q.audioText;
        if (text != null) TtsService.instance.speak(text, speed: speed);
      },
      icon: const Icon(Icons.play_arrow, size: 18),
      label: Text(label),
    );
  }

  Widget _option(int i) {
    Color? bg;
    Color? fg;
    if (_selected != null) {
      if (i == _q.correctIndex) {
        bg = AppColors.green;
        fg = AppColors.white;
      } else if (i == _selected) {
        bg = AppColors.danger;
        fg = AppColors.white;
      }
    }
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        alignment: Alignment.centerLeft,
        minimumSize: const Size.fromHeight(52),
      ),
      onPressed: _selected == null
          ? () => setState(() {
              _selected = i;
              if (i == _q.correctIndex) _score++;
            })
          : () {},
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(_q.options[i]),
        ),
      ),
    );
  }
}
