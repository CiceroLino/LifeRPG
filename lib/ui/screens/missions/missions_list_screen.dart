import '../../widgets/common/mission_warning.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/daily_time_budget_advisor.dart';
import '../../../core/utils/date_bounds.dart';
import '../../../core/utils/mission_hierarchy.dart';
import '../../../core/utils/xp_calculator.dart';
import '../../../data/models/mission.dart';
import '../../../data/repositories/mission_reward_drop_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/inventory_provider.dart';
import '../../../providers/mission_provider.dart';
import '../../../providers/player_provider.dart';
import '../../../providers/skill_provider.dart';
import '../../../services/mission_completion_service.dart';
import '../../widgets/common/game_snack_bar.dart';
import 'mission_editor_screen.dart';
import 'mission_form_screen.dart';
import '../../widgets/mission/mission_card.dart';
import '../../widgets/mission/mission_quick_edit_dialogs.dart';

class MissionsListScreen extends StatefulWidget {
  const MissionsListScreen({super.key});

  @override
  State<MissionsListScreen> createState() => _MissionsListScreenState();
}

class _MissionsListScreenState extends State<MissionsListScreen> {
  final MissionRewardDropRepository _dropsRepo = MissionRewardDropRepository();
  int? _expandedMissionId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return RefreshIndicator(
      onRefresh: () async {
        await context.read<MissionProvider>().loadMissions();
      },
      child: Consumer<MissionProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          final missions = provider.filteredMissions;

          if (missions.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  '${l10n.translate('no_missions_found')}\n${l10n.translate('use_add_button_to_create')}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: missions.length,
            itemBuilder: (context, index) {
              final mission = missions[index];
              final children = provider.missions
                  .where((child) => child.parentMissionId == mission.id)
                  .toList();
              final completedChildren = children
                  .where((child) => child.status == 'completed')
                  .length;
              final progress = children.isEmpty
                  ? 0.0
                  : completedChildren / children.length;
              final timeWarning = _timeWarningForMission(
                mission,
                provider.missions,
              );
              return MissionCard(
                mission: mission,
                isExpanded:
                    mission.id != null && _expandedMissionId == mission.id,
                progress: progress,
                timeWarning: timeWarning,
                onToggleExpanded: () => _toggleMission(mission.id),
                onStatusChanged: (status) =>
                    _updateMissionStatus(mission, status),
                onEdit: () => _editMission(mission),
                onAddSubtask: () => _addSubtask(mission),
                onDuplicate: () => _duplicateMission(mission),
                onAdjustAttributes: () => _adjustAttributes(mission),
                onEditNotes: () => _editMissionNotes(mission),
                onQuickAction: (action) => _handleQuickAction(mission, action),
              );
            },
          );
        },
      ),
    );
  }

  void _toggleMission(int? missionId) {
    if (missionId == null) return;
    setState(() {
      _expandedMissionId = _expandedMissionId == missionId ? null : missionId;
    });
  }

  Future<void> _updateMissionStatus(Mission mission, String status) async {
    if (mission.id == null) return;
    final missionProvider = context.read<MissionProvider>();
    final playerProvider = context.read<PlayerProvider>();
    final skillProvider = context.read<SkillProvider>();
    final inventoryProvider = context.read<InventoryProvider>();
    final l10n = AppLocalizations.of(context);

    await missionProvider.updateMissionStatus(mission.id!, status);
    final failed = missionProvider.error != null;
    final result = missionProvider.lastCompletionResult;
    if (status == 'completed') {
      await Future.wait([
        playerProvider.loadPlayer(),
        skillProvider.loadSkills(),
        inventoryProvider.loadItems(),
      ]);
    }
    if (!mounted) return;
    if (failed) {
      _showActionFailed();
      return;
    }
    if (result?.status == MissionCompletionStatus.duplicateBlocked) {
      GameSnackBar.show(
        context,
        title: mission.title,
        message: l10n.translate('mission_not_due_yet'),
        type: GameSnackBarType.info,
      );
      return;
    }

    final receivedItems = [
      for (final drop in result?.rewardDrops ?? const [])
        if (drop.wasAwarded) '${drop.rewardNameSnapshot} x${drop.quantity}',
    ];
    GameSnackBar.show(
      context,
      title: status == 'completed'
          ? l10n.translate('mission_marked_completed')
          : l10n.translate('mission_status_updated'),
      message: [
        '${mission.title} · ${status.toUpperCase()}',
        if (receivedItems.isNotEmpty)
          l10n
              .translate('mission_items_received')
              .replaceFirst('{items}', receivedItems.join(', ')),
        ?missionProvider.warning,
      ].join('\n'),
      type: status == 'completed'
          ? GameSnackBarType.reward
          : GameSnackBarType.info,
    );
  }

  void _showActionFailed() => GameSnackBar.show(
    context,
    message: AppLocalizations.of(context).translate('action_failed'),
    type: GameSnackBarType.error,
  );

  void _reportMutation(MissionProvider provider) {
    if (!mounted) return;
    if (provider.error != null) {
      _showActionFailed();
    } else {
      showMissionWarning(context, provider.warning);
    }
  }

  Future<void> _addSubtask(Mission mission) async {
    if (mission.id == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MissionFormScreen(initialParentMissionId: mission.id),
      ),
    );
  }

  Future<void> _editMission(Mission mission) async {
    await Navigator.of(context).push<Mission>(
      MaterialPageRoute(builder: (_) => MissionEditorScreen(initial: mission)),
    );
  }

  Future<void> _updateMission(Mission mission) async {
    if (mission.id == null) return;
    final missionProvider = context.read<MissionProvider>();
    // Null drops keep the stored ones.
    await missionProvider.updateMission(mission);
    _reportMutation(missionProvider);
  }

  Future<void> _duplicateMission(Mission mission) async {
    if (mission.id == null) return;
    final missionProvider = context.read<MissionProvider>();
    final l10n = AppLocalizations.of(context);
    final duplicate = mission.copyWith(
      id: null,
      title: '${l10n.translate('copy_of')} ${mission.title}',
      status: 'active',
      completedAt: null,
      lastCompletedAt: null,
      streak: 0,
    );

    final drops = await _dropsRepo.getByMissionId(mission.id!);
    if (!mounted) return;
    await missionProvider.addMission(duplicate, rewardDrops: drops);
    _reportMutation(missionProvider);
  }

  Future<void> _editMissionNotes(Mission mission) async {
    final notes = await showDialog<String>(
      context: context,
      builder: (_) => MissionNotesDialog(notes: mission.notes),
    );
    if (!mounted || notes == null) return;
    await _updateMission(mission.copyWith(notes: notes));
  }

  Future<void> _adjustAttributes(Mission mission) async {
    if (mission.id == null) return;
    double difficulty = mission.difficulty.toDouble();
    double urgency = mission.urgency.toDouble();
    double fear = mission.fear.toDouble();
    final l10n = AppLocalizations.of(context);

    final updated = await showDialog<Mission>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppTheme.surface,
          title: Text(l10n.translate('adjust_attributes')),
          content: StatefulBuilder(
            builder: (context, setState) {
              return SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _attributeSlider(
                      l10n.translate('difficulty'),
                      value: difficulty,
                      onChanged: (value) => setState(() => difficulty = value),
                    ),
                    _attributeSlider(
                      l10n.translate('urgency'),
                      value: urgency,
                      onChanged: (value) => setState(() => urgency = value),
                    ),
                    _attributeSlider(
                      l10n.translate('fear'),
                      value: fear,
                      onChanged: (value) => setState(() => fear = value),
                    ),
                  ],
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.translate('cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(
                context,
                mission.copyWith(
                  difficulty: difficulty.round(),
                  urgency: urgency.round(),
                  fear: fear.round(),
                  xpReward: XPCalculator.calculateMissionXP(
                    difficulty: difficulty.round(),
                    urgency: urgency.round(),
                    fear: fear.round(),
                  ),
                ),
              ),
              child: Text(l10n.translate('apply')),
            ),
          ],
        );
      },
    );

    if (!mounted || updated == null) return;
    await _updateMission(updated);
  }

  Widget _attributeSlider(
    String label, {
    required double value,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppTheme.textPrimary)),
        Slider(
          value: value,
          min: 0,
          max: 100,
          divisions: 100,
          label: value.round().toString(),
          onChanged: onChanged,
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  Future<void> _handleQuickAction(
    Mission mission,
    MissionCardQuickAction action,
  ) async {
    switch (action) {
      case MissionCardQuickAction.delete:
        final missionProvider = context.read<MissionProvider>();
        final l10n = AppLocalizations.of(context);
        final deleteTitle = l10n.translate('delete');
        final deleteMessage = l10n
            .translate('delete_action_done')
            .replaceFirst('{title}', mission.title);
        final confirm = await _confirmDelete(mission);
        if (!confirm || mission.id == null) return;
        await missionProvider.deleteMission(mission.id!);
        if (!mounted) return;
        if (missionProvider.error != null) {
          _showActionFailed();
          return;
        }
        GameSnackBar.show(
          context,
          title: deleteTitle,
          message: deleteMessage,
          type: GameSnackBarType.info,
        );
        return;
      case MissionCardQuickAction.fail:
        await _updateMissionStatus(mission, 'archived');
        return;
      case MissionCardQuickAction.reschedule:
        await _rescheduleMission(mission);
        return;
      case MissionCardQuickAction.recurrence:
        await _editRecurrence(mission);
        return;
      case MissionCardQuickAction.reward:
        await _editMission(mission);
        return;
      case MissionCardQuickAction.duration:
        await _editDuration(mission);
        return;
      case MissionCardQuickAction.skills:
        await _editSkills(mission);
        return;
      case MissionCardQuickAction.move:
        await _moveMission(mission);
        return;
      default:
        return;
    }
  }

  Future<void> _rescheduleMission(Mission mission) async {
    final now = DateTime.now();
    final firstDate = now.subtract(const Duration(days: 365));
    final lastDate = now.add(const Duration(days: 365 * 4));
    final selected = await showDatePicker(
      context: context,
      initialDate: clampDate(mission.dueDate ?? now, firstDate, lastDate),
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (selected == null || mission.id == null) return;
    await _updateMission(mission.copyWith(dueDate: selected));
  }

  Future<void> _editRecurrence(Mission mission) async {
    if (mission.id == null) return;
    final selection = await showDialog<RecurrenceSelection>(
      context: context,
      builder: (_) => RecurrenceDialog(
        type: mission.recurrenceType,
        interval: mission.recurrenceInterval,
      ),
    );
    if (!mounted || selection == null) return;
    await _updateMission(
      mission.copyWith(
        recurrenceType: selection.type,
        recurrenceInterval: selection.interval,
        isRecurring: selection.type != null,
      ),
    );
  }

  Future<void> _editDuration(Mission mission) async {
    if (mission.id == null) return;
    final minutes = await showDialog<int>(
      context: context,
      builder: (_) => DurationDialog(minutes: mission.estimatedDuration),
    );
    if (!mounted || minutes == null) return;
    await _updateMission(mission.copyWith(estimatedDuration: minutes));
  }

  Future<void> _editSkills(Mission mission) async {
    final l10n = AppLocalizations.of(context);
    final availableSkills = context.read<SkillProvider>().skills;
    final Set<int> selected = mission.skillIds.toSet();

    final updated = await showDialog<Set<int>>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppTheme.surface,
          title: Text(l10n.translate('mission_menu_skills')),
          content: StatefulBuilder(
            builder: (context, setState) {
              return SizedBox(
                width: 320,
                child: ListView(
                  shrinkWrap: true,
                  children: availableSkills
                      .where((skill) => skill.id != null)
                      .map(
                        (skill) => CheckboxListTile(
                          title: Text(skill.name),
                          value: selected.contains(skill.id),
                          onChanged: (value) {
                            if (skill.id == null) return;
                            setState(() {
                              if (value == true) {
                                selected.add(skill.id!);
                              } else {
                                selected.remove(skill.id!);
                              }
                            });
                          },
                        ),
                      )
                      .toList(),
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.translate('cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, selected),
              child: Text(l10n.translate('apply')),
            ),
          ],
        );
      },
    );

    if (!mounted || updated == null || mission.id == null) return;
    await _updateMission(mission.copyWith(skillIds: updated.toList()));
  }

  Future<void> _moveMission(Mission mission) async {
    final l10n = AppLocalizations.of(context);
    final parents = MissionHierarchy.availableParents(
      mission.id,
      context.read<MissionProvider>().missions,
    );
    int? selected = mission.parentMissionId;

    // The record tells "no parent" apart from a dismissed dialog.
    final choice = await showDialog<({int? parentId})>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppTheme.surface,
          title: Text(l10n.translate('mission_menu_move')),
          content: StatefulBuilder(
            builder: (context, setState) {
              return SizedBox(
                width: 320,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    ListTile(
                      title: Text(l10n.translate('none')),
                      leading: Icon(
                        selected == null
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: selected == null
                            ? AppTheme.primary
                            : AppTheme.textSecondary,
                      ),
                      onTap: () => setState(() => selected = null),
                    ),
                    ...parents.map(
                      (option) => ListTile(
                        title: Text(option.title),
                        leading: Icon(
                          selected == option.id
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: selected == option.id
                              ? AppTheme.primary
                              : AppTheme.textSecondary,
                        ),
                        onTap: () => setState(() => selected = option.id),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.translate('cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, (parentId: selected)),
              child: Text(l10n.translate('apply')),
            ),
          ],
        );
      },
    );

    if (mission.id == null || !mounted || choice == null) return;
    await _updateMission(mission.copyWith(parentMissionId: choice.parentId));
  }

  Future<bool> _confirmDelete(Mission mission) async {
    final l10n = AppLocalizations.of(context);
    final id = mission.id;
    final subtasks = id == null
        ? 0
        : MissionHierarchy.descendantIds(
            id,
            context.read<MissionProvider>().missions,
          ).length;
    final question = '${l10n.translate('confirm_delete')} ${mission.title}';
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: Text(l10n.translate('confirm')),
        content: Text(
          subtasks == 0
              ? question
              : '$question\n\n${l10n.translate('delete_subtasks_warning').replaceFirst('{count}', '$subtasks')}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.translate('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              l10n.translate('delete'),
              style: const TextStyle(color: AppTheme.accentRed),
            ),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  String? _timeWarningForMission(Mission mission, List<Mission> allMissions) {
    if (!_isDueToday(mission) || (mission.estimatedDuration ?? 0) <= 0) {
      return null;
    }
    final player = context.read<PlayerProvider>().player;
    if (player == null || player.energyMode != 'auto') return null;
    final result = DailyTimeBudgetAdvisor.assess(
      now: DateTime.now(),
      wakeUpTime: player.wakeUpTime,
      sleepTime: player.sleepTime,
      missions: allMissions,
    );
    return result.exceedsAvailableTime ? result.message : null;
  }

  bool _isDueToday(Mission mission) {
    final dueDate = mission.dueDate;
    if (dueDate == null) return false;
    final now = DateTime.now();
    return dueDate.year == now.year &&
        dueDate.month == now.month &&
        dueDate.day == now.day;
  }
}
