import 'package:flutter_test/flutter_test.dart';
import 'package:liferpg/services/share_outcome.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  test('only a dismissed sheet counts as a cancelled export', () {
    expect(shareWasCompleted(ShareResult.unavailable), isTrue);
    expect(
      shareWasCompleted(const ShareResult('app', ShareResultStatus.success)),
      isTrue,
    );
    expect(
      shareWasCompleted(const ShareResult('', ShareResultStatus.dismissed)),
      isFalse,
    );
  });
}
