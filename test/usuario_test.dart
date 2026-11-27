import 'package:flutter_test/flutter_test.dart';

import 'package:sire/modelos/usuario.dart';

import 'soporte.dart';

void main() {
  group('canTakeService', () {
    test('Campo activo con unidad puede atender servicios', () {
      expect(usuarioCampo.canTakeService(), isTrue);
    });

    test('Campo sin unidad asignada no puede', () {
      const sinUnidad = Usuario(
        nombreUsuario: 'sin.unidad',
        correoElectronico: 'sin.unidad@example.test',
        telefono: '5550000021',
        nombre: 'Sin unidad',
        rol: RolUsuario.campo,
      );
      expect(sinUnidad.canTakeService(), isFalse);
    });

    test('Campo inactivo no puede', () {
      expect(usuarioInactivo.canTakeService(), isFalse);
    });

    test('Central no atiende servicios', () {
      expect(usuarioCentral.canTakeService(), isFalse);
    });
  });

  group('puedeCrearServicios', () {
    test('solo Central activo puede crear servicios', () {
      expect(usuarioCentral.puedeCrearServicios, isTrue);
      expect(usuarioCampo.puedeCrearServicios, isFalse);
    });

    test('Central inactivo no puede', () {
      const centralInactivo = Usuario(
        nombreUsuario: 'central.inactivo',
        correoElectronico: 'central.inactivo@example.test',
        telefono: '5550000022',
        nombre: 'Central inactivo',
        rol: RolUsuario.central,
        activo: false,
      );
      expect(centralInactivo.puedeCrearServicios, isFalse);
    });
  });

  group('coincideCon', () {
    test('coincide únicamente por nombre de usuario', () {
      expect(usuarioCampo.coincideCon('campo.uno'), isTrue);
      expect(usuarioCampo.coincideCon('Campo Uno'), isFalse);
    });

    test('ignora mayúsculas y espacios en los extremos', () {
      expect(usuarioCampo.coincideCon('  CAMPO.UNO '), isTrue);
    });

    test('no coincide con texto vacío ni con otras cuentas', () {
      expect(usuarioCampo.coincideCon(''), isFalse);
      expect(usuarioCampo.coincideCon('   '), isFalse);
      expect(usuarioCampo.coincideCon('campo.dos'), isFalse);
    });

    test('no hace coincidencias parciales', () {
      expect(usuarioCampo.coincideCon('Campo'), isFalse);
      expect(usuarioCampo.coincideCon('campo'), isFalse);
    });
  });
}
