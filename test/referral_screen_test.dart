import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/screens/auth_screen.dart';
import 'package:english_learning_app/screens/referral_screen.dart';
import 'package:english_learning_app/services/firebase_service.dart';
import 'package:english_learning_app/services/local_store.dart';
import 'package:english_learning_app/services/referral_logic.dart';
import 'package:english_learning_app/theme/app_theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBloc extends AppBloc {
  _FakeBloc(this._state);
  final AppState _state;
  @override
  AppState get state => _state;
}

Widget _app(AppState state, Widget home) => BlocProvider<AppBloc>.value(
  value: _FakeBloc(state),
  child: MaterialApp(
    locale: const Locale('ar'),
    theme: buildAppTheme(dark: false, fontScale: 1),
    home: Directionality(textDirection: TextDirection.rtl, child: home),
  ),
);

ReferralOverview _overview({int successful = 2}) => ReferralOverview(
  code: 'K7X4-9P2M',
  successfulCount: successful,
  friends: [
    ReferralFriend(
      name: 'أحمد محمود',
      rewarded: true,
      createdAt: DateTime(2026, 12, 20),
    ),
    ReferralFriend(
      name: 'سارة علي',
      rewarded: true,
      createdAt: DateTime(2026, 12, 21),
    ),
    ReferralFriend(
      name: 'محمد حسن',
      rewarded: false,
      createdAt: DateTime(2026, 12, 22),
    ),
  ],
);

void main() {
  setUp(() {
    LocalStore.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('guest gets no referral features, only a sign-in prompt', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var loaderCalls = 0;
    await tester.pumpWidget(
      _app(
        const AppState(loaded: true, onboarded: true, guestName: 'ضيف'),
        ReferralScreen(
          loader: () async {
            loaderCalls++;
            return _overview();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('سجّل الدخول أولًا'), findsOneWidget);
    expect(find.text('K7X4-9P2M'), findsNothing);
    expect(find.text('شارك الدعوة مع أصدقائك'), findsNothing);
    expect(find.text('كود الإحالة بتاعك'), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(loaderCalls, 0);
  });

  testWidgets('signed-in page matches design: code, progress, friends, '
      'copy and share', (tester) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? copied;
    String? shared;
    await tester.pumpWidget(
      _app(
        const AppState(
          loaded: true,
          onboarded: true,
          userEmail: 'karim@example.com',
          accountName: 'كريم',
        ),
        ReferralScreen(
          loader: () async => _overview(),
          copyText: (text) async => copied = text,
          shareText: (text) async {
            shared = text;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ادعُ أصدقاءك'), findsOneWidget);
    expect(find.text('3 أيام برو مجانًا لك ولصديقك'), findsOneWidget);
    expect(find.text('K7X4-9P2M'), findsOneWidget);
    expect(find.text('دعوات ناجحة: 2 من 10'), findsOneWidget);
    expect(find.text('كسبت 6 أيام برو'), findsOneWidget);
    expect(find.textContaining('متبقي 8 دعوات'), findsOneWidget);

    await tester.ensureVisible(find.text('نسخ'));
    await tester.tap(find.text('نسخ'));
    await tester.pumpAndSettle();
    expect(copied, 'K7X4-9P2M');

    await tester.ensureVisible(find.text('شارك الدعوة مع أصدقائك'));
    await tester.tap(find.text('شارك الدعوة مع أصدقائك'));
    await tester.pumpAndSettle();
    expect(shared, contains('K7X4-9P2M'));

    await tester.scrollUntilVisible(find.text('أحمد محمود'), 300);
    expect(find.text('أحمد محمود'), findsOneWidget);
    expect(find.text('مكتملة'), findsNWidgets(2));
    expect(find.text('قيد الانتظار'), findsOneWidget);
    expect(
      find.textContaining('المكافأة تلقائية، من غير موافقة من الإدارة'),
      findsWidgets,
    );
    await tester.scrollUntilVisible(find.text('نظام آمن وعادل'), 300);
    expect(find.text('حساب جديد فقط'), findsOneWidget);
    expect(find.text('لا إحالة ذاتية'), findsOneWidget);
  });

  testWidgets('cap reached disables sharing', (tester) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        const AppState(
          loaded: true,
          onboarded: true,
          userEmail: 'karim@example.com',
        ),
        ReferralScreen(loader: () async => _overview(successful: 10)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('دعوات ناجحة: 10 من 10'), findsOneWidget);
    expect(find.text('كسبت 30 أيام برو'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('وصلت للحد الأقصى من الدعوات'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('invite field shows only in create-account form and only '
      'until consumed on this device', (tester) async {
    tester.view.physicalSize = const Size(1080, 2800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Widget auth(bool available) => MaterialApp(
      locale: const Locale('ar'),
      theme: buildAppTheme(dark: false, fontScale: 1),
      home: AuthScreen(
        key: ValueKey(available),
        referralFieldAvailable: available,
        authChanges: const Stream.empty(),
        isSignedIn: () => false,
      ),
    );

    // Available: hidden in sign-in mode, shown in sign-up mode.
    await tester.pumpWidget(auth(true));
    await tester.pumpAndSettle();
    expect(find.text('كود دعوة صديق (اختياري)'), findsNothing);
    await tester.tap(find.text('حساب جديد'));
    await tester.pumpAndSettle();
    expect(find.text('كود دعوة صديق (اختياري)'), findsOneWidget);

    // Consumed on this device: never shown again, even for sign-up.
    await tester.pumpWidget(auth(false));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حساب جديد'));
    await tester.pumpAndSettle();
    expect(find.text('كود دعوة صديق (اختياري)'), findsNothing);
  });

  testWidgets('sign-up passes the invite code and burns the device field', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? sentCode;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        theme: buildAppTheme(dark: false, fontScale: 1),
        home: AuthScreen(
          referralFieldAvailable: true,
          signUp:
              (email, password, {fullName, dateOfBirth, referralCode}) async {
                sentCode = referralCode;
                return const AuthResult(
                  success: true,
                  needsEmailConfirmation: true,
                  referralNoteAr: 'اتسجلت دعوتك!',
                );
              },
          authChanges: const Stream.empty(),
          isSignedIn: () => false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('حساب جديد'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'الاسم الكامل'),
      'سارة محمد',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'البريد الإلكتروني'),
      'sara@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'كلمة المرور'),
      'pass1234',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'تأكيد كلمة المرور'),
      'pass1234',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'كود دعوة صديق (اختياري)'),
      'K7X4-9P2M',
    );
    await tester.ensureVisible(find.text('اختر تاريخ ميلادك').first);
    await tester.tap(find.text('اختر تاريخ ميلادك').first);
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(DatePickerDialog),
            matching: find.byType(TextButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('إنشاء الحساب'));
    await tester.tap(find.text('إنشاء الحساب'));
    await tester.pumpAndSettle();
    expect(sentCode, 'K7X4-9P2M');
    await tester.scrollUntilVisible(
      find.textContaining('اتسجلت دعوتك'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('اتسجلت دعوتك'), findsOneWidget);
    // The one appearance on this device is burned after sign-up
    // (fire-and-forget write; let its storage timeout elapse).
    await tester.pump(const Duration(seconds: 4));
    expect(await ReferralDeviceGate.fieldAvailable(), isFalse);
  });
}
