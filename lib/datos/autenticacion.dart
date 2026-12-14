import 'package:flutter/foundation.dart';

import '../modelos/entrada_bitacora.dart';
import '../modelos/funcion_operativa.dart';
import '../modelos/usuario.dart';
import 'repositorio_bitacora.dart';

/// Resultado de iniciar sesión o crear una cuenta.
class ResultadoAcceso {
  const ResultadoAcceso._(this.usuario, this.mensaje);

  const ResultadoAcceso.correcto(Usuario usuario) : this._(usuario, null);

  const ResultadoAcceso.fallido(String mensaje) : this._(null, mensaje);

  final Usuario? usuario;
  final String? mensaje;

  bool get exitoso => usuario != null;
}

/// Acceso local de demostración: cuentas y PIN viven en memoria.
/// Para producción se necesitaría persistencia segura y un servicio remoto.
class Autenticacion extends ChangeNotifier {
  Autenticacion._()
    : this._conConfiguracion(BitacoraRepositorio.instancia, DateTime.now);

  Autenticacion._conConfiguracion(this._bitacora, this._ahora);

  /// Instancia aislada para pruebas, con bitácora y reloj controlables.
  @visibleForTesting
  factory Autenticacion.paraPruebas({
    required BitacoraRepositorio bitacora,
    DateTime Function()? reloj,
  }) => Autenticacion._conConfiguracion(bitacora, reloj ?? DateTime.now);

  static final Autenticacion instancia = Autenticacion._();

  static const int maxIntentos = 3;
  static const Duration duracionBloqueo = Duration(seconds: 30);
  static const int longitudPin = 4;

  static final RegExp _patronUsuario = RegExp(r'^[a-zA-Z0-9._-]{3,20}$');
  static final RegExp _patronCorreo = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _patronTelefono = RegExp(r'^\+?[0-9\s().-]{7,20}$');

  final BitacoraRepositorio _bitacora;
  final DateTime Function() _ahora;

  final List<Usuario> _usuarios = [
    const Usuario(
      nombreUsuario: 'urielrg',
      correoElectronico: 'uriel.ramirez@example.test',
      telefono: '5550000001',
      nombre: 'Uriel Ramírez',
      rol: RolUsuario.central,
      rolesAdicionales: {RolUsuario.administrador},
    ),
    const Usuario(
      nombreUsuario: 'juan.gonzalez',
      correoElectronico: 'juan.gonzalez@example.test',
      telefono: '5550000002',
      nombre: 'Juan González',
      rol: RolUsuario.campo,
      funciones: {FuncionOperativa.bombero},
      unidad: 'BYP01',
    ),
    const Usuario(
      nombreUsuario: 'andres.romo',
      correoElectronico: 'andres.romo@example.test',
      telefono: '5550000003',
      nombre: 'Andrés Romo',
      rol: RolUsuario.campo,
      funciones: {FuncionOperativa.maquinista},
      unidad: 'BYP02',
    ),
    const Usuario(
      nombreUsuario: 'rosa.vega',
      correoElectronico: 'rosa.vega@example.test',
      telefono: '5550000004',
      nombre: 'Rosa Vega',
      rol: RolUsuario.campo,
      unidad: 'BYP04',
    ),
    const Usuario(
      nombreUsuario: 'carlos.mendez',
      correoElectronico: 'carlos.mendez@example.test',
      telefono: '5550000005',
      nombre: 'Carlos Méndez',
      rol: RolUsuario.campo,
      unidad: 'BYP03',
      activo: false,
    ),
  ];

  final Map<String, String> _pins = {
    'urielrg': '1234',
    'juan.gonzalez': '5678',
    'andres.romo': '4321',
    'rosa.vega': '2468',
    'carlos.mendez': '0000',
  };

  final Map<String, int> _fallos = {};
  final Map<String, DateTime> _bloqueos = {};
  Usuario? _usuarioActual;

  Usuario? get usuarioActual => _usuarioActual;

  /// Cuentas activas de Campo disponibles para la guardia temporal.
  List<Usuario> get usuariosCampoRegistrados => List.unmodifiable(
    _usuarios.where(
      (usuario) => usuario.tieneRol(RolUsuario.campo),
    ),
  );

  List<Usuario> get usuariosCampoActivos => List.unmodifiable(
    usuariosCampoRegistrados.where((usuario) => usuario.canTakeService()),
  );

