import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:liferpg/data/database/database_helper.dart';
import 'package:liferpg/data/models/mission.dart';
import 'package:liferpg/data/repositories/mission_repository.dart';
import 'package:liferpg/providers/mission_provider.dart';
import 'package:liferpg/services/mission_completion_service.dart';
import 'package:liferpg/services/mission_reminder_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../support/test_database.dart';

class _BrokenCancelBackend implements ReminderBackend {
  @override
  bool get supportsScheduling => true;
  @override
  Future<bool> initialize() async => true;
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<bool> requestPermissions() async => true;
  @override
  Future<void> cancel(int id) async => throw StateError('cancel failed');
  @override
  Future<void> cancelAll() async {}
  @override
  Future<void> schedule(Mission mission, {required bool soundEnabled}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final missions = MissionRepository();

  setUp(() async {
    await resetTestDatabase();
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'clearing history keeps unfinished subtasks of finished missions',
    () async {
      final parent = await missions.insert(
        Mission(title: 'Parent', status: 'completed'),
      );
      final active = await missions.insert(
        Mission(title: 'Active child', parentMissionId: parent),
      );
      await missions.insert(
        Mission(
          title: 'Finished child',
          status: 'completed',
          parentMissionId: parent,
        ),
      );
      final finishedBelowActive = await missions.insert(
        Mission(
          title: 'Finished grandchild',
          status: 'completed',
          parentMissionId: active,
        ),
      );
      final archived = await missions.insert(
        Mission(
          title: 'Archived below',
          status: 'archived',
          parentMissionId: finishedBelowActive,
        ),
      );

      final provider = MissionProvider();
      await provider.clearCompletedMissions();

      expect(provider.error, isNull);
      final left = await missions.getAll();
      expect(
        left.map((mission) => mission.id),
        unorderedEquals([active, archived]),
      );
      expect(left.every((mission) => mission.parentMissionId == null), isTrue);
    },
  );

  test('a mission cannot be moved below its own subtasks', () async {
    final root = await missions.insert(Mission(title: 'Root'));
    final child = await missions.insert(
      Mission(title: 'Child', parentMissionId: root),
    );
    final leaf = await missions.insert(
      Mission(title: 'Leaf', parentMissionId: child),
    );
    final provider = MissionProvider();

    for (final parent in [root, child, leaf]) {
      final mission = (await missions.getById(root))!;
      await provider.updateMission(mission.copyWith(parentMissionId: parent));
      expect(provider.error, isNotNull, reason: 'parent $parent');
      expect((await missions.getById(root))!.parentMissionId, isNull);
    }

    // The export stays restorable.
    await DatabaseHelper().restoreData(
      jsonDecode(jsonEncode(await DatabaseHelper().getAllDataForBackup()))
          as Map<String, dynamic>,
    );
    expect(await missions.getAll(), hasLength(3));
  });

  test('a valid move still works and clears the previous error', () async {
    final first = await missions.insert(Mission(title: 'First'));
    final second = await missions.insert(Mission(title: 'Second'));
    final provider = MissionProvider();
    final mission = (await missions.getById(second))!;

    await provider.updateMission(mission.copyWith(parentMissionId: second));
    expect(provider.error, isNotNull);
    await provider.updateMission(mission.copyWith(parentMissionId: first));
    expect(provider.error, isNull);
    expect((await missions.getById(second))!.parentMissionId, first);
  });

  test('a recurring reminder without a due date keeps repeating', () async {
    final id = await missions.insert(
      Mission(
        title: 'Vitamins',
        isRecurring: true,
        recurrenceType: 'daily',
        reminderAt: DateTime(2026, 10, 21, 8),
      ),
    );

    await MissionCompletionService(
      clock: () => DateTime(2026, 10, 21, 10),
    ).completeMission(id);
    expect((await missions.getById(id))!.reminderAt, DateTime(2026, 10, 22, 8));

    await MissionCompletionService(
      clock: () => DateTime(2026, 10, 22, 11),
    ).completeMission(id);
    expect((await missions.getById(id))!.reminderAt, DateTime(2026, 10, 23, 8));
  });

  test('a continuous mission keeps its reminder', () async {
    final reminder = DateTime(2026, 10, 21, 8);
    final id = await missions.insert(
      Mission(
        title: 'Water',
        isRecurring: true,
        recurrenceType: 'continuous',
        reminderAt: reminder,
      ),
    );
    await MissionCompletionService(
      clock: () => DateTime(2026, 10, 21, 10),
    ).completeMission(id);
    expect((await missions.getById(id))!.reminderAt, reminder);
  });

  test(
    'a failing reminder cancellation does not hide a saved completion',
    () async {
      final id = await missions.insert(Mission(title: 'Done', xpReward: 5));
      final provider = MissionProvider(
        reminders: MissionReminderService(
          backend: _BrokenCancelBackend(),
          readPreferences: () async => const ReminderPreferences(enabled: true),
        ),
      );

      await provider.updateMissionStatus(id, 'completed');

      expect(provider.error, isNull);
      expect(provider.lastCompletionResult!.xpGranted, 5);
      expect(provider.missions.single.status, 'completed');
    },
  );

  test(
    'a later status change does not reuse an old completion result',
    () async {
      final id = await missions.insert(Mission(title: 'Done'));
      final other = await missions.insert(Mission(title: 'Other'));
      final provider = MissionProvider();
      await provider.updateMissionStatus(id, 'completed');
      expect(provider.lastCompletionResult, isNotNull);
      await provider.updateMissionStatus(other, 'archived');
      expect(provider.lastCompletionResult, isNull);
    },
  );

  test(
    'backups with an old zero recurrence interval stay restorable',
    () async {
      await missions.insert(
        Mission(
          title: 'Old',
          isRecurring: true,
          recurrenceType: 'daily',
          recurrenceInterval: 0,
        ),
      );
      await DatabaseHelper().restoreData(
        jsonDecode(jsonEncode(await DatabaseHelper().getAllDataForBackup()))
            as Map<String, dynamic>,
      );
      expect((await missions.getAll()).single.recurrenceInterval, 1);
    },
  );
}
