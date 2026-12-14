import 'dart:async';

import 'package:flutter/material.dart';

import '../datos/acceso_supabase.dart';
import '../datos/seguimiento_local.dart';
import '../componentes/widgets_comunes.dart';
import '../tema/colores_app.dart';
import 'campo_conectado_widgets.dart';

/// Edición de una sola unidad; los datos de Central permanecen de consulta.
class PantallaInformeConectado extends StatefulWidget {
  const PantallaInformeConectado({
    super.key,
    required this.seguimiento,
    required this.incidente,
    required this.unidad,
  });
  final SeguimientoLocal seguimiento;
  final Map<String, dynamic> incidente;
  final Map<String, dynamic> unidad;
  @override
  State<PantallaInformeConectado> createState() =>
      _PantallaInformeConectadoState();
}

class _PantallaInformeConectadoState extends State<PantallaInformeConectado> {
  static const _campos = {
    'eventos_campo': 'Descripción de las actividades realizadas',
    'cierre_servicio': 'Cierre del servicio',
    'area_consumida': 'Área consumida (si aplica)',
    'componentes_afectados': 'Área y componentes afectados',
    'causa_probable': 'Causa probable',
    'personas_afectadas': 'Personas afectadas',
  };
  final _formulario = GlobalKey<FormState>();
  final _controles = <String, TextEditingController>{};
  final _motivo = TextEditingController();
  final _apoyos = <Map<String, TextEditingController>>[];
  Timer? _autoGuardar;
  String? _resultado;
  bool _rechazo = false;
  bool? _huboApoyo;
  bool _ocupado = false;
  bool _exigir = false;
  String _estado = 'Borrador';
  Map<String, dynamic> _contenidoOriginal = {};
  String get _incidente => widget.incidente['id'] as String;
  String get _unidad => widget.unidad['unidad'] as String;
  bool get _esJefe =>
      widget.unidad['jefe_id'] == widget.seguimiento.sesion.idUsuario;

  @override
  void initState() {
    super.initState();
    final informe =
        widget.seguimiento.borrador(_incidente, _unidad) ??
        informeDeUnidad(widget.unidad);
    _contenidoOriginal = Map<String, dynamic>.from(
      informe['contenido'] as Map? ?? {},
    );
    for (final clave in _campos.keys) {
      _controles[clave] = TextEditingController(
        text: '${_contenidoOriginal[clave] ?? ''}',
      );
      _controles[clave]!.addListener(_cambio);
    }
    _resultado = informe['resultado'] as String?;
    _rechazo = informe['resultado_prehospitalario'] == 'atencion_rechazada';
    _huboApoyo = _contenidoOriginal['hubo_apoyo'] as bool?;
    _motivo.text = '${informe['motivo'] ?? ''}';
    _motivo.addListener(_cambio);
    for (final apoyo in _contenidoOriginal['apoyos'] as List? ?? []) {
      _agregarApoyo(Map<String, dynamic>.from(apoyo as Map));
    }
  }

  void _agregarApoyo([Map<String, dynamic>? datos]) {
    _apoyos.add({
      for (final clave in ['corporacion', 'unidad', 'personal'])
        clave: TextEditingController(text: '${datos?[clave] ?? ''}')
          ..addListener(_cambio),
    });
  }

  void _cambio() {
    if (!mounted) return;
    setState(() => _estado = 'Cambios por guardar');
    _autoGuardar?.cancel();
    _autoGuardar = Timer(
      const Duration(milliseconds: 450),
      () => unawaited(_borrador()),
    );
  }

