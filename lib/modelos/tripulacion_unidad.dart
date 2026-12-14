import 'funcion_operativa.dart';

/// Datos de la tripulación asignada a una unidad dentro del formulario local.
class TripulacionUnidad {
  String? maquinistaUsuarioId;
  String? jefeServicioUsuarioId;
  final List<IntegranteApoyo> personalApoyo = [];

  bool get tieneDatos =>
      maquinistaUsuarioId != null ||
      jefeServicioUsuarioId != null ||
      personalApoyo.isNotEmpty;
}

/// Registro independiente para cada integrante de apoyo.
class IntegranteApoyo {
  IntegranteApoyo({this.usaCuenta = false});

  IntegranteApoyo.cuenta()
    : usaCuenta = true,
      funcion = FuncionOperativa.bombero;

  final bool usaCuenta;
  String? usuarioId;
  String nombreManual = '';
  FuncionOperativa? funcion;

  bool get completo => usaCuenta
      ? usuarioId != null && funcion == FuncionOperativa.bombero
      : nombreManual.trim().isNotEmpty &&
            funcion != null &&
            funcion != FuncionOperativa.bombero &&
            funcion != FuncionOperativa.maquinista;
}
