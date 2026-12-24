import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/screens/home_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Karim's report: the home "Favorites" card went to the account tab.
/// It must open the Favorites screen directly.
void main() {
  testWidgets('home favorites card opens favorites screen', (tester) async {
    var wentToTab = -1;
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => AppBloc(),
        child: MaterialApp(
          home: HomeScreen(onGoToTab: (tab) => wentToTab = tab),
        ),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pump();
    }
    await tester.ensureVisible(find.text('Favorites'));
    await tester.pump();
    await tester.tap(find.text('Favorites'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(wentToTab, -1);
    expect(
      find.text(
        'لا توجد عناصر محفوظة بعد. احفظ دروسك وعباراتك المفضلة لمراجعتها بسرعة.',
      ),
      findsOneWidget,
    );
  });
}
