import 'package:sire/datos/almacen_local.dart';

class AlmacenPrueba implements AlmacenLocal {
  final Map<String, String> datos = {};
  bool falla = false;
  @override
  Future<String?> leer(String usuario) async => datos[usuario];
  @override
  Future<void> guardar(String usuario, String contenido) async {
    if (falla) throw StateError('Disco lleno');
    datos[usuario] = contenido;
  }
}
