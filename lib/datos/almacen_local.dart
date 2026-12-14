import 'almacen_local_nativo.dart'
    if (dart.library.js_interop) 'almacen_local_web.dart'
    as plataforma;

abstract interface class AlmacenLocal {
  Future<String?> leer(String usuario);
  Future<void> guardar(String usuario, String datos);
}

class AlmacenDispositivo implements AlmacenLocal {
  @override
  Future<String?> leer(String usuario) => plataforma.leer(usuario);
  @override
  Future<void> guardar(String usuario, String datos) =>
      plataforma.guardar(usuario, datos);
}
