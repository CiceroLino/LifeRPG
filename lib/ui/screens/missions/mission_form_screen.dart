import '../../widgets/common/mission_warning.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/constants/default_content_templates.dart';
import '../../../core/utils/date_bounds.dart';
import '../../../core/utils/reward_point_advisor.dart';
import '../../../core/utils/xp_calculator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/mission.dart';
import '../../../data/models/mission_reward_drop.dart';
import '../../../data/models/reward.dart';
import '../../../data/models/skill.dart';
import '../../../data/repositories/mission_completion_history_repository.dart';
import '../../../providers/mission_provider.dart';
import '../../../providers/reward_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/skill_provider.dart';
import '../../screens/map/location_picker_screen.dart';
import '../../widgets/common/reward_picker_dialog.dart';
import 'mission_icon_assets.dart';

class MissionFormScreen extends StatefulWidget {
  final int? initialParentMissionId;

  const MissionFormScreen({super.key, this.initialParentMissionId});

  @override
  State<MissionFormScreen> createState() => _MissionFormScreenState();
}

class _MissionFormScreenState extends State<MissionFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _notesController = TextEditingController();
  final _reminderNoteController = TextEditingController();
  final _durationController = TextEditingController(text: '30');

  bool _isSaving = false;
  int _rewardPoints = 5;
  double _difficulty = 50;
  double _urgency = 50;
  double _fear = 30;
  DateTime? _dueDate;
  DateTime? _reminderAt;
  String _recurrence = 'once';
  int? _parentMissionId;
  final Set<int> _selectedSkills = {};
  final List<MissionRewardDrop> _rewardDrops = [];
  String _iconAsset = missionIconOptions.first;
  bool _isCompleted = false;
  MissionLocationSelection? _location;
  final MissionCompletionHistoryRepository _historyRepository =
      MissionCompletionHistoryRepository();
  List<RewardPointHistorySample> _historicalRewardSamples = const [];

  @override
  void initState() {
    super.initState();
    _parentMissionId = widget.initialParentMissionId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SkillProvider>().loadSkills();
      context.read<MissionProvider>().loadMissions();
      context.read<RewardProvider>().loadRewards();
      _loadRewardHistorySamples();
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _notesController.dispose();
    _reminderNoteController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skillProvider = context.watch<SkillProvider>();
    final rewardProvider = context.watch<RewardProvider>();
    final missions = context.watch<MissionProvider>().missions;
    final xpPreview = _xpPreview;
    final recommendedRewardPoints = _recommendedRewardPoints;

    return Scaffold(
      appBar: AppBar(title: const Text('Nova Missão')),
      floatingActionButton: FloatingActionButton(
        onPressed: _isSaving ? null : _save,
        child: const Icon(Icons.check),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Section(title: 'Templates'),
            _MissionTemplatePicker(onSelected: _applyMissionTemplate),
            const SizedBox(height: 16),
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Missão (Título)'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Informe o título' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descController,
              decoration: const InputDecoration(labelText: 'Descrição curta'),
              minLines: 2,
              maxLines: 4,
            ),
            const SizedBox(height: 16),
            _Section(title: 'Quest Log'),
            TextFormField(
              controller: _notesController,
              decoration: const InputDecoration(
                labelText: 'Notas da missão',
                prefixIcon: Icon(Icons.menu_book_outlined),
              ),
              minLines: 3,
              maxLines: 6,
            ),
            const SizedBox(height: 16),
            _Section(title: 'Parâmetros (XP)'),
            _SliderField(
              label: 'Dificuldade',
              attribute: MissionAttribute.difficulty,
              value: _difficulty,
              onChanged: (v) => setState(() => _difficulty = v),
            ),
            _SliderField(
              label: 'Urgência',
              attribute: MissionAttribute.urgency,
              value: _urgency,
              onChanged: (v) => setState(() => _urgency = v),
            ),
            _SliderField(
              label: 'Medo',
              attribute: MissionAttribute.fear,
              value: _fear,
              onChanged: (v) => setState(() => _fear = v),
            ),
            const SizedBox(height: 8),
            _StrategyPreview(
              icon: Icons.stars,
              label: 'XP calculado',
              value: '$xpPreview XP',
            ),
            const SizedBox(height: 16),
            _Section(title: 'Skills'),
            if (skillProvider.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: skillProvider.skills
                    .map(
                      (skill) => FilterChip(
                        label: Text(skill.name),
                        selected: _selectedSkills.contains(skill.id),
                        onSelected: (sel) => setState(() {
                          if (skill.id == null) return;
                          sel
                              ? _selectedSkills.add(skill.id!)
                              : _selectedSkills.remove(skill.id!);
                        }),
                      ),
                    )
                    .toList(),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('create-skill-button'),
                onPressed: _createSkillInline,
                icon: const Icon(Icons.add),
                label: const Text('+ Nova skill'),
              ),
            ),
            const SizedBox(height: 16),
            _Section(title: 'Relacionamento'),
            DropdownButtonFormField<int>(
              initialValue: _parentMissionId,
              decoration: const InputDecoration(labelText: 'Parent Mission'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Nenhuma')),
                ...missions
                    .where((m) => m.id != null)
                    .map(
                      (m) =>
                          DropdownMenuItem(value: m.id, child: Text(m.title)),
                    ),
              ],
              onChanged: (v) => setState(() => _parentMissionId = v),
            ),
            const SizedBox(height: 16),
            _Section(title: 'Datas'),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(
                      _dueDate == null
                          ? 'Definir vencimento'
                          : 'Due: ${_dueDate!.toLocal().toString().split(' ').first}',
                    ),
                    onPressed: _pickDate,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey(_recurrence),
              initialValue: _recurrence,
              decoration: const InputDecoration(labelText: 'Repetition'),
              items: const [
                DropdownMenuItem(value: 'once', child: Text('Once')),
                DropdownMenuItem(
                  value: 'continuous',
                  child: Text('Continuous'),
                ),
                DropdownMenuItem(value: 'daily', child: Text('Daily')),
                DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
                DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                DropdownMenuItem(value: 'yearly', child: Text('Yearly')),
              ],
              onChanged: (v) => setState(() => _recurrence = v ?? 'once'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.notifications_outlined, size: 18),
              label: Text(
                _reminderAt == null
                    ? 'Definir lembrete'
                    : 'Lembrete: ${_reminderAt!.toLocal().toString().substring(0, 16)}',
              ),
              onPressed: _pickReminder,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reminderNoteController,
              decoration: const InputDecoration(
                labelText: 'Reminder Rune',
                prefixIcon: Icon(Icons.edit_notifications_outlined),
              ),
              minLines: 2,
              maxLines: 4,
            ),
            const SizedBox(height: 16),
            _Section(title: 'Local'),
            OutlinedButton.icon(
              icon: const Icon(Icons.location_on_outlined, size: 18),
              label: Text(_location?.name ?? _locationLabel),
              onPressed: _pickLocation,
            ),
            if (_location != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _location = null),
                  icon: const Icon(Icons.clear),
                  label: const Text('Limpar local'),
                ),
              ),
            const SizedBox(height: 16),
            _Section(title: 'Duração e Recompensa'),
            TextFormField(
              controller: _durationController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Duration (min, 0-60)',
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickReward,
              borderRadius: BorderRadius.circular(10),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Reward Points',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      _rewardPoints.toString(),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const FaIcon(
                      FontAwesomeIcons.gem,
                      size: 16,
                      color: AppTheme.primary,
                    ),
                    const Spacer(),
                    TextButton(
                      key: const Key('use-recommended-rp-button'),
                      onPressed: () => setState(
                        () => _rewardPoints = recommendedRewardPoints,
                      ),
                      child: Text('Usar $recommendedRewardPoints RP'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _Section(title: 'Drops de Recompensa'),
            _RewardDropsEditor(
              drops: _rewardDrops,
              rewards: rewardProvider.rewards,
              onAdd: _pickRewardDrop,
              onRemove: (drop) => setState(() => _rewardDrops.remove(drop)),
            ),
            const SizedBox(height: 16),
            _Section(title: 'Icon'),
            OutlinedButton.icon(
              onPressed: _pickIcon,
              icon: SvgPicture.asset(
                normalizeMissionIconAsset(_iconAsset),
                width: 20,
                height: 20,
                placeholderBuilder: (_) => const SizedBox(
                  width: 20,
                  height: 20,
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
                errorBuilder: (_, error, stackTrace) =>
                    const Icon(Icons.image_not_supported, size: 18),
              ),
              label: const Text('Escolher ícone'),
            ),
            const SizedBox(height: 16),
            SwitchListTile.adaptive(
              title: const Text('Mission Complete'),
              value: _isCompleted,
              onChanged: (v) => setState(() => _isCompleted = v),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              key: const Key('save-mission-button'),
              onPressed: _isSaving ? null : _save,
              icon: const Icon(Icons.save),
              label: const Text('Salvar Missão'),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  int get _xpPreview => XPCalculator.calculateMissionXP(
    difficulty: _difficulty.round(),
    urgency: _urgency.round(),
    fear: _fear.round(),
  );

  int get _recommendedRewardPoints =>
      RewardPointAdvisor.recommendMissionRewardPoints(
        xpReward: _xpPreview,
        isChildMission: _parentMissionId != null,
        recurrenceType: _recurrence == 'once' ? null : _recurrence,
        historicalSamples: _historicalRewardSamples,
      );

  void _applyMissionTemplate(MissionTemplate template) {
    final xpReward = XPCalculator.calculateMissionXP(
      difficulty: template.difficulty,
      urgency: template.urgency,
      fear: template.fear,
    );
    setState(() {
      _titleController.text = template.title;
      _descController.text = template.description;
      _notesController.text = template.notes;
      _durationController.text = template.durationMinutes.toString();
      _difficulty = template.difficulty.toDouble();
      _urgency = template.urgency.toDouble();
      _fear = template.fear.toDouble();
      _recurrence = template.recurrence;
      _iconAsset = template.iconAsset;
      _rewardPoints = RewardPointAdvisor.recommendMissionRewardPoints(
        xpReward: xpReward,
        isChildMission: _parentMissionId != null,
        recurrenceType: template.recurrence == 'once'
            ? null
            : template.recurrence,
        historicalSamples: _historicalRewardSamples,
      );
    });
  }

  Future<void> _loadRewardHistorySamples() async {
    try {
      final events = await _historyRepository.getAll();
      if (!mounted) return;
      setState(() {
        _historicalRewardSamples = events
            .map(
              (event) => RewardPointHistorySample(
                xpReward: event.xpGranted,
                rewardPoints: event.rewardPointsGranted,
              ),
            )
            .toList();
      });
    } catch (_) {
      // Keep fallback behavior when historical data is temporarily unavailable.
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: DateTime(now.year + 5),
    );
    if (!mounted || picked == null) return;
    setState(() => _dueDate = picked);
  }

  Future<void> _pickReward() async {
    final result = await showDialog<int>(
      context: context,
      builder: (context) => RewardPickerDialog(initialValue: _rewardPoints),
    );

    if (!mounted || result == null) return;
    setState(() => _rewardPoints = result);
  }

  Future<void> _createSkillInline() async {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

    final created = await showDialog<(String, String)>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nova skill'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('new-skill-name-field'),
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Nome'),
              autofocus: true,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('new-skill-description-field'),
              controller: descriptionController,
              decoration: const InputDecoration(
                labelText: 'Descrição (opcional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isEmpty) {
                return;
              }
              Navigator.pop(dialogContext, (
                name,
                descriptionController.text.trim(),
              ));
            },
            child: const Text('Criar'),
          ),
        ],
      ),
    );

    if (created == null || !mounted) return;

    final createdSkillId = await context.read<SkillProvider>().addSkill(
      Skill(name: created.$1, description: created.$2),
    );
    if (!mounted) return;
    if (createdSkillId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível criar a skill.')),
      );
      return;
    }

    setState(() {
      _selectedSkills.add(createdSkillId);
    });
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;

    final duration = int.tryParse(_durationController.text.trim()) ?? 0;

    final isRecurring = _recurrence != 'once';
    final recurrenceType = _recurrence == 'once' ? null : _recurrence;
    final status = _isCompleted ? 'completed' : 'active';
    final completedAt = _isCompleted ? DateTime.now() : null;

    final mission = Mission(
      title: _titleController.text.trim(),
      description: _descController.text.trim(),
      notes: _notesController.text.trim(),
      reminderNote: _reminderNoteController.text.trim(),
      difficulty: _difficulty.round(),
      urgency: _urgency.round(),
      fear: _fear.round(),
      xpReward: _xpPreview,
      estimatedDuration: duration.clamp(0, 60),
      rewardPoints: _rewardPoints,
      dueDate: _dueDate,
      reminderAt: _reminderAt,
      isRecurring: isRecurring,
      recurrenceType: recurrenceType,
      status: status,
      completedAt: completedAt,
      parentMissionId: _parentMissionId,
      icon: _iconAsset,
      locationName: _location?.name,
      latitude: _location?.latitude,
      longitude: _location?.longitude,
      skillIds: _selectedSkills.toList(),
    );

    final provider = context.read<MissionProvider>();
    final enabled = context.read<SettingsProvider>().notificationsEnabled;
    setState(() => _isSaving = true);
    try {
      final id = await provider.addMission(
        mission,
        notificationsEnabled: enabled,
        rewardDrops: _rewardDrops,
      );
      if (id == null) throw StateError(provider.error ?? 'Save failed');
      if (mounted) {
        showMissionWarning(context, provider.warning);
        Navigator.pop(context);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar missão: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickRewardDrop() async {
    final rewards = context.read<RewardProvider>().rewards;
    final result = await showDialog<MissionRewardDrop>(
      context: context,
      builder: (context) => _RewardDropDialog(rewards: rewards),
    );
    if (!mounted || result == null) return;
    setState(() => _rewardDrops.add(result));
  }

  String get _locationLabel {
    final location = _location;
    if (location == null) return 'Definir local da missão';
    return '${location.latitude.toStringAsFixed(4)}, ${location.longitude.toStringAsFixed(4)}';
  }

  Future<void> _pickReminder() async {
    final now = DateTime.now();
    final lastDate = now.add(const Duration(days: 365 * 5));
    final date = await showDatePicker(
      context: context,
      initialDate: clampDate(_reminderAt ?? _dueDate ?? now, now, lastDate),
      firstDate: now,
      lastDate: lastDate,
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_reminderAt ?? DateTime.now()),
    );
    if (!mounted || time == null) return;
    setState(() {
      _reminderAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _pickLocation() async {
    final result = await Navigator.of(context).push<MissionLocationSelection>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(initialLocation: _location),
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _location = result);
  }

  Future<void> _pickIcon() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppTheme.surface,
      builder: (context) {
        return SizedBox(
          height: 360,
          child: GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
            ),
            itemCount: missionIconOptions.length,
            itemBuilder: (context, index) {
              final asset = missionIconOptions[index];
              final isSelected = asset == normalizeMissionIconAsset(_iconAsset);
              return GestureDetector(
                onTap: () => Navigator.pop(context, asset),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected ? AppTheme.primary : AppTheme.border,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  padding: const EdgeInsets.all(10),
                  child: SvgPicture.asset(
                    asset,
                    placeholderBuilder: (_) => const SizedBox(
                      child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                    errorBuilder: (_, error, stackTrace) =>
                        const Icon(Icons.image_not_supported),
                  ),
                ),
              );
            },
          ),
        );
      },
    );

    if (selected != null) {
      setState(() => _iconAsset = selected);
    }
  }
}

