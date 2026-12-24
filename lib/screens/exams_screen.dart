import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_bloc.dart';
import '../data/content_quiz.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'subscription_screen.dart';
import '../widgets/ad_banner.dart';

/// IELTS/TOEFL courses — Pro only. Non-subscribers see the full
/// course layout locked; tapping anything opens the Pro paywall.
/// Only a real Pro account (Firestore subscriptions) opens lessons.
/// Activation is by one-time code on the Pro page; no in-app payment.
class ExamsScreen extends StatefulWidget {
  const ExamsScreen({super.key});

  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamCourse {
  final String id;
  final String title;
  final String duration;
  final String score;
  final String result;
  final String validity;
  final List<(String, IconData, String)> sections;
  final List<String> lessons;
  const _ExamCourse({
    required this.id,
    required this.title,
    required this.duration,
    required this.score,
    required this.result,
    required this.validity,
    required this.sections,
    required this.lessons,
  });
}

const _ielts = _ExamCourse(
  id: 'ielts',
  title: 'IELTS',
  duration: 'ساعتان و45 دقيقة',
  score: 'من 0 إلى 9',
  result: 'خلال 3-5 أيام (كمبيوتر)',
  validity: 'سنتان',
  sections: [
    ('الاستماع', Icons.headphones, '4 تسجيلات • 40 سؤالًا'),
    ('القراءة', Icons.menu_book, '3 نصوص • 40 سؤالًا'),
    ('الكتابة', Icons.edit, 'مهمتان • 60 دقيقة'),
    ('المحادثة', Icons.record_voice_over, 'مقابلة • 11-14 دقيقة'),
  ],
  lessons: [
    'مقدمة IELTS وخطة المذاكرة',
    'الاستماع: فهم التسجيلات واللهجات',
    'الاستماع: أسئلة الخريطة والاختيار',
    'القراءة: القراءة السريعة والمسح',
    'القراءة: صح/خطأ/غير مذكور',
    'القراءة: مطابقة العناوين',
    'الكتابة: وصف الرسم البياني',
    'الكتابة: مقال الرأي',
    'الكتابة: ترابط الأفكار والمفردات الأكاديمية',
    'المحادثة: الجزء الأول والثاني',
    'المحادثة: المناقشة المتقدمة',
    'اختبار كامل بمؤقّت ومراجعة',
  ],
);

const _toefl = _ExamCourse(
  id: 'toefl',
  title: 'TOEFL iBT',
  duration: 'حوالي ساعتين',
  score: 'من 0 إلى 120',
  result: 'خلال 4-8 أيام',
  validity: 'سنتان',
  sections: [
    ('القراءة', Icons.menu_book, 'نصوص أكاديمية • 20 سؤالًا'),
    ('الاستماع', Icons.headphones, 'محاضرات وحوارات • 28 سؤالًا'),
    ('المحادثة', Icons.record_voice_over, '4 مهام'),
    ('الكتابة', Icons.edit, 'مهمتان'),
  ],
  lessons: [
    'مقدمة TOEFL iBT وخطة المذاكرة',
    'القراءة: المفردات الأكاديمية',
    'القراءة: الاستنتاج وملخص النص',
    'الاستماع: تدوين الملاحظات',
    'الاستماع: المحاضرات الجامعية',
    'المحادثة: المهمة المستقلة',
    'المحادثة: المهام المتكاملة',
    'الكتابة: المهمة المتكاملة',
    'الكتابة: المناقشة الأكاديمية',
    'استراتيجيات إدارة الوقت',
    'أخطاء شائعة وكيف تتجنبها',
    'اختبار كامل بمؤقّت ومراجعة',
  ],
);

class _ExamsScreenState extends State<ExamsScreen> {
  int _tab = 0; // 0 IELTS, 1 TOEFL

  _ExamCourse get _course => _tab == 0 ? _ielts : _toefl;

