import 'dart:async';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flutter/material.dart';

import '../i18n.dart';
import '../main.dart' show appVersion, chooseMine, supportEmail, webUrl;
import '../models.dart';
import '../store.dart';
import 'common.dart';
import 'compare.dart';
import 'schedule.dart';
import 'search.dart';

const _monthsIt = [
  'gennaio',
  'febbraio',
  'marzo',
  'aprile',
  'maggio',
  'giugno',
  'luglio',
  'agosto',
  'settembre',
  'ottobre',
  'novembre',
  'dicembre'
];
const _monthsEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December'
];

/// "Giovedì 3 dicembre" / "Thursday 3 December".
String longDate(DateTime t) => '${dayNames[t.weekday - 1]} ${t.day} ${(appEnglish ? _monthsEn : _monthsIt)[t.month - 1]}';

/// Home: la data, "Adesso" (o quando si entra la prossima volta), "Trova orario" grande, poi la giornata.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Future<void> _find(BuildContext context) async {
    final ref = await pickRef(context, tr('Trova orario', 'Find timetable'));
    if (ref == null || !context.mounted) return;
    openSchedule(context, ref);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mine = store.mine;
    final saved = mine == null ? null : store.saved(mine);
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          if (mine != null) await store.fetch(mine);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          children: [
            Text(longDate(DateTime.now()), style: theme.textTheme.titleSmall?.copyWith(color: scheme.onSurfaceVariant)),
            Text('Easy Lesson', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (mine != null) Text(mine.displayName, style: theme.textTheme.titleMedium?.copyWith(color: scheme.primary)),
            const SizedBox(height: 16),
            if (mine != null && saved != null && store.errors[mine.key] != null) ...[
              ScheduleStatus(saved: saved, error: store.errors[mine.key], onRetry: () => store.fetch(mine)),
              const SizedBox(height: 12),
            ],
            if (mine != null && saved == null && store.loading(mine)) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 12),
            ],
            if (mine != null) const NowCard(),
            if (store.changes.isNotEmpty) ...[const SizedBox(height: 12), const ChangesCard()],
            const SizedBox(height: 12),
            SizedBox(
              height: 72,
              child: FilledButton.icon(
                onPressed: () => _find(context),
                icon: const Icon(Icons.search_rounded, size: 28),
                label: Text(tr('Trova orario', 'Find timetable'), style: const TextStyle(fontSize: 20)),
                style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                tr('Di una classe o di un docente', 'Of a class or a teacher'),
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: 20),
            if (mine != null)
              const DayCard()
            else
              Card(
                elevation: 0,
                margin: EdgeInsets.zero,
                color: scheme.surfaceContainerHigh,
                child: ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                  leading: const Icon(Icons.today_rounded),
                  title: Text(tr('La tua giornata, qui', 'Your day, right here')),
                  subtitle: Text(tr('Scegli la tua classe o il tuo nome: vedrai cosa c\'è adesso e le ore di oggi.',
                      'Pick your class or your name to see what\'s on now and today\'s lessons.')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => chooseMine(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

void openSchedule(BuildContext context, ScheduleRef ref) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => SchedulePage(scheduleRef: ref, actions: [ScheduleMenu(scheduleRef: ref)]),
    ),
  );
}

/// Menu ⋮ dell'orario: condividi, confronta, imposta come il mio, segnala un problema.
class ScheduleMenu extends StatelessWidget {
  const ScheduleMenu({super.key, required this.scheduleRef});

  final ScheduleRef scheduleRef;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final ref = scheduleRef;
    return PopupMenuButton<void Function()>(
      tooltip: tr('Altro', 'More'),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (store.week(ref) != null)
          _item(Icons.share_rounded, tr('Condividi orario', 'Share timetable'), () {
            SharePlus.instance.share(ShareParams(text: scheduleText(ref, store.week(ref)!, store.slots), subject: ref.displayName));
          }),
        _item(Icons.compare_arrows_rounded, tr('Confronta con…', 'Compare with…'), () async {
          final other = await pickRef(context, tr('Confronta con…', 'Compare with…'));
          if (other == null || !context.mounted) return;
          Navigator.push(context, MaterialPageRoute(builder: (_) => ComparePage(a: ref, b: other)));
        }),
        if (store.mine != ref)
          _item(Icons.push_pin_outlined, tr('Imposta come il mio orario', 'Set as my timetable'), () {
            store.setMine(ref);
            ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(tr('Ora ${ref.displayName} è il tuo orario', '${ref.displayName} is now your timetable'))));
          }),
        _item(Icons.flag_outlined, tr('Segnala un problema', 'Report a problem'), () => reportProblem(context, ref)),
      ],
    );
  }

  PopupMenuItem<void Function()> _item(IconData icon, String text, void Function() action) =>
      PopupMenuItem(value: action, child: ListTile(leading: Icon(icon), title: Text(text), contentPadding: EdgeInsets.zero));
}

