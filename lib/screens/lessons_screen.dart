import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_bloc.dart';
import '../data/content_lessons.dart';
import '../models/models.dart';
import '../services/ads_service.dart';
import '../theme/app_theme.dart';
import '../widgets/celebration.dart';
import '../widgets/common.dart';
import '../widgets/ad_banner.dart';

/// Lessons matching Karim's approved design (lessons-design-mockup.png):
/// title + subtitle, search on top, grammar/topics tabs under the
/// search, clean cards with no level shown, and no A1/A2/B1/B2 filters.
class LessonsScreen extends StatefulWidget {
  final bool bannerActive;
  const LessonsScreen({super.key, this.bannerActive = true});

  @override
  State<LessonsScreen> createState() => _LessonsScreenState();
}

class _LessonsScreenState extends State<LessonsScreen> {
  int _tab = 0; // 0 grammar, 1 topics
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    final dark = state.darkMode;
    final total = _tab == 0 ? kGrammarLessons.length : kTopicLessons.length;
    final ids = _tab == 0
        ? kGrammarLessons.map((l) => l.id)
        : kTopicLessons.map((t) => t.id);
    final doneCount = ids.where(state.completedLessons.contains).length;

    return Scaffold(
      backgroundColor: dark ? AppColors.darkBg : AppColors.greenLight,
      body: PageWithBanner(
        active: widget.bannerActive,
        child: SafeArea(
          // 1.6.27 (Karim): the whole page scrolls together —
          // header is not fixed above the list anymore.
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Column(
                    children: [
                      const Text(
                        'الدروس',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.greenDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'اختر درسًا وابدأ التعلم خطوة بخطوة',
                        style: TextStyle(color: AppColors.muted),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        onChanged: (v) => setState(() => _query = v.trim()),
                        decoration: InputDecoration(
                          hintText: 'ابحث عن درس...',
                          isDense: true,
                          prefixIcon: const Icon(
                            Icons.search,
                            color: AppColors.green,
                            size: 22,
                          ),
                          filled: true,
                          fillColor: dark
                              ? AppColors.darkSurface
                              : AppColors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: const BorderSide(
                              color: AppColors.green,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: dark ? AppColors.darkSurface : AppColors.white,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            _tabButton(0, 'القواعد'),
                            _tabButton(1, 'دروس موضوعية'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text(
                            _tab == 0 ? 'دروس القواعد' : 'دروس موضوعية',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.greenLight,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              '$total درسًا',
                              style: const TextStyle(
                                color: AppColors.greenDark,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: total == 0 ? 0 : doneCount / total,
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(4),
                        backgroundColor: dark
                            ? AppColors.darkBorder
                            : const Color(0xFFCFE7D8),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          'أكملت $doneCount من $total درسًا',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
              _tab == 0 ? _grammarSliver() : _topicSliver(),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabButton(int value, String label) {
    final selected = _tab == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.green : Colors.transparent,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (selected) ...[
                const Icon(Icons.check, color: AppColors.white, size: 20),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: selected ? AppColors.white : AppColors.greenDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lessonCard({
    required String titleAr,
    required String subtitle,
    required bool done,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          radius: 26,
          backgroundColor: AppColors.greenLight,
          child: done
              ? const CircleAvatar(
                  radius: 19,
                  backgroundColor: AppColors.green,
                  child: Icon(Icons.check, color: AppColors.white, size: 22),
                )
              : Icon(icon, color: AppColors.green, size: 26),
        ),
        title: Text(
          titleAr,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          subtitle,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.right,
        ),
        trailing: const Directionality(
          textDirection: TextDirection.ltr,
          child: Icon(Icons.chevron_left, color: AppColors.muted),
        ),
        onTap: onTap,
      ),
    );
  }

  Widget _grammarSliver() {
    final state = context.watch<AppBloc>().state;
    final lessons = kGrammarLessons.where((l) {
      return _query.isEmpty ||
          l.titleAr.contains(_query) ||
          l.titleEn.toLowerCase().contains(_query.toLowerCase());
    }).toList();
    if (lessons.isEmpty) {
      return const SliverToBoxAdapter(
        child: EmptyState(
          icon: Icons.search_off,
          message: 'لا توجد دروس مطابقة لبحثك.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.separated(
        itemCount: lessons.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final lesson = lessons[i];
          return _lessonCard(
            titleAr: lesson.titleAr,
            subtitle: '${lesson.titleEn} • ${lesson.minutes} دقائق',
            done: state.completedLessons.contains(lesson.id),
            icon: Icons.menu_book_outlined,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => GrammarLessonScreen(lesson: lesson),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _topicSliver() {
    final state = context.watch<AppBloc>().state;
    final topics = kTopicLessons.where((t) {
      return _query.isEmpty ||
          t.titleAr.contains(_query) ||
          t.titleEn.toLowerCase().contains(_query.toLowerCase());
    }).toList();
    if (topics.isEmpty) {
      return const SliverToBoxAdapter(
        child: EmptyState(
          icon: Icons.search_off,
          message: 'لا توجد دروس مطابقة لبحثك.',
        ),
      );
    }
    const icons = [
      Icons.people,
      Icons.flight,
      Icons.work,
      Icons.school,
      Icons.shopping_cart,
      Icons.local_hospital,
    ];
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.separated(
        itemCount: topics.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final topic = topics[i];
          return _lessonCard(
            titleAr: topic.titleAr,
            subtitle:
                '${topic.titleEn} • ${topic.words.length} كلمات • ${topic.sentences.length} جمل',
            done: state.completedLessons.contains(topic.id),
            icon: icons[kTopicLessons.indexOf(topic) % icons.length],
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => TopicLessonScreen(topic: topic),
              ),
            ),
          );
        },
      ),
    );
  }
}

class GrammarLessonScreen extends StatefulWidget {
  final GrammarLesson lesson;
  const GrammarLessonScreen({super.key, required this.lesson});

  @override
  State<GrammarLessonScreen> createState() => _GrammarLessonScreenState();
}

class _GrammarLessonScreenState extends State<GrammarLessonScreen> {
  int _answered = 0;

  @override
  Widget build(BuildContext context) {
    final lesson = widget.lesson;
    final state = context.watch<AppBloc>().state;
    final done = state.completedLessons.contains(lesson.id);
    final favorite = state.favoriteLessons.contains(lesson.id);
    return Scaffold(
      appBar: AppBar(
        title: Text(lesson.titleAr),
        actions: [
          IconButton(
            tooltip: 'المفضلة',
            icon: Icon(
              favorite ? Icons.bookmark : Icons.bookmark_border,
              color: AppColors.green,
            ),
            onPressed: () =>
                context.read<AppBloc>().add(FavoriteLessonToggled(lesson.id)),
          ),
        ],
      ),
      body: PageWithBanner(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '${lesson.titleEn} • ${lesson.minutes} دقائق',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            Text(
              lesson.explanationAr,
              style: const TextStyle(fontSize: 16, height: 1.7),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.greenLight,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.lightbulb, color: AppColors.green),
                      SizedBox(width: 8),
                      Text(
                        'القاعدة',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.greenDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lesson.rule,
                    style: const TextStyle(color: AppColors.ink, height: 1.6),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionTitle(title: 'أمثلة'),
            const SizedBox(height: 8),
            for (final example in lesson.examples) ...[
              ExampleTile(example: example),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 8),
            PracticeSection(
              questions: lesson.practice,
              onProgress: (answered, total) =>
                  setState(() => _answered = answered),
            ),
            if (!done && _answered < lesson.practice.length) ...[
              Text(
                'حل كل أسئلة التدريب أولًا — باقي ${lesson.practice.length - _answered} ${lesson.practice.length - _answered == 1 ? 'سؤال' : 'أسئلة'}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 10),
            ],
            ElevatedButton.icon(
              onPressed: (done || _answered < lesson.practice.length)
                  ? null
                  : () {
                      context.read<AppBloc>().add(LessonOpened(lesson.id));
                      context.read<AppBloc>().add(LessonCompleted(lesson.id));
                      final appState = context.read<AppBloc>().state;
                      showCelebration(
                        context,
                        title: 'أكملت الدرس!',
                        message: encouragementFor(
                          appState.completedLessons.length,
                        ),
                        points: appState.points + 10,
                        streakDays: appState.streakDays,
                      );
                      AdsService.instance.maybeShowInterstitial(
                        isPro: context.read<AppBloc>().state.isPro,
                      );
                    },
              icon: const Icon(Icons.check_circle),
              label: Text(done ? 'تم إكمال الدرس' : 'أكملت الدرس'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class TopicLessonScreen extends StatefulWidget {
  final TopicLesson topic;
  const TopicLessonScreen({super.key, required this.topic});

  @override
  State<TopicLessonScreen> createState() => _TopicLessonScreenState();
}

class _TopicLessonScreenState extends State<TopicLessonScreen> {
  int _answered = 0;

  @override
  Widget build(BuildContext context) {
    final topic = widget.topic;
    final state = context.watch<AppBloc>().state;
    final done = state.completedLessons.contains(topic.id);
    final favorite = state.favoriteLessons.contains(topic.id);
    return Scaffold(
      appBar: AppBar(
        title: Text(topic.titleAr),
        actions: [
          IconButton(
            tooltip: 'المفضلة',
            icon: Icon(
              favorite ? Icons.bookmark : Icons.bookmark_border,
              color: AppColors.green,
            ),
            onPressed: () =>
                context.read<AppBloc>().add(FavoriteLessonToggled(topic.id)),
          ),
        ],
      ),
      body: PageWithBanner(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(topic.titleEn, style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 16),
            const SectionTitle(title: 'كلمات جديدة'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final word in topic.words)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            word.en,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.greenDark,
                            ),
                          ),
                          Text(word.ar),
                          Text(
                            word.pronunciation,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            const SectionTitle(title: 'جمل مفيدة'),
            const SizedBox(height: 8),
            for (final sentence in topic.sentences) ...[
              ExampleTile(example: sentence),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 8),
            const SectionTitle(title: 'حوار قصير'),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    for (final line in topic.dialogue)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 14,
                              backgroundColor: line.speaker == 'A'
                                  ? AppColors.green
                                  : AppColors.greenLight,
                              child: Text(
                                line.speaker,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: line.speaker == 'A'
                                      ? AppColors.white
                                      : AppColors.greenDark,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  EnglishText(
                                    line.en,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    line.ar,
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SpeakButton(text: line.en),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            PracticeSection(
              questions: topic.practice,
              onProgress: (answered, total) =>
                  setState(() => _answered = answered),
            ),
            if (!done && _answered < topic.practice.length) ...[
              Text(
                'حل كل أسئلة التدريب أولًا — باقي ${topic.practice.length - _answered} ${topic.practice.length - _answered == 1 ? 'سؤال' : 'أسئلة'}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 10),
            ],
            ElevatedButton.icon(
              onPressed: (done || _answered < topic.practice.length)
                  ? null
                  : () {
                      context.read<AppBloc>().add(LessonOpened(topic.id));
                      context.read<AppBloc>().add(LessonCompleted(topic.id));
                      final appState = context.read<AppBloc>().state;
                      showCelebration(
                        context,
                        title: 'أكملت الدرس!',
                        message: encouragementFor(
                          appState.completedLessons.length,
                        ),
                        points: appState.points + 10,
                        streakDays: appState.streakDays,
                      );
                      AdsService.instance.maybeShowInterstitial(
                        isPro: context.read<AppBloc>().state.isPro,
                      );
                    },
              icon: const Icon(Icons.check_circle),
              label: Text(done ? 'تم إكمال الدرس' : 'أكملت الدرس'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
