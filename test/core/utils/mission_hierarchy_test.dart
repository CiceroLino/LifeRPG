import 'package:flutter_test/flutter_test.dart';
import 'package:liferpg/core/utils/date_bounds.dart';
import 'package:liferpg/core/utils/mission_hierarchy.dart';
import 'package:liferpg/data/models/mission.dart';

Mission _m(int id, {int? parent}) =>
    Mission(id: id, title: 'M$id', parentMissionId: parent);

void main() {
  test('descendants include every level and stop on stored cycles', () {
    final missions = [_m(1), _m(2, parent: 1), _m(3, parent: 2), _m(4)];
    expect(MissionHierarchy.descendantIds(1, missions), {2, 3});
    expect(MissionHierarchy.descendantIds(3, missions), isEmpty);
    expect(
      MissionHierarchy.descendantIds(1, [_m(1, parent: 2), _m(2, parent: 1)]),
      {1, 2},
    );
  });

  test('available parents exclude the mission and its descendants', () {
    final missions = [_m(1), _m(2, parent: 1), _m(3, parent: 2), _m(4)];
    List<int?> ids(int? id) => MissionHierarchy.availableParents(
      id,
      missions,
    ).map((mission) => mission.id).toList();
    expect(ids(1), [4]);
    expect(ids(3), [1, 2, 4]);
    expect(ids(null), [1, 2, 3, 4]);
  });

  test('clampDate keeps a date inside the picker range', () {
    final first = DateTime(2026);
    final last = DateTime(2027);
    expect(clampDate(DateTime(2020), first, last), first);
    expect(clampDate(DateTime(2030), first, last), last);
    expect(clampDate(DateTime(2026, 6), first, last), DateTime(2026, 6));
  });
}
