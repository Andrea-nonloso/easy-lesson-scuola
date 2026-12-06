import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';

/// Orario di una classe o di un docente: un giorno alla volta, da lunedì a venerdì (sabato se c'è).
class ScheduleView extends StatefulWidget {
  const ScheduleView({super.key, required this.scheduleRef});

  final ScheduleRef scheduleRef;

  @override
  State<ScheduleView> createState() => _ScheduleViewState();
}

class _ScheduleViewState extends State<ScheduleView> {
  int? _day;

  @override
  void initState() {
    super.initState();
    // Ogni volta che si apre si chiede l'orario al server; intanto si vede quello salvato.
    WidgetsBinding.instance.addPostFrameCallback((_) => StoreScope.read(context).fetch(widget.scheduleRef));
  }

  @override
  void didUpdateWidget(ScheduleView old) {
    super.didUpdateWidget(old);
    if (old.scheduleRef != widget.scheduleRef) {
      _day = null;
      StoreScope.read(context).fetch(widget.scheduleRef);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final ref = widget.scheduleRef;
    final saved = store.saved(ref);
    final week = store.week(ref);
    final error = store.errors[ref.key];

    if (week == null) {
      if (store.loading(ref)) return const Center(child: CircularProgressIndicator());
      return EmptyState(
        icon: error == LoadError.offline ? Icons.cloud_off_rounded : Icons.error_outline_rounded,
        text: error == LoadError.offline
            ? tr('Sei offline e questo orario non è ancora salvato sul telefono.', 'You\'re offline and this timetable isn\'t saved yet.')
            : tr('L\'orario non si carica. Riprova tra poco.', 'The timetable won\'t load. Try again soon.'),
        action: tr('Riprova', 'Retry'),
        onAction: () => store.fetch(ref),
      );
    }

    // Sabato solo se ha lezioni.
    var days = week.days.length.clamp(0, 6);
    if (days == 6 && week.days[5].isEmpty) days = 5;
    final today = todayIndex(DateTime.now(), days);
    final day = (_day ?? (today < 0 ? 0 : today)).clamp(0, days - 1);
    final slots = store.slots;
    final now = nowInfo(week, slots, DateTime.now());

    return RefreshIndicator(
      onRefresh: () => store.fetch(ref),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (store.loading(ref)) const LinearProgressIndicator(minHeight: 2) else const SizedBox(height: 2),
          ScheduleStatus(saved: saved!, error: error, onRetry: () => store.fetch(ref)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                for (var d = 0; d < days; d++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        label: SizedBox(width: double.infinity, child: Text(dayShort[d], textAlign: TextAlign.center)),
                        selected: d == day,
                        showCheckmark: false,
                        labelPadding: EdgeInsets.zero,
                        side: d == today && d != day ? BorderSide(color: Theme.of(context).colorScheme.primary) : null,
                        onSelected: (_) => setState(() => _day = d),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (week.days[day].isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(tr('Nessuna lezione', 'No lessons'), textAlign: TextAlign.center),
            )
          else
            // Un foglio solo, come l'orario appeso alla porta: le ore separate da una linea sottile.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final (i, l) in [
                      for (final l in week.days[day].lessons)
                        if (!l.isEmpty) l
                    ].indexed) ...[
                      if (i > 0) const Divider(indent: 16, endIndent: 16),
                      LessonTile(
                        lesson: l,
                        slot: l.index < slots.length ? slots[l.index] : null,
                        prof: ref.prof,
                        current: now != null && now.day == day && now.current == l.index,
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class LessonTile extends StatelessWidget {
  const LessonTile({super.key, required this.lesson, required this.slot, required this.prof, this.current = false});

  final Lesson lesson;
  final TimeSlot? slot;
  final bool prof;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final time = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(ordinal(lesson.index), style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
        if (slot != null) ...[
          Text(slot!.startText, style: theme.textTheme.titleSmall?.copyWith(fontFeatures: tabular)),
          Text(slot!.endText, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant, fontFeatures: tabular)),
        ],
      ],
    );
    final p = lessonParts(lesson, prof: prof);
    final color = subjectColor(p.subject ?? p.who, theme.brightness);
    return ColoredBox(
      color: current ? scheme.primaryContainer : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 16, 12),
        child: Row(
          children: [
            SizedBox(width: 52, child: time),
            // Icona della materia nel suo colore, come nella vecchia app (il pallone per la palestra…).
            Container(
              width: 40,
              height: 40,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
              child: Icon(subjectIcon(p.subject), size: 22, color: color),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.who, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                  if (p.subject != null) Text(p.subject!, style: theme.textTheme.bodyMedium),
                  if (lesson.lab.isNotEmpty || lesson.sostegno.isNotEmpty)
                    Text(
                      [
                        if (lesson.lab.isNotEmpty) lesson.lab,
                        if (lesson.sostegno.isNotEmpty) '${tr('Sostegno', 'Support')}: ${lesson.sostegno.join(', ')}',
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pagina con l'orario di una classe o di un docente cercato (con "Confronta con…").
class SchedulePage extends StatelessWidget {
  const SchedulePage({super.key, required this.scheduleRef, this.actions = const []});

  final ScheduleRef scheduleRef;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(scheduleRef.displayName),
            Text(scheduleRef.kindLabel, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        actions: actions,
      ),
      body: ScheduleView(scheduleRef: scheduleRef),
    );
  }
}
