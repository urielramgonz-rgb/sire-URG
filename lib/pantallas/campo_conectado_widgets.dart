import 'package:flutter/material.dart';

import '../componentes/widgets_comunes.dart';
import '../componentes/widgets_formulario.dart';
import '../datos/acceso_supabase.dart';
import '../tema/colores_app.dart';

List<Map<String, dynamic>> unidadesDeIncidente(
  Map<String, dynamic> incidente,
) => (incidente['incidente_unidades'] as List? ?? [])
    .cast<Map<String, dynamic>>();

Map<String, dynamic> informeDeUnidad(Map<String, dynamic> unidad) {
  final informe = unidad['informes_unidad'];
  if (informe is Map<String, dynamic>) return informe;
  if (informe is List && informe.isNotEmpty) {
    return informe.first as Map<String, dynamic>;
  }
  return {};
}

bool unidadAsignada(Map<String, dynamic> unidad, String? usuario) =>
    usuario != null &&
    (unidad['jefe_id'] == usuario || unidad['maquinista_id'] == usuario);

// Un regreso no equivale al cierre: también se requieren ambas validaciones.
bool incidenteFinalizado(Map<String, dynamic> incidente) {
  final unidades = unidadesDeIncidente(incidente);
  return unidades.isNotEmpty &&
      unidades.every((unidad) {
        final informe = informeDeUnidad(unidad);
        final regreso = (unidad['marcas_unidad'] as List? ?? []).any(
          (marca) => marca['orden'] == 4,
        );
        return regreso &&
            informe['terminado_en'] != null &&
            informe['validado_en'] != null;
      });
}

String estadoInforme(Map<String, dynamic> unidad) {
  final informe = informeDeUnidad(unidad);
  if (informe['validado_en'] != null) return 'Validado por Central';
  if (informe['terminado_en'] != null)
    return 'Pendiente de validación de Central';
  if (informe.isNotEmpty) return 'Informe en edición';
  return 'Informe pendiente';
}

/// Presentación de Campo con la identidad visual del panel original.
/// Todas las filas provienen de la consulta autorizada por Supabase.
class CuerpoCampoConectado extends StatelessWidget {
  const CuerpoCampoConectado({
    super.key,
    required this.sesion,
    required this.incidentes,
    required this.alAbrir,
  });

  final SesionSupabase sesion;
  final List<Map<String, dynamic>> incidentes;
  final ValueChanged<Map<String, dynamic>> alAbrir;

