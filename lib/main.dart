import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart';
import 'i18n.dart';
import 'store.dart';
import 'ui/common.dart';
import 'ui/dev.dart';
import 'ui/home.dart';
import 'ui/schedule.dart';
import 'ui/search.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final store = AppStore(prefs);
  loadAccount(prefs);
  store.loadLists();
  if (store.mine != null) store.fetch(store.mine!);
  runApp(StoreScope(store: store, child: const EasyLessonApp()));
}

/// Da tenere uguale a `version` in pubspec.yaml.
const appVersion = '2.0.5';

const defaultSeed = Color(0xFF0B5A00); // il verde della barra dell'app originale (misurato dalla registrazione)

/// Dove arrivano le segnalazioni ("Segnala un problema").
const supportEmail = 'andrea.bonanno@isrosselliaprilia.edu.it';

/// La versione web, messa in fondo all'orario condiviso.
const webUrl = 'https://andrea-nonloso.github.io/easy-lesson-scuola/';

/// Superfici neutre e calde, come il foglio dell'orario appeso alla porta: il colore lo porta l'accento.
/// `fidelity` tiene l'accento vivo come il colore scelto (il verde dell'originale), invece di spegnerlo.
ThemeData _theme(Brightness b, Color seed) {
  final dark = b == Brightness.dark;
  final text = dark ? const Color(0xFFEFE9DE) : const Color(0xFF1F1B16);
  final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: b, dynamicSchemeVariant: DynamicSchemeVariant.fidelity).copyWith(
    surface: dark ? const Color(0xFF161513) : const Color(0xFFF7F4EE),
    surfaceContainerLowest: dark ? const Color(0xFF12110F) : const Color(0xFFFDFBF7),
    surfaceContainerLow: dark ? const Color(0xFF1A1816) : const Color(0xFFFBF8F3),
    surfaceContainer: dark ? const Color(0xFF1C1A18) : const Color(0xFFFDFBF7),
    surfaceContainerHigh: dark ? const Color(0xFF1C1A18) : const Color(0xFFFDFBF7),
    surfaceContainerHighest: dark ? const Color(0xFF262421) : const Color(0xFFEFE9DF),
    onSurface: text,
    onSurfaceVariant: dark ? const Color(0xFFAAA398) : const Color(0xFF5E554A),
    outline: dark ? const Color(0xFF8A847A) : const Color(0xFF7B7266),
    outlineVariant: text.withValues(alpha: 0.10),
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Hind',
    useMaterial3: true,
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: scheme.outlineVariant)),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
  );
}

