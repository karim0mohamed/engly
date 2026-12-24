import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

const kEncouragements = [
  'أحسنت! خطوة جديدة نحو الإتقان.',
  'رائع! استمر، أنت تتقدم بسرعة.',
  'عمل ممتاز! كل درس يقربك من هدفك.',
  'برافو! سلسلة تعلمك تستحق الاحتفال.',
  'إنجاز جميل! واصل بنفس الحماس.',
];

String encouragementFor(int seed) =>
    kEncouragements[seed.abs() % kEncouragements.length];

/// Flat-color celebration dialog (no gradient/blur): animated circles,
/// trophy, encouragement, points/streak, and a clear next action.
Future<void> showCelebration(
  BuildContext context, {
  required String title,
  required String message,
  int? points,
  int? streakDays,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1),
            duration: const Duration(milliseconds: 450),
            curve: Curves.elasticOut,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Stack(
              alignment: Alignment.center,
              children: [
                for (final offset in const [
                  Offset(-52, -30),
                  Offset(52, -34),
                  Offset(-58, 26),
                  Offset(58, 30),
                  Offset(0, -58),
                ])
                  Transform.translate(
                    offset: offset,
                    child: const CircleAvatar(
                      radius: 7,
                      backgroundColor: AppColors.green,
                    ),
                  ),
                const CircleAvatar(
                  radius: 42,
                  backgroundColor: AppColors.green,
                  child: Icon(
                    Icons.emoji_events,
                    color: AppColors.white,
                    size: 44,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: AppColors.greenDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          if (points != null || streakDays != null) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (points != null)
                  Chip(
                    avatar: const Icon(Icons.stars, color: AppColors.green),
                    label: Text('نقاطك: $points'),
                    backgroundColor: AppColors.greenLight,
                    side: BorderSide.none,
                  ),
                if (streakDays != null)
                  Chip(
                    avatar: const Icon(
                      Icons.local_fire_department,
                      color: AppColors.green,
                    ),
                    label: Text('سلسلة $streakDays أيام'),
                    backgroundColor: AppColors.greenLight,
                    side: BorderSide.none,
                  ),
              ],
            ),
          ],
        ],
      ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('يلا نكمل'),
        ),
      ],
    ),
  );
}
