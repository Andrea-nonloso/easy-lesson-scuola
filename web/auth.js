// Accesso obbligatorio con l'account Microsoft della scuola, come nella web app originale (lo chiede il preside).
// Authorization code + PKCE, client pubblico senza segreto: è un "cancello" per chi apre il sito,
// l'orario arriva dal server come prima e senza token.
(function () {
  var CLIENT = '0087c99c-a5e1-41ad-93ac-9c105efe12e4';
  var TENANT = 'd7947d64-f95a-4cf8-b023-8b90fd64d749';
  // Indirizzi registrati su Microsoft, con la barra finale: il sito vero e quello per le prove dal PC.
  var HOMES = ['https://easy-lesson.web.app/', 'http://localhost:8765/'];
  var HOME = location.origin + '/';
  var AUTH = 'https://login.microsoftonline.com/' + TENANT + '/oauth2/v2.0/';
  var SCOPE = 'openid profile offline_access';
  var ACCOUNT = 'el-account', OUT = 'el-logged-out', PKCE = 'el-pkce';

  function start() {
    var s = document.createElement('script');
    s.src = 'flutter_bootstrap.js';
    s.async = true;
    document.body.appendChild(s);
  }

  // Firebase serve lo stesso sito anche qui: senza questo rinvio si entrerebbe senza login.
  if (location.hostname === 'easy-lesson.firebaseapp.com') return location.replace(HOMES[0]);
  // Solo sugli indirizzi registrati: altrove (es. GitHub Pages) Microsoft rifiuterebbe il ritorno.
  if (HOMES.indexOf(HOME) < 0) return start();

  function get(store, k) { try { return store.getItem(k); } catch (e) { return null; } }
  function set(store, k, v) { try { v == null ? store.removeItem(k) : store.setItem(k, v); } catch (e) {} }
  function b64u(bytes) { return btoa(String.fromCharCode.apply(null, new Uint8Array(bytes))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, ''); }
  function rand() { return b64u(crypto.getRandomValues(new Uint8Array(32))); }
  function claims(jwt) {
    var p = jwt.split('.')[1].replace(/-/g, '+').replace(/_/g, '/');
    return JSON.parse(decodeURIComponent(escape(atob(p + '==='.slice((p.length + 3) % 4)))));
  }

  function showLogin(msg) {
    var box = document.getElementById('login');
    document.getElementById('login-msg').textContent = msg || '';
    box.style.display = 'flex';
    box.querySelector('button').onclick = function () { set(localStorage, OUT, null); signIn(); };
  }

  function signIn() {
    var verifier = rand(), state = rand(), nonce = rand();
    crypto.subtle.digest('SHA-256', new TextEncoder().encode(verifier)).then(function (h) {
      set(sessionStorage, PKCE, JSON.stringify({ verifier: verifier, state: state, nonce: nonce }));
      location.assign(AUTH + 'authorize?' + new URLSearchParams({
        client_id: CLIENT, response_type: 'code', redirect_uri: HOME, response_mode: 'query', scope: SCOPE,
        state: state, nonce: nonce, code_challenge: b64u(h), code_challenge_method: 'S256', prompt: 'select_account',
      }));
    });
  }

  // Ritorno da Microsoft: scambia il codice, controlla che l'account sia della scuola, pulisce l'indirizzo.
  function callback(q) {
    var saved = JSON.parse(get(sessionStorage, PKCE) || 'null');
    set(sessionStorage, PKCE, null);
    history.replaceState(null, '', HOME);
    if (q.get('error')) {
      return showLogin(q.get('error') === 'access_denied' ? 'Accesso annullato.' : 'Accesso non riuscito, riprova.');
    }
    if (!saved || saved.state !== q.get('state')) return showLogin('Accesso scaduto, riprova.');
    fetch(AUTH + 'token', {
      method: 'POST',
      body: new URLSearchParams({
        client_id: CLIENT, grant_type: 'authorization_code', code: q.get('code'), redirect_uri: HOME,
        code_verifier: saved.verifier, scope: SCOPE,
      }),
    }).then(function (r) { return r.json(); }).then(function (t) {
      var c = claims(t.id_token);
      if (c.tid !== TENANT || c.aud !== CLIENT || c.nonce !== saved.nonce) throw new Error('account');
      set(localStorage, ACCOUNT, JSON.stringify({ name: c.name || '', username: c.preferred_username || '' }));
      start();
    }).catch(function () { showLogin('Accesso non riuscito, riprova.'); });
  }

  // Chiamata dall'app (Impostazioni → Esci).
  window.elSignOut = function () {
    set(localStorage, ACCOUNT, null);
    set(localStorage, OUT, '1');
    location.assign(AUTH + 'logout?' + new URLSearchParams({ post_logout_redirect_uri: HOME }));
  };

  var q = new URLSearchParams(location.search);
  if (q.has('code') || q.has('error')) return callback(q);
  if (get(localStorage, ACCOUNT)) return start();
  if (get(localStorage, OUT)) return showLogin('Sei uscito.');
  signIn();
})();
