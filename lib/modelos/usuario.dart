import 'funcion_operativa.dart';

/// Roles de acceso a las áreas principales de la aplicación.
enum RolUsuario {
  central('Central'),
  campo('Campo'),
  administrador('Administrador');

  const RolUsuario(this.etiqueta);

  final String etiqueta;
}

/// Cuenta local de demostración.
class Usuario {
  const Usuario({
    required this.nombreUsuario,
    required this.correoElectronico,
    required this.telefono,
    required this.nombre,
    required this.rol,
    this.rolesAdicionales = const {},
    this.funciones = const {},
    this.unidad,
    this.activo = true,
  });

  /// Nombre completo de la persona.
  final String nombre;

  /// Nombre único que se utiliza para iniciar sesión.
  final String nombreUsuario;
  final String correoElectronico;
  final String telefono;

  /// Rol principal de acceso a la aplicación.
  final RolUsuario rol;

  /// Permisos adicionales de la cuenta, por ejemplo Central y Administrador.
  final Set<RolUsuario> rolesAdicionales;

  /// Funciones operativas autorizadas por Administración.
  /// Las cuentas de Campo solo pueden tener Bombero o Maquinista.
  final Set<FuncionOperativa> funciones;

  /// Unidad de referencia heredada; una persona puede cambiar de unidad
  /// entre servicios y la asignación actual vive en el reporte.
  final String? unidad;
  final bool activo;

  static String normalizar(String texto) => texto.trim().toLowerCase();

  /// El acceso se realiza únicamente con el nombre de usuario.
  bool coincideCon(String entrada) =>
      normalizar(nombreUsuario) == normalizar(entrada);

  bool tieneRol(RolUsuario buscado) =>
      rol == buscado || rolesAdicionales.contains(buscado);

  bool get puedeAdministrarPersonal =>
      activo && tieneRol(RolUsuario.administrador);

  /// Campo necesita una función operativa asignada antes de acceder a reportes.
  bool canTakeService() =>
      activo &&
      tieneRol(RolUsuario.campo) &&
      (funciones.contains(FuncionOperativa.bombero) ||
          funciones.contains(FuncionOperativa.maquinista));

  /// Solo Central activa registra y asigna servicios nuevos.
  bool get puedeCrearServicios => activo && tieneRol(RolUsuario.central);

  Usuario conFuncionesOperativas(Set<FuncionOperativa> nuevas) => Usuario(
    nombreUsuario: nombreUsuario,
    correoElectronico: correoElectronico,
    telefono: telefono,
    nombre: nombre,
    rol: rol,
    rolesAdicionales: rolesAdicionales,
    funciones: Set.unmodifiable(nuevas),
    unidad: unidad,
    activo: activo,
  );
}
