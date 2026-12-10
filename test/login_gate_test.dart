import 'package:easylesson/account.dart';
import 'package:easylesson/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('senza account si vede solo il login; con l\'account si vede l\'app; Esci torna al login', (t) async {
    account.value = null;
    await t.pumpWidget(const MaterialApp(home: LoginGate(child: Text('APP'))));
    expect(find.text('APP'), findsNothing);
    expect(find.text('Accedi con Microsoft'), findsOneWidget);

    account.value = 'Mario Rossi · mario.rossi@example.org';
    await t.pump();
    expect(find.text('APP'), findsOneWidget);

    account.value = null; // quello che fa signOut()
    await t.pump();
    expect(find.text('APP'), findsNothing);
    expect(find.text('Accedi con Microsoft'), findsOneWidget);
  });
}