/// L'orario della settimana come testo da mandare su WhatsApp & co.
String scheduleText(ScheduleRef ref, WeekSchedule w, List<TimeSlot> slots) {
  final b = StringBuffer('${tr('Orario', 'Timetable')} ${ref.displayName}\n');
  for (var d = 0; d < w.days.length && d < 6; d++) {
    final lessons = [
      for (final l in w.days[d].lessons)
        if (!l.isEmpty) l
    ];
    if (lessons.isEmpty) continue;
    b.write('\n${dayNames[d]}\n');
    for (final l in lessons) {
      final p = lessonParts(l, prof: ref.prof);
      final time = l.index < slots.length ? slots[l.index].startText : '${l.index + 1}ª';
      b.write('$time ${p.who}${p.subject == null ? '' : ' · ${p.subject}'}${l.lab.isEmpty ? '' : ' (${l.lab})'}\n');
    }
  }
  b.write('\n$webUrl');
  return b.toString();
}

/// Apre una mail all'assistenza. Se non c'è un'app per la posta, copia l'indirizzo.
Future<void> reportProblem(BuildContext context, [ScheduleRef? ref]) async {
  String enc(String s) => Uri.encodeComponent(s);
  final subject = 'Easy Lesson – ${tr('segnalazione', 'report')}${ref == null ? '' : ' (${ref.displayName})'}';
  final body = '${tr('Scrivi qui il problema', 'Describe the problem here')}:\n\n\n---\nEasy Lesson $appVersion'
      '${ref == null ? '' : ' · ${ref.displayName}'}';
  final ok = await launchUrl(Uri.parse('mailto:$supportEmail?subject=${enc(subject)}&body=${enc(body)}')).catchError((_) => false);
  if (ok || !context.mounted) return;
  await Clipboard.setData(const ClipboardData(text: supportEmail));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(tr('Nessuna app per la posta: ho copiato l\'indirizzo $supportEmail', 'No mail app: address $supportEmail copied'))));
}

/// La lezione di adesso e la prossima, con una barra che mostra quanto manca. Fuori dalle lezioni: quando si entra la prossima volta.
class NowCard extends StatefulWidget {
  const NowCard({super.key});

  @override
  State<NowCard> createState() => _NowCardState();
}

class _NowCardState extends State<NowCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final ref = store.mine!;
    final week = store.week(ref);
    final now = week == null ? null : nowInfo(week, store.slots, DateTime.now());
    if (week == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (now == null) return _nextDay(context, week, ref);
    final lessons = week.days[now.day].lessons;
    final slots = store.slots;
    String who(int i) {
      final p = lessonParts(lessons[i], prof: ref.prof);
      return p.subject == null ? p.who : '${p.who} · ${p.subject}';
    }

    final cur = now.current;
    final title = cur == null ? (now.next == null ? '' : tr('Tra ${now.minutesLeft} min', 'In ${now.minutesLeft} min')) : who(cur);
    return Card(
      elevation: 0,
      color: scheme.primaryContainer,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(cur == null ? tr('Prossima lezione', 'Next lesson') : tr('Adesso', 'Now'),
                style: theme.textTheme.labelLarge?.copyWith(color: scheme.onPrimaryContainer)),
            const SizedBox(height: 4),
            Text(cur == null && now.next != null ? who(now.next!) : title,
                style: theme.textTheme.titleLarge?.copyWith(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700)),
            if (cur != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: now.progress, minHeight: 8),
              ),
              const SizedBox(height: 4),
              Text(tr('Finisce alle ${slots[cur].endText}', 'Ends at ${slots[cur].endText}'),
                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onPrimaryContainer)),
            ] else if (now.next != null)
              Text(tr('Alle ${slots[now.next!].startText}', 'At ${slots[now.next!].startText}'),
                  style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onPrimaryContainer)),
            if (cur != null && now.next != null) ...[
              const Divider(height: 20),
              Text('${tr('Dopo', 'Next')}: ${who(now.next!)}',
                  style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onPrimaryContainer)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Fuori dalle lezioni: "Domani entri alle 8:40", prima ora, uscita.
Widget _nextDay(BuildContext context, WeekSchedule week, ScheduleRef ref) {
  final store = StoreScope.of(context);
  final slots = store.slots;
  final next = nextSchoolDay(week, slots, DateTime.now());
  if (next == null) return const SizedBox.shrink();
  final day = week.days[next.day];
  final r = dayRange(day, slots)!;
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  final p = lessonParts(day.lessons[r.first], prof: ref.prof);
  final when = next.ahead == 1 ? tr('Domani', 'Tomorrow') : dayNames[next.day];
  final style = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSecondaryContainer);
  return Card(
    elevation: 0,
    color: scheme.secondaryContainer,
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(next.ahead == 0 ? tr('Oggi', 'Today') : when,
              style: theme.textTheme.labelLarge?.copyWith(color: scheme.onSecondaryContainer)),
          const SizedBox(height: 4),
          Text(tr('Entri alle ${slots[r.first].startText}', 'You start at ${slots[r.first].startText}'),
              style: theme.textTheme.titleLarge?.copyWith(color: scheme.onSecondaryContainer, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('${tr('Prima ora', 'First lesson')}: ${p.subject == null ? p.who : '${p.who} · ${p.subject}'}', style: style),
          Text(
              tr('Esci alle ${slots[r.last].endText} · ${r.count} ${r.count == 1 ? 'ora' : 'ore'}',
                  'You finish at ${slots[r.last].endText} · ${r.count} ${r.count == 1 ? 'lesson' : 'lessons'}'),
              style: style),
        ],
      ),
    ),
  );
}

