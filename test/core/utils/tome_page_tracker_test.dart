import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:liferpg/core/utils/tome_page_tracker.dart';

void main() {
  List<Rect> pages(int count, {double height = 400}) => [
    for (var i = 0; i < count; i++)
      Rect.fromLTWH(8, 8 + i * (height + 8), 300, height),
  ];
  Rect view(double top, double height) => Rect.fromLTWH(0, top, 316, height);

  test('the end of the document is the last page even with the first half '
      'visible', () {
    // Two pages on a tall screen: 52% of page one is still on screen.
    final document = pages(2);
    const documentHeight = 8 + 2 * 408.0;
    expect(currentTomePage(view(documentHeight - 624, 624), document), 2);
  });

  test('opening at the top stays on the first page', () {
    expect(currentTomePage(view(0, 624), pages(2)), 1);
  });

  test('the most visible page wins and ties go to the earlier one', () {
    final document = pages(6);
    expect(currentTomePage(view(8 + 408 * 2.6, 500), document), 4);
    expect(currentTomePage(view(408.0 * 2, 830), document), 3);
  });

  test('a page taller than the screen is followed while it is read', () {
    final document = pages(3, height: 2000);
    expect(currentTomePage(view(700, 500), document), 1);
    expect(currentTomePage(view(2600, 500), document), 2);
  });

  test('has no page for an empty document or an area outside it', () {
    expect(currentTomePage(view(0, 500), const []), isNull);
    expect(currentTomePage(view(-900, 500), pages(3)), isNull);
  });
}
