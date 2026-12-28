import '../../data/models/mission.dart';

class MissionHierarchy {
  /// Every mission below [missionId], at any depth.
  static Set<int> descendantIds(int missionId, Iterable<Mission> missions) {
    final childrenByParent = <int, List<int>>{};
    for (final mission in missions) {
      final id = mission.id;
      final parentId = mission.parentMissionId;
      if (id == null || parentId == null) continue;
      childrenByParent.putIfAbsent(parentId, () => <int>[]).add(id);
    }
    final descendants = <int>{};
    final pending = [...?childrenByParent[missionId]];
    while (pending.isNotEmpty) {
      final id = pending.removeLast();
      // Set.add also stops the walk on cycles saved by older versions.
      if (descendants.add(id)) pending.addAll(childrenByParent[id] ?? const []);
    }
    return descendants;
  }

  /// Missions that can become the parent of [missionId] without a cycle.
  static List<Mission> availableParents(
    int? missionId,
    Iterable<Mission> missions,
  ) {
    final blocked = missionId == null
        ? const <int>{}
        : {missionId, ...descendantIds(missionId, missions)};
    return missions
        .where((mission) => mission.id != null && !blocked.contains(mission.id))
        .toList();
  }
}
