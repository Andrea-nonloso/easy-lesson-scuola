import 'dart:async';

import 'package:flutter/material.dart';

import '../i18n.dart';
import '../main.dart' show chooseMine;
import '../models.dart';
import '../store.dart';
import 'common.dart';
import 'compare.dart';
import 'schedule.dart';
import 'search.dart';

const _monthsIt = ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'];
const _monthsEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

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
      builder: (context) => SchedulePage(scheduleRef: ref, actions: [compareAction(context, ref)]),
    ),
  );
}

/// Pulsante "Confronta con…" per la barra in alto dell'orario.
Widget compareAction(BuildContext context, ScheduleRef ref) => IconButton(
      tooltip: tr('Confronta con…', 'Compare with…'),
      icon: const Icon(Icons.compare_arrows_rounded),
      onPressed: () async {
        final other = await pickRef(context, tr('Confronta con…', 'Compare with…'));
        if (other == null || !context.mounted) return;
        Navigator.push(context, MaterialPageRoute(builder: (_) => ComparePage(a: ref, b: other)));
      },
    );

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
    final title = cur == null
        ? (now.next == null ? '' : tr('Tra ${now.minutesLeft} min', 'In ${now.minutesLeft} min'))
        : lessons[cur].isEmpty
            ? tr('Ora libera', 'Free period')
            : who(cur);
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
    final p = l.isEmpty ? null : lessonParts(l, prof: prof);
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
              color: p == null ? Colors.transparent : subjectColor(p.subject ?? p.who, theme.brightness).withValues(alpha: past ? 0.4 : 1),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: p == null
                ? Text(tr('Ora libera', 'Free period'), style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant, fontStyle: FontStyle.italic))
                : Text.rich(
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
