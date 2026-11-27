import 'package:flutter_test/flutter_test.dart';

import 'package:sire/datos/autenticacion.dart';
import 'package:sire/datos/repositorio_bitacora.dart';
import 'package:sire/modelos/entrada_bitacora.dart';
import 'package:sire/modelos/usuario.dart';

void main() {
  late BitacoraRepositorio bitacora;
  late DateTime ahora;
  late Autenticacion auth;

  setUp(() {
    bitacora = BitacoraRepositorio.paraPruebas();
    ahora = DateTime(2026, 11, 4, 10, 0);
    auth = Autenticacion.paraPruebas(bitacora: bitacora, reloj: () => ahora);
  });

  // PIN que no corresponde a ninguna cuenta de demostración.
  const pinMalo = '9999';

  ResultadoAcceso fallar(String nombreUsuario) =>
      auth.verificar(nombreUsuario, pinMalo);

  group('Inicio de sesión', () {
    test('acepta nombre de usuario y PIN de cuatro dígitos', () {
      final resultado = auth.iniciarSesion('urielrg', '1234');
      expect(resultado.exitoso, isTrue);
      expect(resultado.usuario?.nombre, 'Uriel Ramírez');
      expect(auth.usuarioActual?.nombreUsuario, 'urielrg');
    });

    test('normaliza mayúsculas y espacios del nombre de usuario', () {
      expect(auth.verificar('  URIEL.RAMIREZ ', '1234').exitoso, isTrue);
      expect(auth.verificar('Uriel Ramírez', '1234').exitoso, isFalse);
    });

    test('el PIN sí distingue entre cuentas', () {
      expect(auth.verificar('urielrg', '5678').exitoso, isFalse);
      expect(auth.verificar('juan.gonzalez', '5678').exitoso, isTrue);
    });

    test('devuelve el rol correcto para cada cuenta', () {
      expect(
        auth.verificar('urielrg', '1234').usuario?.rol,
        RolUsuario.central,
      );
      final campo = auth.verificar('juan.gonzalez', '5678').usuario;
      expect(campo?.rol, RolUsuario.campo);
      expect(campo?.unidad, 'BYP01');
      expect(campo?.canTakeService(), isTrue);
    });

    test('verificar no abre sesión; iniciarSesion sí', () {
      auth.verificar('urielrg', '1234');
      expect(auth.usuarioActual, isNull);
      auth.iniciarSesion('urielrg', '1234');
      expect(auth.usuarioActual, isNotNull);
    });

    test('un intento fallido no abre sesión', () {
      final resultado = auth.iniciarSesion('urielrg', pinMalo);
      expect(resultado.exitoso, isFalse);
      expect(auth.usuarioActual, isNull);
    });

    test('rechaza campos vacíos sin contarlos como intento', () {
      expect(auth.verificar('', '1234').mensaje, contains('Ingresa'));
      expect(auth.verificar('urielrg', '').mensaje, contains('Ingresa'));
      expect(fallar('urielrg').mensaje, contains('Te quedan 2'));
    });

    test('solo permite el acceso a usuarios activos', () {
      final resultado = auth.iniciarSesion('carlos.mendez', '0000');
      expect(resultado.exitoso, isFalse);
      expect(resultado.mensaje, contains('desactivada'));
      expect(auth.usuarioActual, isNull);
    });

    test('avisa a los listeners al iniciar y cerrar sesión', () {
      var avisos = 0;
      auth.addListener(() => avisos++);
      auth.iniciarSesion('urielrg', '1234');
      auth.cerrarSesion();
      expect(avisos, 2);
    });
  });

  group('Límite de intentos y bloqueo temporal', () {
    test('cuenta los intentos restantes', () {
      expect(fallar('urielrg').mensaje, contains('Te quedan 2 intentos'));
      expect(fallar('urielrg').mensaje, contains('Te quedan 1 intento.'));
    });

    test('bloquea al tercer intento fallido', () {
      fallar('urielrg');
      fallar('urielrg');
      final tercero = fallar('urielrg');
      expect(tercero.exitoso, isFalse);
      expect(tercero.mensaje, contains('bloqueado'));
    });

    test('durante el bloqueo rechaza incluso el PIN correcto', () {
      for (var i = 0; i < Autenticacion.maxIntentos; i++) {
        fallar('urielrg');
      }
      final resultado = auth.iniciarSesion('urielrg', '1234');
      expect(resultado.exitoso, isFalse);
      expect(resultado.mensaje, contains('Intenta de nuevo'));
      expect(auth.usuarioActual, isNull);
    });

    test('informa cuántos segundos faltan', () {
      for (var i = 0; i < Autenticacion.maxIntentos; i++) {
        fallar('urielrg');
      }
      ahora = ahora.add(const Duration(seconds: 10));
      expect(auth.verificar('urielrg', '1234').mensaje, contains('20 s'));
    });

    test('sigue bloqueado hasta que se cumple el tiempo', () {
      for (var i = 0; i < Autenticacion.maxIntentos; i++) {
        fallar('urielrg');
      }
      ahora = ahora.add(const Duration(seconds: 29));
      expect(auth.verificar('urielrg', '1234').exitoso, isFalse);
    });

    test('se desbloquea al terminar el tiempo y reinicia los intentos', () {
      for (var i = 0; i < Autenticacion.maxIntentos; i++) {
        fallar('urielrg');
      }
      ahora = ahora.add(const Duration(seconds: 31));
      expect(auth.verificar('urielrg', '1234').exitoso, isTrue);
      expect(fallar('urielrg').mensaje, contains('Te quedan 2'));
    });

    test('un acierto reinicia el contador de fallos', () {
      fallar('urielrg');
      fallar('urielrg');
      expect(auth.verificar('urielrg', '1234').exitoso, isTrue);
      expect(fallar('urielrg').mensaje, contains('Te quedan 2'));
    });

    test('el bloqueo de una cuenta no afecta a las demás', () {
      for (var i = 0; i < Autenticacion.maxIntentos; i++) {
        fallar('urielrg');
      }
      expect(auth.verificar('juan.gonzalez', '5678').exitoso, isTrue);
    });

    test('también limita intentos con nombres de usuario desconocidos', () {
      for (var i = 0; i < Autenticacion.maxIntentos; i++) {
        fallar('nadie');
      }
      expect(auth.verificar('NADIE', '1234').mensaje, contains('Intenta'));
    });

    test('no revela si la cuenta existe', () {
      final conocida = fallar('urielrg').mensaje;
      final desconocida = fallar('no-existe').mensaje;
      expect(desconocida, conocida);
    });
  });

  group('Cierre de sesión', () {
    test('limpia el usuario actual y lo registra', () {
      auth.iniciarSesion('juan.gonzalez', '5678');
      auth.cerrarSesion();

      expect(auth.usuarioActual, isNull);
      expect(
        bitacora.entradas.map((e) => e.accion),
        contains(AccionBitacora.cierreSesion),
      );
    });

    test('sin sesión abierta no hace nada', () {
      var avisos = 0;
      auth.addListener(() => avisos++);
      auth.cerrarSesion();
      expect(avisos, 0);
      expect(bitacora.entradas, isEmpty);
    });
  });

  group('Cambio de PIN', () {
    late Usuario campo;

    setUp(() {
      campo = auth.verificar('juan.gonzalez', '5678').usuario!;
    });

    test('guarda el PIN nuevo y deja de aceptar el anterior', () {
      expect(auth.cambiarPin(campo, '8765'), isNull);
      expect(auth.verificar('juan.gonzalez', '5678').exitoso, isFalse);
      expect(auth.verificar('juan.gonzalez', '8765').exitoso, isTrue);
    });

    test('lo registra en la bitácora', () {
      auth.cambiarPin(campo, '8765');
      expect(
        bitacora.entradas.map((e) => e.accion),
        contains(AccionBitacora.cambioPin),
      );
    });

    test('rechaza un PIN demasiado corto', () {
      expect(auth.cambiarPin(campo, '123'), contains('exactamente 4 dígitos'));
    });

    test('rechaza un PIN demasiado largo', () {
      expect(
        auth.cambiarPin(campo, '12345'),
        contains('exactamente 4 dígitos'),
      );
    });

    test('rechaza un PIN con letras o símbolos', () {
      expect(auth.cambiarPin(campo, 'abcd'), contains('exactamente 4 dígitos'));
      expect(auth.cambiarPin(campo, '12 4'), contains('exactamente 4 dígitos'));
    });

    test('rechaza repetir el PIN actual', () {
      expect(auth.cambiarPin(campo, '5678'), contains('distinto'));
    });

    test('un cambio rechazado no altera el PIN', () {
      auth.cambiarPin(campo, '12');
      expect(auth.verificar('juan.gonzalez', '5678').exitoso, isTrue);
    });
  });

  group('Bitácora de accesos', () {
    test('registra cada intento fallido con su número', () {
      fallar('urielrg');
      fallar('urielrg');

      final detalles = bitacora.entradas
          .where((e) => e.accion == AccionBitacora.intentoFallido)
          .map((e) => e.detalle)
          .toList();
      expect(detalles, ['Intento 1 de 3', 'Intento 2 de 3']);
    });

    test('registra el bloqueo temporal', () {
      for (var i = 0; i < Autenticacion.maxIntentos; i++) {
        fallar('urielrg');
      }
      expect(
        bitacora.entradas.map((e) => e.accion),
        contains(AccionBitacora.bloqueoTemporal),
      );
    });

    test('registra el inicio de sesión con el rol', () {
      auth.iniciarSesion('juan.gonzalez', '5678');
      final entrada = bitacora.entradas.single;
      expect(entrada.accion, AccionBitacora.inicioSesion);
      expect(entrada.usuario, 'Juan González');
      expect(entrada.detalle, contains('Campo'));
    });

    test('nunca guarda el PIN en la bitácora', () {
      fallar('urielrg');
      auth.iniciarSesion('urielrg', '1234');
      auth.cambiarPin(auth.usuarioActual!, '4321');
      auth.cerrarSesion();

      final texto = bitacora.entradas
          .map((e) => '${e.usuario} ${e.detalle}')
          .join(' ');
      for (final pin in [pinMalo, '1234', '4321']) {
        expect(texto.contains(pin), isFalse, reason: 'No debe incluir $pin');
      }
    });

    test(
      'los fallos de cuentas inexistentes quedan atribuidos al texto escrito',
      () {
        fallar('intruso');
        expect(bitacora.entradas.single.usuario, 'intruso');
      },
    );
  });
}
