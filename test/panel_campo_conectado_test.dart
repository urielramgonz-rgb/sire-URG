import 'almacen_prueba.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sire/datos/acceso_supabase.dart';
import 'package:sire/modelos/usuario.dart';
import 'package:sire/pantallas/campo_conectado_widgets.dart';
import 'package:sire/pantallas/pantalla_panel_conectado.dart';

Map<String, dynamic> incidente({
  String jefe = 'campo',
  bool validado = false,
}) => {
  'id': 'incidente',
  'folio_sire': '2026-12-001',
  'folio_c4': null,
  'registrado_en': '2026-12-12T16:00:00Z',
  'datos_emergencia': {
    'categoria': 'INCENDIO',
    'subcategoria': 'Pastizal',
    'ubicacion': 'Carretera a Dolores Hidalgo',
    'tripulaciones': [],
  },
  'incidente_unidades': [
    {
      'unidad': 'BYP01',
      'jefe_id': jefe,
      'maquinista_id': 'maquinista',
      'marcas_unidad': [
        {'orden': 4, 'ocurrio_en': '2026-12-12T17:00:00Z'},
      ],
      'informes_unidad': validado
          ? [
              {'terminado_en': 'fecha', 'validado_en': 'fecha'},
            ]
          : [],
      'validaciones_cancelacion': [],
    },
    {
      'unidad': 'BYP02',
      'jefe_id': 'otro',
      'maquinista_id': 'otro',
      'marcas_unidad': [],
      'informes_unidad': [],
      'validaciones_cancelacion': [],
    },
  ],
};

void main() {
  test('el regreso y validación de una unidad no cierra el incidente de dos unidades', () {
    expect(incidenteFinalizado(incidente(validado: true)), isFalse);
    final completo = incidente(validado: true);
    completo['incidente_unidades'].removeLast();
    expect(incidenteFinalizado(completo), isTrue);
  });

  testWidgets(
    'Campo usa el panel original y consulta tiempos e informe reales a 360 px',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final acceso = AccesoSupabase(
        url: Uri.parse('https://prueba.example'),
        clavePublica: 'prueba',
        cliente: MockClient((peticion) async {
          expect(peticion.method, 'GET');
          return http.Response(
            jsonEncode([incidente()]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      addTearDown(acceso.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: PantallaPanelConectado(almacen: AlmacenPrueba(),
            acceso: acceso,
            sesion: SesionSupabase(
              rol: RolUsuario.campo,
              nombreUsuario: 'campo',
              nombreCompleto: 'Luis Guerrero',
              idUsuario: 'campo',
              token: 'prueba',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mi Panel'), findsOneWidget);
      expect(find.text('Luis Guerrero'), findsOneWidget);
      expect(find.text('SERVICIOS ASIGNADOS'), findsOneWidget);
      expect(find.text('2026-12-001'), findsOneWidget);
      await tester.tap(find.text('2026-12-001'));
      await tester.pumpAndSettle();
      expect(find.text('TIEMPOS'), findsOneWidget);
      expect(find.text('FORMULARIO'), findsOneWidget);
      expect(find.text('Asignado a esta unidad'), findsOneWidget);
      await tester.tap(find.text('BYP02'));
      await tester.pumpAndSettle();
      expect(find.text('Observador · Solo consulta'), findsOneWidget);
      await tester.tap(find.text('FORMULARIO'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Consulta del informe de esta unidad'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('un bombero no asignado observa sin aparecer como responsable', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CuerpoCampoConectado(
            sesion: SesionSupabase(
              rol: RolUsuario.campo,
              nombreUsuario: 'observador',
              idUsuario: 'observador',
              token: 'prueba',
            ),
            incidentes: [incidente()],
            alAbrir: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('No tienes servicios activos asignados.'), findsOneWidget);
    expect(find.text('SERVICIOS EN OBSERVACIÓN'), findsOneWidget);
    expect(find.text('Observador · Solo consulta'), findsOneWidget);
  });
}

