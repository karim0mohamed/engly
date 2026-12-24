import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/app_bloc.dart';
import '../services/firebase_service.dart';
import '../services/referral_logic.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import 'auth_screen.dart';
import '../widgets/ad_banner.dart';

/// Friend referrals, matching Karim's approved design
/// (referral-design.png): dark-green header with the 3-days gift
/// card, how-it-works steps, personal code with copy, share button,
/// progress X of 10 with days earned, friends and their states, and
/// the security conditions. Flat green/white, no gradient or blur.
///
/// Guest mode gets none of this: no code, no sharing, no entry —
/// only a sign-in prompt (Karim's rule).
class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key, this.loader, this.shareText, this.copyText});

  /// Injectable for tests; defaults to the real Firebase service.
  final Future<ReferralOverview?> Function()? loader;
  final Future<bool> Function(String text)? shareText;
  final Future<void> Function(String text)? copyText;

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  ReferralOverview? _overview;
  bool _loading = true;
  bool _failed = false;
  bool _wasSignedIn = false;

  @override
  void initState() {
    super.initState();
    // Guests get no referral features at all: do not even load.
    _wasSignedIn = context.read<AppBloc>().state.isSignedIn;
    if (_wasSignedIn) {
      _load();
    } else {
      _loading = false;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signedIn = context.read<AppBloc>().state.isSignedIn;
    if (signedIn && !_wasSignedIn && _overview == null && !_loading) {
      // Returned from the sign-in prompt with an account: load now.
      _load();
    }
    _wasSignedIn = signedIn;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final loader =
        widget.loader ?? FirebaseService.instance.fetchReferralOverview;
    ReferralOverview? overview;
    try {
      overview = await loader();
    } catch (_) {
      overview = null;
    }
    if (!mounted) return;
    setState(() {
      _overview = overview;
      _loading = false;
      _failed = overview == null;
    });
  }

  Future<void> _copyCode(String code) async {
    final copy =
        widget.copyText ??
        (String text) => Clipboard.setData(ClipboardData(text: text));
    await copy(code);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('اتنسخ كود الدعوة')));
  }

  Future<void> _share(String code) async {
    final text = referralShareTextAr(code);
    final share = widget.shareText ?? ShareService.instance.shareText;
    final shared = await share(text);
    if (shared || !mounted) return;
    // No share target handled it: copy instead and say so honestly.
    await _copyCode(text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تعذّر فتح المشاركة، فنسخنا نص الدعوة عشان تلصقه بنفسك'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    final dark = state.darkMode;
    final bodyBg = dark ? AppColors.darkBg : AppColors.greenLight;

    if (!state.isSignedIn) {
      return Scaffold(
        backgroundColor: bodyBg,
        appBar: AppBar(title: const Text('ادعُ أصدقاءك')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.card_giftcard, size: 64, color: AppColors.green),
              const SizedBox(height: 16),
              const Text(
                'سجّل الدخول أولًا',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'إحالة الأصدقاء متاحة للحسابات المسجلة فقط، عشان كودك ومكافآتك ترتبط بحسابك. سجّل الدخول وهتلاقي كودك الشخصي هنا.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 20),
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
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bodyBg,
      body: PageWithBanner(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _failed || _overview == null
            ? Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.cloud_off_outlined,
                      size: 56,
                      color: AppColors.green,
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'تعذّر تحميل بيانات الدعوات. تحقق من الإنترنت وحاول مرة أخرى.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: _load,
                      child: const Text('إعادة المحاولة'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('رجوع'),
                    ),
                  ],
                ),
              )
            : _content(context, _overview!, dark),
      ),
    );
  }

  Widget _content(BuildContext context, ReferralOverview overview, bool dark) {
    final progress = overview.progress;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Container(
          color: AppColors.greenDark,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.white,
                      child: IconButton(
                        tooltip: 'رجوع',
                        icon: const Icon(
                          Icons.chevron_right,
                          color: AppColors.greenDark,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ادعُ أصدقاءك',
                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'تعلّموا الإنجليزية معًا واكسبوا برو مجانًا',
                            style: TextStyle(color: AppColors.white),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '3 أيام برو مجانًا لك ولصديقك',
                              style: TextStyle(
                                color: AppColors.greenDark,
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'عن كل صديق جديد يؤكد إيميله • حتى 10 أصدقاء',
                              style: TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 12),
                      Icon(
                        Icons.card_giftcard,
                        size: 52,
                        color: AppColors.green,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'إزاي تكسب المكافأة؟',
                        style: TextStyle(
                          color: AppColors.greenDark,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _step(1, 'شارك كودك مع صديقك'),
                      _step(2, 'صديقك ينشئ حسابًا جديدًا ويؤكد إيميله'),
                      _step(
                        3,
                        'أول ما يسجّل الدخول بعد التأكيد، توصلكم 3 أيام برو تلقائيًا — من غير موافقة من الإدارة',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'كود الإحالة بتاعك',
                        style: TextStyle(
                          color: AppColors.greenDark,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: dark ? AppColors.darkBg : AppColors.greenLight,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                overview.code,
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(
                                  color: AppColors.greenDark,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                            ElevatedButton(
                              onPressed: () => _copyCode(overview.code),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(76, 44),
                              ),
                              child: const Text('نسخ'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'كل صديق يستخدم الكود مرة واحدة فقط عند إنشاء حسابه',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: progress.capReached
                    ? null
                    : () => _share(overview.code),
                icon: const Icon(Icons.share_outlined),
                label: Text(
                  progress.capReached
                      ? 'وصلت للحد الأقصى من الدعوات'
                      : 'شارك الدعوة مع أصدقائك',
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'تقدم دعواتك',
                        style: TextStyle(
                          color: AppColors.greenDark,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'دعوات ناجحة: ${progress.successful} من $kReferralMaxInvites',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'كسبت ${progress.daysEarned} أيام برو',
                            style: const TextStyle(
                              color: AppColors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: progress.fraction,
                        minHeight: 12,
                        borderRadius: BorderRadius.circular(6),
                        backgroundColor: AppColors.greenLight,
                        color: AppColors.green,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        progress.capReached
                            ? 'أكملت الحد الأقصى: 10 دعوات ناجحة (30 يومًا)'
                            : 'متبقي ${progress.remainingInvites} دعوات • حتى ${progress.remainingDays} يومًا إضافيًا',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'أصدقاء انضموا بدعوتك',
                        style: TextStyle(
                          color: AppColors.greenDark,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (overview.friends.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            'لسه ما حدش انضم بدعوتك. شارك كودك مع أول صديق!',
                            style: TextStyle(color: AppColors.muted),
                          ),
                        )
                      else
                        for (var i = 0; i < overview.friends.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          _friendTile(overview.friends[i]),
                        ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            color: AppColors.green,
                            size: 28,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'نظام آمن وعادل',
                            style: TextStyle(
                              color: AppColors.greenDark,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Row(
                        children: [
                          Expanded(child: _Condition('حساب جديد فقط')),
                          Expanded(child: _Condition('تأكيد الإيميل')),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Row(
                        children: [
                          Expanded(child: _Condition('مرة واحدة لكل صديق')),
                          Expanded(child: _Condition('لا إحالة ذاتية')),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'تُضاف المكافأة تلقائيًا بعد تأكيد الإيميل وتسجيل الدخول، من غير موافقة يدوية • الحد الأقصى 10 دعوات ناجحة (30 يومًا)',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
    );
  }

  Widget _step(int number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.green,
            child: Text(
              '$number',
              style: const TextStyle(
                color: AppColors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _friendTile(ReferralFriend friend) {
    final initial = friend.name.trim().isEmpty
        ? '؟'
        : friend.name.trim().characters.first;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: AppColors.greenLight,
        child: Text(
          initial,
          style: const TextStyle(
            color: AppColors.greenDark,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      title: Text(
        friend.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(referralFriendStatusAr(friend.rewarded)),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.greenLight,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              friend.rewarded ? Icons.circle : Icons.circle_outlined,
              size: 11,
              color: AppColors.green,
            ),
            const SizedBox(width: 5),
            Text(
              referralFriendChipAr(friend.rewarded),
              style: const TextStyle(
                color: AppColors.greenDark,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Condition extends StatelessWidget {
  final String text;
  const _Condition(this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.check_circle_outline,
          size: 19,
          color: AppColors.green,
        ),
        const SizedBox(width: 6),
        Expanded(child: Text(text)),
      ],
    );
  }
}
