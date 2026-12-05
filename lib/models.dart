import 'dart:convert';

import 'i18n.dart';

/// Classe o docente di cui si vuole l'orario.
class ScheduleRef {
  const ScheduleRef(this.name, {required this.prof});

  final String name;
  final bool prof;

  String get key => '${prof ? 'd' : 'c'}:$name';

  String get displayName => prof ? teacherLabel(name) : name.toUpperCase();

  String get kindLabel {
    if (!prof) return tr('Classe', 'Class');
    final s = teacherSubject(name);
    return s == null ? tr('Docente', 'Teacher') : tr('Docente · $s', 'Teacher · $s');
  }

  static ScheduleRef? fromKey(String key) {
    if (key.length < 3 || key[1] != ':') return null;
    return ScheduleRef(key.substring(2), prof: key[0] == 'd');
  }

  @override
  bool operator ==(Object other) => other is ScheduleRef && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// Nomi delle classi di concorso usate nell'orario (es. "A026 Rossi" = Matematica).
/// AS2A/AS2C sono ipotesi (lingue straniere): correggile se serve.
const subjectNames = <String, String>{
  'A012': 'Italiano e storia',
  'AS12': 'Italiano e storia',
  'A015': 'Discipline sanitarie',
  'A017': 'Disegno e storia dell\'arte',
  'A020': 'Fisica',
  'A021': 'Geografia',
  'A026': 'Matematica',
  'A027': 'Matematica e fisica',
  'A034': 'Chimica',
  'A037': 'Costruzioni e disegno',
  'A040': 'Elettrotecnica ed elettronica',
  'A041': 'Informatica',
  'A042': 'Meccanica',
  'A044': 'Tecnologie della moda',
  'A045': 'Economia aziendale',
  'A046': 'Diritto ed economia',
  'A047': 'Matematica applicata',
  'A048': 'Scienze motorie',
  'A050': 'Scienze naturali',
  'A051': 'Agraria',
  'AB24': 'Inglese',
  'AS2B': 'Inglese',
  'AA24': 'Francese',
  'AS2A': 'Francese',
  'AC24': 'Spagnolo',
  'AS2C': 'Spagnolo',
  'B003': 'Laboratorio di fisica',
  'B012': 'Laboratorio di chimica',
  'B014': 'Laboratorio costruzioni',
  'B015': 'Laboratorio elettronica',
  'B016': 'Laboratorio informatica',
  'B017': 'Laboratorio meccanica',
  'B018': 'Laboratorio moda',
  '_IRC': 'Religione',
};

final _codeRe = RegExp(r'^(_[A-Z]{2,4}|[A-Z]{1,2}\d[A-Z0-9]{1,3})\s+(.+)$');

/// Codice materia all'inizio del nome docente ("A026 Rossi" → "A026").
String? teacherCode(String raw) => _codeRe.firstMatch(raw.trim())?.group(1);

/// Nome del docente senza codice materia ("A026 Rossi" → "Rossi").
String teacherLabel(String raw) => _codeRe.firstMatch(raw.trim())?.group(2)?.trim() ?? raw.trim();

/// Materia associata a un codice.
String subjectForCode(String code) => subjectNames[code] ?? code;

/// Materia del docente, dal codice della classe di concorso.
String? teacherSubject(String raw) {
  final c = teacherCode(raw);
  return c == null ? null : subjectForCode(c);
}

/// Il server scrive le ore come "A041 Rossi con B016 Bianchi": si trasformano in
/// ["Informatica", "Rossi · Bianchi"], come per i dati letti dal file Excel.
List<String> readableLessonLines(List<String> lines) {
  if (lines.isEmpty) return lines;
  final parts = lines.first
      .split(RegExp(r'\s+con\s+|\s*[,;+]\s*', caseSensitive: false))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty || parts.any((p) => teacherCode(p) == null)) return lines;
  final main = parts.firstWhere(
    (p) => !teacherCode(p)!.startsWith('B'),
    orElse: () => parts.first,
  );
  return [
    teacherSubject(main) ?? lines.first,
    parts.map(teacherLabel).join(' · '),
    ...lines.skip(1),
  ];
}

