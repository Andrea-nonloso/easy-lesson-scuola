import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';

/// Cerca una classe o un docente: una casella al centro e l'interruttore Classe/Docente, come nella vecchia app.
/// I risultati compaiono solo mentre si scrive. Restituisce quello scelto con Navigator.pop.
class PickPage extends StatefulWidget {
  const PickPage({super.key, required this.title, this.startWithTeachers = false});

  final String title;
  final bool startWithTeachers;

  @override
  State<PickPage> createState() => _PickPageState();
}

class _PickPageState extends State<PickPage> {
  final _q = TextEditingController();
  late bool _prof = widget.startWithTeachers;

  @override
  void initState() {
    super.initState();
    final store = StoreScope.read(context);
    if (store.classi.isEmpty || store.listsError != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => store.loadLists());
    }
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Widget _results(AppStore store) {
    final all = _prof ? store.docenti : store.classi;
    if (all.isEmpty) {
      if (store.listsLoading) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        text: tr('Non riesco a scaricare l\'elenco. Controlla la connessione.', 'Can\'t download the list. Check your connection.'),
        action: tr('Riprova', 'Retry'),
        onAction: store.loadLists,
      );
    }
    final q = normalizeSearch(_q.text);
    if (q.isEmpty) return const SizedBox.shrink();
    final found = [
      for (final n in all)
        if (normalizeSearch(n).contains(q) || normalizeSearch(_prof ? teacherLabel(n) : n).contains(q)) n,
    ];
    if (found.isEmpty) {
      return Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(tr('Nessun risultato', 'No results'))));
    }
    return Column(
      children: [
        for (final n in found.take(30))
          ListTile(
            leading: Icon(_prof ? Icons.person_outline_rounded : Icons.groups_outlined),
            title: Text(ScheduleRef(n, prof: _prof).displayName),
            subtitle: _prof && teacherSubject(n) != null ? Text(teacherSubject(n)!) : null,
            onTap: () => Navigator.pop(context, ScheduleRef(n, prof: _prof)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final q = _q.text.trim();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          // Finché non si scrive, la casella sta a metà schermo: facile da raggiungere col pollice.
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: q.isEmpty ? MediaQuery.sizeOf(context).height * 0.22 : 8,
          ),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, icon: const Icon(Icons.groups_outlined), label: Text(tr('Classe', 'Class'))),
              ButtonSegment(value: true, icon: const Icon(Icons.person_outline_rounded), label: Text(tr('Docente', 'Teacher'))),
            ],
            selected: {_prof},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _prof = s.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _q,
            autofocus: true,
            textInputAction: TextInputAction.search,
            style: theme.textTheme.titleLarge,
            decoration: InputDecoration(
              hintText: _prof ? tr('Cognome del docente', 'Teacher\'s surname') : tr('Classe, es. 3C', 'Class, e.g. 3C'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: q.isEmpty
                  ? null
                  : IconButton(
                      tooltip: tr('Cancella', 'Clear'),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(_q.clear),
                    ),
              filled: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          _results(store),
        ],
      ),
    );
  }
}

Future<ScheduleRef?> pickRef(BuildContext context, String title) => Navigator.push<ScheduleRef>(
      context,
      MaterialPageRoute(builder: (_) => PickPage(title: title, startWithTeachers: StoreScope.read(context).mine?.prof ?? false)),
    );
