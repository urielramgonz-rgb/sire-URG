import 'package:web/web.dart' as web;

Future<String?> leer(String usuario) async =>
    web.window.localStorage.getItem('sire_pendientes_$usuario');
Future<void> guardar(String usuario, String datos) async =>
    web.window.localStorage.setItem('sire_pendientes_$usuario', datos);