  void _openLesson(BuildContext context, int lesson, bool isPro) {
    if (!isPro) {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const PaywallScreen()));
      return;
    }
    final pool = kQuizQuestions
        .where((q) => q.level == 'B1' || q.level == 'B2')
        .toList();
    final start = ((lesson - 1) * 5) % pool.length;
    final questions = [
      for (var i = 0; i < 5; i++) pool[(start + i) % pool.length],
    ];
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text('${_course.title} — الدرس $lesson')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                _course.lessons[lesson - 1],
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.greenDark,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'تدريب الدرس: أجب عن الأسئلة التالية مع شرح فوري لكل إجابة.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              PracticeSection(questions: questions),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppBloc>().state;
    final isPro = state.isPro;
    final course = _course;
    return Scaffold(
      appBar: AppBar(title: const Text('IELTS و TOEFL')),
      body: PageWithBanner(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('IELTS')),
                ButtonSegment(value: 1, label: Text('TOEFL')),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: AppColors.green,
                selectedForegroundColor: AppColors.white,
                side: const BorderSide(color: AppColors.border),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.greenDark,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.workspace_premium,
                        color: AppColors.white,
                        size: 30,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'دورة ${course.title} الكاملة',
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (!isPro)
                        const Icon(Icons.lock, color: AppColors.white),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isPro
                        ? 'اشتراك Pro مفعّل — كل الدروس مفتوحة لك.'
                        : '12 درسًا خطوة بخطوة — ضمن اشتراك Pro فقط.',
                    style: const TextStyle(color: AppColors.white),
                  ),
                  const SizedBox(height: 14),
                  LinearProgressIndicator(
                    value: isPro ? 0 : 0,
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(5),
                    backgroundColor: AppColors.white,
                    color: AppColors.green,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isPro
                        ? 'تقدمك يبدأ من الدرس الأول'
                        : '0 من 12 درسًا — فعّل Pro للبدء',
                    style: const TextStyle(color: AppColors.white),
                  ),
                  if (!isPro) ...[
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.white,
                        foregroundColor: AppColors.greenDark,
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PaywallScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.workspace_premium),
                      label: const Text('اشترك في Pro'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _infoRow(Icons.timer, 'المدة', course.duration),
                    _infoRow(Icons.grade, 'الدرجة', course.score),
                    _infoRow(Icons.event_available, 'النتيجة', course.result),
                    _infoRow(Icons.verified, 'الصلاحية', course.validity),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const SectionTitle(title: 'أقسام الاختبار'),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.45,
              children: [
                for (final (name, icon, desc) in course.sections)
                  Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _openLesson(context, 1, isPro),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: AppColors.greenLight,
                                  child: Icon(icon, color: AppColors.green),
                                ),
                                const Spacer(),
                                if (!isPro)
                                  const Icon(
                                    Icons.lock,
                                    color: AppColors.muted,
                                    size: 18,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              desc,
                              style: const TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            const SectionTitle(title: 'مسار التعلم خطوة بخطوة'),
            const SizedBox(height: 10),
            for (var i = 0; i < course.lessons.length; i++) ...[
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isPro
                        ? AppColors.green
                        : AppColors.greenLight,
                    child: isPro
                        ? Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: AppColors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : const Icon(
                            Icons.lock,
                            color: AppColors.muted,
                            size: 18,
                          ),
                  ),
                  title: Text(
                    'الدرس ${i + 1}: ${course.lessons[i]}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    isPro ? 'مفتوح — اضغط للبدء' : 'ضمن اشتراك Pro',
                  ),
                  trailing: const Icon(Icons.arrow_back_ios, size: 16),
                  onTap: () => _openLesson(context, i + 1, isPro),
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (!isPro)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.greenLight,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.workspace_premium, color: AppColors.green),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'دورات IELTS وTOEFL كاملة ضمن اشتراك Pro، مع كل الدروس والتدريبات وبدون إعلانات.',
                        style: TextStyle(color: AppColors.ink),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: AppColors.green),
          const SizedBox(width: 10),
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
