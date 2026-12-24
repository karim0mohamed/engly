import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/screens/lessons_screen.dart';
import 'package:english_learning_app/screens/phrases_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// 1.6.27 (Karim): lessons header was big and fixed; it must be
/// smaller and scroll away with the content. Same for phrases.
void main() {
  Widget wrap(Widget child) => MaterialApp(
        home: BlocProvider(create: (_) => AppBloc(), child: child),
      );

  testWidgets('lessons header scrolls with the list', (tester) async {
    tester.view.physicalSize = const Size(412, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(const LessonsScreen()));
    await tester.pump();
    expect(find.byType(CustomScrollView), findsOneWidget);
    final before = tester.getTopLeft(find.text('الدروس')).dy;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    final finder = find.text('الدروس');
    if (finder.evaluate().isNotEmpty) {
      expect(tester.getTopLeft(finder).dy, lessThan(before));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('phrases header scrolls with the list', (tester) async {
    tester.view.physicalSize = const Size(412, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(const PhrasesScreen()));
    await tester.pump();
    expect(find.byType(CustomScrollView), findsOneWidget);
    final before =
        tester.getTopLeft(find.byType(TextField).first).dy;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    final finder = find.byType(TextField);
    if (finder.evaluate().isNotEmpty) {
      expect(tester.getTopLeft(finder.first).dy, lessThan(before));
    }
    expect(tester.takeException(), isNull);
  });
}
