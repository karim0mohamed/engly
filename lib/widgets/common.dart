import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_bloc.dart';
import '../models/models.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';

class SectionTitle extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  const SectionTitle({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        if (actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

/// English text rendered LTR inside the Arabic RTL interface.
class EnglishText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const EnglishText(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(text, style: style, textAlign: TextAlign.left),
      ),
    );
  }
}

class SpeakButton extends StatelessWidget {
  final String text;
  final int? speed;
  const SpeakButton({super.key, required this.text, this.speed});

  @override
  Widget build(BuildContext context) {
    final defaultSpeed = context.watch<AppBloc>().state.ttsSpeed;
    return IconButton(
      tooltip: 'استمع للنطق',
      icon: const Icon(Icons.volume_up, color: AppColors.green),
      onPressed: () =>
          TtsService.instance.speak(text, speed: speed ?? defaultSpeed),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  const EmptyState({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: AppColors.green),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class ExampleTile extends StatelessWidget {
  final ExampleSentence example;
  const ExampleTile({super.key, required this.example});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  EnglishText(
                    example.en,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: AppColors.greenDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(example.ar),
                ],
              ),
            ),
            SpeakButton(text: example.en),
          ],
        ),
      ),
    );
  }
}

/// Inline quick-practice questions used inside lessons.
class PracticeSection extends StatefulWidget {
  final List<QuizQuestion> questions;

  /// Reports (answered, total) so the lesson can keep its complete
  /// button disabled until every practice question is answered.
  final void Function(int answered, int total)? onProgress;
  const PracticeSection({super.key, required this.questions, this.onProgress});

  @override
  State<PracticeSection> createState() => _PracticeSectionState();
}

class _PracticeSectionState extends State<PracticeSection> {
  final Map<String, int> _answers = {};

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(title: 'تدريب سريع'),
        const SizedBox(height: 8),
        for (final q in widget.questions) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EnglishText(
                    q.question,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < q.options.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _optionButton(q, i),
                    ),
                  if (_answers.containsKey(q.id))
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.greenLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _answers[q.id] == q.correctIndex
                            ? 'إجابة صحيحة. ${q.explanationAr}'
                            : 'الإجابة الصحيحة: ${q.options[q.correctIndex]}. ${q.explanationAr}',
                        style: const TextStyle(color: AppColors.ink),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _optionButton(QuizQuestion q, int i) {
    final selected = _answers[q.id];
    Color? bg;
    Color? fg;
    if (selected != null) {
      if (i == q.correctIndex) {
        bg = AppColors.green;
        fg = AppColors.white;
      } else if (i == selected) {
        bg = AppColors.danger;
        fg = AppColors.white;
      }
    }
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        alignment: Alignment.centerLeft,
      ),
      onPressed: selected == null
          ? () {
              setState(() => _answers[q.id] = i);
              widget.onProgress?.call(_answers.length, widget.questions.length);
            }
          : () {},
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(q.options[i]),
        ),
      ),
    );
  }
}

/// Gentle one-time fade/slide entrance for cards. Flat and subtle,
/// matching the approved identity (no blur, no gradient).
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final Duration delay;
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });

  @override
  Widget build(BuildContext context) {
    final total = 450 + delay.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay.inMilliseconds / total, 1, curve: Curves.easeOut),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
