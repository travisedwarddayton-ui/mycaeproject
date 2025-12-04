import 'package:flutter_test/flutter_test.dart';
import 'package:cae_checker/main.dart';

void main() {
  testWidgets('CAE Express app smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const CAEExpressApp());

    // Verify that app title is present
    expect(find.text('CAE Express Web - MVP'), findsOneWidget);
  });
}
