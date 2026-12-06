import 'package:flutter/material.dart';

import '../i18n.dart';
import '../models.dart';
import '../store.dart';

/// Colore stabile per materia (stessa materia = stesso colore), chiaro o scuro.
Color subjectColor(String key, Brightness b) {
  const hues = <double>[145, 205, 262, 330, 24, 45, 175, 228, 292, 355, 95, 12];
  var h = 0;
  for (final c in key.toUpperCase().codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  // Saturazione bassa: le materie si distinguono senza fare l'arcobaleno.
  return HSLColor.fromAHSL(1, hues[h % hues.length], 0.42, b == Brightness.dark ? 0.62 : 0.46).toColor();
}

/// "07:50" → "7:50", per le frasi ("Entri alle 7:50"). In colonna resta con lo zero.
String clock(String t) => t.startsWith('0') ? t.substring(1) : t;

/// "1ª", "2ª"… come sul foglio dell'orario.
String ordinal(int index) => '${index + 1}ª';

const tabular = [FontFeature.tabularFigures()];

String shortDate(DateTime t) => '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}';

String relativeTime(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return tr('adesso', 'just now');
  if (d.inMinutes < 60) return tr('${d.inMinutes} min fa', '${d.inMinutes} min ago');
  if (d.inHours < 24) return tr('${d.inHours} ore fa', '${d.inHours} h ago');
  return tr('il ${shortDate(t)}', 'on ${shortDate(t)}');
}

/// Riga sotto l'orario: quando è stato aggiornato, oppure perché non si è potuto aggiornare.
/// L'avviso compare SOLO se l'ultimo tentativo è fallito, non perché l'orario è vecchio.
class ScheduleStatus extends StatelessWidget {
  const ScheduleStatus({super.key, required this.saved, required this.error, required this.onRetry});

  final Saved saved;
  final LoadError? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (error == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Text(
          tr('Aggiornato ${relativeTime(saved.at)}', 'Updated ${relativeTime(saved.at)}'),
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        ),
      );
    }
    final text = error == LoadError.offline
        ? tr('Sei offline: questo è l\'orario salvato il ${shortDate(saved.at)}.',
            'You\'re offline: this is the timetable saved on ${shortDate(saved.at)}.')
        : tr('L\'orario nuovo non si carica: questo è quello del ${shortDate(saved.at)}, potrebbe non essere aggiornato.',
            'The new timetable won\'t load: this is the one from ${shortDate(saved.at)}, it may be out of date.');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Material(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
          child: Row(
            children: [
              Icon(error == LoadError.offline ? Icons.cloud_off_rounded : Icons.error_outline_rounded,
                  color: scheme.onErrorContainer, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: TextStyle(color: scheme.onErrorContainer))),
              TextButton(onPressed: onRetry, child: Text(tr('Riprova', 'Retry'))),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pagina vuota con un messaggio e, se serve, un pulsante.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text, this.action, this.onAction});

  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: scheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
            if (action != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Nome di chi entra in classe (per una classe) o della classe (per un docente), e la materia.
({String who, String? subject}) lessonParts(Lesson l, {required bool prof}) {
  if (prof) return (who: l.title, subject: l.details.isEmpty ? null : l.details.join(' · '));
  if (l.details.isEmpty) return (who: l.title, subject: null);
  return (who: l.details.first, subject: l.title);
}

/// Icona della materia, come nella vecchia app (il pallone per Scienze motorie…); null o sconosciuta → persona.
IconData subjectIcon(String? subject) {
  final s = (subject ?? '').toLowerCase();
  const byWord = <String, IconData>{
    'motorie': Icons.sports_basketball_rounded,
    'informatica': Icons.computer_rounded,
    'matematica': Icons.calculate_rounded,
    'chimica': Icons.science_rounded,
    'fisica': Icons.bolt_rounded,
    'elettr': Icons.electrical_services_rounded,
    'meccanica': Icons.precision_manufacturing_rounded,
    'moda': Icons.checkroom_rounded,
    'arte': Icons.palette_rounded,
    'costruzioni': Icons.architecture_rounded,
    'italiano': Icons.menu_book_rounded,
    'inglese': Icons.translate_rounded,
    'francese': Icons.translate_rounded,
    'spagnolo': Icons.translate_rounded,
    'geografia': Icons.public_rounded,
    'diritto': Icons.gavel_rounded,
    'economia': Icons.account_balance_rounded,
    'agraria': Icons.agriculture_rounded,
    'sanitarie': Icons.health_and_safety_rounded,
    'naturali': Icons.eco_rounded,
    'religione': Icons.church_rounded,
  };
  for (final e in byWord.entries) {
    if (s.contains(e.key)) return e.value;
  }
  return Icons.person_outline_rounded;
}
