import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liferpg/data/models/mission.dart';
import 'package:liferpg/data/models/mission_completion_event.dart';
import 'package:liferpg/data/models/mission_reward_drop.dart';
import 'package:liferpg/providers/mission_provider.dart';
import 'package:liferpg/providers/reward_provider.dart';
import 'package:liferpg/providers/skill_provider.dart';
import 'package:liferpg/ui/screens/missions/mission_editor_screen.dart';
import 'package:provider/provider.dart';

class _Missions extends MissionProvider {
  _Missions(this.items, {this.drops});

  final List<Mission> items;
  final Future<List<MissionRewardDrop>>? drops;
  Mission? saved;
  List<MissionRewardDrop>? savedDrops;

  @override
  List<Mission> get missions => items;
  @override
  Future<void> loadMissions() async {}
  @override
  Future<List<MissionCompletionEvent>> loadCompletionHistory() async =>
      const [];
  @override
  Future<List<MissionRewardDrop>> loadRewardDrops(int missionId) async =>
      drops ?? const <MissionRewardDrop>[];

  @override
  Future<void> updateMission(
    Mission mission, {
    bool notificationsEnabled = true,
    List<MissionRewardDrop>? rewardDrops,
  }) async {
    saved = mission;
    savedDrops = rewardDrops;
  }
}

class _Skills extends SkillProvider {
  @override
  Future<void> loadSkills() async {}
}

class _Rewards extends RewardProvider {
  @override
  Future<void> loadRewards() async {}
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    _Missions provider,
    Mission initial,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MissionProvider>.value(value: provider),
          ChangeNotifierProvider<SkillProvider>.value(value: _Skills()),
          ChangeNotifierProvider<RewardProvider>.value(value: _Rewards()),
        ],
        child: MaterialApp(home: MissionEditorScreen(initial: initial)),
      ),
    );
    await tester.pumpAndSettle();
  }

  final child = Mission(
    id: 2,
    title: 'Child',
    parentMissionId: 1,
    isRecurring: true,
    recurrenceType: 'weekly',
    recurrenceInterval: 2,
    recurrenceDays: const [1, 3],
  );
  final missions = [
    Mission(id: 1, title: 'Root'),
    child,
    Mission(id: 3, title: 'Leaf', parentMissionId: 2),
    Mission(id: 4, title: 'Other'),
  ];

  testWidgets('dismissing the parent sheet keeps the parent', (tester) async {
    final provider = _Missions(missions);
    await pump(tester, provider, child);
    await tester.tap(find.text('Missão principal'));
    await tester.pumpAndSettle();
    // The mission and its subtasks cannot be its parent.
    expect(find.text('Other'), findsOneWidget);
    expect(find.text('Leaf'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(provider.saved!.parentMissionId, 1);
    expect(provider.savedDrops, isEmpty);
  });

  testWidgets('saving while drops load preserves weekdays and stored drops', (
    tester,
  ) async {
    final pending = Completer<List<MissionRewardDrop>>();
    final provider = _Missions(missions, drops: pending.future);
    await pump(tester, provider, child);
    expect(find.text('Drops não carregados.'), findsOneWidget);
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(provider.saved!.recurrenceDays, [1, 3]);
    expect(provider.saved!.recurrenceInterval, 2);
    expect(provider.savedDrops, isNull);
    pending.complete(const []);
    await tester.pump();
  });

  testWidgets('pickers open for missions with past dates', (tester) async {
    final overdue = child.copyWith(
      dueDate: DateTime(2020),
      reminderAt: DateTime(2020),
    );
    await pump(tester, _Missions(missions), overdue);
    for (final label in ['Prazo', 'Lembrete']) {
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
      expect(find.byType(DatePickerDialog), findsOneWidget, reason: label);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    }
  });
}
