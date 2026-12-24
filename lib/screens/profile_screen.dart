import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_bloc.dart';
import '../config/app_identity.dart';
import '../config/update_config.dart';
import '../data/categories.dart';
import '../data/content_lessons.dart';
import '../data/content_phrases.dart';
import '../data/daily_words.dart';
import '../services/ads_service.dart';
import '../services/firebase_service.dart';
import '../services/support_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'auth_screen.dart';
import 'lessons_screen.dart';
import 'referral_screen.dart';
import 'phrases_screen.dart';
import 'subscription_screen.dart';
import '../widgets/ad_banner.dart';

/// Profile matching Karim's approved design (profile-design-mockup.png):
/// white header, avatar, name, one-line email, plan badge, one stats
/// row, compact info card, settings list — flat green/white, no
/// gradient or blur.
class ProfileScreen extends StatelessWidget {
  final bool bannerActive;
  const ProfileScreen({super.key, this.bannerActive = true});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    final completed = state.completedLessons.length;
    final dark = state.darkMode;
    final headerBg = dark ? AppColors.darkSurface : AppColors.white;
    final bodyBg = dark ? AppColors.darkBg : AppColors.greenLight;

    return Scaffold(
      backgroundColor: bodyBg,
      appBar: AppBar(
        backgroundColor: headerBg,
        title: const Text('حسابي'),
        actions: [
          IconButton(
            tooltip: 'الإعدادات',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: PageWithBanner(
        active: bannerActive,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              color: headerBg,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: Column(
                children: [
                  Stack(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.green, width: 3),
                        ),
                        child: CircleAvatar(
                          radius: 52,
                          backgroundColor: AppColors.greenLight,
                          foregroundImage: state.photoUrl == null
                              ? null
                              : NetworkImage(state.photoUrl!),
                          child: state.photoUrl == null
                              ? const Icon(
                                  Icons.person,
                                  size: 64,
                                  color: AppColors.greenDark,
                                )
                              : Text(
                                  (state.displayName ?? '؟').characters.first,
                                  style: const TextStyle(
                                    color: AppColors.greenDark,
                                    fontSize: 40,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                      if (state.isSignedIn)
                        const Positioned(
                          bottom: 2,
                          left: 2,
                          child: CircleAvatar(
                            radius: 13,
                            backgroundColor: AppColors.green,
                            child: Icon(
                              Icons.check,
                              size: 16,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    state.displayName ?? 'أهلًا بك',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    state.isSignedIn ? (state.userEmail ?? '') : 'وضع الضيف',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: state.isSignedIn
                        ? TextDirection.ltr
                        : TextDirection.rtl,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.greenLight,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.star,
                          size: 18,
                          color: AppColors.greenDark,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          state.isPro ? 'اشتراك Pro مفعّل' : 'الخطة المجانية',
                          style: const TextStyle(
                            color: AppColors.greenDark,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!state.isSignedIn) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'أنت تتصفح كضيف',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'سجّل الدخول لحفظ تقدمك ومفضلتك واشتراكك ومزامنتها على أي جهاز.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          settings: const RouteSettings(name: 'auth'),
                          builder: (_) => const AuthScreen(),
                        ),
                      ),
                      child: const Text('تسجيل الدخول / إنشاء حساب'),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Row(
                        children: [
                          _bigStat(
                            Icons.star,
                            const Color(0xFFF2A81D),
                            '${state.points}',
                            'نقطة',
                          ),
                          _statDivider(),
                          _bigStat(
                            Icons.local_fire_department,
                            const Color(0xFFF26D1D),
                            '${state.streakDays}',
                            'أيام متتالية',
                          ),
                          _statDivider(),
                          _bigStat(
                            Icons.check_box,
                            AppColors.green,
                            '$completed',
                            'درسًا منجزًا',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Column(
                      children: [
                        _infoRow(
                          Icons.school,
                          'المستوى',
                          kLevels[state.level] ?? state.level,
                        ),
                        const Divider(height: 1),
                        _infoRow(
                          Icons.flag,
                          'الهدف',
                          kGoals[state.goal] ?? state.goal,
                        ),
                        const Divider(height: 1),
                        _infoRow(
                          Icons.timer_outlined,
                          'الهدف اليومي',
                          '${state.dailyGoalMinutes} دقائق',
                        ),
                        if (state.dateOfBirth != null) ...[
                          const Divider(height: 1),
                          _infoRow(
                            Icons.cake_outlined,
                            'تاريخ الميلاد',
                            '${state.dateOfBirth!.day}/${state.dateOfBirth!.month}/${state.dateOfBirth!.year}',
                          ),
                        ],
                        if (state.isSignedIn) ...[
                          const Divider(height: 1),
                          _infoRow(
                            Icons.cloud_done_outlined,
                            'الحساب متصل',
                            state.isPro && state.subscriptionExpiresAt != null
                                ? 'Pro حتى ${state.subscriptionExpiresAt!.year}/${state.subscriptionExpiresAt!.month}/${state.subscriptionExpiresAt!.day}'
                                : 'تقدمك يُزامَن تلقائيًا',
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Column(
                      children: [
                        _menuTile(
                          context,
                          Icons.edit_outlined,
                          'تعديل بياناتي',
                          null,
                          () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const EditProfileScreen(),
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        _menuTile(
                          context,
                          Icons.translate,
                          'كلماتي الجديدة',
                          '${state.savedWords.length} كلمة محفوظة',
                          () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const MyWordsScreen(),
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        _menuTile(
                          context,
                          Icons.favorite,
                          'المفضلة',
                          '${state.favoriteLessons.length} درس • ${state.favoritePhrases.length} عبارة',
                          () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const FavoritesScreen(),
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        _menuTile(
                          context,
                          Icons.workspace_premium,
                          'اشتراك Pro',
                          state.isPro ? 'خطتك الحالية: Pro' : 'خطتك الحالية: مجانية — محتوى كامل مع إعلانات خفيفة',
                          () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => state.isPro
                                  ? const SubscriptionManagementScreen()
                                  : const ProScreen(),
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        _menuTile(
                          context,
                          Icons.card_giftcard_outlined,
                          'ادعُ أصدقاءك',
                          '3 أيام برو مجانًا لك ولصديقك عن كل دعوة ناجحة',
                          () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const ReferralScreen(),
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        _menuTile(
                          context,
                          Icons.chat_outlined,
                          'الدعم عبر واتساب',
                          null,
                          () async {
                            final error = await SupportService.instance
                                .openWhatsApp();
                            if (error != null && context.mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(content: Text(error)));
                            }
                          },
                        ),
                        const Divider(height: 1),
                        _menuTile(
                          context,
                          Icons.send_outlined,
                          'الدعم عبر تلجرام',
                          null,
                          () async {
                            final error = await SupportService.instance
                                .openTelegram();
                            if (error != null && context.mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(content: Text(error)));
                            }
                          },
                        ),
                        const Divider(height: 1),
                        _menuTile(
                          context,
                          Icons.settings_outlined,
                          'الإعدادات',
                          null,
                          () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SettingsScreen(),
                            ),
                          ),
                        ),
                        if (!state.isPro) ...[
                          const Divider(height: 1),
                          _menuTile(context, Icons.volunteer_activism_outlined, 'ادعم التطبيق', 'شاهد إعلانًا قصيرًا اختياريًا لدعم استمرار المحتوى المجاني', () async {
                            final earned = await AdsService.instance
                                .showRewarded(isPro: state.isPro);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    earned ? 'شكرًا لدعمك التطبيق!' : 'لا يوجد إعلان متاح الآن، حاول لاحقًا.',
                                  ),
                                ),
                              );
                            }
                          }),
                        ],
                        if (state.isSignedIn) ...[
                          const Divider(height: 1),
                          ListTile(
                            leading: _menuIcon(
                              Icons.logout,
                              AppColors.danger,
                              const Color(0xFFFDECEA),
                            ),
                            title: const Text(
                              'تسجيل الخروج',
                              style: TextStyle(color: AppColors.danger),
                            ),
                            onTap: () => _confirmSignOut(context),
                          ),
                        ],
                        const Divider(height: 1),
                        ListTile(
                          leading: _menuIcon(
                            Icons.delete_forever_outlined,
                            AppColors.danger,
                            const Color(0xFFFDECEA),
                          ),
                          title: Text(
                            state.isSignedIn
                                ? 'حذف الحساب نهائيًا'
                                : 'حذف بياناتي نهائيًا',
                            style: const TextStyle(color: AppColors.danger),
                          ),
                          subtitle: const Text(
                            'لا يمكن التراجع عن هذا الإجراء',
                          ),
                          onTap: () => _confirmDeleteAccount(context, state),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statDivider() =>
      Container(width: 1, height: 56, color: AppColors.border);

  Widget _bigStat(IconData icon, Color color, String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppColors.greenDark,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: AppColors.greenLight,
            child: Icon(icon, size: 18, color: AppColors.green),
          ),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuIcon(IconData icon, Color color, Color bg) {
    return CircleAvatar(
      radius: 19,
      backgroundColor: bg,
      child: Icon(icon, size: 20, color: color),
    );
  }

  Widget _menuTile(
    BuildContext context,
    IconData icon,
    String title,
    String? subtitle,
    VoidCallback onTap,
  ) {
    return ListTile(
      leading: _menuIcon(icon, AppColors.green, AppColors.greenLight),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: const Directionality(
        textDirection: TextDirection.ltr,
        child: Icon(Icons.chevron_left, color: AppColors.muted),
      ),
      onTap: onTap,
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تسجيل الخروج؟'),
        content: const Text(
          'تقدمك محفوظ في حسابك وسيرجع عند تسجيل الدخول مرة أخرى. سيُمسح من هذا الجهاز حتى لا يراه مستخدم آخر.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      context.read<AppBloc>().add(SignOutRequested());
    }
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    AppState state,
  ) async {
    final bloc = context.read<AppBloc>();
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeleteAccountDialog(isSignedIn: state.isSignedIn),
    );
    if (deleted == true) {
      // Wipe local data and return to the welcome flow.
      bloc.add(AccountDeleted());
      if (context.mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم الحذف نهائيًا. نتمنى رؤيتك مجددًا.'),
          ),
        );
      }
    }
  }
}

/// Permanent account deletion confirmation. Explicit about what is
/// deleted and that it cannot be undone; asks for the password (email
/// accounts) or a fresh Google sign-in (Google accounts) before
/// anything is deleted. Guests delete their local data only.
class DeleteAccountDialog extends StatefulWidget {
  final bool isSignedIn;

  const DeleteAccountDialog({super.key, required this.isSignedIn});

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _passwordController = TextEditingController();
  bool _busy = false;
  String? _error;

  bool get _needsPassword =>
      widget.isSignedIn && FirebaseService.instance.hasPasswordProvider;
  bool get _needsGoogle =>
      widget.isSignedIn &&
      !FirebaseService.instance.hasPasswordProvider &&
      FirebaseService.instance.hasGoogleProvider;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    if (!widget.isSignedIn) {
      // Guest: local wipe happens in the bloc after this returns true.
      if (mounted) Navigator.of(context).pop(true);
      return;
    }
    final result = await FirebaseService.instance.deleteAccount(
      password: _needsPassword ? _passwordController.text : null,
    );
    if (!mounted) return;
    if (result.success) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = result.errorAr ?? 'تعذّر حذف الحساب. حاول مرة أخرى.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = widget.isSignedIn;
    return AlertDialog(
      title: Text(signedIn ? 'حذف الحساب نهائيًا؟' : 'حذف بياناتي نهائيًا؟'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              signedIn
                  ? 'سيُحذف حسابك وكل بياناتك نهائيًا: تقدمك ودروسك المكتملة ومفضلتك وكلماتك المحفوظة ونتائج اختباراتك وبروفايلك، من الخادم ومن هذا الجهاز.'
                  : 'ستُحذف كل بياناتك على هذا الجهاز نهائيًا: تقدمك ومفضلتك وكلماتك المحفوظة وبروفايلك، وستعود لشاشة البداية.',
            ),
            const SizedBox(height: 8),
            const Text(
              'لا يمكن التراجع عن هذا الإجراء ولا استرجاع البيانات بعد الحذف.',
              style: TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (signedIn) ...[
              const SizedBox(height: 8),
              const Text(
                'حذف الحساب لا يلغي أي اشتراك مدفوع من متجر التطبيقات؛ ألغِ الاشتراك من المتجر أولًا إن وجد.',
                style: TextStyle(color: AppColors.muted),
              ),
            ],
            if (_needsPassword) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _passwordController,
                obscureText: true,
                enabled: !_busy,
                decoration: const InputDecoration(
                  labelText: 'كلمة المرور الحالية للتأكيد',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
            if (_needsGoogle) ...[
              const SizedBox(height: 14),
              const Text(
                'عند الضغط على «حذف نهائيًا» سيُطلب منك إعادة تسجيل الدخول بجوجل لتأكيد هويتك قبل الحذف.',
                style: TextStyle(color: AppColors.muted),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: AppColors.white,
            minimumSize: const Size(0, 48),
          ),
          onPressed:
              _busy || (_needsPassword && _passwordController.text.isEmpty)
              ? null
              : _delete,
          child: Text(_busy ? 'جارٍ الحذف…' : 'حذف نهائيًا'),
        ),
      ],
    );
  }
}

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    final grammar = kGrammarLessons
        .where((l) => state.favoriteLessons.contains(l.id))
        .toList();
    final topics = kTopicLessons
        .where((t) => state.favoriteLessons.contains(t.id))
        .toList();
    final phrases = kPhrases
        .where((p) => state.favoritePhrases.contains(p.id))
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('المفضلة')),
      body: PageWithBanner(
        child: grammar.isEmpty && topics.isEmpty && phrases.isEmpty
            ? const EmptyState(
                icon: Icons.favorite_border,
                message: 'لا توجد عناصر محفوظة بعد. احفظ دروسك وعباراتك المفضلة لمراجعتها بسرعة.',
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (grammar.isNotEmpty || topics.isNotEmpty) ...[
                    const SectionTitle(title: 'دروس محفوظة'),
                    const SizedBox(height: 8),
                    for (final lesson in grammar) ...[
                      Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.menu_book,
                            color: AppColors.green,
                          ),
                          title: Text(lesson.titleAr),
                          subtitle: Text(lesson.titleEn),
                          trailing: const Icon(Icons.arrow_back_ios, size: 16),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  GrammarLessonScreen(lesson: lesson),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    for (final topic in topics) ...[
                      Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.topic,
                            color: AppColors.green,
                          ),
                          title: Text(topic.titleAr),
                          subtitle: Text(topic.titleEn),
                          trailing: const Icon(Icons.arrow_back_ios, size: 16),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => TopicLessonScreen(topic: topic),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                  if (phrases.isNotEmpty) ...[
                    const SectionTitle(title: 'عبارات محفوظة'),
                    const SizedBox(height: 8),
                    for (final phrase in phrases) ...[
                      PhraseCard(phrase: phrase),
                      const SizedBox(height: 10),
                    ],
                  ],
                ],
              ),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(
                    Icons.notifications,
                    color: AppColors.green,
                  ),
                  title: const Text('التذكير اليومي بالمذاكرة'),
                  subtitle: const Text('سيُفعَّل عند إطلاق الإشعارات قريبًا'),
                  value: state.reminderEnabled,
                  activeThumbColor: AppColors.green,
                  onChanged: (v) =>
                      context.read<AppBloc>().add(ReminderChanged(v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionTitle(title: 'سرعة النطق'),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('بطيء')),
              ButtonSegment(value: 1, label: Text('متوسط')),
              ButtonSegment(value: 2, label: Text('سريع')),
            ],
            selected: {state.ttsSpeed},
            onSelectionChanged: (s) =>
                context.read<AppBloc>().add(TtsSpeedChanged(s.first)),
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: AppColors.green,
              selectedForegroundColor: AppColors.white,
              side: const BorderSide(color: AppColors.border),
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle(title: 'حجم الخط'),
          Slider(
            value: state.fontScale,
            min: 0.85,
            max: 1.3,
            divisions: 9,
            activeColor: AppColors.green,
            label: '${(state.fontScale * 100).round()}%',
            onChanged: (v) => context.read<AppBloc>().add(FontScaleChanged(v)),
          ),
          const SizedBox(height: 20),
          const SectionTitle(title: 'مستواك وهدفك'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in kLevels.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: state.level == entry.key,
                  selectedColor: AppColors.green,
                  labelStyle: TextStyle(
                    color: state.level == entry.key
                        ? AppColors.white
                        : AppColors.greenDark,
                  ),
                  onSelected: (_) =>
                      context.read<AppBloc>().add(LevelChanged(entry.key)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in kGoals.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: state.goal == entry.key,
                  selectedColor: AppColors.green,
                  labelStyle: TextStyle(
                    color: state.goal == entry.key
                        ? AppColors.white
                        : AppColors.greenDark,
                  ),
                  onSelected: (_) =>
                      context.read<AppBloc>().add(GoalChanged(entry.key)),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.workspace_premium,
                    color: AppColors.green,
                  ),
                  title: const Text('إدارة الاشتراك'),
                  subtitle: Text(
                    'الخطة الحالية: ${state.isPro ? 'Pro' : 'مجانية'}',
                  ),
                  trailing: const Icon(Icons.arrow_back_ios, size: 16),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const SubscriptionManagementScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.info_outline,
                    color: AppColors.green,
                  ),
                  title: const Text('عن التطبيق'),
                  subtitle: Text(
                    '${AppIdentity.name} • الإصدار ${UpdateConfig.currentVersionName}',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Edit profile: name, date of birth, level, goal and daily goal.
/// Works for Google, email and guest accounts; saving persists
/// locally and (when signed in) to Firestore users/{uid}.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  DateTime? _dateOfBirth;
  late String _level;
  late String _goal;
  late int _dailyGoalMinutes;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppBloc>().state;
    _nameController = TextEditingController(text: state.displayName ?? '');
    _dateOfBirth = state.dateOfBirth;
    _level = state.level;
    _goal = state.goal;
    _dailyGoalMinutes = state.dailyGoalMinutes;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(now.year - 100),
      lastDate: DateTime(now.year - 5, now.month, now.day),
      helpText: 'اختر تاريخ ميلادك',
    );
    if (picked != null && mounted) {
      setState(() => _dateOfBirth = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    context.read<AppBloc>().add(
      ProfileUpdated(
        name: _nameController.text.trim(),
        dateOfBirth: _dateOfBirth,
        level: _level,
        goal: _goal,
        dailyGoalMinutes: _dailyGoalMinutes,
      ),
    );
    // Give the bloc a moment to persist before closing.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تم حفظ بياناتك بنجاح')));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    return Scaffold(
      appBar: AppBar(title: const Text('تعديل البروفايل')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: CircleAvatar(
                radius: 44,
                backgroundColor: AppColors.greenLight,
                foregroundImage: state.photoUrl == null
                    ? null
                    : NetworkImage(state.photoUrl!),
                child: Text(
                  (state.displayName ?? '؟').characters.first,
                  style: const TextStyle(
                    color: AppColors.greenDark,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                state.isSignedIn
                    ? (state.userEmail ?? '')
                    : 'وضع الضيف — تُحفظ بياناتك على هذا الجهاز',
                textDirection: state.isSignedIn
                    ? TextDirection.ltr
                    : TextDirection.rtl,
                style: const TextStyle(color: AppColors.muted),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'الاسم',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (value) {
                final name = value?.trim() ?? '';
                if (name.length < 2) return 'اكتب اسمك (حرفان على الأقل)';
                return null;
              },
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cake_outlined, color: AppColors.green),
              title: const Text('تاريخ الميلاد'),
              subtitle: Text(
                _dateOfBirth == null
                    ? 'لم يُحدد بعد'
                    : '${_dateOfBirth!.day}/${_dateOfBirth!.month}/${_dateOfBirth!.year}',
              ),
              trailing: TextButton(
                onPressed: _pickDateOfBirth,
                child: const Text('اختيار'),
              ),
            ),
            const SizedBox(height: 16),
            const SectionTitle(title: 'المستوى'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final entry in kLevels.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _level == entry.key,
                    selectedColor: AppColors.green,
                    labelStyle: TextStyle(
                      color: _level == entry.key
                          ? AppColors.white
                          : AppColors.greenDark,
                    ),
                    onSelected: (_) => setState(() => _level = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const SectionTitle(title: 'الهدف'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final entry in kGoals.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _goal == entry.key,
                    selectedColor: AppColors.green,
                    labelStyle: TextStyle(
                      color: _goal == entry.key
                          ? AppColors.white
                          : AppColors.greenDark,
                    ),
                    onSelected: (_) => setState(() => _goal = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const SectionTitle(title: 'الهدف اليومي'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final minutes in [5, 10, 15, 20, 30])
                  ChoiceChip(
                    label: Text('$minutes دقيقة'),
                    selected: _dailyGoalMinutes == minutes,
                    selectedColor: AppColors.green,
                    labelStyle: TextStyle(
                      color: _dailyGoalMinutes == minutes
                          ? AppColors.white
                          : AppColors.greenDark,
                    ),
                    onSelected: (_) =>
                        setState(() => _dailyGoalMinutes = minutes),
                  ),
              ],
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save),
              label: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ البيانات'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Saved daily words ("كلماتي الجديدة"): review with pronunciation,
/// delete any word. Persisted locally and synced when signed in.
class MyWordsScreen extends StatelessWidget {
  const MyWordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    final words = [
      for (final en in state.savedWords)
        if (wordByEn(en) != null) wordByEn(en)!,
    ]..sort((a, b) => a.en.compareTo(b.en));
    return Scaffold(
      appBar: AppBar(title: const Text('كلماتي الجديدة')),
      body: PageWithBanner(
        child: words.isEmpty
            ? const EmptyState(
                icon: Icons.translate,
                message: 'لا توجد كلمات محفوظة بعد. احفظ كلمات اليوم من بطاقة «تعلّم كلمات جديدة» في الرئيسية.',
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: words.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final word = words[i];
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.greenLight,
                        child: Icon(Icons.translate, color: AppColors.green),
                      ),
                      title: EnglishText(
                        word.en,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                          color: AppColors.greenDark,
                        ),
                      ),
                      subtitle: Text('${word.ar} • ${word.pronunciation}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SpeakButton(text: word.en),
                          IconButton(
                            tooltip: 'حذف الكلمة',
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppColors.danger,
                            ),
                            onPressed: () => context.read<AppBloc>().add(
                              SavedWordToggled(word.en),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
