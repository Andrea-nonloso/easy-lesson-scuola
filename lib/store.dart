import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'i18n.dart';
import 'models.dart';

/// Un orario salvato sul telefono: l'ultima risposta buona del server e quando è arrivata.
class Saved {
  Saved(this.raw, this.at);
  final Map<String, dynamic> raw;
  final DateTime at;
}

/// Perché l'ultimo aggiornamento non è riuscito.
enum LoadError { offline, server }

/// Tutto lo stato dell'app: il mio orario, gli orari salvati, le liste, tema e lingua.
class AppStore extends ChangeNotifier {
  AppStore(this._prefs, {EasyLessonApi? api}) : _api = api ?? EasyLessonApi() {
    _load();
  }

  final SharedPreferences _prefs;
  final EasyLessonApi _api;

  static const _kMine = 'mine', _kAsked = 'asked', _kTheme = 'theme', _kLang = 'lang';
  static const _kSaved = 'saved', _kLists = 'lists', _kOre = 'ore', _kChanges = 'changes';
  static const _kSeed = 'seed', _kDev = 'dev';

  ScheduleRef? mine;

  /// La scelta della classe/docente è già stata chiesta (anche se l'utente ha saltato).
  bool asked = false;
  ThemeMode themeMode = ThemeMode.system;

  /// Colore del tema scelto nelle opzioni sviluppatore (null = quello di Easy Lesson).
  Color? seed;

  /// Opzioni sviluppatore sbloccate (20 tocchi sulla versione).
  bool dev = false;

  List<String> classi = [], docenti = [];
  List<String> oreLabels = [];
  final Map<String, Saved> _saved = {};
  final Map<String, LoadError> errors = {};

  /// Cosa è cambiato nel mio orario all'ultimo aggiornamento (vuoto = niente da dire).
  List<String> changes = [];

  List<TimeSlot> get slots => slotsFrom(oreLabels);

  void _load() {
    mine = ScheduleRef.fromKey(_prefs.getString(_kMine) ?? '');
    asked = _prefs.getBool(_kAsked) ?? false;
    themeMode = ThemeMode.values.asNameMap()[_prefs.getString(_kTheme)] ?? ThemeMode.system;
    appEnglish = _prefs.getString(_kLang) == 'en';
    final sd = _prefs.getInt(_kSeed);
    seed = sd == null ? null : Color(sd);
    dev = _prefs.getBool(_kDev) ?? false;
    try {
      final l = jsonDecode(_prefs.getString(_kLists) ?? '{}') as Map;
      classi = List<String>.from(l['classi'] ?? const []);
      docenti = List<String>.from(l['docenti'] ?? const []);
      oreLabels = List<String>.from(jsonDecode(_prefs.getString(_kOre) ?? '[]') as List);
      final s = jsonDecode(_prefs.getString(_kSaved) ?? '{}') as Map;
      s.forEach((k, v) => _saved[k as String] = Saved(Map<String, dynamic>.from(v['raw'] as Map), DateTime.parse(v['at'] as String)));
      changes = List<String>.from(jsonDecode(_prefs.getString(_kChanges) ?? '[]') as List);
    } catch (_) {
      // Dati salvati rovinati: si riparte puliti, al primo collegamento si riscarica tutto.
      _saved.clear();
    }
  }

  // ------------------------------------------------------------------ liste

  bool listsLoading = false;
  LoadError? listsError;

  /// Elenco di classi, docenti e fasce orarie. Se il server non risponde restano quelli salvati.
  Future<void> loadLists() async {
    if (listsLoading) return;
    listsLoading = true;
    notifyListeners();
    try {
      final r = await Future.wait([_api.lista('studs'), _api.lista('profs')]);
      classi = r[0]..sort();
      docenti = r[1]..sort((a, b) => teacherLabel(a).toLowerCase().compareTo(teacherLabel(b).toLowerCase()));
      await _prefs.setString(_kLists, jsonEncode({'classi': classi, 'docenti': docenti}));
      try {
        final ore = await _api.ore();
        if (ore.isNotEmpty) {
          oreLabels = ore;
          await _prefs.setString(_kOre, jsonEncode(ore));
        }
      } catch (_) {} // senza fasce dal server si usano quelle predefinite
      listsError = null;
    } on ApiException catch (e) {
      listsError = e.offline ? LoadError.offline : LoadError.server;
    } catch (_) {
      listsError = LoadError.server;
    }
    listsLoading = false;
    notifyListeners();
  }

