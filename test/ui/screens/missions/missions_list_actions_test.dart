import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:liferpg/data/models/mission.dart';
import 'package:liferpg/data/models/mission_reward_drop.dart';
import 'package:liferpg/providers/inventory_provider.dart';
import 'package:liferpg/providers/mission_provider.dart';
import 'package:liferpg/providers/player_provider.dart';
import 'package:liferpg/providers/skill_provider.dart';
import 'package:liferpg/services/mission_completion_service.dart';
import 'package:liferpg/ui/screens/missions/missions_list_screen.dart';
import 'package:liferpg/ui/widgets/mission/mission_card.dart';

class _Missions extends MissionProvider {
  _Missions(this.items);

  final List<Mission> items;
  final updates = <Mission>[];
  String? fakeError;
  MissionCompletionResult? result;

  @override
  List<Mission> get missions => items;
  @override
  List<Mission> get filteredMissions => items;
  @override
  String? get error => fakeError;
  @override
  MissionCompletionResult? get lastCompletionResult => result;
  @override
  Future<void> loadMissions() async {}
  @override
  Future<void> updateMissionStatus(int id, String status) async {}
  @override
  Future<void> deleteMission(int id) async {}
  @override
  Future<void> updateMission(
    Mission mission, {
    bool notificationsEnabled = true,
    List<MissionRewardDrop>? rewardDrops,
  }) async => updates.add(mission);
}

class _Inventory extends InventoryProvider {
  int loads = 0;
  @override
  Future<void> loadItems() async => loads++;
}

class _Player extends PlayerProvider {
  @override
  Future<void> loadPlayer() async {}
}

class _Skills extends SkillProvider {
  @override
  Future<void> loadSkills() async {}
}

