import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cae_express_tra020/main.dart';

void main() {
  testWidgets('CAE Express TRA020 smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('CAE Express TRA020'), findsOneWidget);
  });
}
