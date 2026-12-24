import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_bloc.dart';
import '../config/app_identity.dart';
import '../data/categories.dart';
import '../theme/app_theme.dart';
import 'auth_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  final _guestFormKey = GlobalKey<FormState>();
  final _guestNameController = TextEditingController();
  int _page = 0;
  String _level = 'beginner';
  String _goal = 'conversation';

  // 3 intro pages + level/goal + sign-in-or-guest choice.
  static const _pageCount = 5;

  static const _intro = [
    (
      Icons.menu_book,
      'قواعد مبسطة',
      'دروس قصيرة بالعربية مع أمثلة واضحة وتدريب فوري.',
    ),
    (
      Icons.volume_up,
      'نطق صوتي',
      'استمع لنطق كل عبارة ومثال بثلاث سرعات مختلفة.',
    ),
    (Icons.quiz, 'اختبارات وتقدم', 'اختبر نفسك وتابع تقدمك يومًا بعد يوم.'),
  ];

  @override
  void dispose() {
    _controller.dispose();
    _guestNameController.dispose();
    super.dispose();
  }

  void _complete({String? guestName}) {
    context.read<AppBloc>().add(
      OnboardingCompleted(_level, _goal, guestName: guestName),
    );
  }

  Future<void> _signIn() async {
    final signedIn = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'auth'),
        builder: (_) => const AuthScreen(),
      ),
    );
    if (!mounted) return;
    if (signedIn == true) {
      _complete();
    }
    // Otherwise stay on the choice page: the user can retry sign-in
    // or continue as guest with their name.
  }

  void _continueAsGuest() {
    if (!_guestFormKey.currentState!.validate()) return;
    _complete(guestName: _guestNameController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final isSignedIn = context.watch<AppBloc>().state.isSignedIn;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 24),
            const Icon(Icons.school, size: 56, color: AppColors.green),
            const SizedBox(height: 8),
            const Text(
              AppIdentity.name,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: AppColors.greenDark,
              ),
            ),
            const Text(
              'خطوة بخطوة نحو الإتقان',
              style: TextStyle(color: AppColors.muted),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final (icon, title, body) in _intro)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(28),
                            decoration: const BoxDecoration(
                              color: AppColors.greenLight,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(icon, size: 64, color: AppColors.green),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            body,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                  _choicesPage(),
                  _accountPage(isSignedIn),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pageCount; i++)
                  Container(
                    width: _page == i ? 24 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: _page == i ? AppColors.green : AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: _page < _pageCount - 1
                  ? ElevatedButton(
                      onPressed: () => _controller.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                      ),
                      child: const Text('التالي'),
                    )
                  : const SizedBox(height: 48),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choicesPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'ما مستواك الحالي؟',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final e in kLevels.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _level == e.key,
                  onSelected: (_) => setState(() => _level = e.key),
                ),
            ],
          ),
          const SizedBox(height: 28),
          const Text(
            'ما هدفك من التعلم؟',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final e in kGoals.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _goal == e.key,
                  onSelected: (_) => setState(() => _goal = e.key),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _accountPage(bool isSignedIn) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'كيف تريد أن تبدأ؟',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'سجّل دخولك ليُحفظ تقدمك على أي جهاز، أو تابع كضيف الآن وسجّل لاحقًا من حسابك.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 24),
          if (isSignedIn) ...[
            ElevatedButton(
              onPressed: () => _complete(),
              child: const Text('المتابعة بحسابي'),
            ),
          ] else ...[
            ElevatedButton(
              onPressed: _signIn,
              child: const Text('تسجيل الدخول'),
            ),
            const SizedBox(height: 18),
            const Row(
              children: [
                Expanded(child: Divider(color: AppColors.border)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('أو', style: TextStyle(color: AppColors.muted)),
                ),
                Expanded(child: Divider(color: AppColors.border)),
              ],
            ),
            const SizedBox(height: 18),
            Form(
              key: _guestFormKey,
              child: TextFormField(
                controller: _guestNameController,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _continueAsGuest(),
                decoration: const InputDecoration(
                  labelText: 'اسمك',
                  hintText: 'اكتب اسمك لنرحّب بك به',
                  prefixIcon: Icon(
                    Icons.person_outline,
                    color: AppColors.green,
                  ),
                ),
                validator: (value) {
                  final name = (value ?? '').trim();
                  if (name.isEmpty) return 'اكتب اسمك للمتابعة كضيف';
                  if (name.length < 2) return 'الاسم قصير جدًا';
                  return null;
                },
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: _continueAsGuest,
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.white,
                foregroundColor: AppColors.greenDark,
                side: const BorderSide(color: AppColors.green),
              ),
              child: const Text('المتابعة كضيف'),
            ),
          ],
        ],
      ),
    );
  }
}
