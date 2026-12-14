import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'acceso_supabase.dart';
import 'almacen_local.dart';

/// Cola por cuenta. Ningún cambio se anuncia guardado antes de persistirlo.
class SeguimientoLocal extends ChangeNotifier {
  SeguimientoLocal(this.acceso, this.sesion, {AlmacenLocal? almacen})
    : almacen = almacen ?? AlmacenDispositivo();
  final AccesoSupabase acceso;
  final SesionSupabase sesion;
  final AlmacenLocal almacen;
  List<Map<String, dynamic>> _cache = [];
  List<Map<String, dynamic>> _cola = [];
  Map<String, dynamic> _borradores = {};
  Future<void> _escritura = Future.value();
  Future<void>? _sincronizando;
  bool _cerrado = false;
  bool disponible = false;
  bool enLinea = false;
  int _generacionRemota = 0;
  String? aviso;
  int get pendientes => _cola.length;
  List<Map<String, dynamic>> get envios =>
      (jsonDecode(jsonEncode(_cola)) as List).cast<Map<String, dynamic>>();
  static T _copiar<T>(T valor) => jsonDecode(jsonEncode(valor)) as T;
  String get _usuario => sesion.idUsuario ?? sesion.nombreUsuario;

  Future<void> iniciar() async {
    try {
      final texto = await almacen.leer(_usuario);
      if (texto != null) {
        final estado = jsonDecode(texto) as Map<String, dynamic>;
        _cache = (estado['cache'] as List).cast<Map<String, dynamic>>();
        _cola = (estado['cola'] as List).cast<Map<String, dynamic>>();
        _borradores = (estado['borradores'] as Map).cast<String, dynamic>();
      }
      disponible = true;
    } catch (_) {
      aviso = 'No se pudo abrir el almacenamiento local. No registres cambios hasta resolverlo.';
    }
    _notificar();
  }

  Future<void> _mutar(void Function() cambio) {
    final siguiente = _escritura.then((_) async {
      final anterior = jsonEncode(_estado());
      cambio();
      try {
        await almacen.guardar(_usuario, jsonEncode(_estado()));
      } catch (_) {
        final respaldo = jsonDecode(anterior) as Map<String, dynamic>;
        _cache = (respaldo['cache'] as List).cast<Map<String, dynamic>>();
        _cola = (respaldo['cola'] as List).cast<Map<String, dynamic>>();
        _borradores = (respaldo['borradores'] as Map).cast<String, dynamic>();
        throw const ErrorAccesoSupabase(
          'No se pudo guardar en el dispositivo. El cambio no se registró.',
        );
      }
      _notificar();
    });
    _escritura = siguiente.catchError((Object _) {});
    return siguiente;
  }

  Map<String, dynamic> _estado() => {
    'cache': _cache,
    'cola': _cola,
    'borradores': _borradores,
  };
  void _notificar() {
    if (!_cerrado) notifyListeners();
  }

  String _clave(String incidente, String unidad) => '$incidente:$unidad';
  Map<String, dynamic>? borrador(String incidente, String unidad) {
    final valor = _borradores[_clave(incidente, unidad)];
    return valor == null ? null : Map<String, dynamic>.from(_copiar(valor));
  }

  Future<void> guardarBorrador(
    String incidente,
    String unidad,
    Map<String, dynamic> datos,
  ) => _mutar(() => _borradores[_clave(incidente, unidad)] = _copiar(datos));

  bool tienePendientes(String incidente, String unidad) => _cola.any(
    (o) =>
        o['parametros']['p_incidente_id'] == incidente &&
        o['parametros']['p_unidad'] == unidad,
  );

  Future<void> encolar(String funcion, Map<String, dynamic> parametros) async {
    if (!disponible)
      throw const ErrorAccesoSupabase(
        'El almacenamiento local no está disponible.',
      );
    await _mutar(() {
      _cola.add({
        'id': AccesoSupabase.nuevoIdIncidente(),
        'funcion': funcion,
        'parametros': _copiar(parametros),
        'error': null,
      });
    });
    unawaited(sincronizar());
  }

