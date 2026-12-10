import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'i18n.dart';

// Stessa registrazione Microsoft della web app (web/auth.js): authorization code + PKCE, client pubblico senza segreto.
const _client = '0087c99c-a5e1-41ad-93ac-9c105efe12e4';
const _tenant = 'd7947d64-f95a-4cf8-b023-8b90fd64d749';
const _scheme = 'msal$_client'; // uguale al CallbackActivity in AndroidManifest.xml
const _redirect = '$_scheme://auth'; // registrato su Azure tra le app "Mobile and desktop"
const _auth = 'https://login.microsoftonline.com/$_tenant/oauth2/v2.0/';
const _scope = 'openid profile offline_access';
const _key = 'el-account';

late SharedPreferences _prefs;

/// Nome e mail dell'account della scuola, o null se non si è fatto l'accesso.
final account = ValueNotifier<String?>(null);

/// Su Android il login lo chiede l'app; nei test (fuori da Android) no.
final appLogin = Platform.isAndroid;

void loadAccount(SharedPreferences prefs) {
  _prefs = prefs;
  account.value = _label(prefs.getString(_key));
}

String? _label(String? raw) {
  if (raw == null) return null;
  final a = jsonDecode(raw) as Map<String, dynamic>;
  return [a['name'], a['username']].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
}

String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

/// Un tentativo di accesso: i valori casuali di PKCE, state e nonce valgono solo per questo.
class _Attempt {
  final verifier = _rand(), state = _rand(), nonce = _rand();

  static String _rand() => _b64(List.generate(32, (_) => Random.secure().nextInt(256)));

  Uri get url => Uri.parse('${_auth}authorize').replace(queryParameters: {
        'client_id': _client,
        'response_type': 'code',
        'redirect_uri': _redirect,
        'response_mode': 'query',
        'scope': _scope,
        'state': state,
        'nonce': nonce,
        'prompt': 'select_account',
        'code_challenge': _b64(sha256.convert(ascii.encode(verifier)).bytes),
        'code_challenge_method': 'S256',
      });

  /// Ritorno da Microsoft: scambia il codice e controlla che l'account sia della scuola. Null se è andata.
  Future<String?> finish(Uri back) async {
    final q = back.queryParameters;
    if (q['error'] == 'access_denied') return tr('Accesso annullato.', 'Sign-in cancelled.');
    if (q['state'] != state || q['code'] == null) return tr('Accesso non riuscito, riprova.', 'Sign-in failed, try again.');
    final r = await http.post(Uri.parse('${_auth}token'), body: {
      'client_id': _client,
      'grant_type': 'authorization_code',
      'code': q['code']!,
      'redirect_uri': _redirect,
      'code_verifier': verifier,
      'scope': _scope,
    });
    final p = (jsonDecode(r.body)['id_token'] as String).split('.')[1];
    final c = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(p)))) as Map<String, dynamic>;
    if (c['tid'] != _tenant || c['aud'] != _client || c['nonce'] != nonce) {
      return tr('Usa l\'account della scuola.', 'Use your school account.');
    }
    final raw = jsonEncode({'name': c['name'] ?? '', 'username': c['preferred_username'] ?? ''});
    await _prefs.setString(_key, raw);
    account.value = _label(raw);
    return null;
  }
}

/// Accesso in Chrome (anche se il browser predefinito è un altro: Firefox non riapre l'app al ritorno).
/// Torna null se è andata, altrimenti il messaggio da mostrare.
Future<String?> signIn() async {
  final a = _Attempt();
  try {
    final back = await FlutterWebAuth2.authenticate(
      url: a.url.toString(),
      callbackUrlScheme: _scheme,
      options: const FlutterWebAuth2Options(customTabsPackageOrder: ['com.android.chrome']),
    );
    return await a.finish(Uri.parse(back));
  } on PlatformException catch (e) {
    if (e.code == 'CANCELED') return tr('Accesso annullato.', 'Sign-in cancelled.');
    return tr('Accesso non riuscito, riprova.', 'Sign-in failed, try again.');
  } catch (_) {
    return tr('Accesso non riuscito, riprova.', 'Sign-in failed, try again.');
  }
}

/// Accesso in una pagina dentro l'app, per quando il browser non torna all'app. [done] riceve null se è andata.
Widget inAppLogin(void Function(String? msg) done) => _InAppLogin(done);

class _InAppLogin extends StatefulWidget {
  const _InAppLogin(this.done);

  final void Function(String? msg) done;

  @override
  State<_InAppLogin> createState() => _InAppLoginState();
}

class _InAppLoginState extends State<_InAppLogin> {
  final _a = _Attempt();
  late final _web = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setNavigationDelegate(NavigationDelegate(onNavigationRequest: (r) {
      if (!r.url.startsWith(_redirect)) return NavigationDecision.navigate;
      _a
          .finish(Uri.parse(r.url))
          .then(widget.done, onError: (_) => widget.done(tr('Accesso non riuscito, riprova.', 'Sign-in failed, try again.')));
      return NavigationDecision.prevent;
    }))
    ..loadRequest(_a.url);

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _web);
}

// shortcut: non chiude la sessione Microsoft in Chrome; "select_account" fa comunque scegliere l'account al
// prossimo accesso. Se serve il logout vero va aperto in Chrome /logout (e registrato l'indirizzo di ritorno).
void signOut() {
  _prefs.remove(_key);
  WebViewCookieManager().clearCookies(); // la sessione Microsoft della pagina dentro l'app
  account.value = null;
}
