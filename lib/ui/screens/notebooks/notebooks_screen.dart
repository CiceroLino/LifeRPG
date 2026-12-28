import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/default_content_templates.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/notebook.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/notebook_provider.dart';
import 'notebook_detail_screen.dart';

class NotebooksScreen extends StatefulWidget {
  const NotebooksScreen({super.key});

  @override
  State<NotebooksScreen> createState() => _NotebooksScreenState();
}

class _NotebooksScreenState extends State<NotebooksScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<NotebookProvider>().loadNotebooks();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Consumer<NotebookProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        final notebooks = provider.filteredNotebooks;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('notebook-search-field'),
                      controller: _searchController,
                      onChanged: provider.setSearchQuery,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: AppTheme.surface,
                        hintText: l10n.translate('search_notebooks'),
                        hintStyle: const TextStyle(
                          color: AppTheme.textSecondary,
                        ),
                        prefixIcon: const Icon(
                          Icons.search,
                          color: AppTheme.textSecondary,
                        ),
                        suffixIcon: provider.searchQuery.isEmpty
                            ? null
                            : IconButton(
                                tooltip: l10n.translate('search_clear'),
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  provider.setSearchQuery('');
                                },
                              ),
                        border: const OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: l10n.translate('new_notebook'),
                    icon: const Icon(Icons.add),
                    onPressed: () => _showNotebookDialog(context),
                  ),
                  const SizedBox(width: 4),
                  PopupMenuButton<NotebookTemplate>(
                    tooltip: 'Templates',
                    icon: const Icon(Icons.library_add_outlined),
                    onSelected: (template) =>
                        _createNotebookFromTemplate(context, template),
                    itemBuilder: (context) => DefaultContentTemplates
                        .notebookTemplates
                        .map(
                          (template) => PopupMenuItem(
                            value: template,
                            child: Text(template.name),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: notebooks.isEmpty
                  ? _NotebookEmptyState(
                      message: provider.searchQuery.isEmpty
                          ? l10n.translate('no_notebooks_yet')
                          : l10n.translate('no_notebooks_found'),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 88),
                      itemCount: notebooks.length,
                      itemBuilder: (context, index) {
                        final notebook = notebooks[index];
                        return _NotebookCard(
                          notebook: notebook,
                          noteCount:
                              provider.noteCountsByNotebook[notebook.id] ?? 0,
                          onTap: () => _openNotebook(context, notebook),
                          onEdit: () =>
                              _showNotebookDialog(context, notebook: notebook),
                          onArchive: notebook.id == null
                              ? null
                              : () => provider.archiveNotebook(notebook.id!),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openNotebook(BuildContext context, Notebook notebook) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotebookDetailScreen(notebook: notebook),
      ),
    );
    if (!context.mounted) return;
    await context.read<NotebookProvider>().loadNotebooks();
  }

  Future<void> _showNotebookDialog(
    BuildContext context, {
    Notebook? notebook,
  }) async {
    final provider = context.read<NotebookProvider>();
    final draft = await showDialog<({String name, String description})>(
      context: context,
      builder: (_) => _NotebookDialog(notebook: notebook),
    );
    if (draft == null) return;
    if (notebook == null) {
      await provider.addNotebook(
        Notebook(name: draft.name, description: draft.description),
      );
    } else {
      await provider.updateNotebook(
        notebook.copyWith(name: draft.name, description: draft.description),
      );
    }
  }

  Future<void> _createNotebookFromTemplate(
    BuildContext context,
    NotebookTemplate template,
  ) async {
    await context.read<NotebookProvider>().addNotebook(
      Notebook(name: template.name, description: template.description),
    );
  }
}

class _NotebookDialog extends StatefulWidget {
  const _NotebookDialog({this.notebook});

  final Notebook? notebook;

  @override
  State<_NotebookDialog> createState() => _NotebookDialogState();
}

class _NotebookDialogState extends State<_NotebookDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.notebook?.name ?? '');
  late final _description = TextEditingController(
    text: widget.notebook?.description ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() {
    // An invalid name keeps the dialog open, so the typed text is not lost.
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, (
      name: _name.text.trim(),
      description: _description.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      backgroundColor: AppTheme.surface,
      title: Text(
        l10n.translate(
          widget.notebook == null ? 'new_notebook' : 'edit_notebook',
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const Key('notebook-name-field'),
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.translate('notebook_name'),
                border: const OutlineInputBorder(),
              ),
              validator: (value) => (value ?? '').trim().isEmpty
                  ? l10n.translate('name_required')
                  : null,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              decoration: InputDecoration(
                labelText: l10n.translate('description'),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.translate('cancel')),
        ),
        TextButton(onPressed: _save, child: Text(l10n.translate('save'))),
      ],
    );
  }
}

class _NotebookEmptyState extends StatelessWidget {
  const _NotebookEmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.menu_book_outlined,
              color: AppTheme.textSecondary,
              size: 56,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotebookCard extends StatelessWidget {
  const _NotebookCard({
    required this.notebook,
    required this.noteCount,
    required this.onTap,
    required this.onEdit,
    required this.onArchive,
  });

  final Notebook notebook;
  final int noteCount;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback? onArchive;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final countLabel = noteCount == 1
        ? l10n.translate('one_note')
        : l10n
              .translate('notes_count')
              .replaceFirst('{count}', noteCount.toString());

    return Card(
      color: AppTheme.surface,
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ListTile(
        onTap: onTap,
        leading: const Icon(Icons.menu_book_outlined, color: AppTheme.primary),
        title: Text(
          notebook.name,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (notebook.description.isNotEmpty) Text(notebook.description),
            Text(countLabel),
          ],
        ),
        trailing: PopupMenuButton<String>(
          tooltip: l10n.translate('more_options'),
          onSelected: (value) {
            if (value == 'edit') onEdit();
            if (value == 'archive') onArchive?.call();
          },
          itemBuilder: (context) => [
            PopupMenuItem(value: 'edit', child: Text(l10n.translate('edit'))),
            PopupMenuItem(
              value: 'archive',
              child: Text(l10n.translate('archive')),
            ),
          ],
        ),
      ),
    );
  }
}