  // El cache remoto nunca borra los pendientes: se superponen al consultarlo.
  List<Map<String, dynamic>> get incidentes {
    final filas = (jsonDecode(jsonEncode(_cache)) as List)
        .cast<Map<String, dynamic>>();
    for (final op in _cola) {
      // Un envío rechazado se muestra en la cola, no como confirmado en el servicio.
      if (op['error'] != null) continue;
      final p = op['parametros'] as Map;
      final incidente = filas
          .where((f) => f['id'] == p['p_incidente_id'])
          .firstOrNull;
      if (incidente == null) continue;
      final unidad = (incidente['incidente_unidades'] as List)
          .cast<Map<String, dynamic>>()
          .where((u) => u['unidad'] == p['p_unidad'])
          .firstOrNull;
      if (unidad == null) continue;
      if (op['funcion'] == 'registrar_marca_unidad') {
        final marcas = (unidad['marcas_unidad'] as List? ?? []);
        if (!marcas.any((m) => m['orden'] == p['p_orden'])) {
          marcas.add({
            'orden': p['p_orden'],
            'ocurrio_en': p['p_ocurrio_en'],
            'pendiente': true,
          });
          unidad['marcas_unidad'] = marcas;
        }
      } else if (p['p_accion'] != 'validar') {
        final datos = Map<String, dynamic>.from(p['p_datos'] as Map);
        final previo = unidad['informes_unidad'];
        final informe = previo is List ? previo.firstOrNull : previo;
        unidad['informes_unidad'] = [
          {
            if (informe is Map) ...informe,
            ...datos,
            'terminado_en': null,
            'validado_en': null,
            'pendiente': true,
          },
        ];
      }
    }
    return filas;
  }

  Future<List<Map<String, dynamic>>> actualizar() async {
    final generacion = ++_generacionRemota;
    try {
      final filas = await acceso.consultarIncidentes(sesion);
      enLinea = true;
      if (generacion != _generacionRemota) return incidentes;
      if (disponible) {
        aviso = null;
        await _mutar(() {
          if (generacion == _generacionRemota) _cache = filas;
        });
      } else {
        _cache = filas;
      }
    } catch (e) {
      enLinea = false;
      if (_cache.isEmpty) rethrow;
      aviso = 'Sin actualización del servidor. Se muestran los datos guardados en este dispositivo.';
      _notificar();
    }
    return incidentes;
  }

  Future<void> sincronizar() {
    if (_cerrado || !disponible) return Future.value();
    return _sincronizando ??= _enviar().whenComplete(
      () => _sincronizando = null,
    );
  }

  Future<void> _enviar() async {
    final bloqueadas = <String>{};
    try {
      while (!_cerrado) {
        await _escritura;
        Map<String, dynamic>? operacion;
        for (final fila in _cola) {
          final p = fila['parametros'] as Map;
          final clave = _clave(
            p['p_incidente_id'] as String,
            p['p_unidad'] as String,
          );
          if (fila['error'] != null) bloqueadas.add(clave);
          if (!bloqueadas.contains(clave)) {
            operacion = fila;
            break;
          }
        }
        if (operacion == null) break;
        final op = operacion;
        final p = op['parametros'] as Map<String, dynamic>;
        try {
          final respuesta = await acceso.enviarOperacion(
            sesion,
            op['funcion'] as String,
            p,
          );
          enLinea = true;
          await _mutar(() {
            _generacionRemota++;
            final incidente = _cache
                .where((i) => i['id'] == p['p_incidente_id'])
                .firstOrNull;
            final unidad = (incidente?['incidente_unidades'] as List? ?? [])
                .cast<Map<String, dynamic>>()
                .where((u) => u['unidad'] == p['p_unidad'])
                .firstOrNull;
            if (unidad != null) {
              if (op['funcion'] == 'registrar_marca_unidad') {
                final marcas = (unidad['marcas_unidad'] as List? ?? []);
                marcas.removeWhere((m) => m['orden'] == respuesta['orden']);
                marcas.add(respuesta);
                unidad['marcas_unidad'] = marcas;
              } else {
                unidad['informes_unidad'] = [respuesta];
              }
            }
            _cola.removeWhere((o) => o['id'] == op['id']);
            if (op['funcion'] == 'aplicar_operacion_unidad' &&
                p['p_accion'] != 'validar') {
              final clave = _clave(
                p['p_incidente_id'] as String,
                p['p_unidad'] as String,
              );
              // Conserva cambios locales nuevos; retira solamente el borrador confirmado.
              if (jsonEncode(_borradores[clave]) == jsonEncode(p['p_datos'])) {
                _borradores.remove(clave);
              }
            }
          });
        } on ErrorOperacionSupabase catch (e) {
          if (!e.requiereRevision) {
            enLinea = false;
            break;
          }
          enLinea = true;
          await _mutar(() => op['error'] = e.mensaje);
          bloqueadas.add(
            _clave(p['p_incidente_id'] as String, p['p_unidad'] as String),
          );
        } catch (_) {
          enLinea = false;
          break;
        }
      }
      if (!_cerrado) await actualizar();
    } catch (_) {
      enLinea = false;
    }
    _notificar();
  }

  Future<void> reintentar(String id) async {
    await _mutar(() {
      for (final op in _cola.where((o) => o['id'] == id)) {
        op['error'] = null;
      }
    });
    await sincronizar();
  }

  /// Solo se retira por acción explícita. El borrador del informe se conserva.
  Future<void> descartar(String id) =>
      _mutar(() => _cola.removeWhere((o) => o['id'] == id));

  void pausar() {
    _cerrado = true;
  }

  @override
  void dispose() {
    _cerrado = true;
    super.dispose();
  }
}