/// Una singola ora di lezione.
class Lesson {
  Lesson({
    required this.index,
    required String text,
    required this.lab,
    required this.sostegno,
  }) : rawLines = readableLessonLines(text
            .split(RegExp(r'[\r\n]+'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty && s.toLowerCase() != 'null')
            .toList());

  /// Indice dell'ora (0 = prima ora).
  final int index;

  /// Testo dell'ora diviso per righe (materia, docente/classe, ...).
  final List<String> rawLines;
  List<String> get lines => rawLines;

  String get rawTitle => rawLines.isEmpty ? '' : rawLines.first;
  final String lab;
  final List<String> sostegno;

  bool get isEmpty => lines.isEmpty;
  String get title => lines.isEmpty ? '' : lines.first;
  List<String> get details => lines.length > 1 ? lines.sublist(1) : const [];

  /// Due ore consecutive con la stessa firma vengono unite nella vista giorno.
  String get signature => '${lines.join('|')}#$lab#${sostegno.join(',')}';
}

class DaySchedule {
  DaySchedule(this.lessons);

  final List<Lesson> lessons;

  bool get isEmpty => lessons.every((l) => l.isEmpty);

  factory DaySchedule.fromJson(Map<String, dynamic> json, {required bool prof}) {
    String s(dynamic v) {
      final t = v?.toString().trim() ?? '';
      return t.toLowerCase() == 'null' ? '' : t;
    }

    int n(dynamic v) => v is int ? v : int.tryParse(s(v)) ?? 0;

    final sost = json['sostegno'] is List ? json['sostegno'] as List : const [];
    final all = <Lesson>[];
    for (var k = 0; k < 10; k++) {
      final rawSost = k < sost.length ? s(sost[k]) : '';
      all.add(Lesson(
        index: k,
        text: s(json['ora${k + 1}']),
        lab: s(json['lab${k + 1}']),
        sostegno: rawSost
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty && e.toLowerCase() != 'null')
            .toList(),
      ));
    }
    var last = -1;
    for (var k = 0; k < all.length; k++) {
      if (!all[k].isEmpty) last = k;
    }
    // Per le classi si rispetta il numero di ore del giorno; per i docenti
    // si tagliano le ore libere finali.
    var count = last + 1;
    if (!prof && n(json['oreGiorno']) > count) count = n(json['oreGiorno']);
    if (count > 10) count = 10;
    return DaySchedule(all.sublist(0, count));
  }
}

class WeekSchedule {
  WeekSchedule(this.days);

  final List<DaySchedule> days;

  bool get isEmpty => days.isEmpty || days.every((d) => d.isEmpty);

  int get maxLessons =>
      days.fold(0, (m, d) => d.lessons.length > m ? d.lessons.length : m);

  factory WeekSchedule.fromJson(Map<String, dynamic> json, {required bool prof}) {
    final days = <DaySchedule>[];
    for (var i = 0; i < 7; i++) {
      final d = json['giorno$i'];
      if (d is! Map) break;
      days.add(DaySchedule.fromJson(Map<String, dynamic>.from(d), prof: prof));
    }
    return WeekSchedule(days);
  }
}

/// Fascia oraria (es. "08:00 - 09:00").
class TimeSlot {
  TimeSlot(this.label, this.start, this.end);

  final String label;
  final int? start; // minuti dalla mezzanotte
  final int? end;

  static String fmt(int? m) =>
      m == null ? '' : '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  String get startText => fmt(start);
  String get endText => fmt(end);

  static List<TimeSlot> parseAll(List<String> labels) {
    final re = RegExp(r'(\d{1,2})\s*[:.]\s*(\d{2})');
    final starts = <int?>[];
    final ends = <int?>[];
    for (final l in labels) {
      final m = re.allMatches(l).toList();
      int? at(int i) => i < m.length ? int.parse(m[i].group(1)!) * 60 + int.parse(m[i].group(2)!) : null;
      starts.add(at(0));
      ends.add(at(1));
    }
    return [
      for (var i = 0; i < labels.length; i++)
        TimeSlot(
          labels[i],
          starts[i],
          ends[i] ??
              (i + 1 < labels.length ? starts[i + 1] : null) ??
              (starts[i] == null ? null : starts[i]! + 60),
        ),
    ];
  }
}

/// Fasce scritte come "07:50 - 08:40" a partire da minuti (inizio, fine).
List<String> bellLabels(List<(int, int)> bells) =>
    [for (final b in bells) '${TimeSlot.fmt(b.$1)} - ${TimeSlot.fmt(b.$2)}'];

