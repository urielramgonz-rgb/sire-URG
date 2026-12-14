import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sire/datos/autenticacion.dart';
import 'package:sire/datos/repositorio_bitacora.dart';
import 'package:sire/datos/repositorio_reportes.dart';
import 'package:sire/modelos/entrada_bitacora.dart';
import 'package:sire/pantallas/pantalla_reporte.dart';

import 'soporte.dart';

void main() {
  final repo = ReportesRepositorio.instancia;

  testWidgets('Central muestra la versión publicada del reporte', (
    tester,
  ) async {
    final report = reportePrueba(id: 'audit-version', folio: 'version');
    expect(repo.agregar(report, creadoPor: usuarioCentral), isTrue);
    void editar(String texto) {
      expect(
        repo.actualizarDatosServicio(
          id: report.id,
          eventos: texto,
          corporaciones: [],
          unidades: [],
          cierre: '',
          usuario: usuarioCampo,
        ),
        isTrue,
      );
    }

    editar('Versión aprobada');
    expect(
      repo.publicarDatosServicio(report.id, usuario: usuarioCampo),
      isTrue,
    );
    editar('Cambio sin enviar');
    final publicado = repo.porIdParaCentral(report.id)!;
    expect(publicado.eventosCampo, 'Versión aprobada');
    await tester.pumpWidget(
      MaterialApp(home: PantallaReporte(reporte: publicado, esCentral: true)),
    );
    expect(find.text('Cambio sin enviar'), findsNothing);
    expect(find.text('Versión aprobada'), findsOneWidget);
  });

  testWidgets('Enviar desde la vista previa publica el reporte', (
    tester,
  ) async {
    final report = reportePrueba(id: 'audit-envio', folio: 'envio');
    expect(repo.agregar(report, creadoPor: usuarioCentral), isTrue);
    expect(
      Autenticacion.instancia.iniciarSesion('juan.gonzalez', '5678').exitoso,
      isTrue,
    );
    await tester.pumpWidget(
      MaterialApp(home: PantallaReporte(reporte: report)),
    );
    await tester.ensureVisible(find.text('ENVIAR A CENTRAL'));
    await tester.tap(find.text('ENVIAR A CENTRAL'));
    await tester.pumpAndSettle();
    final registros = BitacoraRepositorio.instancia.deServicio(report.id);
    expect(
      registros.where(
        (entrada) => entrada.accion == AccionBitacora.reporteEnviado,
      ),
      hasLength(1),
    );
  });

  testWidgets('Guardar el folio C4 desde el reporte', (tester) async {
    final auth = Autenticacion.instancia;
    final cuenta = auth.iniciarSesion('urielrg', '1234');
    expect(cuenta.exitoso, isTrue);
    final report = reportePrueba(id: 'audit-folio', folio: '');
    expect(repo.agregar(report, creadoPor: cuenta.usuario!), isTrue);
    await tester.pumpWidget(
      MaterialApp(home: PantallaReporte(reporte: report, esCentral: true)),
    );
    final boton = find.text('REGISTRAR FOLIO C4');
    await tester.ensureVisible(boton);
    await tester.tap(boton);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'C4-audit-1');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(repo.porId(report.id)!.folio, 'C4-audit-1');
    expect(tester.takeException(), isNull);
  });
}
