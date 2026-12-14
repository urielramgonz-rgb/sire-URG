import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../modelos/funcion_operativa.dart';
import '../modelos/reporte_servicio.dart';
import '../modelos/usuario.dart';
import 'tiempo_real_supabase.dart';

FuncionOperativa? _leerFuncion(Object? valor) => switch (valor) {
  'bombero' => FuncionOperativa.bombero,
  'maquinista' => FuncionOperativa.maquinista,
  _ => null,
};

class ErrorAccesoSupabase implements Exception {
  const ErrorAccesoSupabase(this.mensaje);

  final String mensaje;
}

class ErrorOperacionSupabase extends ErrorAccesoSupabase {
  const ErrorOperacionSupabase(super.mensaje, this.estado);
  final int estado;
  bool get requiereRevision => estado >= 400 && estado < 500 && estado != 429;
}

class SesionSupabase {
  SesionSupabase({
    required this.rol,
    required this.nombreUsuario,
    required String token,
    this.funcion,
    this.idUsuario,
    this.nombreCompleto,
    String? refreshToken,
    DateTime? expiraEn,
  }) : _token = token,
       _refreshToken = refreshToken,
       _expiraEn = expiraEn;

  final RolUsuario rol;
  final String nombreUsuario;
  final FuncionOperativa? funcion;
  String _token;
  String? _refreshToken;
  DateTime? _expiraEn;
  Future<String>? _renovando;
  final String? idUsuario;
  final String? nombreCompleto;
}

class CuentaOperativaSupabase {
  const CuentaOperativaSupabase({
    required this.id,
    required this.usuario,
    required this.rol,
    required this.activa,
    this.funcion,
    this.nombreCompleto,
  });

  factory CuentaOperativaSupabase.desdeJson(Map<String, dynamic> datos) =>
      CuentaOperativaSupabase(
        id: datos['usuario_id'] as String,
        usuario: datos['nombre_usuario'] as String?,
        rol: RolUsuario.values.byName(datos['rol'] as String),
        activa: datos['activo'] as bool,
        funcion: _leerFuncion(datos['funcion_operativa']),
        nombreCompleto: datos['nombre_completo'] as String?,
      );

  final String id;
  final String? usuario;
  final RolUsuario rol;
  final bool activa;
  final FuncionOperativa? funcion;
  final String? nombreCompleto;
}

class AccesoSupabase {
  AccesoSupabase({
    required this.url,
    required this.clavePublica,
    http.Client? cliente,
  }) : _cliente = cliente ?? http.Client(),
       _tiempoRealHabilitado = cliente == null;

  final Uri url;
  final String clavePublica;
  final http.Client _cliente;
  final bool _tiempoRealHabilitado;

  static const longitudPin = 8;
  static final _usuarioValido = RegExp(r'^[a-z0-9._-]{3,20}$');
  static final _pinValido = RegExp(r'^[0-9]{8}$');
  static const _espera = Duration(seconds: 15);

  /// Identidad interna de Supabase Auth. El personal solo escribe su usuario.
  static String correoInterno(String usuario) {
    final alias = Usuario.normalizar(usuario).codeUnits
        .map((codigo) => codigo.toRadixString(16).padLeft(2, '0'))
        .join();
    return 'sire-$alias@cuentas.sire.example';
  }