class _SliderField extends StatelessWidget {
  final String label;
  final MissionAttribute attribute;
  final double value;
  final ValueChanged<double> onChanged;

  const _SliderField({
    required this.label,
    required this.attribute,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${value.toStringAsFixed(0)}%'),
          ],
        ),
        Slider(
          value: value,
          min: 0,
          max: 100,
          divisions: 100,
          label: '${value.toStringAsFixed(0)}%',
          onChanged: onChanged,
        ),
        Text(
          '${XPCalculator.attributeBand(value.round())}: '
          '${XPCalculator.attributeGuideLabel(attribute, value.round())}',
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}

class _StrategyPreview extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StrategyPreview({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.primary, size: 18),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(color: AppTheme.textSecondary)),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _RewardDropsEditor extends StatelessWidget {
  final List<MissionRewardDrop> drops;
  final List<Reward> rewards;
  final VoidCallback onAdd;
  final ValueChanged<MissionRewardDrop> onRemove;

  const _RewardDropsEditor({
    required this.drops,
    required this.rewards,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final rewardById = {
      for (final reward in rewards)
        if (reward.id != null) reward.id!: reward,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (drops.isEmpty)
          const Text(
            'Nenhum drop vinculado.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          )
        else
          ...drops.map((drop) {
            final reward = rewardById[drop.rewardId];
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.auto_awesome, color: AppTheme.primary),
              title: Text(reward?.name ?? 'Reward #${drop.rewardId}'),
              subtitle: Text(
                '${drop.chancePercent}% de chance | qtd. ${drop.quantity}',
              ),
              trailing: IconButton(
                tooltip: 'Remover drop',
                onPressed: () => onRemove(drop),
                icon: const Icon(Icons.close),
              ),
            );
          }),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: rewards.isEmpty ? null : onAdd,
            icon: const Icon(Icons.add),
            label: Text(
              rewards.isEmpty
                  ? 'Cadastre uma recompensa antes'
                  : 'Adicionar drop',
            ),
          ),
        ),
      ],
    );
  }
}

