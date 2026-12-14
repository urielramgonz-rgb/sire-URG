import 'almacen_prueba.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sire/datos/acceso_supabase.dart';
import 'package:sire/modelos/usuario.dart';
import 'package:sire/pantallas/pantalla_panel_conectado.dart';

class _AccesoEnTiempoReal extends AccesoSupabase {
  _AccesoEnTiempoReal({required super.cliente})
    : super(
        url: Uri.parse('https://prueba.supabase.co'),
        clavePublica: 'prueba',
      );

  final eventos = StreamController<void>();

  @override
  Stream<void> observarIncidentes(SesionSupabase sesion) => eventos.stream;

  @override
  void dispose() {
    unawaited(eventos.close());
    super.dispose();
  }
}

void main() {
  final url = Uri.parse('https://prueba.supabase.co');

  test(
    'Renueva el token una sola vez cuando coinciden dos consultas',
    () async {
      var renovaciones = 0;
      final acceso = AccesoSupabase(
        url: url,
        clavePublica: 'prueba',
        cliente: MockClient((solicitud) async {
          if (solicitud.url.path == '/auth/v1/token') {
            renovaciones++;
            expect(
              solicitud.url.queryParameters['grant_type'],
              'refresh_token',
            );
            expect(jsonDecode(solicitud.body)['refresh_token'], 'renovacion');
            return http.Response(
              '{"access_token":"nuevo","refresh_token":"actualizado","expires_in":3600}',
              200,
            );
          }
          expect(solicitud.headers['authorization'], 'Bearer nuevo');
          return http.Response('[]', 200);
        }),
      );
      addTearDown(acceso.dispose);
      final sesion = SesionSupabase(
        rol: RolUsuario.central,
        nombreUsuario: 'central',
        token: 'anterior',
        refreshToken: 'renovacion',
        expiraEn: DateTime(2000),
      );
      await Future.wait([
        acceso.consultarIncidentes(sesion),
        acceso.consultarIncidentes(sesion),
      ]);
      expect(renovaciones, 1);
    },
  );

  testWidgets('Nueva asignación y detalle se actualizan sin tocar actualizar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var filas = <Map<String, dynamic>>[];
    final acceso = _AccesoEnTiempoReal(
      cliente: MockClient((_) async => http.Response(jsonEncode(filas), 200)),
    );
    addTearDown(acceso.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PantallaPanelConectado(almacen: AlmacenPrueba(),
          acceso: acceso,
          sesion: SesionSupabase(
            nombreUsuario: 'campo',
            rol: RolUsuario.campo,
            token: 'prueba',
            idUsuario: 'jefe',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No tienes servicios activos asignados.'), findsOneWidget);
    final unidad = <String, dynamic>{
      'unidad': 'BYP01',
      'jefe_id': 'jefe',
      'maquinista_id': 'maquinista',
      'marcas_unidad': <Map<String, dynamic>>[],
    };
    filas = [
      {
        'id': 'uno',
        'folio_sire': '2026-12-001',
        'incidente_unidades': [unidad],
      },
    ];
    acceso.eventos.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('2026-12-001'), findsOneWidget);
    expect(find.text('Nueva asignación: 2026-12-001'), findsOneWidget);
    await tester.tap(find.text('2026-12-001'));
    await tester.pumpAndSettle();
    expect(find.text('Pendiente'), findsNWidgets(4));
    unidad['marcas_unidad'] = [
      {'orden': 1, 'ocurrio_en': '2026-12-10T18:00:00Z'},
    ];
    acceso.eventos.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('Pendiente'), findsNWidgets(3));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('Bombero puede abrir el flujo de una unidad en consulta', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final acceso = AccesoSupabase(
      url: url,
      clavePublica: 'clave-de-prueba',
      cliente: MockClient((solicitud) async {
        expect(solicitud.url.path, '/rest/v1/incidentes');
        expect(
          solicitud.url.queryParameters['select'],
          contains('marcas_unidad'),
        );
        return http.Response(
          '[{"id":"uno","folio_sire":"2026-12-001","incidente_unidades":['
          '{"unidad":"BYP01","marcas_unidad":['
          '{"orden":1,"ocurrio_en":"2026-12-07T10:15:00Z"}],'
          '"informes_unidad":{"contenido":{"eventos_campo":"Informe uno"}}},'
          '{"unidad":"BYP02","marcas_unidad":[],'
          '"informes_unidad":{"contenido":{"eventos_campo":"Informe dos"}}}]}]',
          200,
        );
      }),
    );
    addTearDown(acceso.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PantallaPanelConectado(almacen: AlmacenPrueba(),
          acceso: acceso,
          sesion: SesionSupabase(
            nombreUsuario: 'consulta',
            rol: RolUsuario.campo,
            token: 'token-de-prueba',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('2026-12-001'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unidad BYP01'), findsOneWidget);
    expect(find.textContaining('Informe en edición'), findsOneWidget);
    expect(find.text('Salida de Central'), findsOneWidget);
    expect(find.text('Pendiente'), findsNWidgets(3));
    await tester.tap(find.text('BYP02'));
    await tester.pumpAndSettle();
    expect(find.text('Pendiente'), findsNWidgets(4));

    const canal = MethodChannel('sire/archivos');
    final mensajero = tester.binding.defaultBinaryMessenger;
    MethodCall? exportacion;
    mensajero.setMockMethodCallHandler(canal, (llamada) async {
      exportacion = llamada;
      return true;
    });
    addTearDown(() => mensajero.setMockMethodCallHandler(canal, null));

    await tester.ensureVisible(find.text('PDF DEL REPORTE'));
    await tester.tap(find.text('PDF DEL REPORTE'));
    await tester.pumpAndSettle();
    expect(find.text('Sobreimpresión'), findsOneWidget);
    await tester.tap(find.text('Reporte completo'));
    await tester.pumpAndSettle();
    expect(exportacion?.method, 'guardarPdf');
    expect(
      exportacion?.arguments['nombre'],
      'Reporte_completo_2026-12-001_BYP02.pdf',
    );
    final pdf = ascii.decode(exportacion!.arguments['bytes'] as List<int>);
    expect(pdf, contains('/Count 1'));
    expect(pdf, contains('<496e666f726d6520646f73>')); // Informe dos.
    expect(pdf, isNot(contains('<496e666f726d6520756e6f>'))); // Informe uno.
  });

  test('usa el PIN de ocho cifras y confirma el rol en Supabase', () async {
    final rutas = <String>[];
    final acceso = AccesoSupabase(
      url: url,
      clavePublica: 'clave-publica-de-prueba',
      cliente: MockClient((solicitud) async {
        rutas.add(solicitud.url.path);
        expect(solicitud.headers['apikey'], 'clave-publica-de-prueba');
        if (solicitud.url.path == '/auth/v1/token') {
          expect(solicitud.url.queryParameters['grant_type'], 'password');
          expect(jsonDecode(solicitud.body), {
            'email': 'sire-6279702e3031@cuentas.sire.example',
            'password': '00123456',
          });
          return http.Response('{"access_token":"token-de-prueba"}', 200);
        }
        expect(solicitud.headers['authorization'], 'Bearer token-de-prueba');
        return http.Response(
          solicitud.url.path == '/rest/v1/perfiles_sire'
              ? '[{"rol":"campo","activo":true}]'
              : '[{"id":"uno","folio_sire":"2026-12-001"}]',
          200,
        );
      }),
    );
    addTearDown(acceso.dispose);

    final sesion = await acceso.iniciarSesion(' BYP.01 ', '00123456');
    expect(sesion.rol, RolUsuario.campo);
    expect(
      (await acceso.consultarIncidentes(sesion)).single['folio_sire'],
      '2026-12-001',
    );
    expect(rutas, [
      '/auth/v1/token',
      '/rest/v1/perfiles_sire',
      '/rest/v1/incidentes',
    ]);
  });

  test(
    'rechaza una cuenta deshabilitada aunque tenga una sesión válida',
    () async {
      final acceso = AccesoSupabase(
        url: url,
        clavePublica: 'clave-de-prueba',
        cliente: MockClient(
          (solicitud) async => http.Response(
            solicitud.url.path == '/auth/v1/token'
                ? '{"access_token":"token-de-prueba"}'
                : '[{"rol":"central","activo":false}]',
            200,
          ),
        ),
      );
      addTearDown(acceso.dispose);
      await expectLater(
        acceso.iniciarSesion('central', '10293847'),
        throwsA(isA<ErrorAccesoSupabase>()),
      );
    },
  );
}