/// Orario delle campanelle dell'IIS Rosselli (usato se il server non fornisce
/// fasce orarie valide). La 7ª ora c'è solo in alcuni giorni.
const defaultOreLabels = [
  '07:50 - 08:40',
  '08:40 - 09:30',
  '09:30 - 10:20',
  '10:30 - 11:30',
  '11:30 - 12:10',
  '12:20 - 13:10',
  '13:10 - 14:00',
];

/// Fasce dal server se tutte hanno un orario leggibile, altrimenti quelle predefinite.
List<TimeSlot> slotsFrom(List<String> labels) {
  final parsed = TimeSlot.parseAll(labels);
  if (parsed.isNotEmpty && parsed.every((s) => s.start != null && s.end != null)) return parsed;
  return TimeSlot.parseAll(defaultOreLabels);
}

/// Ricreazione: pausa tra la fine di un'ora e l'inizio della successiva.
class BreakSlot {
  const BreakSlot(this.afterIndex, this.start, this.end);

  /// Indice dell'ora dopo cui cade la pausa (0 = dopo la 1ª ora).
  final int afterIndex;
  final int start;
  final int end;

  String get label => 'Ricreazione ${TimeSlot.fmt(start)} – ${TimeSlot.fmt(end)}';
}

/// Le pause si ricavano dai "buchi" tra le fasce (es. 10:20 → 10:30).
List<BreakSlot> breaksOf(List<TimeSlot> slots) => [
      for (var i = 0; i + 1 < slots.length; i++)
        if (slots[i].end != null && slots[i + 1].start != null && slots[i + 1].start! > slots[i].end!)
          BreakSlot(i, slots[i].end!, slots[i + 1].start!),
    ];

BreakSlot? breakAfter(List<BreakSlot> breaks, int index) {
  for (final b in breaks) {
    if (b.afterIndex == index) return b;
  }
  return null;
}

/// Estrae i testi degli elementi `<ora>` dall'XML delle fasce orarie.
List<String> parseOreXml(String xml) {
  String decode(String s) => s
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&')
      .trim();
  return RegExp(r'<ora(?:\s[^>]*)?>([\s\S]*?)</ora>')
      .allMatches(xml)
      .map((m) => decode(m.group(1) ?? ''))
      .toList();
}

/// La cloud function restituisce il JSON dell'orario dentro una stringa JSON.
Map<String, dynamic> decodeOrario(String body) {
  dynamic d;
  try {
    d = jsonDecode(body);
    if (d is String) d = jsonDecode(d);
  } catch (_) {
    var s = body.trim().replaceAll(r'\"', '"');
    if (s.length > 1 && s.startsWith('"') && s.endsWith('"')) {
      s = s.substring(1, s.length - 1);
    }
    d = jsonDecode(s);
  }
  if (d is Map) return Map<String, dynamic>.from(d);
  throw FormatException(tr('Orario non trovato', 'Timetable not found'));
}

const _dayNamesIt = ['Lunedì', 'Martedì', 'Mercoledì', 'Giovedì', 'Venerdì', 'Sabato', 'Domenica'];
const _dayShortIt = ['Lun', 'Mar', 'Mer', 'Gio', 'Ven', 'Sab', 'Dom'];
const _dayNamesEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _dayShortEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Nomi dei giorni nella lingua dell'app.
List<String> get dayNames => appEnglish ? _dayNamesEn : _dayNamesIt;
List<String> get dayShort => appEnglish ? _dayShortEn : _dayShortIt;

/// Indice del giorno corrente nella settimana scolastica, -1 se non c'è scuola.
int todayIndex(DateTime now, int days) => now.weekday <= days ? now.weekday - 1 : -1;

/// Lunedì della settimana mostrata (nel weekend si passa a quella successiva).
DateTime weekStart(DateTime now, int days) {
  final d = DateTime(now.year, now.month, now.day);
  if (now.weekday > days) return d.add(Duration(days: 8 - now.weekday));
  return d.subtract(Duration(days: now.weekday - 1));
}

int? currentSlot(List<TimeSlot> slots, DateTime now) {
  final m = now.hour * 60 + now.minute;
  for (var i = 0; i < slots.length; i++) {
    final s = slots[i];
    if (s.start != null && s.end != null && m >= s.start! && m < s.end!) return i;
  }
  return null;
}

String normalizeSearch(String s) {
  const from = 'àáâäèéêëìíîïòóôöùúûü';
  const to = 'aaaaeeeeiiiioooouuuu';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    if (ch.trim().isEmpty || ch == "'" || ch == '’') continue;
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString();
}

