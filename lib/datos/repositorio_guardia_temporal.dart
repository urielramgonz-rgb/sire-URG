import 'package:flutter/foundation.dart';

import '../modelos/funcion_operativa.dart';
import '../modelos/usuario.dart';
import 'autenticacion.dart';

/// Disponibilidad temporal de una cuenta operativa durante el turno.
/// Las funciones pertenecen al perfil de usuario, no a la guardia.
class PerfilPersonalTemporal {
  const PerfilPersonalTemporal({
    required this.usuario,
    required this.enGuardia,
  });

  final Usuario usuario;
  final bool enGuardia;

  String get id => usuario.nombreUsuario;
  Set<FuncionOperativa> get funciones => usuario.funciones;
}

class RepositorioGuardiaTemporal extends ChangeNotifier {
  RepositorioGuardiaTemporal._() {
    Autenticacion.instancia.addListener(_quitarCuentasSinFuncion);
  }

  RepositorioGuardiaTemporal.conectado() : _personalConectado = [];

  List<Usuario>? _personalConectado;

  void actualizarPersonalConectado(List<Usuario> personal) {
    _personalConectado = List.unmodifiable(personal);
    final ids = personal.map((p) => p.nombreUsuario).toSet();
    _usuariosEnGuardia.removeWhere((id) => !ids.contains(id));
    notifyListeners();
  }

  static final RepositorioGuardiaTemporal instancia =
      RepositorioGuardiaTemporal._();

  final Set<String> _usuariosEnGuardia = {};

  void _quitarCuentasSinFuncion() {
    final elegibles = Autenticacion.instancia.usuariosCampoActivos
        .map((usuario) => usuario.nombreUsuario)
        .toSet();
    final cantidadAnterior = _usuariosEnGuardia.length;
    _usuariosEnGuardia.removeWhere((id) => !elegibles.contains(id));
    if (_usuariosEnGuardia.length != cantidadAnterior) notifyListeners();
  }

  List<PerfilPersonalTemporal> get perfiles => List.unmodifiable(
    (_personalConectado ?? Autenticacion.instancia.usuariosCampoActivos).map(
      (usuario) => PerfilPersonalTemporal(
        usuario: usuario,
        enGuardia: _usuariosEnGuardia.contains(usuario.nombreUsuario),
      ),
    ),
  );

  List<PerfilPersonalTemporal> get personalEnGuardia =>
      List.unmodifiable(perfiles.where((perfil) => perfil.enGuardia));

  int get cantidadEnGuardia => personalEnGuardia.length;

  PerfilPersonalTemporal? porId(String id) {
    for (final perfil in perfiles) {
      if (perfil.id == id) return perfil;
    }
    return null;
  }

  List<PerfilPersonalTemporal> conFuncionEnGuardia(FuncionOperativa funcion) =>
      List.unmodifiable(
        personalEnGuardia.where((perfil) => perfil.funciones.contains(funcion)),
      );

  bool cambiarEstadoGuardia(
    String id,
    bool enGuardia, {
    required Usuario? usuario,
  }) {
    if (usuario?.puedeCrearServicios != true || porId(id) == null) {
      return false;
    }
    if (enGuardia) {
      _usuariosEnGuardia.add(id);
    } else {
      _usuariosEnGuardia.remove(id);
    }
    notifyListeners();
    return true;
  }

  void finalizarTurno({required Usuario? usuario}) {
    if (usuario?.puedeCrearServicios != true) return;
    if (_usuariosEnGuardia.isEmpty) return;
    _usuariosEnGuardia.clear();
    notifyListeners();
  }
}
