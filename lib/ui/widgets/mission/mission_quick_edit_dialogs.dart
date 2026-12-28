import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';

typedef RecurrenceSelection = ({String? type, int? interval});

/// Returns the new recurrence, or null when the dialog is dismissed.
class RecurrenceDialog extends StatefulWidget {
  const RecurrenceDialog({super.key, this.type, this.interval});

  static const types = [
    'once',
    'continuous',
    'daily',
    'weekly',
    'monthly',
    'yearly',
  ];
  static const maxInterval = 999;

  final String? type;
  final int? interval;

  @override
  State<RecurrenceDialog> createState() => _RecurrenceDialogState();
}

class _RecurrenceDialogState extends State<RecurrenceDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _interval;
  late String _type;

  @override
  void initState() {
    super.initState();
    final type = widget.type ?? 'once';
    // Unknown types already behave as daily when a mission is completed.
    _type = RecurrenceDialog.types.contains(type) ? type : 'daily';
    _interval = TextEditingController(text: '${widget.interval ?? 1}');
  }

  @override
  void dispose() {
    _interval.dispose();
    super.dispose();
  }

  bool get _hasInterval => _type != 'once' && _type != 'continuous';

  void _apply() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop<RecurrenceSelection>(context, (
      type: _type == 'once' ? null : _type,
      interval: _hasInterval ? int.parse(_interval.text.trim()) : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      backgroundColor: AppTheme.surface,
      title: Text(l10n.translate('mission_menu_recurrence')),
      content: SizedBox(
        width: 320,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _type,
                items: [
                  for (final type in RecurrenceDialog.types)
                    DropdownMenuItem(
                      value: type,
                      child: Text(l10n.translate('mission_recurrence_$type')),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _type = value);
                },
              ),
              if (_hasInterval) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _interval,
                  decoration: InputDecoration(
                    labelText: l10n.translate('recurrence_interval'),
                    border: const OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    final interval = int.tryParse(value?.trim() ?? '');
                    final valid =
                        interval != null &&
                        interval >= 1 &&
                        interval <= RecurrenceDialog.maxInterval;
                    return valid
                        ? null
                        : l10n.translate('recurrence_interval_invalid');
                  },
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.translate('cancel')),
        ),
        TextButton(onPressed: _apply, child: Text(l10n.translate('apply'))),
      ],
    );
  }
}

/// Returns the duration in minutes, or null when the dialog is dismissed.
class DurationDialog extends StatefulWidget {
  const DurationDialog({super.key, this.minutes});

  final int? minutes;

  @override
  State<DurationDialog> createState() => _DurationDialogState();
}

class _DurationDialogState extends State<DurationDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _minutes = TextEditingController(
    text: widget.minutes?.toString() ?? '',
  );

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  void _apply() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, int.parse(_minutes.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      backgroundColor: AppTheme.surface,
      title: Text(l10n.translate('mission_menu_duration')),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _minutes,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: l10n.translate('duration_minutes'),
            border: const OutlineInputBorder(),
          ),
          validator: (value) {
            final minutes = int.tryParse(value?.trim() ?? '');
            return minutes == null || minutes < 0 || minutes > 60
                ? l10n.translate('duration_invalid')
                : null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.translate('cancel')),
        ),
        TextButton(onPressed: _apply, child: Text(l10n.translate('apply'))),
      ],
    );
  }
}

/// Returns the edited notes, or null when the dialog is dismissed.
class MissionNotesDialog extends StatefulWidget {
  const MissionNotesDialog({super.key, required this.notes});

  final String notes;

  @override
  State<MissionNotesDialog> createState() => _MissionNotesDialogState();
}

class _MissionNotesDialogState extends State<MissionNotesDialog> {
  late final _notes = TextEditingController(text: widget.notes);

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      backgroundColor: AppTheme.background,
      title: Text(l10n.translate('edit_notes')),
      content: TextField(
        controller: _notes,
        minLines: 4,
        maxLines: 8,
        decoration: const InputDecoration(border: OutlineInputBorder()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.translate('cancel')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _notes.text.trim()),
          child: Text(l10n.translate('apply')),
        ),
      ],
    );
  }
}
