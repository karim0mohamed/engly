import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_bloc.dart';
import '../data/categories.dart';
import '../data/daily_words.dart';
import '../models/models.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';
import 'daily_words_screen.dart';
import 'profile_screen.dart';
import 'subscription_screen.dart';
import '../services/subscription_logic.dart';
import '../widgets/ad_banner.dart';

/// «كلماتي اليومية» hub (approved design): today's session, review of
/// saved words, word of the day, level progress, learning/saved counts,
/// and topics by level. Flat green/white, no gradient/blur. All counts
/// are real, from saved/learning words and topic content.
class DailyWordsHubScreen extends StatefulWidget {
  const DailyWordsHubScreen({super.key});

  @override
  State<DailyWordsHubScreen> createState() => _DailyWordsHubScreenState();
}

class _DailyWordsHubScreenState extends State<DailyWordsHubScreen> {
  int _reviewCount = 10;
  String? _topicLevel;

  static const _topicIcons = <String, IconData>{
    'topic01': Icons.people,
    'topic02': Icons.flight,
    'topic03': Icons.work,
    'topic04': Icons.menu_book,
    'topic05': Icons.shopping_cart,
    'topic06': Icons.medical_services,
    'topic07': Icons.fitness_center,
    'topic08': Icons.shopping_bag,
    'topic09': Icons.wb_sunny,
    'topic10': Icons.computer,
    'topic11': Icons.sports_soccer,
    'topic12': Icons.home,
  };