class _RewardDropDialog extends StatefulWidget {
  final List<Reward> rewards;

  const _RewardDropDialog({required this.rewards});

  @override
  State<_RewardDropDialog> createState() => _RewardDropDialogState();
}

class _RewardDropDialogState extends State<_RewardDropDialog> {
  int? _rewardId;
  double _chance = 25;
  final _quantityController = TextEditingController(text: '1');

  @override
  void initState() {
    super.initState();
    _rewardId = widget.rewards.isEmpty ? null : widget.rewards.first.id;
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Drop da missão'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
            initialValue: _rewardId,
            decoration: const InputDecoration(labelText: 'Recompensa'),
            items: widget.rewards
                .where((reward) => reward.id != null)
                .map(
                  (reward) => DropdownMenuItem(
                    value: reward.id,
                    child: Text(reward.name),
                  ),
                )
                .toList(),
            onChanged: (value) => setState(() => _rewardId = value),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('Chance'),
              Expanded(
                child: Slider(
                  value: _chance,
                  min: 0,
                  max: 100,
                  divisions: 20,
                  label: '${_chance.round()}%',
                  onChanged: (value) => setState(() => _chance = value),
                ),
              ),
              SizedBox(width: 42, child: Text('${_chance.round()}%')),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _quantityController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Quantidade'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: _rewardId == null
              ? null
              : () {
                  Navigator.pop(
                    context,
                    MissionRewardDrop(
                      missionId: 0,
                      rewardId: _rewardId!,
                      chancePercent: _chance.round(),
                      quantity:
                          int.tryParse(_quantityController.text.trim()) ?? 1,
                    ),
                  );
                },
          child: const Text('Adicionar'),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  const _Section({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: AppTheme.textSecondary,
        ),
      ),
    );
  }
}

class _MissionTemplatePicker extends StatelessWidget {
  final ValueChanged<MissionTemplate> onSelected;

  const _MissionTemplatePicker({required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: DefaultContentTemplates.missionTemplates
          .map(
            (template) => ActionChip(
              avatar: const Icon(Icons.auto_awesome_outlined, size: 16),
              label: Text(template.label),
              onPressed: () => onSelected(template),
            ),
          )
          .toList(),
    );
  }
}
