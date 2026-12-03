import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';

/// Cerca una classe o un docente. Restituisce quello scelto con Navigator.pop.
class PickPage extends StatefulWidget {
  const PickPage({super.key, required this.title, this.startWithTeachers = false});

  final String title;
  final bool startWithTeachers;

  @override
  State<PickPage> createState() => _PickPageState();
}

class _PickPageState extends State<PickPage> {
  final _q = TextEditingController();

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

  Widget _list(AppStore store, List<String> all, bool prof) {
    if (all.isEmpty) {
      if (store.listsLoading) return const Center(child: CircularProgressIndicator());
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        text: tr('Non riesco a scaricare l\'elenco. Controlla la connessione.', 'Can\'t download the list. Check your connection.'),
        action: tr('Riprova', 'Retry'),
        onAction: store.loadLists,
      );
    }
    final q = normalizeSearch(_q.text);
    final found = [
      for (final n in all)
        if (q.isEmpty || normalizeSearch(n).contains(q) || normalizeSearch(prof ? teacherLabel(n) : n).contains(q)) n,
    ];
    if (found.isEmpty) return Center(child: Text(tr('Nessun risultato', 'No results')));
    return ListView.builder(
      itemCount: found.length,
      itemBuilder: (context, i) {
        final ref = ScheduleRef(found[i], prof: prof);
        return ListTile(
          leading: Icon(prof ? Icons.person_outline_rounded : Icons.groups_outlined),
          title: Text(ref.displayName),
          subtitle: prof ? Text(teacherSubject(found[i]) ?? '') : null,
          onTap: () => Navigator.pop(context, ref),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return DefaultTabController(
      length: 2,
      initialIndex: widget.startWithTeachers ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(112),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: SearchBar(
                    controller: _q,
                    hintText: tr('Cerca…', 'Search…'),
                    leading: const Icon(Icons.search_rounded),
                    elevation: const WidgetStatePropertyAll(0),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                TabBar(tabs: [Tab(text: tr('Classi', 'Classes')), Tab(text: tr('Docenti', 'Teachers'))]),
              ],
            ),
          ),
        ),
        body: TabBarView(children: [_list(store, store.classi, false), _list(store, store.docenti, true)]),
      ),
    );
  }
}

Future<ScheduleRef?> pickRef(BuildContext context, String title) =>
    Navigator.push<ScheduleRef>(context, MaterialPageRoute(builder: (_) => PickPage(title: title)));
