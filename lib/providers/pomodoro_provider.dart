import '../data/database/data_operations.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../services/focus_session_service.dart';

class PomodoroProvider extends ChangeNotifier {
  final FocusSessionService _service;
  final Future<void> Function()? _onCompleted;
  final DateTime Function() _clock;
  String? _sessionKey;
  String? _error;
  bool _disposed = false;

  int _plannedMinutes = 25;
  int _remainingSeconds = 25 * 60;
  DateTime? _startedAt;
  Timer? _timer;
  DateTime? _runStartedAt;
  int _remainingAtRunStart = 0;
  bool _isCompleting = false;

  PomodoroProvider({
    FocusSessionService? service,
    this._onCompleted,
    DateTime Function()? clock,
  }) : _service = service ?? FocusSessionService(),
       _clock = clock ?? DateTime.now;

  String? get error => _error;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  int get plannedMinutes => _plannedMinutes;
  int get remainingSeconds => _remainingSeconds;
  bool get isRunning => _timer?.isActive ?? false;
  bool get isCompleting => _isCompleting;

  double get progress {
    final total = _plannedMinutes * 60;
    if (total <= 0) return 0;
    return 1 - (_remainingSeconds / total);
  }

  void setPlannedMinutes(int minutes) {
    // The elapsed time is measured against the plan the session started with.
    if (isRunning) return;
    _plannedMinutes = minutes.clamp(1, FocusSessionService.maxSessionMinutes);
    _remainingSeconds = _plannedMinutes * 60;
    _notify();
  }

  void start() {
    if (isRunning) return;
    final now = _clock();
    _startedAt ??= now;
    _sessionKey ??= const Uuid().v4();
    _error = null;
    _runStartedAt = now;
    _remainingAtRunStart = _remainingSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _syncRemaining();
      if (_remainingSeconds <= 0) {
        unawaited(_completeAutomatically());
        return;
      }
      _notify();
    });
    _notify();
  }

  /// The system can suspend timers in the background, so ticks alone lose time.
  /// Ticks still count when the wall clock is moved back.
  void _syncRemaining() {
    final timer = _timer;
    final runStartedAt = _runStartedAt;
    if (timer == null || runStartedAt == null) return;
    final elapsed = max(
      timer.tick,
      _clock().difference(runStartedAt).inSeconds,
    );
    _remainingSeconds = max(0, _remainingAtRunStart - elapsed);
  }

  void _stopTimer() {
    _syncRemaining();
    _timer?.cancel();
    _timer = null;
    _runStartedAt = null;
  }

  void pause() {
    _stopTimer();
    _notify();
  }

  void reset() {
    _stopTimer();
    _startedAt = null;
    _sessionKey = null;
    _error = null;
    _remainingSeconds = _plannedMinutes * 60;
    _notify();
  }

  Future<FocusSessionResult?> completeNow() =>
      DataOperations.instance.run(() async {
        if (_isCompleting) return null;
        _isCompleting = true;
        _sessionKey ??= const Uuid().v4();
        _stopTimer();
        _notify();
        try {
          final elapsedSeconds = (_plannedMinutes * 60 - _remainingSeconds)
              .clamp(0, _plannedMinutes * 60);
          final completedMinutes = elapsedSeconds == 0
              ? _plannedMinutes
              : (elapsedSeconds / 60).ceil();
          final result = await _service.completeSession(
            plannedMinutes: _plannedMinutes,
            completedMinutes: completedMinutes,
            startedAt: _startedAt,
            sessionKey: _sessionKey,
          );
          _startedAt = null;
          _sessionKey = null;
          _error = null;
          _remainingSeconds = _plannedMinutes * 60;
          if (!_disposed) await _onCompleted?.call();
          return result;
        } finally {
          _isCompleting = false;
          _notify();
        }
      }, readOnly: false);

  Future<void> _completeAutomatically() async {
    try {
      await completeNow();
    } catch (error) {
      _error = 'Unable to save focus session: $error';
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
