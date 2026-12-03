import 'dart:async';

import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';
import 'compare.dart';
import 'schedule.dart';
import 'search.dart';

/// Home: in cima "Adesso" (solo durante le lezioni), sotto "Trova orario" grande.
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
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        children: [
          Text('Easy Lesson', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 20),
          if (store.mine != null) ...[const NowCard(), const SizedBox(height: 12)],
          if (store.changes.isNotEmpty) ...[const ChangesCard(), const SizedBox(height: 12)],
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
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ],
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

/// La lezione di adesso e la prossima, con una barra che mostra quanto manca. Sparisce fuori dalle lezioni.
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
    if (week == null || now == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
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