  // ------------------------------------------------------------------ orari

  Saved? saved(ScheduleRef ref) => _saved[ref.key];
  WeekSchedule? week(ScheduleRef ref) {
    final s = _saved[ref.key];
    return s == null ? null : WeekSchedule.fromJson(s.raw, prof: ref.prof);
  }

  final Map<String, Future<void>> _loading = {};
  bool loading(ScheduleRef ref) => _loading.containsKey(ref.key);

  /// Riscarica un orario (se sta già scaricando, aspetta quello). Se non riesce resta quello salvato e [errors] dice perché.
  Future<void> fetch(ScheduleRef ref) => _loading[ref.key] ??= _fetch(ref);

  Future<void> _fetch(ScheduleRef ref) async {
    await Future<void>.value(); // così _loading contiene già la chiave quando si avvisa l'interfaccia
    notifyListeners();
    try {
      final raw = await _api.orario(ref, ore: oreLabels.isNotEmpty ? oreLabels.length : defaultOreLabels.length);
      final next = WeekSchedule.fromJson(raw, prof: ref.prof);
      if (next.isEmpty) throw ApiException(tr('Orario non trovato', 'Timetable not found'));
      final old = week(ref);
      if (old != null && ref == mine) {
        final diff = scheduleDiff(old, next);
        if (diff.isNotEmpty) {
          changes = diff;
          await _prefs.setString(_kChanges, jsonEncode(diff));
        }
      }
      _saved[ref.key] = Saved(raw, DateTime.now());
      // Si tengono solo il mio orario e gli ultimi 10 aperti.
      final keep = _saved.keys.where((k) => k != mine?.key).toList()
        ..sort((a, b) => _saved[b]!.at.compareTo(_saved[a]!.at));
      for (final k in keep.skip(10)) {
        _saved.remove(k);
      }
      await _prefs.setString(
        _kSaved,
        jsonEncode({for (final e in _saved.entries) e.key: {'raw': e.value.raw, 'at': e.value.at.toIso8601String()}}),
      );
      errors.remove(ref.key);
    } on ApiException catch (e) {
      errors[ref.key] = e.offline ? LoadError.offline : LoadError.server;
    } catch (_) {
      errors[ref.key] = LoadError.server; // risposta che non si riesce a leggere
    } finally {
      _loading.remove(ref.key);
      notifyListeners();
    }
  }

  // ------------------------------------------------------------------ impostazioni

  Future<void> setMine(ScheduleRef? ref) async {
    mine = ref;
    asked = true;
    changes = [];
    await _prefs.remove(_kChanges);
    await _prefs.setBool(_kAsked, true);
    if (ref == null) {
      await _prefs.remove(_kMine);
    } else {
      await _prefs.setString(_kMine, ref.key);
    }
    notifyListeners();
    if (ref != null) fetch(ref);
  }

  Future<void> dismissChanges() async {
    changes = [];
    await _prefs.remove(_kChanges);
    notifyListeners();
  }

  Future<void> setTheme(ThemeMode m) async {
    themeMode = m;
    await _prefs.setString(_kTheme, m.name);
    notifyListeners();
  }

  Future<void> setSeed(Color? c) async {
    seed = c;
    c == null ? await _prefs.remove(_kSeed) : await _prefs.setInt(_kSeed, c.toARGB32());
    notifyListeners();
  }

  Future<void> unlockDev() async {
    dev = true;
    await _prefs.setBool(_kDev, true);
    notifyListeners();
  }

  Future<void> setEnglish(bool en) async {
    appEnglish = en;
    await _prefs.setString(_kLang, en ? 'en' : 'it');
    notifyListeners();
  }
}

/// Lo store per tutta l'app.
class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child}) : super(notifier: store);

  static AppStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
  static AppStore read(BuildContext context) => context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
