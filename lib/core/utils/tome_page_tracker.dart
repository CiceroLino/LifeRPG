import 'dart:ui';

/// Page a reader is on, from the visible area and the page rectangles, both in
/// document coordinates. Pages are 1-based and laid out from top to bottom.
///
/// Reaching the end of the document always means the last page. The viewer's
/// own rule keeps the page it opened on while half of it is still visible, so
/// on tall screens the last page would never count as read.
int? currentTomePage(Rect visible, List<Rect> pages) {
  if (pages.isEmpty) return null;
  if (visible.bottom >= pages.last.bottom - 1) return pages.length;

  int? best;
  var bestShare = 0.0;
  for (var index = 0; index < pages.length; index++) {
    final page = pages[index];
    if (page.height <= 0) continue;
    final overlap = visible.intersect(page).height;
    final share = overlap / page.height;
    // Ties go to the earlier page, so progress never runs ahead.
    if (overlap > 0 && share > bestShare + 0.001) {
      best = index + 1;
      bestShare = share;
    }
  }
  return best;
}
