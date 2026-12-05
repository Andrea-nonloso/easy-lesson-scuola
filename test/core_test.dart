import 'dart:convert';

import 'package:easylesson/api.dart';
import 'package:easylesson/models.dart';
import 'package:easylesson/store.dart';
import 'package:easylesson/ui/home.dart' show scheduleText;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _week(List<String> monday) => {
      for (var d = 0; d < 5; d++)
        'giorno$d': {
          for (var h = 0; h < 7; h++) 'ora${h + 1}': d == 0 && h < monday.length ? monday[h] : (h < 2 ? 'A026 Rossi' : ''),
          'oreGiorno': '7',
        },
    };

void main() {
  final slots = slotsFrom(defaultOreLabels); // 07:50 - 08:40, 08:40 - 09:30, ... 10:20-10:30 ricreazione

  group('adesso', () {
    final w = WeekSchedule.fromJson(_week(['A026 Rossi', 'A041 Bianchi', '', 'A020 Verdi']), prof: false);
    // 2026-11-30 è lunedì.
    test('durante una lezione: in corso, prossima, barra', () {
      final n = nowInfo(w, slots, DateTime(2026, 11, 30, 8, 15))!;
      expect(n.current, 0);
      expect(n.next, 1);
      expect(n.minutesLeft, 25);
      expect(n.progress, closeTo(0.5, 0.01));
    });
    test('ora buca e ricreazione: niente in corso, si salta alla prossima con lezione', () {
      final n = nowInfo(w, slots, DateTime(2026, 11, 30, 10, 25))!; // ricreazione
      expect(n.current, isNull);
      expect(n.next, 3);
      expect(n.minutesLeft, 5);
    });
    test('durante un\'ora senza lezione non c\'è niente "in corso"', () {
      final n = nowInfo(w, slots, DateTime(2026, 11, 30, 9, 45))!; // 3ª ora vuota
      expect(n.current, isNull);
      expect(n.next, 3);
    });
    test('orario da condividere: solo le ore con lezione', () {
      final t = scheduleText(const ScheduleRef('1a it', prof: false), w, slots);
      expect(t, startsWith('Orario 1A IT'));
      expect(t, contains('Lunedì'));
      expect(t, isNot(contains('09:30')));
      expect(t, contains('https://'));
    });
    test('prima della campanella e dopo l\'ultima ora', () {
      expect(nowInfo(w, slots, DateTime(2026, 11, 30, 7, 30))!.next, 0);
      expect(nowInfo(w, slots, DateTime(2026, 11, 30, 11, 30)), isNull);
      expect(nowInfo(w, slots, DateTime(2026, 12, 5, 9, 0)), isNull); // sabato
    });
  });

  group('prossimo giorno', () {
    final w = WeekSchedule.fromJson(_week(['', 'A041 Bianchi', '', 'A020 Verdi']), prof: false);
    test('lunedì prima della fine: oggi, si entra alla seconda ora', () {
      final n = nextSchoolDay(w, slots, DateTime(2026, 11, 30, 7, 0))!;
      expect((n.day, n.ahead), (0, 0));
      final r = dayRange(w.days[0], slots)!;
      expect((r.first, r.last, r.count), (1, 3, 2));
    });
    test('lunedì sera: domani; venerdì pomeriggio e sabato: lunedì', () {
      expect(nextSchoolDay(w, slots, DateTime(2026, 11, 30, 20, 0)), (day: 1, ahead: 1));
      expect(nextSchoolDay(w, slots, DateTime(2026, 12, 4, 15, 0)), (day: 0, ahead: 3));
      expect(nextSchoolDay(w, slots, DateTime(2026, 12, 5, 9, 0)), (day: 0, ahead: 2));
    });
  });

  group('aggiornamento e avvisi', () {
    late http.Response Function(http.Request) reply;
    late AppStore store;
    const ref = ScheduleRef('3c bs', prof: false);

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      reply = (_) => http.Response(jsonEncode(jsonEncode(_week(['A026 Rossi']))), 200);
      store = AppStore(
        await SharedPreferences.getInstance(),
        api: EasyLessonApi(client: MockClient((r) async => reply(r))),
      );
    });

    test('scarica e salva; niente avviso finché il server risponde', () async {
      await store.fetch(ref);
      expect(store.week(ref), isNotNull);
      expect(store.errors[ref.key], isNull);
    });

    test('server che risponde con errore o JSON rotto = "non si carica", l\'orario salvato resta', () async {
      await store.fetch(ref);
      reply = (_) => http.Response('{rotto', 200);
      await store.fetch(ref);
      expect(store.errors[ref.key], LoadError.server);
      expect(store.week(ref), isNotNull);
      reply = (_) => http.Response('no', 500);
      await store.fetch(ref);
      expect(store.errors[ref.key], LoadError.server);
    });

    test('senza rete = offline', () async {
      reply = (_) => throw http.ClientException('no network');
      await store.fetch(ref);
      expect(store.errors[ref.key], LoadError.offline);
      expect(store.week(ref), isNull);
    });

    test('il mio orario cambiato: si salva cosa è diverso', () async {
      await store.setMine(ref);
      await store.fetch(ref);
      expect(store.changes, isEmpty);
      reply = (_) => http.Response(jsonEncode(jsonEncode(_week(['A020 Verdi']))), 200);
      await store.fetch(ref);
      expect(store.changes.single, contains('Lunedì 1ª ora'));
    });
  });
}
