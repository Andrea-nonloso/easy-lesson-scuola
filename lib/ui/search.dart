import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';

/// Casella di ricerca a pillola con sotto l'interruttore Classe/Docente.
/// I risultati compaiono sotto solo mentre si scrive; [onPick] riceve quello scelto.
/// Sta sia nella Home (subito, senza aprire un'altra pagina) sia in [PickPage].
class ScheduleSearch extends StatefulWidget {
  const ScheduleSearch({
    super.key,
    required this.onPick,
    this.onActiveChanged,
    this.startWithTeachers = false,
    this.autofocus = false,
    this.centered = false,
    this.compact = false,
  });

  final ValueChanged<ScheduleRef> onPick;

  /// true quando si sta cercando (casella toccata o con del testo): la Home spegne il resto.
  final ValueChanged<bool>? onActiveChanged;

  /// Home: l'interruttore Classe/Docente compare solo mentre si cerca.
  final bool compact;
  final bool startWithTeachers;
  final bool autofocus;

  /// Finché non si scrive, lascia spazio sopra: la casella sta a metà schermo, facile col pollice.
  final bool centered;

  @override
  State<ScheduleSearch> createState() => ScheduleSearchState();
}

class ScheduleSearchState extends State<ScheduleSearch> {
  final _q = TextEditingController();
  final _focus = FocusNode();
  late bool _prof = widget.startWithTeachers;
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
            onTap: () => _pick(ScheduleRef(n, prof: _prof)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final q = _q.text.trim();
    // Pillola e risultati contano come "dentro" la casella: toccarli non chiude la ricerca.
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
              hintText: _prof ? tr('Cognome del docente', 'Teacher\'s surname') : tr('Classe, es. 3C', 'Class, e.g. 3C'),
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
          // La pillola Classe | Docente sotto la casella; in Home solo mentre si cerca.
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            child: !widget.compact || _active
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    // La pillola non prende il focus: la casella resta attiva e la tastiera su.
                    child: ExcludeFocus(
                      child: SegmentedButton<bool>(
                        segments: [
                          ButtonSegment(value: false, icon: const Icon(Icons.groups_outlined), label: Text(tr('Classe', 'Class'))),
                          ButtonSegment(value: true, icon: const Icon(Icons.person_outline_rounded), label: Text(tr('Docente', 'Teacher'))),
                        ],
                        selected: {_prof},
                        showSelectedIcon: false,
                        onSelectionChanged: (s) => setState(() => _prof = s.first),
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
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
  const PickPage({super.key, required this.title, this.startWithTeachers = false});

  final String title;
  final bool startWithTeachers;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            ScheduleSearch(
              centered: true,
              autofocus: true,
              startWithTeachers: startWithTeachers,
              onPick: (ref) => Navigator.pop(context, ref),
            ),
          ],
        ),
      );
}

Future<ScheduleRef?> pickRef(BuildContext context, String title) => Navigator.push<ScheduleRef>(
      context,
      MaterialPageRoute(builder: (_) => PickPage(title: title, startWithTeachers: StoreScope.read(context).mine?.prof ?? false)),
    );
