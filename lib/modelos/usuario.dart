/// Rol de acceso. El modelo actual no define un rol de administración.
enum RolUsuario {
  central('Central'),
  campo('Campo');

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
    this.unidad,
    this.activo = true,
  });

  /// Nombre completo de la persona.
  final String nombre;

  /// Nombre único que se utiliza para iniciar sesión.
  final String nombreUsuario;
  final String correoElectronico;
  final String telefono;
  final RolUsuario rol;

  /// Unidad asignada (solo personal de Campo).
  final String? unidad;
  final bool activo;

  static String normalizar(String texto) => texto.trim().toLowerCase();

  /// El acceso se realiza únicamente con el nombre de usuario.
  bool coincideCon(String entrada) =>
      normalizar(nombreUsuario) == normalizar(entrada);

  /// Indica si el usuario puede recibir y atender servicios.
  bool canTakeService() => activo && rol == RolUsuario.campo && unidad != null;

  /// Solo Central activa registra y asigna servicios nuevos.
  bool get puedeCrearServicios => activo && rol == RolUsuario.central;
}
