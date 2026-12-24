import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_bloc.dart';
import '../data/categories.dart';
import '../data/content_phrases.dart';
import '../models/models.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/ad_banner.dart';

class PhrasesScreen extends StatefulWidget {
  final bool bannerActive;
  const PhrasesScreen({super.key, this.bannerActive = true});

  @override
  State<PhrasesScreen> createState() => _PhrasesScreenState();
}

class _PhrasesScreenState extends State<PhrasesScreen> {
  String _category = 'greetings';
  String _query = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phrases = kPhrases.where((p) {
      final inCategory = _query.isNotEmpty || p.category == _category;
      final matches =
          _query.isEmpty ||
          p.en.toLowerCase().contains(_query.toLowerCase()) ||
          p.ar.contains(_query);
      return inCategory && matches;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('العبارات الشائعة')),
      body: PageWithBanner(
        active: widget.bannerActive,
        // 1.6.27: whole page scrolls together, header not fixed.
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: const InputDecoration(
                    hintText: 'ابحث في كل العبارات...',
                    prefixIcon: Icon(Icons.search, color: AppColors.green),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final e in kPhraseCategories.entries) ...[
                      ChoiceChip(
                        label: Text(e.value),
                        selected: _category == e.key && _query.isEmpty,
                        onSelected: (_) => setState(() {
                          _category = e.key;
                          _query = '';
                          _searchController.clear();
                        }),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            if (phrases.isEmpty)
              const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.search_off,
                  message: 'لا توجد عبارات مطابقة لبحثك.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverList.separated(
                  itemCount: phrases.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    return PhraseCard(phrase: phrases[i]);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class PhraseCard extends StatelessWidget {
  final Phrase phrase;
  const PhraseCard({super.key, required this.phrase});

  @override
  Widget build(BuildContext context) {
    final favorite = context.watch<AppBloc>().state.favoritePhrases.contains(
      phrase.id,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      EnglishText(
                        phrase.en,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.greenDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(phrase.ar, style: const TextStyle(fontSize: 15)),
                      Text(
                        phrase.pronunciation,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'المفضلة',
                  icon: Icon(
                    favorite ? Icons.favorite : Icons.favorite_border,
                    color: favorite ? AppColors.danger : AppColors.green,
                  ),
                  onPressed: () => context.read<AppBloc>().add(
                    FavoritePhraseToggled(phrase.id),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Wrap (not Row) so the speed buttons don't overflow on
            // narrow screens or with a large font scale.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _speedButton(context, 'بطيء', 0),
                _speedButton(context, 'متوسط', 1),
                _speedButton(context, 'سريع', 2),
                IconButton(
                  tooltip: 'نسخ العبارة',
                  icon: const Icon(Icons.copy, color: AppColors.green),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: phrase.en));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم نسخ العبارة.')),
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _speedButton(BuildContext context, String label, int speed) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      onPressed: () => TtsService.instance.speak(phrase.en, speed: speed),
      icon: const Icon(Icons.volume_up, size: 18),
      label: Text(label),
    );
  }
}