  /// Administración asigna funciones operativas a las cuentas de Campo.
  bool asignarFuncionesOperativas({
    required String nombreUsuario,
    required Set<FuncionOperativa> funciones,
    required Usuario? administrador,
  }) {
    if (administrador?.puedeAdministrarPersonal != true) return false;
    const funcionesPermitidas = {
      FuncionOperativa.bombero,
      FuncionOperativa.maquinista,
    };
    if (!funcionesPermitidas.containsAll(funciones)) return false;

    final indice = _usuarios.indexWhere(
      (usuario) =>
          Usuario.normalizar(usuario.nombreUsuario) ==
          Usuario.normalizar(nombreUsuario),
    );
    if (indice < 0 || !_usuarios[indice].tieneRol(RolUsuario.campo)) {
      return false;
    }

    final actualizado = _usuarios[indice].conFuncionesOperativas(funciones);
    _usuarios[indice] = actualizado;
    if (_usuarioActual?.nombreUsuario == actualizado.nombreUsuario) {
      _usuarioActual = actualizado;
    }
    _bitacora.registrar(
      usuario: administrador!.nombre,
      accion: AccionBitacora.funcionesPersonalActualizadas,
      detalle: 'Funciones de ${actualizado.nombre}: '
          '${funciones.isEmpty ? 'Sin asignar' : funciones.map((funcion) => funcion.etiqueta).join(', ')}',
    );
    notifyListeners();
    return true;
  }

  Usuario? _buscar(String nombreUsuario) {
    final buscado = Usuario.normalizar(nombreUsuario);
    for (final usuario in _usuarios) {
      if (Usuario.normalizar(usuario.nombreUsuario) == buscado) return usuario;
    }
    return null;
  }

  /// Registra una cuenta local y abre su sesión de demostración.
  ResultadoAcceso registrar({
    required String nombreCompleto,
    required String nombreUsuario,
    required String pin,
    required String telefono,
    required String correoElectronico,
  }) {
    final nombreLimpio = nombreCompleto.trim();
    final usuarioLimpio = Usuario.normalizar(nombreUsuario);
    final telefonoLimpio = telefono.trim();
    final correoLimpio = correoElectronico.trim().toLowerCase();

    if (nombreLimpio.length < 2 ||
        usuarioLimpio.isEmpty ||
        pin.isEmpty ||
        telefonoLimpio.isEmpty ||
        correoLimpio.isEmpty) {
      return const ResultadoAcceso.fallido(
        'Completa todos los campos para crear tu cuenta.',
      );
    }
    if (!_patronUsuario.hasMatch(usuarioLimpio)) {
      return const ResultadoAcceso.fallido(
        'El nombre de usuario debe tener entre 3 y 20 caracteres: letras, '
        'números, punto, guion o guion bajo.',
      );
    }
    if (_buscar(usuarioLimpio) != null) {
      return const ResultadoAcceso.fallido(
        'Ese nombre de usuario ya está en uso.',
      );
    }
    if (pin.length != longitudPin || !RegExp(r'^\d{4}$').hasMatch(pin)) {
      return const ResultadoAcceso.fallido(
        'El PIN debe tener exactamente 4 dígitos.',
      );
    }
    if (!_patronTelefono.hasMatch(telefonoLimpio) ||
        telefonoLimpio.replaceAll(RegExp(r'\D'), '').length < 7 ||
        telefonoLimpio.replaceAll(RegExp(r'\D'), '').length > 15) {
      return const ResultadoAcceso.fallido(
        'Ingresa un número de teléfono válido.',
      );
    }
    if (!_patronCorreo.hasMatch(correoLimpio)) {
      return const ResultadoAcceso.fallido(
        'Ingresa un correo electrónico válido.',
      );
    }

    final usuario = Usuario(
      nombreUsuario: usuarioLimpio,
      correoElectronico: correoLimpio,
      telefono: telefonoLimpio,
      nombre: nombreLimpio,
      rol: RolUsuario.campo,
    );
    _usuarios.add(usuario);
    _pins[usuarioLimpio] = pin;
    _usuarioActual = usuario;
    _bitacora.registrar(
      usuario: usuario.nombre,
      accion: AccionBitacora.registroCuenta,
      detalle: 'Cuenta local de demostración',
    );
    _bitacora.registrar(
      usuario: usuario.nombre,
      accion: AccionBitacora.inicioSesion,
      detalle: 'Rol ${usuario.rol.etiqueta}',
    );
    notifyListeners();
    return ResultadoAcceso.correcto(usuario);
  }

