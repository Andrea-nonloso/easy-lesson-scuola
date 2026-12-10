// Account Microsoft della scuola: sul web lo gestisce web/auth.js prima che parta l'app, su Android l'app stessa.
export 'account_stub.dart' if (dart.library.js_interop) 'account_web.dart';
