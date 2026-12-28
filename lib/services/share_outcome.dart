import 'package:share_plus/share_plus.dart';

/// Only a dismissed share sheet means the file did not leave the app. The Web
/// implementation reports `unavailable` for every completed share or download.
bool shareWasCompleted(ShareResult result) =>
    result.status != ShareResultStatus.dismissed;
