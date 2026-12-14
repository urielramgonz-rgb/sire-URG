import 'enums.dart';
import 'usuario.dart';

/// Formato HH:mm usado en cronologías y reportes.
String formatearHora(DateTime momento) {
  final hora = momento.hour.toString().padLeft(2, '0');
  final minuto = momento.minute.toString().padLeft(2, '0');
  return '$hora:$minuto';
}

class ReporteServicio {
  const ReporteServicio({
    required this.id,
    required this.folio,
    required this.categoria,
    required this.subcategoria,
    required this.camposFormulario,
    required this.ubicacion,
    required this.detallesUbicacion,
    required this.solicitante,
    required this.datosSolicitante,
    required this.unidadesAsignadas,
    required this.personal,
    required this.apoyoExterno,
    required this.cronologia,
    this.folioSire,
    this.eventosCampo = '',
    this.corporacionesApoyo = const [],
    this.estadoCorporacionesApoyo = 'No especificado',
    this.unidadesApoyo = const [],
    this.estadoUnidadesApoyo = 'Pendiente',
    this.estadoTripulacionApoyo = 'Pendiente',
    this.cierreServicio = '',
  });

  final String id;
  final String folio;
  final String? folioSire;
  final String categoria;
  final String subcategoria;
  final Map<String, String> camposFormulario;
  final String ubicacion;
  final Map<String, String> detallesUbicacion;
  final String solicitante;
  final Map<String, String> datosSolicitante;
  final List<String> unidadesAsignadas;
  final List<PersonalReporte> personal;
  final String apoyoExterno;
  final List<EventoCronologia> cronologia;
  final String eventosCampo;
  final List<String> corporacionesApoyo;
  final String estadoCorporacionesApoyo;
  final List<UnidadApoyoReporte> unidadesApoyo;
  final String estadoUnidadesApoyo;
  final String estadoTripulacionApoyo;
  final String cierreServicio;

  /// Estado derivado del último tiempo registrado.
  EstadoServicio get estado {
    EstatusServicio? ultimo;
    for (final evento in cronologia) {
      if (evento.completado) ultimo = evento.estatus;
    }
    return EstadoServicio.desdeEstatus(ultimo);
  }

  /// Un servicio finalizado es de solo consulta.
  bool get cerrado => estado == EstadoServicio.finalizado;

  /// Primer tiempo que aún no se registra (null si ya están todos).
  EventoCronologia? get siguientePendiente {
    for (final evento in cronologia) {
      if (!evento.completado) return evento;
    }
    return null;
  }

  /// Hora del último tiempo registrado.
  DateTime? get ultimaMarca {
    DateTime? ultima;
    for (final evento in cronologia) {
      final marca = evento.marcadoEn;
      if (marca != null && (ultima == null || marca.isAfter(ultima))) {
        ultima = marca;
      }
    }
    return ultima;
  }

  DatosServicioReporte get datosServicio => DatosServicioReporte(
    eventosCampo: eventosCampo,
    corporacionesApoyo: corporacionesApoyo,
    estadoCorporacionesApoyo: estadoCorporacionesApoyo,
    unidadesApoyo: unidadesApoyo,
    estadoUnidadesApoyo: estadoUnidadesApoyo,
    estadoTripulacionApoyo: estadoTripulacionApoyo,
    cierreServicio: cierreServicio,
  );

  ReporteServicio _copiar({
    String? nuevoFolio,
    String? nuevoFolioSire,
    List<EventoCronologia>? nuevaCronologia,
    DatosServicioReporte? datos,
    Map<String, String>? nuevosCamposFormulario,
  }) {
    final d = datos ?? datosServicio;
    return ReporteServicio(
      id: id,
      folio: nuevoFolio ?? folio,
      folioSire: nuevoFolioSire ?? folioSire,
      categoria: categoria,
      subcategoria: subcategoria,
      camposFormulario: nuevosCamposFormulario ?? camposFormulario,
      ubicacion: ubicacion,
      detallesUbicacion: detallesUbicacion,
      solicitante: solicitante,
      datosSolicitante: datosSolicitante,
      unidadesAsignadas: unidadesAsignadas,
      personal: personal,
      apoyoExterno: apoyoExterno,
      cronologia: nuevaCronologia ?? cronologia,
      eventosCampo: d.eventosCampo,
      corporacionesApoyo: d.corporacionesApoyo,
      estadoCorporacionesApoyo: d.estadoCorporacionesApoyo,
      unidadesApoyo: d.unidadesApoyo,
      estadoUnidadesApoyo: d.estadoUnidadesApoyo,
      estadoTripulacionApoyo: d.estadoTripulacionApoyo,
      cierreServicio: d.cierreServicio,
    );
  }

  ReporteServicio conDatosServicio(DatosServicioReporte datos) =>
      _copiar(datos: datos);

  ReporteServicio conFolio(String nuevoFolio) =>
      _copiar(nuevoFolio: nuevoFolio.trim());

  ReporteServicio conFolioSire(String nuevoFolio) =>
      _copiar(nuevoFolioSire: nuevoFolio);

  ReporteServicio conCronologia(List<EventoCronologia> nueva) =>
      _copiar(nuevaCronologia: List.unmodifiable(nueva));

  ReporteServicio conCamposFormulario(Map<String, String> nuevosCampos) =>
      _copiar(
        nuevosCamposFormulario: Map<String, String>.unmodifiable(nuevosCampos),
      );

