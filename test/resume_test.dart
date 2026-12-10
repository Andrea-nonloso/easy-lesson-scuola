import 'dart:convert';

import 'package:easylesson/api.dart';
import 'package:easylesson/store.dart';
import 'package:easylesson/ui/home.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('quando l\'app torna in primo piano la Home riscarica il mio orario', (tester) async {
    SharedPreferences.setMockInitialValues({'mine': 'c:1a it', 'asked': true});
    var orari = 0;
    final week = {
      for (var d = 0; d < 5; d++) 'giorno$d': {'ora1': 'A026 Rossi', 'oreGiorno': '1'},
    };
    final store = AppStore(
      await SharedPreferences.getInstance(),
      api: EasyLessonApi(
        client: MockClient((r) async {
          if (r.url.path == '/getOrario') {
            orari++;
            return http.Response(jsonEncode(jsonEncode(week)), 200);
          }
          return http.Response('[]', 200);
        }),
      ),
    );
    await tester.pumpWidget(StoreScope(store: store, child: const MaterialApp(home: Scaffold(body: HomePage()))));
    await tester.pumpAndSettle();
    final before = orari;

    // In sottofondo e ritorno, nell'ordine che Flutter accetta.
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(orari, before + 1);
    await tester.pumpWidget(const SizedBox()); // chiude il timer della card "Adesso"
  });
}
