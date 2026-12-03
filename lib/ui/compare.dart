import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';

/// Due orari uno accanto all'altro, un giorno alla volta: si vede subito quando uno dei due è libero.
class ComparePage extends StatefulWidget {
  const ComparePage({super.key, required this.a, required this.b});

  final ScheduleRef a, b;

  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  int? _day;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = StoreScope.read(context);
      s.fetch(widget.a);
      s.fetch(widget.b);
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final wa = store.week(widget.a), wb = store.week(widget.b);
    final slots = store.slots;

    Widget body;
    if (wa == null || wb == null) {
      body = store.loading(widget.a) || store.loading(widget.b)
          ? const Center(child: CircularProgressIndicator())
          : EmptyState(
              icon: Icons.error_outline_rounded,
              text: tr('Uno dei due orari non si carica.', 'One of the timetables won\'t load.'),
              action: tr('Riprova', 'Retry'),
              onAction: () {
                store.fetch(widget.a);
                store.fetch(widget.b);
              },
            );
    } else {
      final days = (wa.days.length < wb.days.length ? wa.days.length : wb.days.length).clamp(1, 5);
      final today = todayIndex(DateTime.now(), days);
      final day = (_day ?? (today < 0 ? 0 : today)).clamp(0, days - 1);
      final la = wa.days[day].lessons, lb = wb.days[day].lessons;
      final hours = la.length > lb.length ? la.length : lb.length;

      Widget cell(List<Lesson> ls, int h, bool prof) {
        final l = h < ls.length ? ls[h] : null;
        if (l == null || l.isEmpty) {
          return Text(tr('libero', 'free'),
              style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w600));
        }
        final p = lessonParts(l, prof: prof);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.who, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (p.subject != null) Text(p.subject!, style: theme.textTheme.bodySmall),
          ],
        );
      }

      body = ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          SegmentedButton<int>(
            segments: [for (var d = 0; d < days; d++) ButtonSegment(value: d, label: Text(dayShort[d]))],
            selected: {day},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _day = s.first),
          ),
          const SizedBox(height: 12),
          for (var h = 0; h < hours; h++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 48,
                    child: Text(h < slots.length ? slots[h].startText : '${h + 1}ª', style: theme.textTheme.titleSmall),
                  ),
                  Expanded(child: cell(la, h, widget.a.prof)),
                  const SizedBox(width: 12),
                  Expanded(child: cell(lb, h, widget.b.prof)),
                ],
              ),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.a.displayName} · ${widget.b.displayName}', overflow: TextOverflow.ellipsis),
      ),
      body: body,
    );
  }
}
