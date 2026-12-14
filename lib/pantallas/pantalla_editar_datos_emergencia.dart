import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../componentes/barra_superior.dart';
import '../datos/autenticacion.dart';
import '../datos/repositorio_reportes.dart';
import '../modelos/configuracion_campos_alerta.dart';
import '../modelos/reporte_servicio.dart';
import '../tema/colores_app.dart';

class PantallaEditarDatosEmergencia extends StatefulWidget {
  const PantallaEditarDatosEmergencia({super.key, required this.reporte});

  final ReporteServicio reporte;

  @override
  State<PantallaEditarDatosEmergencia> createState() =>
      _PantallaEditarDatosEmergenciaState();
}

class _PantallaEditarDatosEmergenciaState
    extends State<PantallaEditarDatosEmergencia> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _controladores;
  late final Map<String, String?> _selecciones;
  late final Map<String, String?> _respuestasPersonas;
  late bool _materialesDesconocidos;
  late bool _cantidadAtrapadasDesconocida;
  late bool _cantidadLesionadasDesconocida;

  static const _bloquesPersonas = ['personas_atrapadas', 'personas_lesionadas'];

  Map<String, String> get _campos => widget.reporte.camposFormulario;
  bool get _esIncendioIndustrial =>
      widget.reporte.categoria == 'INCENDIO' &&
      widget.reporte.subcategoria == 'Industrial';
  ConfiguracionSeccionPersonas? get _configuracionPersonas =>
      ConfiguracionSeccionPersonas.para(
        widget.reporte.categoria,
        widget.reporte.subcategoria,
      );

  @override
  void initState() {
    super.initState();
    _selecciones = {
      for (final id in ['instalacion', 'magnitud', 'propagacion'])
        id: _valorInicial(_campos[id]),
    };
    _respuestasPersonas = {
      for (final id in _bloquesPersonas) id: _valorInicial(_campos[id]),
    };
    _materialesDesconocidos = _campos['materiales'] == 'Desconocido';
    _cantidadAtrapadasDesconocida = _cantidadEsDesconocida(
      'personas_atrapadas',
    );
    _cantidadLesionadasDesconocida = _cantidadEsDesconocida(
      'personas_lesionadas',
    );
    _controladores = {
      'instalacion_especificacion': _controladorInicial(
        _campos['instalacion_especificacion'],
      ),
      'area_proceso': _controladorInicial(_campos['area_proceso']),
      'materiales': TextEditingController(
        text: _materialesDesconocidos
            ? 'Desconocido'
            : _textoInicial(_campos['materiales']),
      ),
      'cantidad_personas_atrapadas': TextEditingController(
        text: _cantidadAtrapadasDesconocida
            ? 'Desconocido'
            : _cantidadInicial('personas_atrapadas'),
      ),
      'cantidad_personas_lesionadas': TextEditingController(
        text: _cantidadLesionadasDesconocida
            ? 'Desconocido'
            : _cantidadInicial('personas_lesionadas'),
      ),
      'observaciones_adicionales': _controladorInicial(
        _campos['observaciones_adicionales'],
      ),
    };
  }

  @override
  void dispose() {
    for (final controlador in _controladores.values) {
      controlador.dispose();
    }
    super.dispose();
  }

  String? _valorInicial(String? valor) {
    if (valor == null || valor == 'No especificado') return null;
    return valor;
  }

  String _textoInicial(String? valor) {
    if (valor == null ||
        valor == 'No especificado' ||
        valor == 'Pendiente de completar') {
      return '';
    }
    return valor;
  }

  TextEditingController _controladorInicial(String? valor) =>
      TextEditingController(text: _textoInicial(valor));

  bool _cantidadEsDesconocida(String bloque) =>
      _campos['cantidad_$bloque'] == 'Cantidad desconocida' ||
      _campos['cantidad_${bloque}_desconocida'] == 'Sí';

  String _cantidadInicial(String bloque) {
    final valor = _campos['cantidad_$bloque'];
    if (valor == 'Cantidad desconocida' ||
        valor == 'Pendiente de completar' ||
        valor == 'No especificado') {
      return '';
    }
    return valor ?? '';
  }

  String? _validarCantidad(String? valor) {
    final texto = valor?.trim() ?? '';
    if (texto.isEmpty || texto == 'Desconocido') return null;
    final cantidad = int.tryParse(texto);
    if (cantidad == null || cantidad <= 0) {
      return 'Ingresa un número entero positivo mayor que cero.';
    }
    return null;
  }

  void _cambiarRespuesta(String id, String? valor) {
    setState(() {
      _respuestasPersonas[id] = valor;
      if (valor != 'Sí') {
        _controladores['cantidad_$id']!.clear();
        if (id == 'personas_atrapadas') {
          _cantidadAtrapadasDesconocida = false;
        } else {
          _cantidadLesionadasDesconocida = false;
        }
      }
    });
  }

  void _cambiarCantidadDesconocida(String id, bool desconocida) {
    setState(() {
      if (id == 'personas_atrapadas') {
        _cantidadAtrapadasDesconocida = desconocida;
      } else {
        _cantidadLesionadasDesconocida = desconocida;
      }
      _controladores['cantidad_$id']!.text = desconocida ? 'Desconocido' : '';
    });
  }

  void _actualizarCamposPersonas(
    Map<String, String> campos,
    ConfiguracionSeccionPersonas configuracion,
  ) {
    for (final id in [
      if (configuracion.mostrarAtrapadas) 'personas_atrapadas',
      if (configuracion.mostrarLesionadas) 'personas_lesionadas',
    ]) {
      final respuesta = _respuestasPersonas[id];
      if (respuesta == null) continue;
      campos[id] = respuesta;
      if (respuesta == 'Sí') {
        final desconocida = id == 'personas_atrapadas'
            ? _cantidadAtrapadasDesconocida
            : _cantidadLesionadasDesconocida;
        final cantidad = _controladores['cantidad_$id']!.text.trim();
        campos['cantidad_$id'] = desconocida
            ? 'Cantidad desconocida'
            : cantidad.ifEmpty('Pendiente de completar');
        campos['cantidad_${id}_desconocida'] = desconocida ? 'Sí' : 'No';
      } else {
        campos.remove('cantidad_$id');
        campos.remove('cantidad_${id}_desconocida');
      }
    }
  }

  void _guardarCampos(Map<String, String> campos) {
    final guardado = ReportesRepositorio.instancia.actualizarDatosEmergencia(
      id: widget.reporte.id,
      camposFormulario: campos,
      usuario: Autenticacion.instancia.usuarioActual,
    );
    if (!guardado) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudieron guardar los cambios.')),
      );
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    final campos = Map<String, String>.from(_campos);
    if (!_esIncendioIndustrial) {
      final configuracionPersonas = _configuracionPersonas;
      if (configuracionPersonas == null) return;
      _actualizarCamposPersonas(campos, configuracionPersonas);
      _guardarCampos(campos);
      return;
    }

    for (final id in ['instalacion', 'magnitud', 'propagacion']) {
      final opciones = ConfiguracionCamposAlerta
          .porCategoria['INCENDIO']!['Industrial']!
          .firstWhere((campo) => campo.id == id)
          .opciones;
      final seleccion = _selecciones[id];
      if (seleccion != null && opciones.contains(seleccion)) {
        campos[id] = seleccion;
      }
    }

    final instalacion = _selecciones['instalacion'];
    if (instalacion == 'Otro') {
      campos['instalacion_especificacion'] =
          _controladores['instalacion_especificacion']!.text.trim();
    } else if (instalacion != null) {
      campos.remove('instalacion_especificacion');
    }

    campos['area_proceso'] = _controladores['area_proceso']!.text
        .trim()
        .ifEmpty('Pendiente de completar');
    campos['materiales'] = _materialesDesconocidos
        ? 'Desconocido'
        : _controladores['materiales']!.text.trim();

    _actualizarCamposPersonas(campos, const ConfiguracionSeccionPersonas());
    campos['observaciones_adicionales'] =
        _controladores['observaciones_adicionales']!.text.trim();

    _guardarCampos(campos);
  }

  @override
  Widget build(BuildContext context) {
    if (!_esIncendioIndustrial) return _buildEdicionPersonas();

    final configuracion =
        ConfiguracionCamposAlerta.porCategoria['INCENDIO']!['Industrial']!;
    final opcionesInstalacion = configuracion
        .firstWhere((campo) => campo.id == 'instalacion')
        .opciones;
    final opcionesMagnitud = configuracion
        .firstWhere((campo) => campo.id == 'magnitud')
        .opciones;
    final opcionesPropagacion = configuracion
        .firstWhere((campo) => campo.id == 'propagacion')
        .opciones;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            BarraSuperiorSire(
              titulo: 'Editar emergencia · ${widget.reporte.referenciaVisible}',
              mostrarAtras: true,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Completa los datos pendientes del incendio.',
                            style: TextStyle(
                              color: ColoresApp.atenuado,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 18),
                          _bloqueCampoEditar(
                            _campoSeleccion(
                              id: 'instalacion',
                              etiqueta: 'Tipo de instalación industrial',
                              opciones: opcionesInstalacion,
                              espacioInferior: 0,
                            ),
                          ),
                          if (_selecciones['instalacion'] == 'Otro')
                            _bloqueCampoEditar(
                              _campoTexto(
                                id: 'instalacion_especificacion',
                                etiqueta: 'Especifique el tipo de instalación',
                                controlador:
                                    _controladores['instalacion_especificacion']!,
                                requerido: true,
                                espacioInferior: 0,
                              ),
                            ),
                          _bloqueCampoEditar(
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _campoTexto(
                                  id: 'materiales',
                                  etiqueta: '¿Qué se está quemando?',
                                  controlador: _controladores['materiales']!,
                                  requerido: !_materialesDesconocidos,
                                  habilitado: !_materialesDesconocidos,
                                  espacioInferior: 0,
                                ),
                                CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  value: _materialesDesconocidos,
                                  title: const Text('Dato desconocido'),
                                  onChanged: (valor) {
                                    setState(() {
                                      _materialesDesconocidos = valor ?? false;
                                      if (_materialesDesconocidos) {
                                        _controladores['materiales']!.text =
                                            'Desconocido';
                                      } else {
                                        _controladores['materiales']!.clear();
                                      }
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                          _bloqueCampoEditar(
                            _campoTexto(
                              id: 'area_proceso',
                              etiqueta: 'Área afectada',
                              controlador: _controladores['area_proceso']!,
                              espacioInferior: 0,
                            ),
                          ),
                          _bloqueCampoEditar(
                            _campoSeleccion(
                              id: 'magnitud',
                              etiqueta: 'Extensión del incendio',
                              opciones: opcionesMagnitud,
                              espacioInferior: 0,
                            ),
                          ),
                          _bloqueCampoEditar(
                            _campoSeleccion(
                              id: 'propagacion',
                              etiqueta: '¿El fuego se está propagando?',
                              opciones: opcionesPropagacion,
                              espacioInferior: 0,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _SeccionPersonasEditar(
                              respuestas: _respuestasPersonas,
                              cantidadAtrapadas:
                                  _controladores['cantidad_personas_atrapadas']!,
                              cantidadLesionadas:
                                  _controladores['cantidad_personas_lesionadas']!,
                              atrapadasDesconocida:
                                  _cantidadAtrapadasDesconocida,
                              lesionadasDesconocida:
                                  _cantidadLesionadasDesconocida,
                              alCambiarRespuesta: _cambiarRespuesta,
                              alCambiarDesconocida: _cambiarCantidadDesconocida,
                              validarCantidad: _validarCantidad,
                            ),
                          ),
                          _bloqueCampoEditar(
                            _campoTexto(
                              id: 'observaciones_adicionales',
                              etiqueta: 'Observaciones adicionales',
                              controlador:
                                  _controladores['observaciones_adicionales']!,
                              multilinea: true,
                              espacioInferior: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _guardar,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('GUARDAR CAMBIOS'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ColoresApp.azulMarino,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEdicionPersonas() {
    final configuracion = _configuracionPersonas!;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            BarraSuperiorSire(
              titulo: 'Editar emergencia · ${widget.reporte.referenciaVisible}',
              mostrarAtras: true,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Actualiza la información de personas atrapadas o lesionadas.',
                            style: TextStyle(
                              color: ColoresApp.atenuado,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 18),
                          _SeccionPersonasEditar(
                            mostrarAtrapadas: configuracion.mostrarAtrapadas,
                            mostrarLesionadas: configuracion.mostrarLesionadas,
                            respuestas: _respuestasPersonas,
                            cantidadAtrapadas:
                                _controladores['cantidad_personas_atrapadas']!,
                            cantidadLesionadas:
                                _controladores['cantidad_personas_lesionadas']!,
                            atrapadasDesconocida: _cantidadAtrapadasDesconocida,
                            lesionadasDesconocida:
                                _cantidadLesionadasDesconocida,
                            alCambiarRespuesta: _cambiarRespuesta,
                            alCambiarDesconocida: _cambiarCantidadDesconocida,
                            validarCantidad: _validarCantidad,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _guardar,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('GUARDAR CAMBIOS'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ColoresApp.azulMarino,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bloqueCampoEditar(Widget contenido) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: ColoresApp.bordeBloque, width: 1.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: contenido,
    );
  }

  Widget _campoSeleccion({
    required String id,
    required String etiqueta,
    required List<String> opciones,
    double espacioInferior = 14,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: espacioInferior),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _EtiquetaEditar(etiqueta),
          const SizedBox(height: 7),
          DropdownButtonFormField<String>(
            key: ValueKey(id),
            initialValue: _selecciones[id],
            decoration: _decoracion(),
            hint: const Text('Selecciona una opción'),
            items: opciones
                .map(
                  (opcion) =>
                      DropdownMenuItem(value: opcion, child: Text(opcion)),
                )
                .toList(),
            onChanged: (valor) => setState(() => _selecciones[id] = valor),
          ),
        ],
      ),
    );
  }

  Widget _campoTexto({
    required String id,
    required String etiqueta,
    required TextEditingController controlador,
    bool requerido = false,
    bool habilitado = true,
    bool multilinea = false,
    double espacioInferior = 14,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: espacioInferior),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _EtiquetaEditar(etiqueta),
          const SizedBox(height: 7),
          TextFormField(
            key: ValueKey(id),
            controller: controlador,
            enabled: habilitado,
            maxLines: multilinea ? 3 : 1,
            validator: requerido
                ? (valor) => valor == null || valor.trim().isEmpty
                      ? 'Completa este campo o marca dato desconocido.'
                      : null
                : null,
            decoration: _decoracion(),
          ),
        ],
      ),
    );
  }

  InputDecoration _decoracion() => InputDecoration(
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: ColoresApp.linea, width: 1.5),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: ColoresApp.azulMarino, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: ColoresApp.rojo, width: 1.5),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: ColoresApp.rojo, width: 1.5),
    ),
  );
}

class _SeccionPersonasEditar extends StatelessWidget {
  const _SeccionPersonasEditar({
    this.mostrarAtrapadas = true,
    this.mostrarLesionadas = true,
    required this.respuestas,
    required this.cantidadAtrapadas,
    required this.cantidadLesionadas,
    required this.atrapadasDesconocida,
    required this.lesionadasDesconocida,
    required this.alCambiarRespuesta,
    required this.alCambiarDesconocida,
    required this.validarCantidad,
  });

  final bool mostrarAtrapadas;
  final bool mostrarLesionadas;
  final Map<String, String?> respuestas;
  final TextEditingController cantidadAtrapadas;
  final TextEditingController cantidadLesionadas;
  final bool atrapadasDesconocida;
  final bool lesionadasDesconocida;
  final void Function(String id, String? valor) alCambiarRespuesta;
  final void Function(String id, bool desconocida) alCambiarDesconocida;
  final FormFieldValidator<String> validarCantidad;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mostrarAtrapadas)
          _persona(
            etiqueta: '¿Hay personas atrapadas?',
            etiquetaCantidad:
                'Número aproximado de personas atrapadas (opcional)',
            id: 'personas_atrapadas',
            respuesta: respuestas['personas_atrapadas'],
            controlador: cantidadAtrapadas,
            desconocida: atrapadasDesconocida,
          ),
        if (mostrarAtrapadas && mostrarLesionadas) const SizedBox(height: 14),
        if (mostrarLesionadas)
          _persona(
            etiqueta: '¿Hay personas lesionadas?',
            etiquetaCantidad:
                'Número aproximado de personas lesionadas (opcional)',
            id: 'personas_lesionadas',
            respuesta: respuestas['personas_lesionadas'],
            controlador: cantidadLesionadas,
            desconocida: lesionadasDesconocida,
          ),
      ],
    );
  }

  Widget _persona({
    required String etiqueta,
    required String etiquetaCantidad,
    required String id,
    required String? respuesta,
    required TextEditingController controlador,
    required bool desconocida,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: ColoresApp.bordeBloque, width: 1.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _EtiquetaEditar(etiqueta),
          const SizedBox(height: 7),
          DropdownButtonFormField<String>(
            key: ValueKey('$id:respuesta'),
            initialValue: respuesta,
            decoration: _decoracion(),
            hint: const Text('Selecciona una opción'),
            items: const ['Sí', 'No', 'Desconocido']
                .map(
                  (opcion) =>
                      DropdownMenuItem(value: opcion, child: Text(opcion)),
                )
                .toList(),
            onChanged: (valor) => alCambiarRespuesta(id, valor),
          ),
          if (respuesta == 'Sí') ...[
            const SizedBox(height: 8),
            _EtiquetaEditar(etiquetaCantidad),
            const SizedBox(height: 7),
            TextFormField(
              key: ValueKey('$id:cantidad'),
              controller: controlador,
              enabled: !desconocida,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: false,
                signed: false,
              ),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: validarCantidad,
              decoration: _decoracion(),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: desconocida,
              title: const Text('Cantidad desconocida'),
              onChanged: (valor) => alCambiarDesconocida(id, valor ?? false),
            ),
          ],
        ],
      ),
    );
  }
}

class _EtiquetaEditar extends StatelessWidget {
  const _EtiquetaEditar(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    style: const TextStyle(
      fontSize: 13.5,
      fontWeight: FontWeight.w600,
      color: ColoresApp.tinta,
    ),
  );
}

InputDecoration _decoracion() => InputDecoration(
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: ColoresApp.linea, width: 1.5),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: ColoresApp.azulMarino, width: 1.5),
  ),
  errorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: ColoresApp.rojo, width: 1.5),
  ),
  focusedErrorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: ColoresApp.rojo, width: 1.5),
  ),
);

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
