import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liferpg/ui/widgets/common/reward_picker_dialog.dart';

void main() {
  testWidgets('tapping the knob selects the value under the pointer', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: RewardPickerDialog(initialValue: 10)),
      ),
    );
    final knob = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.size == const Size(280, 280),
    );
    final center = tester.getCenter(knob);

    // A quarter turn from the top is a quarter of the 0..200 range.
    await tester.tapAt(center + const Offset(120, 0));
    await tester.pump();
    expect(find.text('50'), findsOneWidget);

    await tester.tapAt(center + const Offset(0, 120));
    await tester.pump();
    expect(find.text('100'), findsOneWidget);
  });
}
