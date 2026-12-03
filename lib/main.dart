import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'store.dart';
import 'ui/common.dart';
import 'ui/home.dart';
import 'ui/schedule.dart';
import 'ui/search.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore(await SharedPreferences.getInstance());
  store.loadLists();
  if (store.mine != null) store.fetch(store.mine!);
  runApp(StoreScope(store: store, child: const EasyLessonApp()));
}

ThemeData _theme(Brightness b) => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3B82F6), brightness: b),
      fontFamily: 'Hind',
      useMaterial3: true,
    );

class EasyLessonApp extends StatelessWidget {
  const EasyLessonApp({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return MaterialApp(
      title: 'Easy Lesson',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: store.themeMode,
      locale: Locale(appEnglish ? 'en' : 'it'),
      supportedLocales: const [Locale('it'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: store.asked ? const Shell() : const WelcomePage(),
    );
  }
}

/// Tre schede in basso: Home, Orario, Impostazioni.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: const [HomePage(), MyScheduleTab(), SettingsPage()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: tr('Home', 'Home')),
          NavigationDestination(
              icon: const Icon(Icons.calendar_view_week_outlined),
              selectedIcon: const Icon(Icons.calendar_view_week_rounded),
              label: tr('Orario', 'Timetable')),
          NavigationDestination(
              icon: const Icon(Icons.settings_outlined), selectedIcon: const Icon(Icons.settings_rounded), label: tr('Impostazioni', 'Settings')),
        ],
      ),
    );
  }
}

/// Il mio orario. Se non l'ho scelto, la pagina resta vuota con un pulsante per sceglierlo.
class MyScheduleTab extends StatelessWidget {
  const MyScheduleTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final mine = store.mine;
    return Scaffold(
      appBar: AppBar(
        title: Text(mine == null ? tr('Il mio orario', 'My timetable') : mine.displayName),
        actions: [if (mine != null) compareAction(context, mine)],
      ),
      body: mine == null
          ? EmptyState(
              icon: Icons.calendar_view_week_outlined,
              text: tr('Scegli la tua classe o il tuo nome: il tuo orario sarà sempre qui.',
                  'Pick your class or your name: your timetable will always be here.'),
              action: tr('Scegli', 'Choose'),
              onAction: () => chooseMine(context),
            )
          : ScheduleView(scheduleRef: mine),
    );
  }
}

Future<void> chooseMine(BuildContext context) async {
  final ref = await pickRef(context, tr('Chi sei?', 'Who are you?'));
  if (ref != null && context.mounted) await StoreScope.read(context).setMine(ref);
}

/// Primo avvio (anche dopo l'aggiornamento dalla vecchia app): classe o docente, oppure salta.
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Text('Easy Lesson', style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Text(
                tr('Scegli la tua classe o il tuo nome se sei un docente: il tuo orario lo trovi sempre nella scheda Orario.',
                    'Pick your class, or your name if you\'re a teacher: your timetable will always be in the Timetable tab.'),
                style: theme.textTheme.bodyLarge,
              ),
              const Spacer(),
              FilledButton(onPressed: () => chooseMine(context), child: Text(tr('Scegli', 'Choose'))),
              const SizedBox(height: 8),
              TextButton(onPressed: () => StoreScope.read(context).setMine(null), child: Text(tr('Salta', 'Skip'))),
            ],
          ),
        ),
      ),
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Impostazioni', 'Settings'))),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.person_outline_rounded),
            title: Text(tr('Il mio orario', 'My timetable')),
            subtitle: Text(store.mine?.displayName ?? tr('Non scelto', 'Not chosen')),
            onTap: () => chooseMine(context),
            trailing: store.mine == null
                ? null
                : IconButton(
                    tooltip: tr('Togli', 'Remove'),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => store.setMine(null),
                  ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(tr('Tema', 'Theme'), style: Theme.of(context).textTheme.titleSmall),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment(value: ThemeMode.system, label: Text(tr('Automatico', 'Auto'))),
                ButtonSegment(value: ThemeMode.light, label: Text(tr('Chiaro', 'Light'))),
                ButtonSegment(value: ThemeMode.dark, label: Text(tr('Scuro', 'Dark'))),
              ],
              selected: {store.themeMode},
              showSelectedIcon: false,
              onSelectionChanged: (s) => store.setTheme(s.first),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(tr('Lingua', 'Language'), style: Theme.of(context).textTheme.titleSmall),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Italiano')),
                ButtonSegment(value: true, label: Text('English')),
              ],
              selected: {appEnglish},
              showSelectedIcon: false,
              onSelectionChanged: (s) => store.setEnglish(s.first),
            ),
          ),
        ],
      ),
    );
  }
}