void main() {
  late _Inventory inventory;

  Future<void> pump(WidgetTester tester, _Missions provider) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    inventory = _Inventory();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MissionProvider>.value(value: provider),
          ChangeNotifierProvider<InventoryProvider>.value(value: inventory),
          ChangeNotifierProvider<PlayerProvider>.value(value: _Player()),
          ChangeNotifierProvider<SkillProvider>.value(value: _Skills()),
        ],
        child: const MaterialApp(home: Scaffold(body: MissionsListScreen())),
      ),
    );
    await tester.pumpAndSettle();
  }

  MissionCard card(WidgetTester tester, int id) => tester
      .widgetList<MissionCard>(find.byType(MissionCard))
      .firstWhere((card) => card.mission.id == id);

  Future<void> quickAction(
    WidgetTester tester,
    int id,
    MissionCardQuickAction action,
  ) async {
    card(tester, id).onQuickAction!(action);
    await tester.pumpAndSettle();
  }

  MissionCompletionResult completion(
    Mission mission,
    MissionCompletionStatus status, {
    List<MissionCompletionRewardDrop> drops = const [],
  }) => MissionCompletionResult(
    mission: mission,
    status: status,
    xpGranted: 0,
    rewardPointsGranted: 0,
    rewardDrops: drops,
  );

  testWidgets('cancelling the move dialog keeps the parent mission', (
    tester,
  ) async {
    final provider = _Missions([
      Mission(id: 1, title: 'Root'),
      Mission(id: 2, title: 'Child', parentMissionId: 1),
    ]);
    await pump(tester, provider);

    await quickAction(tester, 2, MissionCardQuickAction.move);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(provider.updates, isEmpty);

    await quickAction(tester, 2, MissionCardQuickAction.move);
    await tester.tap(find.text('None'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(provider.updates.single.parentMissionId, isNull);
  });

  testWidgets('the move dialog does not offer subtasks as parents', (
    tester,
  ) async {
    await pump(
      tester,
      _Missions([
        Mission(id: 1, title: 'Root'),
        Mission(id: 2, title: 'Child', parentMissionId: 1),
        Mission(id: 3, title: 'Other'),
      ]),
    );
    await quickAction(tester, 1, MissionCardQuickAction.move);

    Finder option(String title) => find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(title),
    );
    expect(option('Other'), findsOneWidget);
    expect(option('Child'), findsNothing);
    expect(option('Root'), findsNothing);
  });

  testWidgets('adjusting attributes recalculates the XP reward', (
    tester,
  ) async {
    final provider = _Missions([
      Mission(
        id: 1,
        title: 'Study',
        difficulty: 50,
        urgency: 40,
        fear: 0,
        xpReward: 1,
      ),
    ]);
    await pump(tester, provider);
    card(tester, 1).onAdjustAttributes!();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(provider.updates.single.xpReward, 2000);
  });

  testWidgets('recurrence dialog supports monthly and rejects bad intervals', (
    tester,
  ) async {
    final provider = _Missions([
      Mission(
        id: 1,
        title: 'Rent',
        isRecurring: true,
        recurrenceType: 'monthly',
        recurrenceInterval: 2,
      ),
    ]);
    await pump(tester, provider);
    await quickAction(tester, 1, MissionCardQuickAction.recurrence);
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    for (final invalid in ['0', '-3', '', '1000']) {
      await tester.enterText(find.byType(TextFormField), invalid);
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(provider.updates, isEmpty, reason: '"$invalid"');
    }

    await tester.enterText(find.byType(TextFormField), '3');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(provider.updates.single.recurrenceType, 'monthly');
    expect(provider.updates.single.recurrenceInterval, 3);
  });

  testWidgets('duration dialog keeps the 0 to 60 minute rule', (tester) async {
    final provider = _Missions([Mission(id: 1, title: 'Run')]);
    await pump(tester, provider);
    await quickAction(tester, 1, MissionCardQuickAction.duration);
    await tester.enterText(find.byType(TextFormField), '90');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(provider.updates, isEmpty);

    await tester.enterText(find.byType(TextFormField), '45');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(provider.updates.single.estimatedDuration, 45);
  });

  testWidgets('a very old due date can still be rescheduled', (tester) async {
    await pump(
      tester,
      _Missions([Mission(id: 1, title: 'Old', dueDate: DateTime(2020))]),
    );
    await quickAction(tester, 1, MissionCardQuickAction.reschedule);
    expect(tester.takeException(), isNull);
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  testWidgets('completion refreshes the inventory and lists dropped items', (
    tester,
  ) async {
    final mission = Mission(id: 1, title: 'Quest');
    final provider = _Missions([mission])
      ..result = completion(
        mission,
        MissionCompletionStatus.completed,
        drops: [
          MissionCompletionRewardDrop(
            eventId: 1,
            rewardId: 1,
            rewardNameSnapshot: 'Potion',
            quantity: 2,
            chancePercent: 100,
            wasAwarded: true,
          ),
          MissionCompletionRewardDrop(
            eventId: 1,
            rewardId: 2,
            rewardNameSnapshot: 'Sword',
            quantity: 1,
            chancePercent: 1,
            wasAwarded: false,
          ),
        ],
      );
    await pump(tester, provider);
    card(tester, 1).onStatusChanged!('completed');
    await tester.pumpAndSettle();
    expect(inventory.loads, 1);
    expect(find.textContaining('Potion x2'), findsOneWidget);
    expect(find.textContaining('Sword'), findsNothing);
  });

  testWidgets('a blocked or failed completion is not shown as success', (
    tester,
  ) async {
    final mission = Mission(id: 1, title: 'Daily');
    final provider = _Missions([mission])
      ..result = completion(mission, MissionCompletionStatus.duplicateBlocked);
    await pump(tester, provider);
    card(tester, 1).onStatusChanged!('completed');
    await tester.pumpAndSettle();
    expect(find.textContaining('not due yet'), findsOneWidget);
    expect(find.text('Mission marked as completed.'), findsNothing);

    ScaffoldMessenger.of(
      tester.element(find.byType(MissionsListScreen)),
    ).removeCurrentSnackBar();
    provider
      ..result = null
      ..fakeError = 'Disk unavailable';
    card(tester, 1).onStatusChanged!('completed');
    await tester.pumpAndSettle();
    expect(find.text('Could not finish the action.'), findsOneWidget);
    expect(find.text('Mission marked as completed.'), findsNothing);
  });

  testWidgets('deleting a parent warns about its subtasks', (tester) async {
    await pump(
      tester,
      _Missions([
        Mission(id: 1, title: 'Root'),
        Mission(id: 2, title: 'Child', parentMissionId: 1),
        Mission(id: 3, title: 'Leaf', parentMissionId: 2),
      ]),
    );
    await quickAction(tester, 1, MissionCardQuickAction.delete);
    expect(find.textContaining('subtasks (2)'), findsOneWidget);
  });

  testWidgets('editing notes saves without controller errors', (tester) async {
    final provider = _Missions([Mission(id: 1, title: 'Quest')]);
    await pump(tester, provider);
    card(tester, 1).onEditNotes!();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Remember');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(provider.updates.single.notes, 'Remember');
  });
}
