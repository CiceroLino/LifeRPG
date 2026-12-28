import 'package:sqflite/sqflite.dart';

import '../data/database/database_helper.dart';
import '../data/database/data_operations.dart';
import '../data/models/mission.dart';
import '../data/models/mission_reward_drop.dart';
import '../data/repositories/mission_repository.dart';
import '../data/repositories/mission_reward_drop_repository.dart';

class MissionSaveService {
  MissionSaveService({required this.missions, required this.drops});
  final MissionRepository missions;
  final MissionRewardDropRepository drops;

  Future<int> save(
    Mission mission, {
    required bool create,
    List<MissionRewardDrop>? rewardDrops,
  }) => DataOperations.instance.run(() async {
    final db = await DatabaseHelper().database;
    return db.transaction((txn) async {
      final int id;
      if (create) {
        id = await missions.insert(mission, executor: txn);
      } else {
        id = mission.id!;
        await _rejectCycle(txn, id, mission.parentMissionId);
        if (await missions.update(mission, executor: txn) != 1) {
          throw StateError('Mission is unavailable.');
        }
      }
      await missions.linkSkills(id, mission.skillIds, executor: txn);
      if (rewardDrops != null) {
        await drops.replaceForMission(id, rewardDrops, executor: txn);
      }
      return id;
    });
  });

  Future<void> _rejectCycle(
    DatabaseExecutor txn,
    int missionId,
    int? parentId,
  ) async {
    final visited = <int>{};
    var current = parentId;
    while (current != null && visited.add(current)) {
      if (current == missionId) {
        throw StateError('A mission cannot be moved under its own subtasks.');
      }
      final rows = await txn.query(
        'missions',
        columns: ['parent_mission_id'],
        where: 'id = ?',
        whereArgs: [current],
        limit: 1,
      );
      current = rows.isEmpty ? null : rows.first['parent_mission_id'] as int?;
    }
  }
}