  /// Verifica nombre de usuario y PIN, sin abrir sesión.
  /// También confirma identidad antes de cambiar el PIN.
  ResultadoAcceso verificar(String nombreUsuario, String pin) {
    final usuarioLimpio = Usuario.normalizar(nombreUsuario);
    if (usuarioLimpio.isEmpty || pin.isEmpty) {
      return const ResultadoAcceso.fallido(
        'Ingresa tu nombre de usuario y PIN.',
      );
    }

    final usuario = _buscar(usuarioLimpio);
    final clave = usuario?.nombreUsuario ?? 'desconocido:$usuarioLimpio';

    final restante = _segundosDeBloqueo(clave);
    if (restante > 0) {
      return ResultadoAcceso.fallido(
        'Demasiados intentos fallidos. Intenta de nuevo en $restante s.',
      );
    }

    if (usuario == null || _pins[clave] != pin) {
      return _registrarFallo(clave, usuario, usuarioLimpio);
    }

    if (!usuario.activo) {
      _bitacora.registrar(
        usuario: usuario.nombre,
        accion: AccionBitacora.intentoFallido,
        detalle: 'Cuenta desactivada',
      );
      return const ResultadoAcceso.fallido(
        'Tu cuenta está desactivada. Contacta a administración.',
      );
    }

    _fallos.remove(clave);
    _bloqueos.remove(clave);
    return ResultadoAcceso.correcto(usuario);
  }

  ResultadoAcceso iniciarSesion(String nombreUsuario, String pin) {
    final resultado = verificar(nombreUsuario, pin);
    final usuario = resultado.usuario;
    if (usuario != null) {
      _usuarioActual = usuario;
      _bitacora.registrar(
        usuario: usuario.nombre,
        accion: AccionBitacora.inicioSesion,
        detalle: 'Rol ${usuario.rol.etiqueta}',
      );
      notifyListeners();
    }
    return resultado;
  }

  void cerrarSesion() {
    final usuario = _usuarioActual;
    if (usuario == null) return;
    _bitacora.registrar(
      usuario: usuario.nombre,
      accion: AccionBitacora.cierreSesion,
    );
    _usuarioActual = null;
    notifyListeners();
  }

  /// Devuelve null si el cambio se guardó o el mensaje del problema.
  String? cambiarPin(Usuario usuario, String pinNuevo) {
    if (pinNuevo.length != longitudPin ||
        !RegExp(r'^\d{4}$').hasMatch(pinNuevo)) {
      return 'El PIN debe tener exactamente 4 dígitos.';
    }
    final clave = Usuario.normalizar(usuario.nombreUsuario);
    if (_pins[clave] == pinNuevo) {
      return 'El nuevo PIN debe ser distinto al actual.';
    }
    _pins[clave] = pinNuevo;
    _bitacora.registrar(
      usuario: usuario.nombre,
      accion: AccionBitacora.cambioPin,
    );
    return null;
  }

  int _segundosDeBloqueo(String clave) {
    final hasta = _bloqueos[clave];
    if (hasta == null) return 0;
    final restante = hasta.difference(_ahora());
    if (restante.inMilliseconds <= 0) {
      _bloqueos.remove(clave);
      _fallos.remove(clave);
      return 0;
    }
    return (restante.inMilliseconds / 1000).ceil();
  }

  ResultadoAcceso _registrarFallo(
    String clave,
    Usuario? usuario,
    String entrada,
  ) {
    final fallos = (_fallos[clave] ?? 0) + 1;
    _fallos[clave] = fallos;
    final quien = usuario?.nombre ?? entrada;
    _bitacora.registrar(
      usuario: quien,
      accion: AccionBitacora.intentoFallido,
      detalle: 'Intento $fallos de $maxIntentos',
    );

    if (fallos >= maxIntentos) {
      _bloqueos[clave] = _ahora().add(duracionBloqueo);
      _bitacora.registrar(
        usuario: quien,
        accion: AccionBitacora.bloqueoTemporal,
        detalle: '${duracionBloqueo.inSeconds} s',
      );
      return ResultadoAcceso.fallido(
        'Demasiados intentos fallidos. Acceso bloqueado '
        '${duracionBloqueo.inSeconds} s.',
      );
    }

    final restantes = maxIntentos - fallos;
    return ResultadoAcceso.fallido(
      'Nombre de usuario o PIN incorrecto. '
      'Te quedan $restantes intento${restantes == 1 ? '' : 's'}.',
    );
  }
}