  @override
  Widget build(BuildContext context) {
    bool asignado(Map<String, dynamic> incidente) =>
        unidadesDeIncidente(incidente)
            .any((unidad) => unidadAsignada(unidad, sesion.idUsuario));
    final activos = incidentes.where((i) => !incidenteFinalizado(i));
    final propios = activos.where(asignado).toList();
    final observados = activos.where((i) => !asignado(i)).toList();
    final historial = incidentes.where(incidenteFinalizado).toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          sesion.nombreCompleto ?? sesion.nombreUsuario,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: ColoresApp.tinta,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Personal de respuesta SMA · ${sesion.funcion?.etiqueta ?? 'Campo'}',
          style: const TextStyle(color: ColoresApp.atenuado),
        ),
        const SizedBox(height: 24),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: EtiquetaSeccion('SERVICIOS ASIGNADOS')),
            ChipPanel(
              texto: 'CAMPO',
              colorTexto: ColoresApp.verdeAzulado,
              colorFondo: ColoresApp.verdeAzuladoClaro,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (propios.isEmpty)
          const Text('No tienes servicios activos asignados.'),
        for (final incidente in propios)
          _tarjeta(context, incidente, asignado: true),
        if (observados.isNotEmpty) ...[
          const SizedBox(height: 24),
          const EtiquetaSeccion('SERVICIOS EN OBSERVACIÓN'),
          const SizedBox(height: 8),
          const Text(
            'Puedes consultar el seguimiento de estas unidades.',
            style: TextStyle(color: ColoresApp.atenuado),
          ),
          const SizedBox(height: 12),
          for (final incidente in observados)
            _tarjeta(context, incidente, asignado: false),
        ],
        const SizedBox(height: 24),
        const EtiquetaSeccion('HISTORIAL RECIENTE'),
        const SizedBox(height: 12),
        if (historial.isEmpty) const Text('Aún no hay servicios finalizados.'),
        for (final incidente in historial)
          _tarjeta(
            context,
            incidente,
            asignado: asignado(incidente),
            cerrado: true,
          ),
      ],
    );
  }

  Widget _tarjeta(
    BuildContext context,
    Map<String, dynamic> incidente, {
    required bool asignado,
    bool cerrado = false,
  }) {
    final datos = incidente['datos_emergencia'] as Map? ?? {};
    final unidades = unidadesDeIncidente(incidente);
    final color = cerrado
        ? ColoresApp.verde
        : asignado
        ? ColoresApp.rojo
        : ColoresApp.verdeAzulado;
    final tipo = [
      datos['categoria'],
      datos['subcategoria'],
    ].whereType<String>().where((v) => v.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: cerrado
            ? Colors.white
            : asignado
            ? ColoresApp.rojoClaro
            : ColoresApp.verdeAzuladoClaro,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color, width: asignado && !cerrado ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => alAbrir(incidente),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${incidente['folio_sire']}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Icon(
                      cerrado ? Icons.check_circle : Icons.chevron_right,
                      color: color,
                    ),
                  ],
                ),
                if (tipo.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    tipo,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
                const SizedBox(height: 8),
                Text('${datos['ubicacion'] ?? 'Ubicación pendiente'}'),
                const SizedBox(height: 10),
                Text(
                  'Unidades: ${unidades.map((u) => u['unidad']).join(', ')}',
                ),
                if (incidente['folio_c4'] != null)
                  Text('Folio C4: ${incidente['folio_c4']}'),
                const SizedBox(height: 10),
                Text(
                  cerrado
                      ? 'Servicio finalizado'
                      : asignado
                      ? 'Servicio asignado'
                      : 'Observador · Solo consulta',
                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                ),
                if (asignado && !cerrado)
                  for (final unidad in unidades.where(
                    (u) => unidadAsignada(u, sesion.idUsuario),
                  ))
                    Text(
                      '${unidad['unidad']} · ${estadoInforme(unidad)}',
                      style: const TextStyle(color: ColoresApp.atenuado),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Resumen legible del informe persistido; no utiliza borradores del modo demo.
class ConsultaInformeConectado extends StatelessWidget {
  const ConsultaInformeConectado({super.key, required this.datos});
  final Map<String, String> datos;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const CajaInfo(
        'Consulta del informe de esta unidad. Solo el jefe y el maquinista '
        'asignados pueden modificarlo antes de la validación de Central.',
        fondo: ColoresApp.ambarClaro,
        colorTexto: ColoresApp.ambarOscuro,
      ),
      const SizedBox(height: 20),
      for (final seccion in <String, Map<String, String>>{
        'DATOS DE LA EMERGENCIA': {
          'fecha': 'Fecha',
          'reporte': 'Hora del reporte',
          'c4': 'Folio C4',
          'tipo': 'Tipo de servicio',
          'reporta': 'Quién reporta',
          'telefono': 'Teléfono',
          'ubicacion': 'Ubicación',
          'colonia': 'Colonia',
          'municipio': 'Municipio y estado',
          'coordenadas': 'Coordenadas',
          'zona': 'Zona',
          'carretera': 'Carretera',
        },
        'TRIPULACIÓN Y APOYOS': {
          'jefe': 'Jefe de servicio',
          'maquinista': 'Maquinista',
          'personal': 'Personal de apoyo',
          'corporaciones': 'Corporaciones de apoyo',
          'otras': 'Otras unidades',
        },
        'INFORME DE CAMPO': {
          'hechos': 'Descripción de los hechos y acciones realizadas',
          'area': 'Área consumida',
          'afectados': 'Área y componentes afectados',
          'causa': 'Causa probable',
          'personas': 'Personas afectadas',
          'resultado': 'Estado del servicio',
          'prehospitalario': 'Resultado prehospitalario',
          'cierre': 'Cierre del servicio y observaciones del resultado',
        },
      }.entries) ...[
        EtiquetaSeccion(seccion.key),
        const SizedBox(height: 12),
        for (final campo in seccion.value.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  campo.value,
                  style: const TextStyle(color: ColoresApp.atenuado),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  (datos[campo.key]?.trim().isNotEmpty ?? false)
                      ? datos[campo.key]!
                      : 'Sin registrar',
                  style: const TextStyle(fontSize: 16, color: ColoresApp.tinta),
                ),
              ],
            ),
          ),
        const Divider(),
        const SizedBox(height: 12),
      ],
    ],
  );
}
