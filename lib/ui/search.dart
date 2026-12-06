import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';

/// Casella di ricerca a pillola, tipo Google Maps: classi e docenti nella stessa lista,
/// distinti dall'icona (per i docenti quella della materia). I risultati compaiono solo mentre si scrive.
/// Sta sia nella Home (subito, senza aprire un'altra pagina) sia in [PickPage].
class ScheduleSearch extends StatefulWidget {
  const ScheduleSearch({
    super.key,
    required this.onPick,
    this.onActiveChanged,
    this.autofocus = false,
    this.centered = false,
  });

  final ValueChanged<ScheduleRef> onPick;

  /// true quando si sta cercando (casella toccata o con del testo): la Home spegne il resto.
  final ValueChanged<bool>? onActiveChanged;

  final bool autofocus;

  /// Finché non si scrive, lascia spazio sopra: la casella sta a metà schermo, facile col pollice.
  final bool centered;

  @override
  State<ScheduleSearch> createState() => ScheduleSearchState();
}

class ScheduleSearchState extends State<ScheduleSearch> {
  final _q = TextEditingController();
  final _focus = FocusNode();
  bool _wasActive = false;

  bool get _active => _focus.hasFocus || _q.text.isNotEmpty;

  void _changed() {
    setState(() {});
    if (_active != _wasActive) {
      _wasActive = _active;
      widget.onActiveChanged?.call(_active);
    }
  }

  /// Chiude la ricerca: casella vuota, tastiera giù.
  void close() {
    _q.clear();
    _focus.unfocus();
    _changed();
  }

  @override
  void initState() {
    super.initState();
    _focus.addListener(_changed);
    final store = StoreScope.read(context);
    if (store.classi.isEmpty || store.listsError != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => store.loadLists());
    }
  }

  @override
  void dispose() {
    _q.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _pick(ScheduleRef ref) {
    close();
    widget.onPick(ref);
  }

  Widget _results(AppStore store) {
    final q = normalizeSearch(_q.text);
    // Finché non si scrive niente sotto, neanche l'errore di rete: in Home coprirebbe la giornata salvata.
    if (q.isEmpty) return const SizedBox.shrink();
    if (store.classi.isEmpty && store.docenti.isEmpty) {
      if (store.listsLoading) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        text: tr('Non riesco a scaricare l\'elenco. Controlla la connessione.', 'Can\'t download the list. Check your connection.'),
        action: tr('Riprova', 'Retry'),
        onAction: store.loadLists,
      );
    }
    final found = searchRefs(store.classi, store.docenti, q);
    if (found.isEmpty) {
      return Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(tr('Nessun risultato', 'No results'))));
    }
    final b = Theme.of(context).brightness;
    return Column(
      children: [
        for (final r in found.take(30))
          ListTile(
            leading: r.prof
                ? Icon(subjectIcon(teacherSubject(r.name)), color: subjectColor(teacherSubject(r.name) ?? r.name, b))
                : const Icon(Icons.groups_outlined),
            title: Text(r.displayName),
            subtitle: Text(r.kindLabel),
            onTap: () => _pick(r),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final q = _q.text.trim();
    // I risultati contano come "dentro" la casella: toccarli non chiude la ricerca.
    // Toccando fuori (anche col dito) la tastiera scende; se la casella è vuota torna la Home.
    return TapRegion(
      groupId: this,
      onTapOutside: (_) => _focus.unfocus(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.centered)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: q.isEmpty ? MediaQuery.sizeOf(context).height * 0.22 : 8,
            ),
          TextField(
            controller: _q,
            focusNode: _focus,
            groupId: this,
            autofocus: widget.autofocus,
            textInputAction: TextInputAction.search,
            style: theme.textTheme.titleLarge,
            decoration: InputDecoration(
              hintText: tr('Classe o docente', 'Class or teacher'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: q.isEmpty
                  ? null
                  : IconButton(
                      tooltip: tr('Cancella', 'Clear'),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _q.clear();
                        _changed();
                      },
                    ),
              filled: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
            ),
            onChanged: (_) => _changed(),
          ),
          if (q.isNotEmpty) const SizedBox(height: 8),
          _results(store),
        ],
      ),
    );
  }
}

/// Pagina di ricerca (scegli il tuo orario, confronta): la casella al centro. Restituisce quello scelto con Navigator.pop.
class PickPage extends StatelessWidget {
  const PickPage({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            ScheduleSearch(
              centered: true,
              autofocus: true,
              onPick: (ref) => Navigator.pop(context, ref),
            ),
          ],
        ),
      );
}

Future<ScheduleRef?> pickRef(BuildContext context, String title) => Navigator.push<ScheduleRef>(
      context,
      MaterialPageRoute(builder: (_) => PickPage(title: title)),
    );

/// Classi e docenti che contengono [q] (già normalizzata): prima quelli con una parola che inizia così
/// ("cat" → "1A CAT", "Cati Luigi"), poi gli altri.
List<ScheduleRef> searchRefs(List<String> classi, List<String> docenti, String q) {
  final starts = <ScheduleRef>[], contains = <ScheduleRef>[];
  void add(ScheduleRef r, String label) {
    final words = [label, ...label.split(' ')].map(normalizeSearch);
    if (words.any((w) => w.startsWith(q))) {
      starts.add(r);
    } else if (normalizeSearch(r.name).contains(q) || normalizeSearch(label).contains(q)) {
      contains.add(r);
    }
  }

  for (final n in classi) {
    add(ScheduleRef(n, prof: false), n);
  }
  for (final n in docenti) {
    add(ScheduleRef(n, prof: true), teacherLabel(n));
  }
  return [...starts, ...contains];
}
