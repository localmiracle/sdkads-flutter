import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdk_ads_example/main.dart';

void main() {
  testWidgets('without app settings the demo cannot initialize or show ads', (
    tester,
  ) async {
    await tester.pumpWidget(const Demo());
    expect(find.text('Test mode'), findsOneWidget);
    expect(find.textContaining('--dart-define-from-file'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Initialize'))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Rewarded'))
          .onPressed,
      isNull,
    );
  });
}
