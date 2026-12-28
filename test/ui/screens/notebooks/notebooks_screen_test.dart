import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:liferpg/data/models/note.dart';
import 'package:liferpg/data/models/notebook.dart';
import 'package:liferpg/l10n/app_localizations.dart';
import 'package:liferpg/providers/notebook_provider.dart';
import 'package:liferpg/ui/screens/notebooks/notebook_detail_screen.dart';
import 'package:liferpg/ui/screens/notebooks/notebooks_screen.dart';

class FakeNotebookProvider extends NotebookProvider {
  FakeNotebookProvider(this.fakeNotebooks);

  final List<Notebook> fakeNotebooks;

  @override
  List<Notebook> get filteredNotebooks => fakeNotebooks;

  @override
  List<Notebook> get notebooks => fakeNotebooks;

  @override
  Map<int, int> get noteCountsByNotebook => {
    for (final notebook in fakeNotebooks)
      if (notebook.id != null) notebook.id!: 2,
  };

  @override
  bool get isLoading => false;

  @override
  Future<void> loadNotebooks() async {}
}

void main() {
  testWidgets('shows notebook empty state and add action', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<NotebookProvider>.value(
        value: FakeNotebookProvider(const []),
        child: const MaterialApp(
          localizationsDelegates: [AppLocalizations.delegate],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: NotebooksScreen()),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('No notebooks yet'), findsOneWidget);
    expect(find.byTooltip('New notebook'), findsOneWidget);
  });

  testWidgets('renders notebook cards with note counts', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<NotebookProvider>.value(
        value: FakeNotebookProvider([
          Notebook(id: 1, name: 'Field Journal', description: 'Routes'),
        ]),
        child: const MaterialApp(
          localizationsDelegates: [AppLocalizations.delegate],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: NotebooksScreen()),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Field Journal'), findsOneWidget);
    expect(find.text('Routes'), findsOneWidget);
    expect(find.text('2 notes'), findsOneWidget);
  });

  testWidgets('an empty name keeps the notebook dialog and its text', (
    tester,
  ) async {
    final provider = _RecordingNotebookProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider<NotebookProvider>.value(
        value: provider,
        child: const MaterialApp(
          localizationsDelegates: [AppLocalizations.delegate],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: NotebooksScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('New notebook'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Typed description');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a name.'), findsOneWidget);
    expect(find.text('Typed description'), findsOneWidget);
    expect(provider.added, isEmpty);

    await tester.enterText(
      find.byKey(const Key('notebook-name-field')),
      ' Journal ',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(provider.added.single.name, 'Journal');
    expect(provider.added.single.description, 'Typed description');
  });

  testWidgets('an empty title keeps the note dialog and its text', (
    tester,
  ) async {
    final provider = _RecordingNotebookProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider<NotebookProvider>.value(
        value: provider,
        child: MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate],
          supportedLocales: AppLocalizations.supportedLocales,
          home: NotebookDetailScreen(notebook: Notebook(id: 7, name: 'Book')),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('note-body-field')), 'Body');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a title.'), findsOneWidget);
    expect(find.text('Body'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('note-title-field')), 'Title');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(provider.addedNotes.single.notebookId, 7);
    expect(provider.addedNotes.single.body, 'Body');
  });
}

class _RecordingNotebookProvider extends FakeNotebookProvider {
  _RecordingNotebookProvider() : super(const []);

  final added = <Notebook>[];
  final addedNotes = <Note>[];

  @override
  Future<void> loadNotes(int notebookId) async {}

  @override
  Future<int?> addNotebook(Notebook notebook) async {
    added.add(notebook);
    return 1;
  }

  @override
  Future<int?> addNote(Note note) async {
    addedNotes.add(note);
    return 1;
  }
}
