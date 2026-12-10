import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

@JS('localStorage.getItem')
external String? _getItem(String key);

@JS('elSignOut')
external JSFunction? get _signOutFn;

/// Nome e mail dell'account della scuola, o null se il sito non chiede l'accesso (es. GitHub Pages).
final account = ValueNotifier<String?>(null);

/// Sul web il login lo fa web/auth.js prima che parta l'app.
const appLogin = false;

void loadAccount(SharedPreferences prefs) {
  final raw = _getItem('el-account');
  if (raw == null || _signOutFn == null) return;
  final a = jsonDecode(raw) as Map<String, dynamic>;
  final name = a['name'] as String? ?? '', user = a['username'] as String? ?? '';
  account.value = [name, user].where((s) => s.isNotEmpty).join(' · ');
}

Future<String?> signIn() async => null;

Widget inAppLogin(void Function(String? msg) done) => const SizedBox();

void signOut() => _signOutFn?.callAsFunction();
