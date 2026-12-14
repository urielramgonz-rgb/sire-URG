import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sire/datos/acceso_supabase.dart';
import 'package:sire/modelos/reporte_servicio.dart';
import 'package:sire/modelos/usuario.dart';

void main() {
  test('Central envía una sola identidad y asignaciones por unidad', () async {
    final id = AccesoSupabase.nuevoIdIncidente();
    final peticiones = <Map<String, dynamic>>[];
    final acceso = AccesoSupabase(
      url: Uri.parse('https://prueba.example'),
      clavePublica: 'prueba',
      cliente: MockClient((solicitud) async {
        expect(solicitud.url.path, '/rest/v1/rpc/registrar_incidente');
        peticiones.add(jsonDecode(solicitud.body) as Map<String, dynamic>);
        return http.Response('{"folio_sire":"2026-12-001"}', 200);
      }),
    );
    addTearDown(acceso.dispose);
    final sesion = SesionSupabase(
      rol: RolUsuario.central,
      nombreUsuario: 'central',
      token: 'prueba',
    );
    const reporte = ReporteServicio(
      id: 'local',
      folio: '',
      categoria: 'INCENDIO',
      subcategoria: 'Pastizal',
      camposFormulario: {},
      ubicacion: 'Camino de prueba',
      detallesUbicacion: {},
      solicitante: 'C4',
      datosSolicitante: {},
      unidadesAsignadas: ['BYP01', 'BYP02'],
      apoyoExterno: '',
      cronologia: [],
      personal: [
        PersonalReporte(
          nombre: 'Prueba uno',
          funcion: 'Jefe de servicio',
          unidad: 'BYP01',
          usuarioId: 'id-uno',
        ),
        PersonalReporte(
          nombre: 'Prueba uno',
          funcion: 'Maquinista',
          unidad: 'BYP01',
          usuarioId: 'id-uno',
        ),
        PersonalReporte(
          nombre: 'Prueba dos',
          funcion: 'Jefe de servicio',
          unidad: 'BYP02',
          usuarioId: 'id-dos',
        ),
        PersonalReporte(
          nombre: 'Prueba tres',
          funcion: 'Maquinista',
          unidad: 'BYP02',
          usuarioId: 'id-tres',
        ),
      ],
    );
    for (var i = 0; i < 2; i++) {
      final fila = await acceso.registrarIncidente(
        sesion,
        reporte,
        idIncidente: id,
      );
      expect(fila['folio_sire'], '2026-12-001');
    }
    expect(peticiones.first, peticiones.last);
    expect(peticiones.first['p_id'], id);
    expect(peticiones.first['p_folio_c4'], '');
    expect(peticiones.first['p_unidades'], [
      {'unidad': 'BYP01', 'jefe_id': 'id-uno', 'maquinista_id': 'id-uno'},
      {'unidad': 'BYP02', 'jefe_id': 'id-dos', 'maquinista_id': 'id-tres'},
    ]);
    expect(peticiones.first['p_datos']['tripulaciones'], hasLength(4));
  });
}