/// La giornata in breve: oggi durante la scuola, altrimenti il prossimo giorno. Ore passate in grigio, quella in corso evidenziata.
class DayCard extends StatelessWidget {
  const DayCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final ref = store.mine!;
    final week = store.week(ref);
    if (week == null) return const SizedBox.shrink();
    final slots = store.slots;
    final now = DateTime.now();
    final next = nextSchoolDay(week, slots, now);
    if (next == null) return const SizedBox.shrink();
    final day = week.days[next.day];
    final r = dayRange(day, slots)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final m = now.hour * 60 + now.minute;
    final today = next.ahead == 0;
    final title = today
        ? tr('Oggi', 'Today')
        : next.ahead == 1
            ? tr('Domani', 'Tomorrow')
            : dayNames[next.day];
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text(
              tr('${slots[r.first].startText} – ${slots[r.last].endText} · ${r.count} ${r.count == 1 ? 'ora' : 'ore'}',
                  '${slots[r.first].startText} – ${slots[r.last].endText} · ${r.count} ${r.count == 1 ? 'lesson' : 'lessons'}'),
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            for (var i = r.first; i <= r.last; i++)
              if (!day.lessons[i].isEmpty)
                _row(context, day.lessons[i], slots[i],
                    past: today && (slots[i].end ?? 0) <= m,
                    current: today && slots[i].start != null && slots[i].start! <= m && m < (slots[i].end ?? 0),
                    prof: ref.prof),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, Lesson l, TimeSlot slot, {required bool past, required bool current, required bool prof}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final faded = past ? scheme.onSurfaceVariant.withValues(alpha: 0.6) : null;
    final p = lessonParts(l, prof: prof);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: current ? BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(10)) : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 48,
            child: Text(slot.startText,
                style: theme.textTheme.bodyMedium?.copyWith(color: faded, fontFeatures: const [FontFeature.tabularFigures()])),
          ),
          Container(
            width: 4,
            height: 20,
            margin: const EdgeInsets.only(right: 10, top: 1),
            decoration: BoxDecoration(
              color: subjectColor(p.subject ?? p.who, theme.brightness).withValues(alpha: past ? 0.4 : 1),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: p.who, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (p.subject != null) TextSpan(text: ' · ${p.subject}'),
              ]),
              style: theme.textTheme.bodyMedium?.copyWith(color: faded),
            ),
          ),
          if (l.lab.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Chip(
                label: Text(l.lab),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: EdgeInsets.zero,
                labelStyle: theme.textTheme.labelSmall,
              ),
            ),
        ],
      ),
    );
  }
}

/// "Il tuo orario è cambiato": cosa è diverso rispetto a quello salvato.
class ChangesCard extends StatelessWidget {
  const ChangesCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: scheme.tertiaryContainer,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Il tuo orario è cambiato', 'Your timetable changed'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(color: scheme.onTertiaryContainer)),
            const SizedBox(height: 6),
            for (final c in store.changes.take(6)) Text('• $c', style: TextStyle(color: scheme.onTertiaryContainer)),
            if (store.changes.length > 6)
              Text(tr('…e altre ${store.changes.length - 6}', '…and ${store.changes.length - 6} more'),
                  style: TextStyle(color: scheme.onTertiaryContainer)),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: store.dismissChanges, child: Text(tr('Ho capito', 'Got it'))),
            ),
          ],
        ),
      ),
    );
  }
}