  Map<String, String> _cabeceras([String? token]) => {
    'apikey': clavePublica,
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Future<SesionSupabase> iniciarSesion(String usuario, String pin) async {
    final nombre = Usuario.normalizar(usuario);
    if (!_usuarioValido.hasMatch(nombre) || !_pinValido.hasMatch(pin)) {
      throw const ErrorAccesoSupabase(
        'Ingresa tu usuario y un PIN de 8 dígitos.',
      );
    }

    final respuesta = await _cliente
        .post(
          url.replace(
            path: '/auth/v1/token',
            queryParameters: {'grant_type': 'password'},
          ),
          headers: _cabeceras(),
          body: jsonEncode({'email': correoInterno(nombre), 'password': pin}),
        )
        .timeout(_espera);
    if (respuesta.statusCode == 400 || respuesta.statusCode == 401) {
      throw const ErrorAccesoSupabase('El usuario o PIN no son válidos.');
    }
    if (respuesta.statusCode == 429) {
      throw const ErrorAccesoSupabase(
        'Demasiados intentos. Intenta más tarde.',
      );
    }
    if (respuesta.statusCode != 200) {
      throw const ErrorAccesoSupabase('Supabase no pudo iniciar la sesión.');
    }
    final datos = jsonDecode(utf8.decode(respuesta.bodyBytes));
    if (datos is! Map<String, dynamic> || datos['access_token'] is! String) {
      throw const ErrorAccesoSupabase('No se recibió una sesión válida.');
    }
    final token = datos['access_token'] as String;
    final perfiles = await _consultar(
      'perfiles_sire',
      'usuario_id,rol,activo,funcion_operativa,nombre_completo',
      token,
    );
    if (perfiles.length != 1 || perfiles.single['activo'] != true) {
      throw const ErrorAccesoSupabase(
        'Administración debe habilitar tu cuenta.',
      );
    }
    final rol = switch (perfiles.single['rol']) {
      'central' => RolUsuario.central,
      'campo' => RolUsuario.campo,
      'administrador' => RolUsuario.administrador,
      _ => throw const ErrorAccesoSupabase('La cuenta no tiene un rol válido.'),
    };
    return SesionSupabase(
      rol: rol,
      nombreUsuario: nombre,
      token: token,
      funcion: _leerFuncion(perfiles.single['funcion_operativa']),
      idUsuario: perfiles.single['usuario_id'] as String?,
      nombreCompleto: perfiles.single['nombre_completo'] as String?,
      refreshToken: datos['refresh_token'] as String?,
      expiraEn: datos['expires_in'] is num
          ? DateTime.now().add(
              Duration(seconds: (datos['expires_in'] as num).toInt()),
            )
          : null,
    );
  }

  Future<String> _tokenVigente(SesionSupabase sesion) async {
    final expira = sesion._expiraEn;
    if (expira == null ||
        expira.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      return sesion._token;
    }
    return sesion._renovando ??= _renovar(sesion)
        .whenComplete(() => sesion._renovando = null);
  }

  Future<String> _renovar(SesionSupabase sesion) async {
    final respuesta = await _cliente
        .post(
          url.replace(
            path: '/auth/v1/token',
            queryParameters: {'grant_type': 'refresh_token'},
          ),
          headers: _cabeceras(),
          body: jsonEncode({'refresh_token': sesion._refreshToken}),
        )
        .timeout(_espera);
    if (respuesta.statusCode != 200) {
      throw const ErrorAccesoSupabase(
        'No se pudo renovar la sesión. Vuelve a ingresar.',
      );
    }
    final datos =
        jsonDecode(utf8.decode(respuesta.bodyBytes)) as Map<String, dynamic>;
    sesion._token = datos['access_token'] as String;
    sesion._refreshToken = datos['refresh_token'] as String;
    sesion._expiraEn = DateTime.now().add(
      Duration(seconds: datos['expires_in'] as int),
    );
    return sesion._token;
  }

  Stream<void> observarIncidentes(SesionSupabase sesion) =>
      _tiempoRealHabilitado
      ? cambiosIncidentes(url, clavePublica, () => _tokenVigente(sesion))
      : const Stream.empty();

  Future<List<Map<String, dynamic>>> consultarIncidentes(
    SesionSupabase sesion,
  ) async => _consultar(
    'incidentes',
    'id,folio_sire,folio_c4,registrado_en,datos_emergencia,'
        'cancelaciones_incidente(motivo),'
        'incidente_unidades(unidad,jefe_id,maquinista_id,marcas_unidad(orden,ocurrio_en),'
        'informes_unidad(revision,terminado_en,validado_en,resultado,'
        'resultado_prehospitalario,motivo,contenido),'
        'validaciones_cancelacion(motivo,ubicacion_al_cancelar))',
    await _tokenVigente(sesion),
    orden: 'registrado_en.desc',
  );

  /// Identificador estable para reintentar el alta sin generar otro folio.
  Future<Map<String, dynamic>> enviarOperacion(
    SesionSupabase sesion,
    String funcion,
    Map<String, dynamic> parametros,
  ) async {
    const permitidas = {'registrar_marca_unidad', 'aplicar_operacion_unidad'};
    if (!permitidas.contains(funcion))
      throw ArgumentError('Operación no admitida');
    final respuesta = await _cliente
        .post(
          url.replace(path: '/rest/v1/rpc/$funcion'),
          headers: _cabeceras(await _tokenVigente(sesion)),
          body: jsonEncode(parametros),
        )
        .timeout(_espera);
    Object? datos;
    try {
      datos = jsonDecode(utf8.decode(respuesta.bodyBytes));
    } catch (_) {}
    if (respuesta.statusCode < 200 || respuesta.statusCode >= 300) {
      throw ErrorOperacionSupabase(
        datos is Map && datos['message'] is String
            ? datos['message'] as String
            : 'No se confirmó el cambio en el servidor.',
        respuesta.statusCode,
      );
    }
    if (datos is List && datos.length == 1) datos = datos.single;
    if (datos is! Map<String, dynamic>) {
      throw const ErrorAccesoSupabase(
        'No se recibió confirmación del registro. Se reintentará.',
      );
    }
    return datos;
  }

  static String nuevoIdIncidente() {
    final azar = Random.secure();
    final bytes = List.generate(16, (_) => azar.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<Map<String, dynamic>> registrarIncidente(
    SesionSupabase sesion,
    ReporteServicio reporte, {
    required String idIncidente,
  }) async {
    if (sesion.rol != RolUsuario.central) {
      throw const ErrorAccesoSupabase(
        'Solo Central puede registrar incidentes.',
      );
    }
    final unidades = [
      for (final unidad in reporte.unidadesAsignadas)
        {
          'unidad': unidad,
          'jefe_id': reporte.personal
              .where(
                (p) => p.unidad == unidad && p.funcion == 'Jefe de servicio',
              )
              .single
              .usuarioId,
          'maquinista_id': reporte.personal
              .where((p) => p.unidad == unidad && p.funcion == 'Maquinista')
              .single
              .usuarioId,
        },
    ];
    final respuesta = await _cliente
        .post(
          url.replace(path: '/rest/v1/rpc/registrar_incidente'),
          headers: _cabeceras(await _tokenVigente(sesion)),
          body: jsonEncode({
            'p_id': idIncidente,
            'p_folio_c4': reporte.folio,
            'p_datos': {
              'categoria': reporte.categoria,
              'subcategoria': reporte.subcategoria,
              'campos_formulario': reporte.camposFormulario,
              'ubicacion': reporte.ubicacion,
              'detalles_ubicacion': reporte.detallesUbicacion,
              'solicitante': reporte.solicitante,
              'datos_solicitante': reporte.datosSolicitante,
              'tripulaciones': [
                for (final persona in reporte.personal)
                  {
                    'unidad': persona.unidad,
                    'usuario_id': persona.usuarioId,
                    'nombre': persona.nombre,
                    'funcion': persona.funcion,
                    'es_manual': persona.esManual,
                  },
              ],
            },
            'p_unidades': unidades,
          }),
        )
        .timeout(_espera);
    if (respuesta.statusCode == 401) {
      throw const ErrorAccesoSupabase('La sesión expiró. Vuelve a ingresar.');
    }
    final contenido = jsonDecode(utf8.decode(respuesta.bodyBytes));
    if (respuesta.statusCode != 200 && respuesta.statusCode != 201) {
      throw ErrorAccesoSupabase(
        contenido is Map && contenido['message'] is String
            ? contenido['message'] as String
            : 'No se pudo registrar el incidente.',
      );
    }
    final fila = contenido is List ? contenido.single : contenido;
    if (fila is! Map<String, dynamic> || fila['folio_sire'] is! String) {
      throw const ErrorAccesoSupabase('No se recibió el folio del incidente.');
    }
    return fila;
  }

  Future<List<CuentaOperativaSupabase>> listarPersonal(
    SesionSupabase sesion,
  ) async {
    final respuesta = await _administrarPersonal(sesion, {'accion': 'listar'});
    return (respuesta as List)
        .cast<Map<String, dynamic>>()
        .map(CuentaOperativaSupabase.desdeJson)
        .toList();
  }

  Future<List<CuentaOperativaSupabase>> listarPersonalCentral(
    SesionSupabase sesion,
  ) async {
    final respuesta = await _cliente
        .post(
          url.replace(path: '/rest/v1/rpc/personal_para_guardia'),
          headers: _cabeceras(await _tokenVigente(sesion)),
          body: '{}',
        )
        .timeout(_espera);
    if (respuesta.statusCode != 200) {
      throw const ErrorAccesoSupabase(
        'No se pudo consultar el personal de guardia.',
      );
    }
    return (jsonDecode(utf8.decode(respuesta.bodyBytes)) as List)
        .cast<Map<String, dynamic>>()
        .map(CuentaOperativaSupabase.desdeJson)
        .toList();
  }

  Future<void> registrarFolioC4(
    SesionSupabase sesion,
    String id,
    String folio,
  ) async {
    final respuesta = await _cliente
        .post(
          url.replace(path: '/rest/v1/rpc/registrar_folio_c4'),
          headers: _cabeceras(await _tokenVigente(sesion)),
          body: jsonEncode({'p_id': id, 'p_folio': folio.trim()}),
        )
        .timeout(_espera);
    if (respuesta.statusCode != 200 && respuesta.statusCode != 204) {
      throw const ErrorAccesoSupabase(
        'No se pudo registrar el folio C4. Actualiza los incidentes.',
      );
    }
  }

  Future<void> crearCuentaOperativa(
    SesionSupabase sesion, {
    required String usuario,
    required String nombreCompleto,
    required String pin,
    required FuncionOperativa funcion,
  }) async {
    await _administrarPersonal(sesion, {
      'accion': 'crear',
      'usuario': usuario,
      'nombre_completo': nombreCompleto,
      'pin': pin,
      'funcion_operativa': funcion.name,
    });
  }

  Future<void> actualizarNombrePersonal(
    SesionSupabase sesion,
    CuentaOperativaSupabase cuenta,
    String nombre,
  ) async {
    await _administrarPersonal(sesion, {
      'accion': 'nombre',
      'usuario_id': cuenta.id,
      'nombre_completo': nombre,
    });
  }

  Future<void> asignarFuncionOperativa(
    SesionSupabase sesion,
    CuentaOperativaSupabase cuenta,
    FuncionOperativa funcion,
  ) async {
    await _administrarPersonal(sesion, {
      'accion': 'funcion',
      'usuario_id': cuenta.id,
      'funcion_operativa': funcion.name,
    });
  }

  Future<void> cambiarEstadoCuenta(
    SesionSupabase sesion,
    CuentaOperativaSupabase cuenta, {
    required bool activa,
  }) async {
    await _administrarPersonal(sesion, {
      'accion': 'estado',
      'usuario_id': cuenta.id,
      'activo': activa,
    });
  }

  Future<Object?> _administrarPersonal(
    SesionSupabase sesion,
    Map<String, dynamic> datos,
  ) async {
    final respuesta = await _cliente
        .post(
          url.replace(path: '/functions/v1/administrar-personal'),
          headers: _cabeceras(await _tokenVigente(sesion)),
          body: jsonEncode(datos),
        )
        .timeout(_espera);
    final contenido = jsonDecode(utf8.decode(respuesta.bodyBytes));
    if (respuesta.statusCode >= 200 && respuesta.statusCode < 300) {
      return contenido;
    }
    final mensaje = contenido is Map ? contenido['mensaje'] : null;
    throw ErrorAccesoSupabase(
      mensaje is String
          ? mensaje
          : switch (respuesta.statusCode) {
              401 => 'La sesión expiró. Vuelve a ingresar.',
              403 =>
                'Esta operación requiere una cuenta administradora activa.',
              _ => 'El servicio de administración no está disponible.',
            },
    );
  }

  Future<List<Map<String, dynamic>>> _consultar(
    String tabla,
    String campos,
    String token, {
    String? orden,
  }) async {
    final respuesta = await _cliente
        .get(
          url.replace(
            path: '/rest/v1/$tabla',
            queryParameters: {
              'select': campos,
              if (orden != null) 'order': orden,
            },
          ),
          headers: _cabeceras(token),
        )
        .timeout(_espera);
    if (respuesta.statusCode == 401) {
      throw const ErrorAccesoSupabase('La sesión expiró. Vuelve a ingresar.');
    }
    if (respuesta.statusCode != 200) {
      throw const ErrorAccesoSupabase('No se pudieron consultar los datos.');
    }
    final datos = jsonDecode(utf8.decode(respuesta.bodyBytes));
    if (datos is! List || datos.any((fila) => fila is! Map<String, dynamic>)) {
      throw const ErrorAccesoSupabase('La respuesta de Supabase no es válida.');
    }
    return datos.cast<Map<String, dynamic>>();
  }

  Future<void> cerrarSesion(SesionSupabase sesion) async {
    await _cliente
        .post(
          url.replace(
            path: '/auth/v1/logout',
            queryParameters: {'scope': 'local'},
          ),
          headers: _cabeceras(await _tokenVigente(sesion)),
        )
        .timeout(_espera);
  }

  void dispose() => _cliente.close();
}
