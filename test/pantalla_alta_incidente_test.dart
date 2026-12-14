import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sire/datos/autenticacion.dart';
import 'package:sire/datos/repositorio_guardia_temporal.dart';
import 'package:sire/datos/repositorio_reportes.dart';
import 'package:sire/pantallas/pantalla_nueva_alerta.dart';
import 'package:sire/pantallas/pantalla_bitacora.dart';

void main() {
  testWidgets('Volver de la bitácora no permite repetir la misma alta', (
    tester,
  ) async {
    final auth = Autenticacion.instancia;
    final central = auth.iniciarSesion('urielrg', '1234').usuario!;
    final guardia = RepositorioGuardiaTemporal.instancia;
    for (final persona in auth.usuariosCampoActivos) {
      guardia.cambiarEstadoGuardia(
        persona.nombreUsuario,
        true,
        usuario: central,
      );
    }
    final repo = ReportesRepositorio.instancia;
    final originales = repo.reportes.length;
    Future<void> tocar(Finder control) async {
      await tester.ensureVisible(control);
      await tester.tap(control);
      await tester.pumpAndSettle();
    }

    Future<void> seleccionar(Finder campo, String opcion) async {
      await tocar(campo);
      await tocar(find.text(opcion).last);
    }

    Future<void> escribir(String id) async {
      final campo = find.byKey(ValueKey(id));
      await tester.ensureVisible(campo);
      await tester.enterText(campo, 'Dato de prueba');
    }

    final next = find.text('Continuar');
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                child: const Text('Abrir captura'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PantallaNuevaAlerta(),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tocar(find.text('Abrir captura'));
    await tocar(find.text('SERVICIO ESPECIAL'));
    await seleccionar(find.byType(DropdownButton<String>), 'Otro');
    await tocar(next);
    const prefix = 'detalle:SERVICIO ESPECIAL:Otro:';
    for (final id in ['tipo_servicio', 'motivo', 'ubicacion']) {
      await escribir(prefix + id);
    }
    await seleccionar(
      find.byKey(const ValueKey('${prefix}tipo_atencion')),
      'Preventivo',
    );
    await tocar(next);
    await seleccionar(
      find.byKey(const ValueKey('ubicacion:tipo_asentamiento')),
      'Colonia',
    );
    await escribir('ubicacion:colonia');
    await escribir('ubicacion:calle');
    await tocar(next);
    await seleccionar(find.byType(DropdownButton<String>), 'C4');
    await tocar(next);
    await tocar(find.text('BYP01'));
    await seleccionar(
      find.byKey(const ValueKey('maquinista:BYP01:sin-seleccion')),
      'Andrés Romo',
    );
    await seleccionar(
      find.byKey(const ValueKey('jefe_servicio:BYP01:sin-seleccion')),
      'Juan González',
    );
    await tocar(next);
    await tocar(find.byType(CheckboxListTile));
    final registrar = find.text('Registrar y ver bitácora');
    await tocar(registrar);
    expect(repo.reportes.length, originales + 1);
    Navigator.of(tester.element(find.byType(PantallaBitacora))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Abrir captura'), findsOneWidget);
    expect(find.byType(PantallaNuevaAlerta), findsNothing);
    expect(repo.reportes.length, originales + 1);
  });
}

