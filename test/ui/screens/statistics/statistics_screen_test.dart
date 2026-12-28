import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liferpg/data/models/mission.dart';
import 'package:liferpg/data/models/mission_completion_event.dart';
import 'package:liferpg/data/repositories/mission_completion_history_repository.dart';
import 'package:liferpg/providers/mission_provider.dart';
import 'package:liferpg/ui/screens/statistics/statistics_screen.dart';
import 'package:provider/provider.dart';

class _History extends MissionCompletionHistoryRepository {
  List<MissionCompletionEvent> events = [];
  int reads = 0;

  @override
  Future<List<MissionCompletionEvent>> getAll() async {
    reads++;
    return events;
  }
}

class _Missions extends MissionProvider {
  void publish(List<Mission> missions) {
    setMissionsForTesting(missions);
    notifyListeners();
  }

  void ping() => notifyListeners();
}

void main() {
  testWidgets('statistics follow completions made during the session', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final history = _History();
    final provider = _Missions();
    await tester.pumpWidget(
      ChangeNotifierProvider<MissionProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(body: StatisticsScreen(historyRepository: history)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ainda não há sessões concluídas.'), findsOneWidget);

    history.events = [
      MissionCompletionEvent(
        id: 1,
        missionId: 1,
        missionTitleSnapshot: 'Fresh quest',
        xpGranted: 77,
        rewardPointsGranted: 3,
        resultingStreak: 0,
        completedAt: DateTime.now(),
      ),
    ];
    provider.publish([Mission(id: 1, title: 'Fresh quest')]);
    await tester.pumpAndSettle();
    expect(find.textContaining('Fresh quest'), findsOneWidget);
    expect(find.text('77'), findsWidgets);

    // Notifications without new data, such as a search, do not reload.
    final reads = history.reads;
    provider.ping();
    await tester.pumpAndSettle();
    expect(history.reads, reads);
  });
}