  ReporteServicio actualizarDatosServicio({
    required String eventos,
    required List<String> corporaciones,
    required List<UnidadApoyoReporte> unidades,
    required String cierre,
  }) => conDatosServicio(
    DatosServicioReporte(
      eventosCampo: eventos,
      corporacionesApoyo: List.unmodifiable(corporaciones),
      estadoCorporacionesApoyo: corporaciones.isEmpty
          ? 'Sin corporaciones de apoyo registradas'
          : 'Confirmado',
      unidadesApoyo: List.unmodifiable(unidades),
      estadoUnidadesApoyo: unidades.isEmpty
          ? 'Sin unidades externas registradas'
          : 'Registradas',
      estadoTripulacionApoyo: 'No especificado',
      cierreServicio: cierre,
    ),
  );

  String get folioVisible => folio.trim().isEmpty ? 'Sin folio' : folio;
  String get referenciaVisible => folioSire ?? folioVisible;
  String get unidadesTexto => unidadesAsignadas.join(', ');
  String get personalTexto {
    final nombres = <String, String>{};
    for (final persona in personal) {
      nombres.putIfAbsent(
        persona.usuarioId ?? _normalizarNombre(persona.nombre),
        () => persona.nombre,
      );
    }
    return nombres.values.join(', ');
  }

  /// Identificadores únicos de quienes deben recibir la alerta.
  List<String> get destinatariosAlerta => List.unmodifiable(
    personal.map((persona) => persona.usuarioId).whereType<String>().toSet(),
  );

  /// Comprueba la asignación individual al servicio.
  /// Reportes anteriores sin cuenta vinculada conservan acceso por nombre;
  /// reportes antiguos sin tripulación usan la unidad como compatibilidad.
  bool incluyePersonal(Usuario usuario) {
    if (personal.isEmpty) {
      return usuario.unidad != null &&
          unidadesAsignadas.contains(usuario.unidad);
    }
    return personal.any((persona) {
      if (persona.usuarioId != null) {
        return persona.usuarioId == usuario.nombreUsuario;
      }
      if (persona.esManual) return false;
      return _normalizarNombre(persona.nombre) ==
          _normalizarNombre(usuario.nombre);
    });
  }

  List<String> unidadesDePersonal(Usuario usuario) {
    if (personal.isEmpty) {
      return usuario.unidad != null &&
              unidadesAsignadas.contains(usuario.unidad)
          ? [usuario.unidad!]
          : const [];
    }
    return List.unmodifiable(
      personal
          .where((persona) {
            if (persona.usuarioId != null) {
              return persona.usuarioId == usuario.nombreUsuario;
            }
            if (persona.esManual) return false;
            return _normalizarNombre(persona.nombre) ==
                _normalizarNombre(usuario.nombre);
          })
          .map((persona) => persona.unidad)
          .toSet(),
    );
  }
}

String _normalizarNombre(String valor) => valor
    .trim()
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ü', 'u')
    .replaceAll(RegExp(r'\s+'), ' ');

class DatosServicioReporte {
  const DatosServicioReporte({
    required this.eventosCampo,
    required this.corporacionesApoyo,
    required this.estadoCorporacionesApoyo,
    required this.unidadesApoyo,
    required this.estadoUnidadesApoyo,
    required this.estadoTripulacionApoyo,
    required this.cierreServicio,
  });

  final String eventosCampo;
  final List<String> corporacionesApoyo;
  final String estadoCorporacionesApoyo;
  final List<UnidadApoyoReporte> unidadesApoyo;
  final String estadoUnidadesApoyo;
  final String estadoTripulacionApoyo;
  final String cierreServicio;
}

class UnidadApoyoReporte {
  const UnidadApoyoReporte({
    required this.corporacion,
    required this.identificador,
    required this.responsable,
    required this.tripulacion,
  });

  final String corporacion;
  final String identificador;
  final String responsable;
  final List<String> tripulacion;
}

class PersonalReporte {
  const PersonalReporte({
    required this.nombre,
    required this.funcion,
    required this.unidad,
    this.usuarioId,
    this.esManual = false,
  });

  /// Nombre de cuenta estable para identificar al destinatario.
  final String? usuarioId;

  /// Personal capturado en el reporte sin cuenta ni acceso a la aplicación.
  final bool esManual;
  final String nombre;
  final String funcion;
  final String unidad;
}

/// Un tiempo de la línea de tiempo del servicio. Se registra una sola vez
/// con la hora real del dispositivo; después es inmutable.
class EventoCronologia {
  const EventoCronologia({
    required this.estatus,
    this.marcadoEn,
    this.detalle = '',
  });

  /// La línea inicial registra la creación en Central, no una notificación.
  static List<EventoCronologia> lineaInicial(
    DateTime registradoEn, {
    String detalle = 'Central',
  }) {
    final eventos = <EventoCronologia>[];
    for (final estatus in EstatusServicio.values) {
      if (estatus == EstatusServicio.reporteRegistrado) {
        eventos.add(
          EventoCronologia(
            estatus: estatus,
            marcadoEn: registradoEn,
            detalle: detalle,
          ),
        );
      } else {
        eventos.add(EventoCronologia(estatus: estatus));
      }
    }
    return List.unmodifiable(eventos);
  }

  final EstatusServicio estatus;
  final DateTime? marcadoEn;
  final String detalle;

  String get titulo => estatus.etiqueta;
  bool get completado => marcadoEn != null;
  String get hora => marcadoEn == null ? '--:--' : formatearHora(marcadoEn!);

  EventoCronologia marcar(DateTime momento, String detalle) =>
      EventoCronologia(estatus: estatus, marcadoEn: momento, detalle: detalle);
}