  void _openSession(List<WordItem> words, String title, String summary) {
    if (words.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            DailyWordsScreen(words: words, title: title, summaryTitle: summary),
      ),
    );
  }

  Future<void> _changeLevel(String current) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'اختر مستواك',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            for (final level in kWordLevels)
              ListTile(
                leading: Icon(
                  level == current ? Icons.check_circle : Icons.circle_outlined,
                  color: AppColors.green,
                ),
                title: Text(kLevels[level] ?? level),
                subtitle: Text('${wordsForLevel(level).length} كلمة'),
                onTap: () => Navigator.of(sheetContext).pop(level),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (chosen != null && chosen != current && mounted) {
      context.read<AppBloc>().add(LevelChanged(chosen));
      setState(() => _topicLevel = chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final level = normalizeWordLevel(state.level);
    final topicLevel = _topicLevel ?? level;
    final levelName = kLevels[level] ?? level;
    final today = dailyWords(null, 5, level);
    final wordDay = today.isEmpty ? null : today.first;
    final savedKeys = state.savedWords;
    final learningKeys = state.learningWords;
    // Review pool: every old word kept — saved plus still-learning.
    final reviewPool = <WordItem>[
      for (final key in {...savedKeys, ...learningKeys})
        if (wordByEn(key) != null) wordByEn(key)!,
    ];
    final levelWords = wordsForLevel(level);
    final levelDone = levelWords
        .where((w) => savedKeys.contains(w.en.toLowerCase()))
        .length;
    final nextLevel = switch (level) {
      'beginner' => 'المتوسط',
      'intermediate' => 'المتقدم',
      _ => null,
    };

    return Scaffold(
      backgroundColor: dark ? AppColors.darkBg : AppColors.greenLight,
      appBar: AppBar(
        backgroundColor: AppColors.greenDark,
        foregroundColor: AppColors.white,
        title: const Text(
          'كلماتي اليومية',
          style: TextStyle(color: AppColors.white, fontWeight: FontWeight.bold),
        ),
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: CircleAvatar(
            backgroundColor: AppColors.white,
            child: IconButton(
              tooltip: 'رجوع',
              icon: const Icon(Icons.arrow_forward, color: AppColors.greenDark),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: CircleAvatar(
              backgroundColor: AppColors.white,
              child: IconButton(
                tooltip: 'الإعدادات',
                icon: const Icon(Icons.tune, color: AppColors.greenDark),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
              ),
            ),
          ),
        ],
      ),
      body: PageWithBanner(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ---- جلسة اليوم ----
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.greenDark,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.track_changes,
                        color: AppColors.white,
                        size: 28,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'جلسة اليوم',
                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'كلمات جديدة من مستوى $levelName',
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _statBox('${today.length}', 'كلمات جديدة'),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _statBox('${state.streakDays}', 'أيام متتالية'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.white,
                      foregroundColor: AppColors.greenDark,
                      minimumSize: const Size.fromHeight(54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: today.isEmpty
                        ? null
                        : () => _openSession(
                            today,
                            'جلسة اليوم',
                            'أحسنت! خلصت كلمات اليوم',
                          ),
                    child: const Text(
                      'ابدأ',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ---- مراجعة الكلمات المحفوظة ----
            _card(
              dark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.refresh, color: AppColors.green, size: 26),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'مراجعة الكلمات المحفوظة',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.greenDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    reviewPool.isEmpty
                        ? 'لسه ما حفظتش كلمات. ابدأ جلسة اليوم وهتلاقي كلماتك هنا للمراجعة.'
                        : 'لديك ${reviewPool.length} كلمة للمراجعة. اختر عدد الكلمات التي تريد مراجعتها الآن، وتبقى البقية لوقت لاحق.${context.watch<AppBloc>().state.isPro ? '' : ' المراجعة المجانية حتى $kFreeReviewLimit كلمات في الجلسة، وبرو بلا حدود.'}',
                    style: const TextStyle(color: AppColors.muted, height: 1.5),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final count in [5, 10, 20, 30])
                        _countChip('$count', count, reviewPool.length),
                      _countChip(
                        'الكل (${reviewPool.length})',
                        reviewPool.length,
                        reviewPool.length,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: reviewPool.isEmpty
                        ? null
                        : () {
                            final isPro = context.read<AppBloc>().state.isPro;
                            final wanted = isPro
                                ? _reviewCount
                                : (_reviewCount > kFreeReviewLimit
                                      ? kFreeReviewLimit
                                      : _reviewCount);
                            final n = wanted < reviewPool.length
                                ? wanted
                                : reviewPool.length;
                            _openSession(
                              reviewPool.take(n).toList(),
                              'مراجعة الكلمات',
                              'أحسنت! خلصت المراجعة',
                            );
                          },
                    icon: const Icon(Icons.refresh),
                    label: const Text('ابدأ المراجعة'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ---- كلمة اليوم ----
            if (wordDay != null) ...[
              _card(
                dark,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.star,
                                color: AppColors.green,
                                size: 20,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'كلمة اليوم',
                                style: TextStyle(
                                  color: AppColors.green,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            wordDay.en,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.bold,
                              color: AppColors.greenDark,
                            ),
                          ),
                          Text(
                            wordDay.ar,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 17,
                            ),
                          ),
                        ],
                      ),
                    ),
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: AppColors.greenLight,
                      child: IconButton(
                        tooltip: 'اسمع كلمة اليوم',
                        icon: const Icon(
                          Icons.volume_up,
                          color: AppColors.greenDark,
                          size: 28,
                        ),
                        onPressed: () => TtsService.instance.speak(
                          wordDay.en,
                          speed: state.ttsSpeed,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // ---- مستواك ----
            _card(
              dark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.green,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.menu_book,
                          color: AppColors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'مستواك: $levelName',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.greenDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$levelDone من ${levelWords.length} كلمة',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: levelWords.isEmpty
                        ? 0
                        : levelDone / levelWords.length,
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(5),
                    backgroundColor: AppColors.greenLight,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          nextLevel == null
                              ? 'أنت في أعلى مستوى، كمّل للنهاية'
                              : 'عند إكماله تنتقل تلقائيًا إلى $nextLevel',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _changeLevel(level),
                        child: const Text('تغيير المستوى'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ---- أتعلّمها / محفوظة ----
            Row(
              children: [
                Expanded(
                  child: _countCard(
                    dark,
                    Icons.menu_book,
                    '${learningKeys.length}',
                    'أتعلّمها',
                    () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MyWordsScreen()),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _countCard(
                    dark,
                    Icons.check_circle,
                    '${savedKeys.length}',
                    'محفوظة',
                    () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MyWordsScreen()),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ---- المواضيع ----
            const Row(
              children: [
                Icon(Icons.grid_view, color: AppColors.green, size: 24),
                SizedBox(width: 8),
                Text(
                  'المواضيع',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.greenDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: dark ? AppColors.darkSurface : AppColors.greenLight,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Row(
                children: [
                  for (final lvl in kWordLevels)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _topicLevel = lvl),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: topicLevel == lvl
                                ? AppColors.green
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Text(
                            kLevels[lvl] ?? lvl,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: topicLevel == lvl
                                  ? AppColors.white
                                  : AppColors.greenDark,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'اختر أي موضوع وابدأ به مباشرة — تقدّمك في كل موضوع محفوظ',
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 12),
            for (final topic in topicsForLevel(topicLevel)) ...[
              _topicCard(dark, topic, savedKeys),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statBox(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(label, style: const TextStyle(color: AppColors.white)),
        ],
      ),
    );
  }

  Widget _card(bool dark, {required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSurface : AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dark ? AppColors.darkBorder : AppColors.border,
        ),
      ),
      child: child,
    );
  }

  Widget _countChip(String label, int value, int poolLength) {
    final isPro = context.watch<AppBloc>().state.isPro;
    // Free review is capped per session; Pro reviews without a cap.
    final locked = !isPro && value > kFreeReviewLimit;
    final selected = _reviewCount == value && !locked;
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          if (locked) ...[
            const SizedBox(width: 4),
            const Icon(Icons.lock, size: 14, color: AppColors.greenDark),
          ],
        ],
      ),
      selected: selected,
      selectedColor: AppColors.green,
      backgroundColor: AppColors.greenLight,
      labelStyle: TextStyle(
        fontWeight: FontWeight.bold,
        color: selected ? AppColors.white : AppColors.greenDark,
      ),
      side: BorderSide.none,
      onSelected: poolLength == 0
          ? null
          : (_) {
              if (locked) {
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const ProScreen()));
              } else {
                setState(() => _reviewCount = value);
              }
            },
    );
  }

  Widget _countCard(
    bool dark,
    IconData icon,
    String value,
    String label,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: _card(
        dark,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.green,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: AppColors.white, size: 28),
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.greenDark,
              ),
            ),
            Text(label, style: const TextStyle(color: AppColors.muted)),
          ],
        ),
      ),
    );
  }

  Widget _topicCard(bool dark, TopicLesson topic, Set<String> savedKeys) {
    final done = topic.words
        .where((w) => savedKeys.contains(w.en.toLowerCase()))
        .length;
    final total = topic.words.length;
    final complete = total > 0 && done >= total;
    return InkWell(
      onTap: () => _openSession(
        topic.words,
        topic.titleAr,
        'أحسنت! خلصت موضوع ${topic.titleAr}',
      ),
      borderRadius: BorderRadius.circular(20),
      child: _card(
        dark,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _topicIcons[topic.id] ?? Icons.menu_book,
                    color: AppColors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    topic.titleAr,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.greenDark,
                    ),
                  ),
                ),
                Text(
                  '$done / $total',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(width: 6),
                Icon(
                  complete ? Icons.check_circle : Icons.chevron_left,
                  color: AppColors.green,
                ),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
              backgroundColor: AppColors.greenLight,
            ),
          ],
        ),
      ),
    );
  }
}
