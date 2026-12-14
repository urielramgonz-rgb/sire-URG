import '../modelos/enums.dart';
import '../modelos/reporte_servicio.dart';

Map<String, String> datosPdfDeUnidadConectada(
  Map<String, dynamic> incidente,
  Map<String, dynamic> unidad,
  List<Map<String, dynamic>> unidades,
) {
  final emergencia = _objeto(incidente['datos_emergencia']);
  final informe = _registro(unidad['informes_unidad']);
  final contenido = _objeto(informe['contenido']);
  final cancelacion = _registro(incidente['cancelaciones_incidente']);
  final validacion = _registro(unidad['validaciones_cancelacion']);
  final marcas = {
    for (final marca in _registros(unidad['marcas_unidad']))
      marca['orden']: _fecha(marca['ocurrio_en']),
  };
  final registro = _fecha(incidente['registrado_en']);
  final claveUnidad = _texto(unidad['unidad']);
  final solicitante = _objeto(emergencia['datos_solicitante']);
  final ubicacion = _objeto(emergencia['detalles_ubicacion']);
  final personal = _registros(emergencia['tripulaciones'])
      .where((persona) => persona['unidad'] == claveUnidad);
  String nombres(String funcion) => _juntar(
    personal
        .where((persona) => persona['funcion'] == funcion)
        .map((persona) => persona['nombre']),
    ', ',
  );

  return {
    'folio': _texto(incidente['folio_sire']),
    'c4': _texto(incidente['folio_c4']),
    'unidad': claveUnidad,
    'fecha': _formatearFecha(registro),
    'reporte': _hora(registro),
    'salida': _hora(marcas[1]),
    'escena': _hora(marcas[2]),
    'disponible': _hora(marcas[3]),
    'regreso': _hora(marcas[4]),
    'tipo': _juntar([
      emergencia['categoria'],
      emergencia['subcategoria'],
    ], ' / '),
    'resultado': cancelacion.isNotEmpty
        ? 'Cancelado'
        : switch (informe['resultado']) {
            'atendido' => 'Atendido',
            'falsa_alarma' => 'Falsa alarma',
            _ => '',
          },
    'reporta': _juntar([
      solicitante['Nombre del reportante'],
      emergencia['solicitante'],
    ], ' / '),
    'telefono': _texto(
      emergencia['telefono_reportante'] ??
          solicitante['Teléfono del reportante'],
    ),
    'direccion': _texto(emergencia['direccion_reportante']),
    'ubicacion': _texto(emergencia['ubicacion']),
    'colonia': _texto(
      emergencia['colonia'] ?? ubicacion['Nombre del asentamiento'],
    ),
    'municipio': _juntar([emergencia['municipio'], emergencia['estado']], ', '),
    'coordenadas': _texto(emergencia['coordenadas']),
    'zona': _texto(emergencia['zona']),
    'carretera': _texto(emergencia['carretera']),
    'area': _texto(contenido['area_consumida']),
    'jefe': nombres('Jefe de servicio').isEmpty
        ? _texto(contenido['jefe_servicio'])
        : nombres('Jefe de servicio'),
    'maquinista': nombres('Maquinista').isEmpty
        ? _texto(contenido['maquinista'])
        : nombres('Maquinista'),
    'personal': personal.isEmpty
        ? _texto(contenido['personal_apoyo'])
        : _juntar([
            for (final persona in personal)
              if (persona['funcion'] != 'Jefe de servicio' &&
                  persona['funcion'] != 'Maquinista')
                persona['nombre'],
          ], ', '),
    'corporaciones': _texto(contenido['corporaciones_apoyo']),
    'otras': _juntar([
      for (final otra in unidades)
        if (otra['unidad'] != claveUnidad &&
            _registros(otra['marcas_unidad'])
                .any((marca) => marca['orden'] == 1))
          otra['unidad'],
    ], ', '),
    'prehospitalario':
        informe['resultado_prehospitalario'] == 'atencion_rechazada'
        ? 'Atención rechazada'
        : '',
    'hechos': _texto(contenido['eventos_campo']),
    'cierre': _juntar([
      contenido['cierre_servicio'],
      informe['motivo'],
      cancelacion['motivo'],
      validacion['motivo'],
      if (_texto(validacion['ubicacion_al_cancelar']).isNotEmpty)
        'Ubicación al cancelar: ${validacion['ubicacion_al_cancelar']}',
    ], '\n'),
    'afectados': _texto(contenido['componentes_afectados']),
    'causa': _texto(contenido['causa_probable']),
    'personas': _texto(contenido['personas_afectadas']),
  };
}

