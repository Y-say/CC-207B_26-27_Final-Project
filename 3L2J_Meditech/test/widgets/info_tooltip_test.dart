import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditech/widgets/common/info_tooltip.dart';
import 'package:meditech/widgets/theme/app_theme.dart';

void main() {
  testWidgets('InfoTooltip displays on tap for Android phones and tablets',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const helpText = 'Only a licensed pharmacist can release this medicine.';

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Center(
            child: InfoTooltip(message: helpText),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(InfoTooltip));
    await tester.pumpAndSettle();

    expect(find.text(helpText), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('InfoTooltip displays on hover for laptops', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    const helpText = 'Only a licensed pharmacist can release this medicine.';

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Center(
            child: InfoTooltip(message: helpText),
          ),
        ),
      ),
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    await gesture.moveTo(tester.getCenter(find.byType(InfoTooltip)));
    await tester.pumpAndSettle();

    expect(find.text(helpText), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });
}