/// Differenze tra due orari ("Martedì 3ª ora: Fisica → Chimica"). Vuota se uguali.
List<String> scheduleDiff(WeekSchedule before, WeekSchedule after) {
  final out = <String>[];
  final days = before.days.length > after.days.length ? before.days.length : after.days.length;
  String what(Lesson? l) {
    if (l == null || l.isEmpty) return tr('libera', 'free');
    return l.lab.isEmpty ? l.rawTitle : '${l.rawTitle} (${l.lab})';
  }

  String where(int d, int h) =>
      '${d < dayNames.length ? dayNames[d] : '${tr('Giorno', 'Day')} ${d + 1}'} ${tr('${h + 1}ª ora', 'period ${h + 1}')}';

  for (var d = 0; d < days; d++) {
    final a = d < before.days.length ? before.days[d].lessons : const <Lesson>[];
    final b = d < after.days.length ? after.days[d].lessons : const <Lesson>[];
    final n = a.length > b.length ? a.length : b.length;
    for (var h = 0; h < n; h++) {
      final x = h < a.length ? a[h] : null;
      final y = h < b.length ? b[h] : null;
      final wx = what(x), wy = what(y);
      if (wx == wy) {
        // Stessa materia ma docente diverso.
        final tx = x == null || x.rawLines.length < 2 ? '' : x.rawLines[1];
        final ty = y == null || y.rawLines.length < 2 ? '' : y.rawLines[1];
        if (tx != ty && tx.isNotEmpty && ty.isNotEmpty) out.add('${where(d, h)} ($wx): $tx → $ty');
        continue;
      }
      out.add('${where(d, h)}: $wx → $wy');
    }
  }
  return out;
}

/// "Adesso": l'ora in corso (null in ricreazione o prima della campanella), la prossima lezione e quanto manca.
typedef NowInfo = ({int day, int? current, int? next, double progress, int minutesLeft});

/// null se oggi non c'è scuola o le lezioni sono finite.
NowInfo? nowInfo(WeekSchedule w, List<TimeSlot> slots, DateTime now) {
  final d = todayIndex(now, w.days.length);
  if (d < 0 || w.days[d].isEmpty) return null;
  final lessons = w.days[d].lessons;
  final n = lessons.length < slots.length ? lessons.length : slots.length;
  final taught = [for (var i = 0; i < n; i++) if (!lessons[i].isEmpty) i];
  if (taught.isEmpty) return null;
  final m = now.hour * 60 + now.minute;
  final end = slots[taught.last].end;
  if (end == null || m >= end) return null;
  final c = currentSlot(slots.sublist(0, n), now);
  final cur = c != null && !lessons[c].isEmpty ? c : null; // ore senza lezione: non esistono
  int? next;
  for (final i in taught) {
    if (slots[i].start != null && slots[i].start! > m) {
      next = i;
      break;
    }
  }
  if (cur == null) {
    final s = next == null ? null : slots[next].start;
    return (day: d, current: null, next: next, progress: 0, minutesLeft: s == null ? 0 : s - m);
  }
  final s = slots[cur];
  return (
    day: d,
    current: cur,
    next: next,
    progress: ((m - s.start!) / (s.end! - s.start!)).clamp(0.0, 1.0),
    minutesLeft: s.end! - m,
  );
}

/// Prima e ultima ora con lezione di un giorno, e quante sono. null se quel giorno non c'è scuola.
({int first, int last, int count})? dayRange(DaySchedule day, List<TimeSlot> slots) {
  final n = day.lessons.length < slots.length ? day.lessons.length : slots.length;
  final taught = [for (var i = 0; i < n; i++) if (!day.lessons[i].isEmpty) i];
  if (taught.isEmpty) return null;
  return (first: taught.first, last: taught.last, count: taught.length);
}

/// Il prossimo giorno di scuola: oggi se le lezioni non sono ancora finite, altrimenti domani, lunedì…
/// [ahead] = quanti giorni mancano.
({int day, int ahead})? nextSchoolDay(WeekSchedule w, List<TimeSlot> slots, DateTime now) {
  final m = now.hour * 60 + now.minute;
  for (var ahead = 0; ahead < 7; ahead++) {
    final d = now.add(Duration(days: ahead)).weekday - 1;
    if (d >= w.days.length) continue;
    final r = dayRange(w.days[d], slots);
    if (r == null) continue;
    if (ahead == 0 && m >= (slots[r.last].end ?? 24 * 60)) continue;
    return (day: d, ahead: ahead);
  }
  return null;
}
