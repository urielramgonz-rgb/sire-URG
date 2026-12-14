import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:sire/datos/acceso_supabase.dart';
import 'package:sire/datos/seguimiento_local.dart';
import 'package:sire/modelos/usuario.dart';
import 'package:sire/pantallas/pantalla_informe_conectado.dart';

import 'almacen_prueba.dart';

void main() {
  for (final jefe in [true, false]) {
    testWidgets(
      jefe
          ? 'Jefe no termina un informe vacío'
          : 'Maquinista guarda borrador y no dispone del cierre',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final acceso = AccesoSupabase(
          url: Uri.parse('https://prueba.supabase.co'),
          clavePublica: 'prueba',
          cliente: MockClient((_) async => throw Exception('Sin conexión')),
        );
        addTearDown(acceso.dispose);
        final local = SeguimientoLocal(
          acceso,
          SesionSupabase(
            rol: RolUsuario.campo,
            nombreUsuario: 'campo',
            idUsuario: jefe ? 'jefe' : 'driver',
            token: 'token',
          ),
          almacen: AlmacenPrueba(),
        );
        await local.iniciar();
        addTearDown(local.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: PantallaInformeConectado(
              seguimiento: local,
              incidente: const {'id': 'incidente'},
              unidad: const {
                'unidad': 'BYP01',
                'jefe_id': 'jefe',
                'maquinista_id': 'driver',
                'marcas_unidad': [
                  {'orden': 4},
                ],
                'informes_unidad': [],
              },
            ),
          ),
        );
        if (jefe) {
          await tester.ensureVisible(find.text('TERMINAR Y ENVIAR A CENTRAL'));
          await tester.tap(find.text('TERMINAR Y ENVIAR A CENTRAL'));
          await tester.pumpAndSettle();
          expect(
            find.text('Completa este campo para terminar.'),
            findsNWidgets(2),
          );
          expect(find.text('Indica si hubo o no apoyos.'), findsOneWidget);
          expect(local.pendientes, 0);
        } else {
          expect(find.text('TERMINAR Y ENVIAR A CENTRAL'), findsNothing);
          await tester.enterText(
            find.byType(TextFormField).first,
            'Se realizó el rescate.',
          );
          await tester.pump(const Duration(seconds: 1));
          expect(
            local.borrador('incidente', 'BYP01')!['contenido']['eventos_campo'],
            'Se realizó el rescate.',
          );
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
