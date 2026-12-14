// Datos y utilidades compartidas por las pruebas.

import 'package:sire/modelos/enums.dart';
import 'package:sire/modelos/funcion_operativa.dart';
import 'package:sire/modelos/reporte_servicio.dart';
import 'package:sire/modelos/usuario.dart';

/// Hora fija para que las pruebas no dependan del reloj real.
final DateTime horaBase = DateTime(2026, 11, 4, 10, 0);

const usuarioCampo = Usuario(
  nombreUsuario: 'campo.uno',
  correoElectronico: 'campo.uno@example.test',
  telefono: '5550000011',
  nombre: 'Campo Uno',
  rol: RolUsuario.campo,
  funciones: {FuncionOperativa.bombero},
  unidad: 'BYP01',
);

const usuarioOtraUnidad = Usuario(
  nombreUsuario: 'campo.dos',
  correoElectronico: 'campo.dos@example.test',
  telefono: '5550000012',
  nombre: 'Campo Dos',
  rol: RolUsuario.campo,
  funciones: {FuncionOperativa.bombero},
  unidad: 'BYP02',
);

const usuarioCentral = Usuario(
  nombreUsuario: 'central.uno',
  correoElectronico: 'central.uno@example.test',
  telefono: '5550000013',
  nombre: 'Central Uno',
  rol: RolUsuario.central,
);

const usuarioInactivo = Usuario(
  nombreUsuario: 'campo.inactivo',
  correoElectronico: 'campo.inactivo@example.test',
  telefono: '5550000014',
  nombre: 'Campo Inactivo',
  rol: RolUsuario.campo,
  funciones: {FuncionOperativa.bombero},
  unidad: 'BYP01',
  activo: false,
);

/// Cronología con los primeros [cuantas] tiempos registrados, uno por minuto
/// a partir de [horaBase].
List<EventoCronologia> cronologiaConMarcas(int cuantas) {
  final eventos = <EventoCronologia>[];
  var indice = 0;
  for (final estatus in EstatusServicio.values) {
    if (indice < cuantas) {
      eventos.add(
        EventoCronologia(
          estatus: estatus,
          marcadoEn: horaBase.add(Duration(minutes: indice)),
          detalle: 'prueba',
        ),
      );
    } else {
      eventos.add(EventoCronologia(estatus: estatus));
    }
    indice++;
  }
  return eventos;
}

/// Reporte mínimo y válido. Por defecto solo tiene registrado el envío.
ReporteServicio reportePrueba({
  String id = 't-1',
  String folio = '9001',
  List<String> unidades = const ['BYP01'],
  List<EventoCronologia>? cronologia,
}) {
  return ReporteServicio(
    id: id,
    folio: folio,
    categoria: 'INCENDIO',
    subcategoria: 'Pastizal',
    camposFormulario: const {},
    ubicacion: 'Camino de prueba',
    detallesUbicacion: const {},
    solicitante: 'C4 (Central)',
    datosSolicitante: const {},
    unidadesAsignadas: unidades,
    personal: const [],
    apoyoExterno: 'No especificado',
    cronologia: cronologia ?? EventoCronologia.lineaInicial(horaBase),
  );
}
