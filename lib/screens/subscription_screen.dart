import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_bloc.dart';
import '../services/firebase_service.dart';
import '../services/local_store.dart';
import '../services/subscription_logic.dart';
import '../theme/app_theme.dart';
import 'auth_screen.dart';

/// Pro subscription by one-time activation code — Karim's approved
/// designs (subscription-design-1.png / subscription-management-design-2.png).
/// No Google Play billing and no card payment inside the app: the user
/// gets a code from support outside this page and activates it here.
/// Flat green/white, no gradient or blur.
class ProScreen extends StatelessWidget {
  const ProScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    return Scaffold(
      backgroundColor: state.darkMode ? AppColors.darkBg : AppColors.greenLight,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const _Header(
            title: 'اشتراك برو',
            subtitle: 'كل مزايا برو في مكان واحد',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 28, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _card(
                  state.darkMode,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'مزايا برو',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppColors.greenDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < kProBenefitsAr.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle,
                                color: AppColors.green,
                                size: 26,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  kProBenefitsAr[i],
                                  style: const TextStyle(fontSize: 17),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (state.isPro)
                  _card(
                    state.darkMode,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'اشتراك برو مفعّل عندك',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: AppColors.greenDark,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          state.subscriptionExpiresAt == null
                              ? packageLabelAr(state.subscriptionPackage)
                              : '${packageLabelAr(state.subscriptionPackage)} • متبقي ${daysRemaining(state.subscriptionExpiresAt)} يوم',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const SubscriptionManagementScreen(),
                            ),
                          ),
                          child: const Text('إدارة الاشتراك'),
                        ),
                      ],
                    ),
                  )
                else
                  _CodeEntryCard(
                    dark: state.darkMode,
                    title: 'عندك كود تفعيل؟',
                    hint: 'أدخل كود التفعيل',
                    buttonLabel: 'تفعيل الباقة',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Backwards-compatible name used by exams/profile entry points.
typedef PaywallScreen = ProScreen;

/// Subscription management: status, dates, days left, renewal by a new
/// code (extends from current expiry), expiry notice and history.
class SubscriptionManagementScreen extends StatelessWidget {
  const SubscriptionManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    final dark = state.darkMode;
    final expires = state.subscriptionExpiresAt;
    final remaining = daysRemaining(expires);
    final started = state.subscriptionStartedAt;
    final totalDays = (started != null && expires != null)
        ? expires.difference(started).inDays
        : 0;
    final progress = totalDays > 0
        ? (remaining / totalDays).clamp(0.0, 1.0)
        : (state.isPro ? 1.0 : 0.0);

    return Scaffold(
      backgroundColor: dark ? AppColors.darkBg : AppColors.greenLight,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const _Header(
            title: 'إدارة الاشتراك',
            subtitle: 'حالة باقتك وتجديدها',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 28, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.greenDark,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            state.isPro
                                ? Icons.check_circle
                                : Icons.star_outline,
                            color: AppColors.white,
                            size: 30,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              state.isPro ? 'برو مفعّل' : 'الخطة المجانية',
                              style: const TextStyle(
                                color: AppColors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (state.isPro && expires != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.green,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'متبقي $remaining يوم',
                                style: const TextStyle(
                                  color: AppColors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        state.isPro
                            ? packageLabelAr(state.subscriptionPackage)
                            : 'فعّل كود برو لفتح كل المزايا',
                        style: const TextStyle(color: AppColors.white),
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 10,
                          backgroundColor: AppColors.green,
                          valueColor: const AlwaysStoppedAnimation(
                            AppColors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _card(
                  dark,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'تفاصيل الاشتراك',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.greenDark,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _detailRow('تاريخ البدء', _dateAr(started)),
                      const Divider(height: 1),
                      _detailRow('تاريخ الانتهاء', _dateAr(expires)),
                      const Divider(height: 1),
                      _detailRow(
                        'الأيام المتبقية',
                        state.isPro ? '$remaining يوم' : '—',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _CodeEntryCard(
                  dark: dark,
                  title: 'تجديد الاشتراك',
                  subtitle: 'عندك كود تجديد؟ اكتبه هنا وهيتضاف لاشتراكك',
                  hint: 'أدخل كود التجديد',
                  buttonLabel: 'تفعيل كود التجديد',
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: dark ? AppColors.darkSurface : AppColors.greenLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    isExpiringSoon(expires)
                        ? 'اشتراكك قرب ينتهي: متبقي $remaining يوم. جدّد بكود جديد عشان مزايا برو ما تقفش.'
                        : 'هننبهك قبل انتهاء اشتراكك بـ 7 أيام',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.greenDark,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'سجل التفعيلات',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                _card(
                  dark,
                  child: state.subscriptionHistory.isEmpty
                      ? const Text(
                          'لسه ما فعّلتش أي باقة. أول تفعيل هيظهر هنا.',
                          style: TextStyle(color: AppColors.muted),
                        )
                      : Column(
                          children: [
                            for (
                              var i = 0;
                              i < state.subscriptionHistory.length;
                              i++
                            ) ...[
                              if (i > 0) const Divider(height: 1),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      state.subscriptionHistory[i].isCurrent
                                          ? Icons.check_circle
                                          : Icons.radio_button_unchecked,
                                      color: AppColors.green,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            packageLabelAr(
                                              state
                                                  .subscriptionHistory[i]
                                                  .package,
                                            ),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                          Text(
                                            _dateAr(
                                              state
                                                  .subscriptionHistory[i]
                                                  .activatedAt,
                                            ),
                                            style: const TextStyle(
                                              color: AppColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      state.subscriptionHistory[i].isCurrent
                                          ? 'مفعّلة'
                                          : 'منتهية',
                                      style: TextStyle(
                                        color:
                                            state
                                                .subscriptionHistory[i]
                                                .isCurrent
                                            ? AppColors.green
                                            : AppColors.muted,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String title;
  final String subtitle;
  const _Header({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          color: AppColors.greenDark,
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.of(context).padding.top + 14,
            16,
            44,
          ),
          child: Column(
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(color: AppColors.white, fontSize: 16),
              ),
            ],
          ),
        ),
        PositionedDirectional(
          start: 16,
          top: MediaQuery.of(context).padding.top + 14,
          child: Material(
            color: AppColors.white,
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: 'رجوع',
              icon: const Icon(
                Icons.arrow_forward_ios,
                color: AppColors.greenDark,
              ),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: -24,
          child: Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.green,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.white, width: 3),
              ),
              child: const Icon(Icons.star, color: AppColors.white, size: 30),
            ),
          ),
        ),
      ],
    );
  }
}

Widget _card(bool dark, {required Widget child}) {
  return Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: dark ? AppColors.darkSurface : AppColors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: dark ? AppColors.darkBorder : AppColors.border),
    ),
    child: child,
  );
}

String _dateAr(DateTime? date) {
  if (date == null) return '—';
  const months = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

/// Code entry with an escalating local attempt limit: 5 wrong-code
/// attempts lock further tries on this device for 15 minutes, then
/// 1 hour, 6 hours, 24 hours on repeat lockouts. Only wrong/used/
/// expired codes count; network failures do not. The code itself is
/// verified server-side and works exactly once, bound to the account.
class _CodeEntryCard extends StatefulWidget {
  final bool dark;
  final String title;
  final String? subtitle;
  final String hint;
  final String buttonLabel;

  const _CodeEntryCard({
    required this.dark,
    required this.title,
    this.subtitle,
    required this.hint,
    required this.buttonLabel,
  });

  @override
  State<_CodeEntryCard> createState() => _CodeEntryCardState();
}

class _CodeEntryCardState extends State<_CodeEntryCard> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<int> _lockMinutesLeft() async {
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    return RedeemAttemptLimiter.lockMinutesLeft(
      prefs.getInt('redeemLockUntilMs') ?? 0,
      DateTime.now(),
    );
  }

  /// Records a wrong/used/expired code. Returns lock minutes when
  /// this failure triggered a lockout, else 0. Lockout count is
  /// persisted so repeat lockouts escalate; success resets both.
  Future<int> _recordFailure() async {
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    final attempts = (prefs.getInt('redeemAttempts') ?? 0) + 1;
    if (attempts >= RedeemAttemptLimiter.maxFailures) {
      final lockouts = (prefs.getInt('redeemLockouts') ?? 0) + 1;
      final lock = RedeemAttemptLimiter.lockFor(lockouts);
      await prefs.setInt('redeemAttempts', 0);
      await prefs.setInt('redeemLockouts', lockouts);
      await prefs.setInt(
        'redeemLockUntilMs',
        DateTime.now().add(lock).millisecondsSinceEpoch,
      );
      return lock.inMinutes;
    }
    await prefs.setInt('redeemAttempts', attempts);
    return 0;
  }

  Future<void> _submit() async {
    if (_busy) return; // double tap / keyboard submit race
    final code = _controller.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'اكتب كود التفعيل الأول.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    final lock = await _lockMinutesLeft();
    if (!mounted) return;
    if (lock > 0) {
      setState(() {
        _busy = false;
        _error = 'محاولات كتير غلط. استنى $lock دقيقة وحاول مرة أخرى.';
      });
      return;
    }
    final result = await FirebaseService.instance.redeemActivationCode(code);
    if (!mounted) return;
    if (result.success && result.subscription != null) {
      final prefs = LocalStore.instance;
      await prefs.ensureLoaded();
      await prefs.setInt('redeemAttempts', 0);
      await prefs.setInt('redeemLockouts', 0);
      await prefs.setInt('redeemLockUntilMs', 0);
      if (!mounted) return;
      context.read<AppBloc>().add(SubscriptionUpdated(result.subscription!));
      _controller.clear();
      setState(() {
        _busy = false;
        _success =
            'تم تفعيل ${packageLabelAr(result.subscription!.package)} بنجاح. استمتع بمزايا برو!';
      });
    } else {
      var message = result.errorAr ?? 'تعذّر تفعيل الكود. حاول مرة أخرى.';
      if (result.failureKind == RedeemFailureKind.invalidCode) {
        final lockMinutes = await _recordFailure();
        if (lockMinutes > 0) {
          message =
              '$message\nمحاولات كتير غلط، التفعيل مقفول على الجهاز ده $lockMinutes دقيقة.';
        }
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    return _card(
      widget.dark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.title,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: AppColors.greenDark,
            ),
          ),
          if (widget.subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              widget.subtitle!,
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
          const SizedBox(height: 14),
          if (!state.isSignedIn) ...[
            const Text(
              'سجّل الدخول الأول عشان الباقة ترتبط بحسابك وتفضل معاك على أي جهاز.',
              style: TextStyle(color: AppColors.muted, height: 1.5),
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
          ] else ...[
            TextField(
              controller: _controller,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                hintText: widget.hint,
                filled: true,
                fillColor: widget.dark
                    ? AppColors.darkBg
                    : AppColors.greenLight,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.green),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.green),
                ),
              ),
              onSubmitted: (_) => _busy ? null : _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.danger, height: 1.5),
              ),
            ],
            if (_success != null) ...[
              const SizedBox(height: 10),
              Text(
                _success!,
                style: const TextStyle(
                  color: AppColors.green,
                  fontWeight: FontWeight.bold,
                  height: 1.5,
                ),
              ),
            ],
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _busy ? null : _submit,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: AppColors.green,
                foregroundColor: AppColors.white,
              ),
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.white,
                      ),
                    )
                  : Text(
                      widget.buttonLabel,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'الكود صالح لمرة واحدة ويرتبط بحسابك فقط',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
