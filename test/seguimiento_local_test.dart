import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sire/datos/acceso_supabase.dart';
import 'package:sire/datos/seguimiento_local.dart';
import 'package:sire/modelos/usuario.dart';

import 'almacen_prueba.dart';

void main() {
  final sesion = SesionSupabase(
    rol: RolUsuario.campo,
    nombreUsuario: 'campo',
    idUsuario: 'cuenta',
    token: 'token',
  );
  Map<String, dynamic> marca([String unidad = 'BYP01']) => {
    'p_incidente_id': 'incidente',
    'p_unidad': unidad,
    'p_orden': 1,
    'p_ocurrio_en': '2026-12-13T01:15:00.000Z',
  };
  List<Map<String, dynamic>> filas() => [
    {
      'id': 'incidente',
      'incidente_unidades': [
        for (final u in ['BYP01', 'BYP02'])
          {'unidad': u, 'marcas_unidad': [], 'informes_unidad': []},
      ],
    },
  ];

  test(
    'Conserva hora original, borrador y cola después de reiniciar sin conexión',
    () async {
      var online = true;
      final enviados = <Map<String, dynamic>>[];
      final acceso = AccesoSupabase(
        url: Uri.parse('https://prueba.supabase.co'),
        clavePublica: 'prueba',
        cliente: MockClient((r) async {
          if (!online) throw Exception('Sin conexión');
          if (r.method == 'GET') return http.Response(jsonEncode(filas()), 200);
          final p = jsonDecode(r.body) as Map<String, dynamic>;
          enviados.add(p);
          return http.Response(
            jsonEncode({
              'orden': p['p_orden'],
              'ocurrio_en': p['p_ocurrio_en'],
            }),
            200,
          );
        }),
      );
      addTearDown(acceso.dispose);
      final disco = AlmacenPrueba();
      final primero = SeguimientoLocal(acceso, sesion, almacen: disco);
      await primero.iniciar();
      await primero.actualizar();
      online = false;
      await primero.guardarBorrador('incidente', 'BYP01', {
        'contenido': {'eventos_campo': 'Rescate'},
      });
      await primero.encolar('registrar_marca_unidad', marca());
      await primero.sincronizar();
      expect(primero.pendientes, 1);
      primero.dispose();
      final segundo = SeguimientoLocal(acceso, sesion, almacen: disco);
      addTearDown(segundo.dispose);
      await segundo.iniciar();
      expect(
        segundo.borrador('incidente', 'BYP01')!['contenido']['eventos_campo'],
        'Rescate',
      );
      final m = segundo
          .incidentes
          .single['incidente_unidades'][0]['marcas_unidad'][0];
      expect(m['pendiente'], true);
      expect(m['ocurrio_en'], marca()['p_ocurrio_en']);
      online = true;
      await segundo.sincronizar();
      expect(segundo.pendientes, 0);
      expect(enviados.single['p_ocurrio_en'], marca()['p_ocurrio_en']);
    },
  );

  test('Un fallo de disco no anuncia ni envía un cambio guardado', () async {
    var llamadas = 0;
    final acceso = AccesoSupabase(
      url: Uri.parse('https://prueba.supabase.co'),
      clavePublica: 'prueba',
      cliente: MockClient((r) async {
        llamadas++;
        return http.Response('[]', 200);
      }),
    );
    addTearDown(acceso.dispose);
    final disco = AlmacenPrueba();
    final local = SeguimientoLocal(acceso, sesion, almacen: disco);
    addTearDown(local.dispose);
    await local.iniciar();
    disco.falla = true;
    await expectLater(
      local.encolar('registrar_marca_unidad', marca()),
      throwsA(isA<ErrorAccesoSupabase>()),
    );
    expect(local.pendientes, 0);
    expect(llamadas, 0);
  });

  test('Rechazo bloquea su unidad pero permite sincronizar otra', () async {
    var online = false;
    final enviados = <String>[];
    final acceso = AccesoSupabase(
      url: Uri.parse('https://prueba.supabase.co'),
      clavePublica: 'prueba',
      cliente: MockClient((r) async {
        if (!online) throw Exception('Sin conexión');
        if (r.method == 'GET') return http.Response(jsonEncode(filas()), 200);
        final p = jsonDecode(r.body) as Map;
        enviados.add(p['p_unidad'] as String);
        if (p['p_unidad'] == 'BYP01')
          return http.Response('{"message":"No autorizado"}', 403);
        return http.Response(
          '{"orden":1,"ocurrio_en":"2026-12-13T01:15:00Z"}',
          200,
        );
      }),
    );
    addTearDown(acceso.dispose);
    final local = SeguimientoLocal(acceso, sesion, almacen: AlmacenPrueba());
    addTearDown(local.dispose);
    await local.iniciar();
    await local.encolar('registrar_marca_unidad', marca());
    await local.sincronizar();
    await local.encolar('registrar_marca_unidad', {...marca(), 'p_orden': 2});
    await local.sincronizar();
    await local.encolar('registrar_marca_unidad', marca('BYP02'));
    await local.sincronizar();
    online = true;
    await local.sincronizar();
    expect(enviados, ['BYP01', 'BYP02']);
    expect(local.pendientes, 2);
    expect(local.envios.first['error'], isNotNull);
  });
}