  Map<String, dynamic> _datos() {
    final apoyos = _huboApoyo == true
        ? [
            for (final apoyo in _apoyos)
              {
                for (final campo in apoyo.entries)
                  campo.key: campo.value.text.trim(),
              },
          ]
        : <Map<String, String>>[];
    return {
      'resultado': _resultado,
      'resultado_prehospitalario': _rechazo && _resultado == 'atendido'
          ? 'atencion_rechazada'
          : null,
      'motivo': _motivo.text.trim(),
      'contenido': {
        ..._contenidoOriginal,
        for (final campo in _controles.entries)
          campo.key: campo.value.text.trim(),
        'hubo_apoyo': _huboApoyo,
        'apoyos': apoyos,
        'corporaciones_apoyo': _huboApoyo == null
            ? ''
            : _huboApoyo == false
            ? 'Sin corporaciones de apoyo'
            : apoyos
                  .map(
                    (a) =>
                        '${a['corporacion']} · Unidad: ${a['unidad']} · Personal: ${a['personal']}',
                  )
                  .join('\n'),
      },
    };
  }

  Future<bool> _borrador() async {
    try {
      await widget.seguimiento.guardarBorrador(_incidente, _unidad, _datos());
      if (mounted)
        setState(() => _estado = 'Borrador guardado en este dispositivo');
      return true;
    } catch (_) {
      if (mounted)
        setState(
          () => _estado = 'No se pudo guardar. Mantén esta pantalla abierta e inténtalo de nuevo.',
        );
      return false;
    }
  }

