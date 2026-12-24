import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_bloc.dart';
import '../data/content_lessons.dart';
import '../data/daily_words.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'exams_screen.dart';
import 'lessons_screen.dart';
import 'listening_screen.dart';
import 'daily_words_hub_screen.dart';
import 'dictation_screen.dart';
import 'profile_screen.dart';
import '../widgets/ad_banner.dart';

class HomeScreen extends StatelessWidget {
  final void Function(int tab) onGoToTab;
  final bool bannerActive;
  const HomeScreen({
    super.key,
    required this.onGoToTab,
    this.bannerActive = true,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    final totalLessons = kGrammarLessons.length + kTopicLessons.length;
    final completed = state.completedLessons.length;
    final progress = totalLessons == 0 ? 0.0 : completed / totalLessons;

    final lessonOfDay = kGrammarLessons.firstWhere(
      (l) => !state.completedLessons.contains(l.id),
      orElse: () => kGrammarLessons.first,
    );
    final lastGrammar = kGrammarLessons
        .where((l) => l.id == state.lastLessonId)
        .firstOrNull;
    final lastTopic = kTopicLessons
        .where((t) => t.id == state.lastLessonId)
        .firstOrNull;

    return Scaffold(
      body: PageWithBanner(
        active: bannerActive,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: AppColors.greenLight,
                        child: state.displayName == null
                            ? const Icon(
                                Icons.person,
                                color: AppColors.greenDark,
                              )
                            : Text(
                                String.fromCharCode(
                                  state.displayName!.runes.first,
                                ),
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.greenDark,
                                ),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.displayName == null
                                  ? 'أهلًا بك'
                                  : 'أهلًا يا ${state.displayName}',
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Text(
                              'جاهز تكمل رحلتك اليوم؟',
                              style: TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        children: [
                          const Icon(
                            Icons.local_fire_department,
                            color: AppColors.green,
                            size: 28,
                          ),
                          Text(
                            '${state.streakDays} أيام',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const Text(
                            'سلسلة التعلم',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 72,
                        height: 72,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: progress),
                              duration: const Duration(milliseconds: 800),
                              curve: Curves.easeOut,
                              builder: (context, value, _) =>
                                  CircularProgressIndicator(
                                    value: value,
                                    strokeWidth: 8,
                                    backgroundColor: AppColors.greenLight,
                                    color: AppColors.green,
                                  ),
                            ),
                            Text(
                              '${(progress * 100).round()}%',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'تقدمك في الدروس',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'أكملت $completed من $totalLessons درسًا',
                              style: const TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FadeSlideIn(
                delay: const Duration(milliseconds: 120),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.flag_outlined,
                              color: AppColors.green,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'تحدي اليوم: درس واحد واختبار سريع',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => onGoToTab(3),
                              child: const Text('اختبار سريع'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(
                              Icons.local_fire_department,
                              color: AppColors.green,
                              size: 20,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                state.streakDays == 0
                                    ? 'ابدأ سلسلة أيامك اليوم'
                                    : 'سلسلة ${state.streakDays} أيام — واصل!',
                                style: const TextStyle(color: AppColors.muted),
                              ),
                            ),
                            for (var i = 0; i < 7; i++)
                              Container(
                                width: 14,
                                height: 14,
                                margin: const EdgeInsetsDirectional.only(
                                  start: 5,
                                ),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: i < state.streakDays.clamp(0, 7)
                                      ? AppColors.green
                                      : AppColors.greenLight,
                                  border: Border.all(color: AppColors.border),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.greenDark,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'درس اليوم',
                      style: TextStyle(color: AppColors.white),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      lessonOfDay.titleAr,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${lessonOfDay.titleEn} • ${lessonOfDay.minutes} دقائق • ${lessonOfDay.practice.length} تمارين',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: AppColors.white),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.white,
                        foregroundColor: AppColors.greenDark,
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              GrammarLessonScreen(lesson: lessonOfDay),
                        ),
                      ),
                      child: const Text('ابدأ الدرس'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Approved design (home-words-design-mockup.png): compact
              // white card, no English word shown on the home screen.
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: AppColors.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CircleAvatar(
                            radius: 28,
                            backgroundColor: AppColors.greenLight,
                            child: Text(
                              'Aa',
                              style: TextStyle(
                                color: AppColors.green,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'تعلّم كلمات جديدة',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.greenDark,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'خمس كلمات جديدة مستنياك النهاردة، اسمعها واكتبها واحفظها في كلماتي',
                                  style: TextStyle(color: AppColors.muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Text(
                            'تقدّم اليوم',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const Spacer(),
                          Text(
                            '${dailyWords(null, 5, state.level).where((w) => state.savedWords.contains(w.en.toLowerCase())).length} / ${dailyWords(null, 5, state.level).length}',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              color: AppColors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: dailyWords(null, 5, state.level).isEmpty
                            ? 0
                            : dailyWords(null, 5, state.level)
                                      .where(
                                        (w) => state.savedWords.contains(
                                          w.en.toLowerCase(),
                                        ),
                                      )
                                      .length /
                                  dailyWords(null, 5, state.level).length,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                        backgroundColor: AppColors.greenLight,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DailyWordsHubScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('ابدأ تعلّم كلمات اليوم'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const MyWordsScreen(),
                          ),
                        ),
                        child: const Text('كلماتي الجديدة'),
                      ),
                    ],
                  ),
                ),
              ),
              if (lastGrammar != null || lastTopic != null) ...[
                const SizedBox(height: 16),
                const SectionTitle(title: 'استكمل من حيث توقفت'),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.play_circle,
                      color: AppColors.green,
                      size: 32,
                    ),
                    title: Text(
                      lastGrammar?.titleAr ?? lastTopic?.titleAr ?? '',
                    ),
                    subtitle: Text(
                      lastGrammar?.titleEn ?? lastTopic?.titleEn ?? '',
                    ),
                    trailing: const Icon(Icons.arrow_back_ios, size: 16),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => lastGrammar != null
                            ? GrammarLessonScreen(lesson: lastGrammar)
                            : TopicLessonScreen(topic: lastTopic!),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SectionTitle(
                title: 'الأقسام',
                actionLabel: 'عرض الكل',
                onAction: () => onGoToTab(1),
              ),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.55,
                children: [
                  _sectionCard(
                    context,
                    Icons.menu_book,
                    'القواعد',
                    'Grammar',
                    () => onGoToTab(1),
                  ),
                  _sectionCard(
                    context,
                    Icons.chat,
                    'العبارات',
                    'Phrases',
                    () => onGoToTab(2),
                  ),
                  _sectionCard(
                    context,
                    Icons.headphones,
                    'الاستماع',
                    'Listening',
                    () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ListeningScreen(),
                        ),
                      );
                    },
                  ),
                  _sectionCard(
                    context,
                    Icons.quiz,
                    'الاختبارات',
                    'Quizzes',
                    () => onGoToTab(3),
                  ),
                  _sectionCard(
                    context,
                    Icons.school,
                    'IELTS و TOEFL',
                    'Exams',
                    () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const ExamsScreen()),
                      );
                    },
                  ),
                  _sectionCard(
                    context,
                    Icons.favorite,
                    'المفضلة',
                    'Favorites',
                    () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const FavoritesScreen(),
                        ),
                      );
                    },
                  ),
                  _sectionCard(
                    context,
                    Icons.hearing,
                    'الإملاء',
                    'Dictation',
                    () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const DictationScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard(
    BuildContext context,
    IconData icon,
    String titleAr,
    String titleEn,
    VoidCallback onTap,
  ) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                backgroundColor: AppColors.greenLight,
                child: Icon(icon, color: AppColors.green),
              ),
              const SizedBox(height: 8),
              Text(
                titleAr,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(titleEn, style: const TextStyle(color: AppColors.muted)),
            ],
          ),
        ),
      ),
    );
  }
}
