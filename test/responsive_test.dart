import 'package:english_learning_app/screens/listening_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Responsive coverage (Karim, 1.6.17): small phones, tablets
/// and large system font must not overflow or clip content.
void main() {
  for (final size in const [
    Size(320, 640), // small phone
    Size(360, 800), // common phone
    Size(800, 1280), // tablet
  ]) {
    testWidgets('listening fits ${size.width}x${size.height}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: ListeningScreen()));
      await tester.pump();
      expect(find.text('استمع للجملة ثم اختر ما سمعته'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('listening fits large system font', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: ListeningScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