class EasyLessonApp extends StatelessWidget {
  const EasyLessonApp({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return MaterialApp(
      title: 'Easy Lesson',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light, store.seed ?? defaultSeed),
      darkTheme: _theme(Brightness.dark, store.seed ?? defaultSeed),
      themeMode: store.themeMode,
      locale: Locale(appEnglish ? 'en' : 'it'),
      supportedLocales: const [Locale('it'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const Shell(),
      // Sul sito lo splash è in web/index.html (stessa animazione), così non aspetta le immagini di Flutter.
      builder: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? (context, child) => IntroSplash(child: appLogin ? LoginGate(child: child!) : child!)
          : null,
    );
  }
}

/// Lo splash dell'app originale, con i tempi misurati dalla sua registrazione: il logo scende e la scritta sale
/// comparendo (320 ms), restano fermi, poi sfumano sulla Home (430 ms). Sul web l'entrata la fa già index.html
/// con gli stessi numeri, quindi qui si parte dalla posizione finale. Stessa impaginazione di index.html.
class IntroSplash extends StatefulWidget {
  const IntroSplash({super.key, required this.child});

  final Widget child;

  @override
  State<IntroSplash> createState() => _IntroSplashState();
}

class _IntroSplashState extends State<IntroSplash> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));
  bool _fading = false, _done = false;

  @override
  void initState() {
    super.initState();
    // shortcut: l'originale resta fermo ~6 s a ogni avvio; qui 1,5 s, se Daniele lo vuole uguale basta cambiare il numero.
    _in.forward().then((_) => Future.delayed(const Duration(milliseconds: 1500), () {
          if (mounted) setState(() => _fading = true);
        }));
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  Widget _part(String asset, double fromY, {String? label}) => FadeTransition(
        opacity: Tween(begin: 0.15, end: 1.0).animate(CurvedAnimation(parent: _in, curve: const Interval(0, 0.62))),
        child: SlideTransition(
          position:
              Tween(begin: Offset(0, fromY), end: Offset.zero).animate(CurvedAnimation(parent: _in, curve: const Cubic(0, 0, 0.2, 1))),
          child: Image.asset(asset, semanticLabel: label, excludeFromSemantics: label == null),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    return Stack(
      children: [
        widget.child,
        AnimatedOpacity(
          opacity: _fading ? 0 : 1,
          duration: const Duration(milliseconds: 430),
          onEnd: () {
            setState(() => _done = true);
            if (!_splashDone.isCompleted) _splashDone.complete();
          },
          child: ColoredBox(
            color: const Color(0xFF1F1F1F),
            child: LayoutBuilder(
              builder: (context, c) => Padding(
                padding: EdgeInsets.only(bottom: c.maxHeight * 0.14),
                child: Center(
                  child: SizedBox(
                    width: c.maxWidth * 0.7 < 260 ? c.maxWidth * 0.7 : 260,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _part('assets/images/splash_logo.png', -0.58),
                        _part('assets/images/splash_title.png', 0.83, label: 'Easy Lesson'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

final _splashDone = Completer<void>();

/// Android: senza accesso con l'account della scuola si vede solo questa schermata (stessa grafica dello splash,
/// così lo splash ci sfuma sopra senza stacco). Il login parte da solo appena finito lo splash, come sul sito.
class LoginGate extends StatefulWidget {
  const LoginGate({super.key, required this.child});

  final Widget child;

  @override
  State<LoginGate> createState() => _LoginGateState();
}

class _LoginGateState extends State<LoginGate> {
  String? _msg;
  bool _busy = false, _tried = false, _inApp = false;

  @override
  void initState() {
    super.initState();
    if (account.value == null) _splashDone.future.then((_) => _signIn());
  }

  Future<void> _signIn() async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _msg = null;
    });
    final msg = await signIn();
    if (mounted) {
      setState(() {
        _busy = false;
        _msg = msg;
        _tried = true; // Chrome non è tornato all'app: si offre anche la pagina dentro l'app
      });
    }
  }

  void _inAppDone(String? msg) {
    if (mounted) {
      setState(() {
        _inApp = false;
        _msg = msg;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: account,
        builder: (context, name, _) => name != null ? widget.child : (_inApp ? _inAppView() : _loginView()),
      );

  /// La pagina Microsoft dentro l'app, con la X per tornare indietro.
  Widget _inAppView() => ColoredBox(
        color: Colors.white,
        child: SafeArea(
          child: Column(children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.black87),
                tooltip: tr('Chiudi', 'Close'),
                onPressed: () => _inAppDone(null),
              ),
            ),
            Expanded(child: inAppLogin(_inAppDone)),
          ]),
        ),
      );

  Widget _loginView() => ColoredBox(
        color: const Color(0xFF1F1F1F),
        child: LayoutBuilder(
          builder: (context, c) => Stack(
            children: [
              Padding(
                padding: EdgeInsets.only(bottom: c.maxHeight * 0.14),
                child: Center(
                  child: SizedBox(
                    width: c.maxWidth * 0.7 < 260 ? c.maxWidth * 0.7 : 260,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Image.asset('assets/images/splash_logo.png', excludeFromSemantics: true),
                      Image.asset('assets/images/splash_title.png', semanticLabel: 'Easy Lesson'),
                    ]),
                  ),
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                bottom: c.maxHeight * 0.18,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (_msg != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(_msg!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15)),
                    ),
                  if (!_busy)
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF1F1F1F)),
                      onPressed: _signIn,
                      child: Text(tr('Accedi con Microsoft', 'Sign in with Microsoft')),
                    ),
                  if (_tried && !_busy)
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: Colors.white),
                      onPressed: () => setState(() => _inApp = true),
                      child: Text(tr('Accedi dentro l\'app', 'Sign in inside the app')),
                    ),
                ]),
              ),
            ],
          ),
        ),
      );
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
          NavigationDestination(
              icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: tr('Home', 'Home')),
          NavigationDestination(
              icon: const Icon(Icons.calendar_view_week_outlined),
              selectedIcon: const Icon(Icons.calendar_view_week_rounded),
              label: tr('Orario', 'Timetable')),
          NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings_rounded),
              label: tr('Impostazioni', 'Settings')),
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
        actions: [if (mine != null) ScheduleMenu(scheduleRef: mine)],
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

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  int _taps = 0;

  /// Come su Android: 20 tocchi sulla versione sbloccano le opzioni sviluppatore.
  void _tapVersion(AppStore store) {
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (store.dev) {
      messenger.showSnackBar(SnackBar(content: Text(tr('Le opzioni sviluppatore sono già attive', 'Developer options are already on'))));
      return;
    }
    _taps++;
    final left = 20 - _taps;
    if (left <= 0) {
      store.unlockDev();
      messenger.showSnackBar(SnackBar(content: Text(tr('Ora sei uno sviluppatore!', 'You are now a developer!'))));
    } else if (left <= 5) {
      messenger.showSnackBar(SnackBar(
        duration: const Duration(milliseconds: 800),
        content: Text(tr('Ancora $left ${left == 1 ? 'tocco' : 'tocchi'}', '$left more ${left == 1 ? 'tap' : 'taps'}')),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Impostazioni', 'Settings'))),
      bottomNavigationBar: SafeArea(
        child: InkWell(
          onTap: () => _tapVersion(store),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text('Easy Lesson $appVersion',
                textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        ),
      ),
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
          const SizedBox(height: 16),
          const Divider(),
          if (account.value case final name?)
            ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: Text(tr('Account della scuola', 'School account')),
              subtitle: Text(name),
              trailing: TextButton(onPressed: signOut, child: Text(tr('Esci', 'Sign out'))),
            ),
          ListTile(
            leading: const Icon(Icons.support_agent_rounded),
            title: Text(tr('Assistenza', 'Support')),
            subtitle: Text(tr('Segnala un problema', 'Report a problem')),
            onTap: () => reportProblem(context),
          ),
          if (store.dev) ...[
            ListTile(
              leading: const Icon(Icons.developer_mode_rounded),
              title: Text(tr('Opzioni sviluppatore', 'Developer options')),
              subtitle: Text(tr('Crea un tema', 'Create a theme')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ThemeEditorPage())),
            ),
          ],
        ],
      ),
    );
  }
}