Map<String, String> datosPdfDeUnidadLocal(
  ReporteServicio reporte,
  String unidad,
) {
  DateTime? marca(EstatusServicio estatus) => reporte.cronologia
      .where(
        (evento) =>
            evento.estatus == estatus &&
            (estatus == EstatusServicio.reporteRegistrado ||
                evento.detalle == 'Unidad $unidad'),
      )
      .firstOrNull
      ?.marcadoEn;
  final registro = marca(EstatusServicio.reporteRegistrado);
  final personal = reporte.personal.where(
    (persona) => persona.unidad == unidad,
  );
  final solicitante = reporte.datosSolicitante;
  final ubicacion = reporte.detallesUbicacion;
  final unico = reporte.unidadesAsignadas.length == 1;
  return {
    'folio': reporte.folioSire ?? '',
    'c4': reporte.folio,
    'unidad': unidad,
    'fecha': _formatearFecha(registro),
    'reporte': _hora(registro),
    'salida': _hora(marca(EstatusServicio.salidaBase)),
    'escena': _hora(marca(EstatusServicio.llegadaLugar)),
    'tipo': _juntar([reporte.categoria, reporte.subcategoria], ' / '),
    'reporta': _juntar([
      solicitante['Nombre del reportante'],
      reporte.solicitante,
    ], ' / '),
    'telefono': _texto(solicitante['Teléfono del reportante']),
    'ubicacion': _juntar([
      reporte.ubicacion,
      ubicacion['Referencias adicionales'] ?? ubicacion['Referencias'],
    ], ' / '),
    'colonia': _texto(
      ubicacion['Nombre del asentamiento'] ?? ubicacion['Colonia'],
    ),
    'jefe': _juntar(
      personal
          .where((p) => p.funcion == 'Jefe de servicio')
          .map((p) => p.nombre),
      ', ',
    ),
    'maquinista': _juntar(
      personal.where((p) => p.funcion == 'Maquinista').map((p) => p.nombre),
      ', ',
    ),
    'personal': _juntar([
      for (final persona in personal)
        if (persona.funcion != 'Maquinista' &&
            persona.funcion != 'Jefe de servicio')
          persona.nombre,
    ], ', '),
    if (unico) ...{
      'corporaciones': _juntar([
        for (final corporacion in {
          ...reporte.corporacionesApoyo,
          ...reporte.unidadesApoyo.map((apoyo) => apoyo.corporacion),
        })
          _juntar([
            corporacion,
            for (final apoyo in reporte.unidadesApoyo.where(
              (a) => a.corporacion == corporacion,
            ))
              _juntar([
                apoyo.identificador,
                apoyo.responsable,
                ...apoyo.tripulacion,
              ], ', '),
          ], ' / '),
      ], '\n'),
      'hechos': reporte.eventosCampo,
      'cierre': reporte.cierreServicio,
    },
  };
}

Map<String, dynamic> _objeto(Object? valor) =>
    valor is Map<String, dynamic> ? valor : const {};

Iterable<Map<String, dynamic>> _registros(Object? valor) =>
    valor is List ? valor.whereType<Map<String, dynamic>>() : const [];

Map<String, dynamic> _registro(Object? valor) =>
    valor is List ? _registros(valor).firstOrNull ?? const {} : _objeto(valor);

String _texto(Object? valor) {
  if (valor is! String) return '';
  final texto = valor.trim();
  return texto == 'No especificado' || texto == 'Sin capturar' ? '' : texto;
}

String _juntar(Iterable<Object?> valores, String separador) => valores
    .map(_texto)
    .where((valor) => valor.isNotEmpty)
    .toSet()
    .join(separador);

DateTime? _fecha(Object? valor) =>
    valor is String ? DateTime.tryParse(valor)?.toLocal() : null;

String _hora(DateTime? fecha) => fecha == null ? '' : formatearHora(fecha);

String _formatearFecha(DateTime? fecha) {
  if (fecha == null) return '';
  final dia = fecha.day.toString().padLeft(2, '0');
  final mes = fecha.month.toString().padLeft(2, '0');
  return '$dia/$mes/${fecha.year}';
}