  Future<void> _enviar({required bool terminar}) async {
    setState(() => _exigir = terminar);
    if (!_formulario.currentState!.validate()) return;
    if (terminar && _huboApoyo == true && _apoyos.isEmpty) {
      _mensaje('Agrega al menos una corporación con su unidad y personal.');
      return;
    }
    final actual = widget.seguimiento.incidentes
        .where((i) => i['id'] == _incidente)
        .firstOrNull;
    final unidad = actual == null
        ? widget.unidad
        : unidadesDeIncidente(actual)
                  .where((u) => u['unidad'] == _unidad)
                  .firstOrNull ??
              widget.unidad;
    final regreso = (unidad['marcas_unidad'] as List? ?? []).any(
      (m) => m['orden'] == 4,
    );
    if (terminar && !regreso) {
      _mensaje('Primero registra el regreso a Central.');
      return;
    }
    if (terminar) {
      final acepta = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Terminar informe de la unidad'),
          content: const Text(
            'El informe se enviará a Central para su revisión y validación.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Revisar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Terminar'),
            ),
          ],
        ),
      );
      if (acepta != true || !mounted) return;
    }
    setState(() => _ocupado = true);
    _autoGuardar?.cancel();
    try {
      if (!await _borrador()) return;
      await widget.seguimiento.encolar('aplicar_operacion_unidad', {
        'p_operacion_id': AccesoSupabase.nuevoIdIncidente(),
        'p_accion': terminar ? 'terminar' : 'guardar',
        'p_incidente_id': _incidente,
        'p_unidad': _unidad,
        'p_datos': _datos(),
      });
      if (mounted) {
        _mensaje(
          'Informe guardado en el dispositivo. Pendiente de confirmación del servidor.',
        );
        Navigator.pop(context);
      }
    } catch (e) {
      _mensaje(
        e is ErrorAccesoSupabase ? e.mensaje : 'No se pudo guardar el informe.',
      );
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _mensaje(String texto) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _salir() async {
    _autoGuardar?.cancel();
    if (await _borrador() && mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _autoGuardar?.cancel();
    for (final c in _controles.values) {
      c.dispose();
    }
    for (final apoyo in _apoyos) {
      for (final c in apoyo.values) {
        c.dispose();
      }
    }
    _motivo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !_ocupado) unawaited(_salir());
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text('Informe $_unidad'),
        backgroundColor: ColoresApp.azulMarino,
        foregroundColor: Colors.white,
        leading: IconButton(
          onPressed: _ocupado ? null : _salir,
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: AbsorbPointer(
        absorbing: _ocupado,
        child: Form(
          key: _formulario,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(_estado, style: const TextStyle(color: ColoresApp.atenuado)),
              const SizedBox(height: 16),
              for (final campo in _campos.entries) ...[
                TextFormField(
                  controller: _controles[campo.key],
                  decoration: InputDecoration(
                    labelText: campo.value,
                    border: const OutlineInputBorder(),
                  ),
                  minLines: campo.key == 'area_consumida' ? 1 : 3,
                  maxLines: null,
                  validator: (v) =>
                      _exigir &&
                          [
                            'eventos_campo',
                            'cierre_servicio',
                          ].contains(campo.key) &&
                          (v?.trim().isEmpty ?? true)
                      ? 'Completa este campo para terminar.'
                      : null,
                ),
                const SizedBox(height: 18),
              ],
              DropdownButtonFormField<bool>(
                initialValue: _huboApoyo,
                decoration: const InputDecoration(
                  labelText: '¿Hubo corporaciones de apoyo?',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: false, child: Text('No hubo apoyos')),
                  DropdownMenuItem(value: true, child: Text('Sí hubo apoyos')),
                ],
                onChanged: (v) {
                  setState(() => _huboApoyo = v);
                  _cambio();
                },
                validator: (v) =>
                    _exigir && v == null ? 'Indica si hubo o no apoyos.' : null,
              ),
              if (_huboApoyo == true) ...[
                const SizedBox(height: 12),
                for (var i = 0; i < _apoyos.length; i++)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          for (final campo in {
                            'corporacion': 'Corporación',
                            'unidad': 'Unidad de apoyo',
                            'personal': 'Personal de apoyo',
                          }.entries)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: TextFormField(
                                controller: _apoyos[i][campo.key],
                                decoration: InputDecoration(
                                  labelText: campo.value,
                                ),
                                validator: (v) =>
                                    _exigir && (v?.trim().isEmpty ?? true)
                                    ? 'Completa este dato del apoyo.'
                                    : null,
                              ),
                            ),
                          TextButton(
                            onPressed: () {
                              final quitado = _apoyos.removeAt(i);
                              // Liberar después de reconstruir los campos que usan estos controladores.
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                for (final c in quitado.values) {
                                  c.dispose();
                                }
                              });
                              setState(() {});
                              _cambio();
                            },
                            child: const Text('Quitar apoyo'),
                          ),
                        ],
                      ),
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: () {
                    setState(() => _agregarApoyo());
                    _cambio();
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Agregar corporación / unidad'),
                ),
              ],
              const SizedBox(height: 18),
              DropdownButtonFormField<String>(
                initialValue: _resultado,
                decoration: const InputDecoration(
                  labelText: 'Resultado del servicio',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'atendido', child: Text('Atendido')),
                  DropdownMenuItem(
                    value: 'falsa_alarma',
                    child: Text('Falsa alarma'),
                  ),
                ],
                onChanged: (v) {
                  setState(() {
                    _resultado = v;
                    if (v != 'atendido') _rechazo = false;
                  });
                  _cambio();
                },
                validator: (v) =>
                    _exigir && v == null ? 'Selecciona el resultado.' : null,
              ),
              if (_resultado == 'atendido')
                CheckboxListTile(
                  value: _rechazo,
                  title: const Text('Atención prehospitalaria rechazada'),
                  onChanged: (v) {
                    setState(() => _rechazo = v ?? false);
                    _cambio();
                  },
                ),
              if (_resultado == 'falsa_alarma' || _rechazo) ...[
                const SizedBox(height: 16),
                TextFormField(
                  controller: _motivo,
                  minLines: 2,
                  maxLines: null,
                  decoration: const InputDecoration(
                    labelText: 'Motivo',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v?.trim().isEmpty ?? true) ? 'Escribe el motivo.' : null,
                ),
              ],
              const SizedBox(height: 24),
              BotonSire(
                etiqueta: _ocupado ? 'GUARDANDO…' : 'GUARDAR INFORME',
                alPresionar: _ocupado ? null : () => _enviar(terminar: false),
              ),
              const SizedBox(height: 12),
              if (_esJefe)
                BotonSire(
                  etiqueta: 'TERMINAR Y ENVIAR A CENTRAL',
                  color: ColoresApp.verdeAzulado,
                  alPresionar: _ocupado ? null : () => _enviar(terminar: true),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
