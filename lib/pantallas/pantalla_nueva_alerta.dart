import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../componentes/barra_superior.dart';
import '../componentes/widgets_comunes.dart';
import '../componentes/widgets_formulario.dart';
import '../componentes/seccion_informacion_personas.dart';
import '../datos/autenticacion.dart';
import '../datos/acceso_supabase.dart';
import '../datos/repositorio_guardia_temporal.dart';
import '../datos/repositorio_reportes.dart';
import '../modelos/configuracion_campos_alerta.dart';
import '../modelos/funcion_operativa.dart';
import '../modelos/reporte_servicio.dart';
import '../modelos/tripulacion_unidad.dart';
import '../modelos/usuario.dart';
import '../tema/colores_app.dart';
import 'pantalla_bitacora.dart';
import 'pantalla_guardia.dart';

part '../componentes/nueva_alerta/nueva_alerta_widgets.dart';
part '../componentes/nueva_alerta/nueva_alerta_pasos.dart';
part '../datos/nueva_alerta_datos.dart';

/// Formulario local para preparar una alerta desde la central.
/// La confirmación conserva el flujo existente hacia la bitácora; no realiza
/// una transmisión a las unidades.
class PantallaNuevaAlerta extends StatefulWidget {
  const PantallaNuevaAlerta({
    super.key,
    this.directorio,
    this.operador,
    this.registrar,
  });

  final RepositorioGuardiaTemporal? directorio;
  final Usuario? operador;
  final Future<String> Function(ReporteServicio)? registrar;

  @override
  State<PantallaNuevaAlerta> createState() => _PantallaNuevaAlertaState();
}

class _PantallaNuevaAlertaState extends State<PantallaNuevaAlerta> {
  static const _titulosPasos = [
    'Tipo de emergencia',
    'Detalles de la emergencia',
    'Ubicación',
    'Datos del reportante',
    'Unidades y tripulación',
    'Resumen y confirmación',
  ];

  final _formKey = GlobalKey<FormState>();
  RepositorioGuardiaTemporal get _directorioGuardia =>
      widget.directorio ?? RepositorioGuardiaTemporal.instancia;
  bool _registrando = false;
  final _scrollController = ScrollController();
  final Map<String, TextEditingController> _controladores = {};
  final Map<String, FocusNode> _focosCampos = {};
  final Map<Key, FocusNode> _focosPorClaveCampo = {};
  final Map<Key, GlobalKey> _anclasPorClaveCampo = {};
  final Map<String, String> _selecciones = {};
  final Map<String, Set<String>> _seleccionesMultiples = {};
  final Map<String, DateTime> _fechasHoras = {};
  final Map<IntegranteApoyo, GlobalKey> _clavesIntegrantesApoyo = {};
  final _claveTarjetasCategoria = GlobalKey();
  final _claveSubcategoria = GlobalKey();
  final _claveSolicitante = GlobalKey();
  final _claveUnidades = GlobalKey();
  final _claveConfirmacion = GlobalKey();
  bool _mostrarErrores = false;
  bool _confirmacionMarcada = false;
  int _pasoActual = 0;

  final Set<String> _unidadesSeleccionadas = {};
  final Map<String, TripulacionUnidad> _tripulacionesPorUnidad = {};
  String? _unidadActiva;

  String? _tipoSolicitante;
  String? _categoriaSeleccionada;
  String? _subcategoriaSeleccionada;

  TextEditingController _controlador(String id) {
    return _controladores.putIfAbsent(id, TextEditingController.new);
  }

  FocusNode _foco(String id) {
    return _focosCampos.putIfAbsent(id, FocusNode.new);
  }

  GlobalKey _anclaCampo(Key key) {
    return _anclasPorClaveCampo.putIfAbsent(key, GlobalKey.new);
  }

  String _valor(String id) => _controladores[id]?.text.trim() ?? '';

  String _textoAsentamiento() => [
    _selecciones['ubicacion:tipo_asentamiento']?.trim() ?? '',
    _valor('ubicacion:colonia'),
  ].where((parte) => parte.isNotEmpty).join(' ');

  @override
  void dispose() {
    for (final controlador in _controladores.values) {
      controlador.dispose();
    }
    for (final foco in _focosCampos.values) {
      foco.dispose();
    }
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_registrando,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              BarraSuperiorSire(
                titulo: 'Nueva alerta',
                mostrarAtras: !_registrando,
              ),
              _IndicadorProgreso(
                pasoActual: _pasoActual,
                titulos: _titulosPasos,
              ),
              Expanded(
                child: Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Form(
                          key: _formKey,
                          autovalidateMode: _mostrarErrores
                              ? AutovalidateMode.onUserInteraction
                              : AutovalidateMode.disabled,
                          child: _contenidoPaso(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _NavegacionPasos(
                puedeRetroceder: _pasoActual > 0 && !_registrando,
                esUltimoPaso: _pasoActual == _titulosPasos.length - 1,
                alRetroceder: _anterior,
                alContinuar: _avanzar,
              ),
            ],
          ),
        ),
      ),
    );
  }

  TripulacionUnidad _tripulacionDe(String unidad) {
    return _tripulacionesPorUnidad.putIfAbsent(unidad, TripulacionUnidad.new);
  }

  Future<void> _abrirConfiguracionGuardia() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PantallaGuardia(
          directorio: widget.directorio,
          operador: widget.operador,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  bool _asignadoEnOtraUnidad(String usuarioId, String unidadActual) {
    for (final unidad in _unidadesSeleccionadas) {
      if (unidad == unidadActual) continue;
      final tripulacion = _tripulacionesPorUnidad[unidad];
      if (tripulacion == null) continue;
      if (tripulacion.maquinistaUsuarioId == usuarioId ||
          tripulacion.jefeServicioUsuarioId == usuarioId ||
          tripulacion.personalApoyo.any(
            (integrante) => integrante.usuarioId == usuarioId,
          )) {
        return true;
      }
    }
    return false;
  }

  bool _tripulacionValida(String unidad) {
    final tripulacion = _tripulacionDe(unidad);
    final maquinistaId = tripulacion.maquinistaUsuarioId;
    final jefeId = tripulacion.jefeServicioUsuarioId;
    if (maquinistaId == null || jefeId == null) return false;

    final maquinista = _directorioGuardia.porId(maquinistaId);
    final jefe = _directorioGuardia.porId(jefeId);
    if (maquinista == null ||
        !maquinista.enGuardia ||
        !maquinista.funciones.contains(FuncionOperativa.maquinista) ||
        jefe == null ||
        !jefe.enGuardia ||
        (jefeId != maquinistaId &&
            !jefe.funciones.contains(FuncionOperativa.bombero)) ||
        _asignadoEnOtraUnidad(maquinistaId, unidad) ||
        _asignadoEnOtraUnidad(jefeId, unidad)) {
      return false;
    }

    final apoyosAsignados = <String>{};
    for (final integrante in tripulacion.personalApoyo) {
      if (!integrante.completo) return false;
      if (!integrante.usaCuenta) continue;

      final usuarioId = integrante.usuarioId;
      final perfil = usuarioId == null
          ? null
          : _directorioGuardia.porId(usuarioId);
      if (usuarioId == null ||
          integrante.funcion != FuncionOperativa.bombero ||
          perfil == null ||
          !perfil.enGuardia ||
          !perfil.funciones.contains(FuncionOperativa.bombero) ||
          usuarioId == maquinistaId ||
          usuarioId == jefeId ||
          !apoyosAsignados.add(usuarioId) ||
          _asignadoEnOtraUnidad(usuarioId, unidad)) {
        return false;
      }
    }
    return true;
  }

  Future<void> _cambiarSeleccionUnidad(String unidad) async {
    if (!_unidadesSeleccionadas.contains(unidad)) {
      setState(() {
        _unidadesSeleccionadas.add(unidad);
        _tripulacionDe(unidad);
        _unidadActiva = unidad;
      });
      return;
    }

    final tripulacion = _tripulacionesPorUnidad[unidad];
    if (tripulacion?.tieneDatos == true) {
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('¿Deseas deseleccionar $unidad?'),
          content: Text(
            'La unidad dejará de incluirse en esta alerta. Sus datos de tripulación se conservarán mientras el formulario siga abierto y estarán disponibles si vuelves a seleccionarla.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Deseleccionar'),
            ),
          ],
        ),
      );
      if (confirmar != true || !mounted) return;
    }

    setState(() {
      _unidadesSeleccionadas.remove(unidad);
      if (_unidadActiva == unidad) {
        final restantes = _unidadesDisponibles
            .where(_unidadesSeleccionadas.contains)
            .toList();
        _unidadActiva = restantes.isEmpty ? null : restantes.first;
      }
    });
  }

  Widget _formularioTripulacion(String unidad, TripulacionUnidad tripulacion) {
    final maquinistas = _directorioGuardia
        .conFuncionEnGuardia(FuncionOperativa.maquinista)
        .where((perfil) => !_asignadoEnOtraUnidad(perfil.id, unidad))
        .toList();
    final jefesServicio = _directorioGuardia
        .conFuncionEnGuardia(FuncionOperativa.bombero)
        .where((perfil) => !_asignadoEnOtraUnidad(perfil.id, unidad))
        .toList();
    final maquinistaAsignado = tripulacion.maquinistaUsuarioId;
    for (final perfil in maquinistas) {
      if (perfil.id == maquinistaAsignado &&
          !jefesServicio.any((jefe) => jefe.id == perfil.id)) {
        jefesServicio.add(perfil);
      }
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ColoresApp.linea, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _tituloSeccion(Icons.groups_outlined, 'Tripulación de $unidad'),
          _campoSeleccionPersonal(
            id: 'maquinista:$unidad',
            etiqueta: 'Maquinista',
            valor: tripulacion.maquinistaUsuarioId,
            opciones: maquinistas,
            textoSinOpciones: 'Sin maquinistas en guardia',
            alCambiar: (usuarioId) => setState(() {
              if (tripulacion.jefeServicioUsuarioId ==
                      tripulacion.maquinistaUsuarioId &&
                  usuarioId != tripulacion.maquinistaUsuarioId) {
                tripulacion.jefeServicioUsuarioId = null;
              }
              tripulacion.maquinistaUsuarioId = usuarioId;
            }),
          ),
          _campoSeleccionPersonal(
            id: 'jefe_servicio:$unidad',
            etiqueta: 'Jefe de servicio',
            valor: tripulacion.jefeServicioUsuarioId,
            opciones: jefesServicio,
            textoSinOpciones: 'Sin bomberos en guardia',
            alCambiar: (usuarioId) => setState(() {
              tripulacion.jefeServicioUsuarioId = usuarioId;
            }),
          ),
          for (
            var indice = 0;
            indice < tripulacion.personalApoyo.length;
            indice++
          )
            _campoIntegranteApoyo(
              unidad,
              indice,
              tripulacion.personalApoyo[indice],
              tripulacion,
            ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              OutlinedButton.icon(
                onPressed: () =>
                    _agregarPersonalApoyo(tripulacion, usaCuenta: true),
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Agregar Bombero con cuenta'),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    _agregarPersonalApoyo(tripulacion, usaCuenta: false),
                icon: const Icon(Icons.person_add_alt),
                label: const Text('Agregar otro personal'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _campoSeleccionPersonal({
    required String id,
    required String etiqueta,
    required String? valor,
    required List<PerfilPersonalTemporal> opciones,
    String textoSinOpciones = 'Sin personal de guardia disponible',
    required ValueChanged<String?> alCambiar,
  }) {
    final valorValido = opciones.any((perfil) => perfil.id == valor)
        ? valor
        : null;
    final clave = ValueKey('$id:${valorValido ?? 'sin-seleccion'}');
    return _campoConEtiqueta(
      etiqueta,
      DropdownButtonFormField<String>(
        key: clave,
        initialValue: valorValido,
        isExpanded: true,
        decoration: _decoracionCampo(),
        hint: Text(
          opciones.isEmpty ? textoSinOpciones : 'Selecciona una persona',
        ),
        validator: (seleccion) =>
            seleccion == null ? 'Selecciona una persona.' : null,
        items: opciones
            .map(
              (perfil) => DropdownMenuItem<String>(
                value: perfil.id,
                child: Text(perfil.usuario.nombre),
              ),
            )
            .toList(),
        onChanged: opciones.isEmpty ? null : alCambiar,
      ),
      requerido: true,
      claveAncla: _anclaCampo(clave),
    );
  }

  void _agregarPersonalApoyo(
    TripulacionUnidad tripulacion, {
    required bool usaCuenta,
  }) {
    final integrante = usaCuenta ? IntegranteApoyo.cuenta() : IntegranteApoyo();
    final clave = GlobalKey();
    _clavesIntegrantesApoyo[integrante] = clave;
    setState(() => tripulacion.personalApoyo.add(integrante));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final contexto = clave.currentContext;
      if (!mounted || contexto == null) return;
      unawaited(
        Scrollable.ensureVisible(
          contexto,
          alignment: 0.18,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  Widget _campoIntegranteApoyo(
    String unidad,
    int indice,
    IntegranteApoyo integrante,
    TripulacionUnidad tripulacion,
  ) {
    final clave = identityHashCode(integrante);
    final widgetDatos = integrante.usaCuenta
        ? _camposApoyoBombero(unidad, integrante, tripulacion, clave)
        : _camposApoyoManual(unidad, integrante, clave);
    return Container(
      key: _clavesIntegrantesApoyo.putIfAbsent(integrante, GlobalKey.new),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColoresApp.fondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColoresApp.linea),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Integrante ${indice + 1}',
                  style: const TextStyle(
                    color: ColoresApp.azulMarino,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Eliminar integrante',
                onPressed: () => setState(() {
                  tripulacion.personalApoyo.remove(integrante);
                  _clavesIntegrantesApoyo.remove(integrante);
                }),
                icon: const Icon(Icons.delete_outline),
                color: ColoresApp.rojo,
              ),
            ],
          ),
          ...widgetDatos,
        ],
      ),
    );
  }

  List<PerfilPersonalTemporal> _opcionesBomberosApoyo(
    String unidad,
    TripulacionUnidad tripulacion,
    IntegranteApoyo integrante,
  ) => _directorioGuardia.conFuncionEnGuardia(FuncionOperativa.bombero).where((
    perfil,
  ) {
    final enPuestoFijo =
        perfil.id == tripulacion.maquinistaUsuarioId ||
        perfil.id == tripulacion.jefeServicioUsuarioId;
    final repetido = tripulacion.personalApoyo.any(
      (otro) => otro != integrante && otro.usuarioId == perfil.id,
    );
    return !enPuestoFijo &&
        !repetido &&
        !_asignadoEnOtraUnidad(perfil.id, unidad);
  }).toList();

  List<Widget> _camposApoyoBombero(
    String unidad,
    IntegranteApoyo integrante,
    TripulacionUnidad tripulacion,
    int clave,
  ) => [
    _campoSeleccionPersonal(
      id: 'apoyo_persona:$unidad:$clave',
      etiqueta: 'Bombero',
      valor: integrante.usuarioId,
      opciones: _opcionesBomberosApoyo(unidad, tripulacion, integrante),
      textoSinOpciones: 'Sin Bomberos disponibles en guardia',
      alCambiar: (usuarioId) => setState(() {
        integrante.usuarioId = usuarioId;
        integrante.funcion = FuncionOperativa.bombero;
      }),
    ),
    const Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Text(
        'Función en esta unidad: Bombero',
        style: TextStyle(color: ColoresApp.atenuado, fontSize: 13),
      ),
    ),
  ];

  List<Widget> _camposApoyoManual(
    String unidad,
    IntegranteApoyo integrante,
    int clave,
  ) {
    const funcionesManuales = [
      FuncionOperativa.aspirante,
      FuncionOperativa.cadete,
      FuncionOperativa.radioperador,
      FuncionOperativa.combatienteForestal,
    ];
    final funcionValida = funcionesManuales.contains(integrante.funcion)
        ? integrante.funcion
        : null;
    final claveNombre = ValueKey('apoyo_nombre:$unidad:$clave');
    final claveFuncion = ValueKey(
      'apoyo_funcion:$unidad:$clave:$funcionValida',
    );
    return [
      _campoConEtiqueta(
        'Nombre del integrante',
        TextFormField(
          key: claveNombre,
          initialValue: integrante.nombreManual,
          decoration: _decoracionCampo(),
          textCapitalization: TextCapitalization.words,
          validator: _validarObligatorio(),
          onChanged: (nombre) => integrante.nombreManual = nombre,
        ),
        requerido: true,
        claveAncla: _anclaCampo(claveNombre),
      ),
      _campoConEtiqueta(
        'Función en esta unidad',
        DropdownButtonFormField<FuncionOperativa>(
          key: claveFuncion,
          initialValue: funcionValida,
          isExpanded: true,
          decoration: _decoracionCampo(),
          hint: const Text('Selecciona una función'),
          validator: (valor) =>
              valor == null ? 'Selecciona una función.' : null,
          items: funcionesManuales
              .map(
                (funcion) => DropdownMenuItem<FuncionOperativa>(
                  value: funcion,
                  child: Text(funcion.etiqueta),
                ),
              )
              .toList(),
          onChanged: (funcion) => setState(() {
            integrante.funcion = funcion;
          }),
        ),
        requerido: true,
        claveAncla: _anclaCampo(claveFuncion),
      ),
    ];
  }

  List<MapEntry<String, String>> _camposResumenSolicitante() {
    final campos = _tipoSolicitante == 'compañia_Gas'
        ? const [
            MapEntry('Nombre de la compañía', 'solicitante:gas_compania'),
            MapEntry('Nombre del operador', 'solicitante:gas_habla'),
            MapEntry('Nombre del reportante', 'solicitante:gas_reporto'),
            MapEntry('Teléfono del reportante', 'solicitante:gas_telefono'),
          ]
        : const [
            MapEntry('Nombre del reportante', 'solicitante:reportante_nombre'),
            MapEntry(
              'Teléfono del reportante',
              'solicitante:reportante_telefono',
            ),
          ];

    return campos
        .map(
          (campo) => MapEntry(
            campo.key,
            _valor(campo.value).ifEmpty('No especificado'),
          ),
        )
        .toList();
  }

  void _seleccionarCategoria(String categoria) {
    if (_categoriaSeleccionada == categoria) return;
    _limpiarDetallesEmergencia();
    setState(() {
      _categoriaSeleccionada = categoria;
      _subcategoriaSeleccionada = null;
      _mostrarErrores = false;
    });
  }

  void _seleccionarSubcategoria(String? subcategoria) {
    if (subcategoria == null || subcategoria == _subcategoriaSeleccionada) {
      return;
    }
    _limpiarDetallesEmergencia();
    setState(() {
      _subcategoriaSeleccionada = subcategoria;
      _mostrarErrores = false;
    });
  }

  void _limpiarDetallesEmergencia() {
    for (final entrada in _controladores.entries) {
      if (entrada.key.startsWith('detalle:')) {
        entrada.value.clear();
      }
    }
    _selecciones.removeWhere((id, _) => id.startsWith('detalle:'));
    _seleccionesMultiples.removeWhere((id, _) => id.startsWith('detalle:'));
    _fechasHoras.removeWhere((id, _) => id.startsWith('detalle:'));
  }

  String _idCampoEmergencia(String categoria, String subtipo, String id) {
    return 'detalle:$categoria:$subtipo:$id';
  }

  Map<String, String> _camposPersonasEmergencia(
    String categoria,
    String subtipo,
  ) {
    final configuracion = ConfiguracionSeccionPersonas.para(categoria, subtipo);
    if (configuracion == null) return const {};

    final campos = <String, String>{};
    for (final bloque in [
      if (configuracion.mostrarAtrapadas) 'personas_atrapadas',
      if (configuracion.mostrarLesionadas) 'personas_lesionadas',
    ]) {
      final id = _idCampoEmergencia(categoria, subtipo, bloque);
      final respuesta = _selecciones[id] ?? 'Desconocido';
      campos[bloque] = respuesta;
      if (respuesta != 'Sí') continue;

      final cantidadDesconocida =
          _selecciones['$id:cantidad_desconocida'] == 'Sí';
      campos['cantidad_$bloque'] = cantidadDesconocida
          ? 'Cantidad desconocida'
          : _valor('$id:cantidad').ifEmpty('Pendiente de completar');
      campos['cantidad_${bloque}_desconocida'] = cantidadDesconocida
          ? 'Sí'
          : 'No';
    }
    return campos;
  }

  List<MapEntry<String, String>> _resumenPersonasEmergencia(
    String categoria,
    String subtipo,
  ) {
    final configuracion = ConfiguracionSeccionPersonas.para(categoria, subtipo);
    if (configuracion == null) return const [];

    final detalles = <MapEntry<String, String>>[];
    for (final bloque in [
      if (configuracion.mostrarAtrapadas)
        (
          'personas_atrapadas',
          'Personas atrapadas',
          'Cantidad de personas atrapadas',
        ),
      if (configuracion.mostrarLesionadas)
        (
          'personas_lesionadas',
          'Personas lesionadas',
          'Cantidad de personas lesionadas',
        ),
    ]) {
      final id = _idCampoEmergencia(categoria, subtipo, bloque.$1);
      final respuesta = _selecciones[id] ?? 'Sin seleccionar';
      detalles.add(MapEntry(bloque.$2, respuesta));
      if (respuesta != 'Sí') continue;

      final desconocida = _selecciones['$id:cantidad_desconocida'] == 'Sí';
      final cantidad = _valor('$id:cantidad');
      detalles.add(
        MapEntry(
          bloque.$3,
          desconocida
              ? 'Cantidad desconocida'
              : cantidad.ifEmpty('Pendiente de completar'),
        ),
      );
    }
    return detalles;
  }

  Widget _construirCampoAlerta(
    CampoAlerta campo,
    String id, {
    Color? colorFondoCasilla,
    double espacioInferior = 14,
  }) {
    switch (campo.tipo) {
      case TipoCampoAlerta.textoCorto:
      case TipoCampoAlerta.textoLargo:
        final desconocido = _selecciones['$id:desconocido'] == 'Sí';
        final editor = _campoTexto(
          id: id,
          etiqueta: campo.etiqueta,
          requerido: campo.obligatorio,
          multilinea: campo.tipo == TipoCampoAlerta.textoLargo,
          habilitado: !desconocido,
          espacioInferior: campo.permiteDesconocido ? 0 : espacioInferior,
          validator: (valor) => _validarTexto(campo, valor),
        );
        if (!campo.permiteDesconocido) return editor;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: BloqueCampoConCasilla(
            contenido: editor,
            textoCasilla: 'Dato desconocido',
            seleccionado: desconocido,
            colorFondo: colorFondoCasilla,
            alCambiar: (valor) {
              setState(() {
                _selecciones['$id:desconocido'] = valor ? 'Sí' : 'No';
                if (valor) {
                  _controlador(id).text = 'Desconocido';
                } else {
                  _controlador(id).clear();
                }
              });
            },
          ),
        );
      case TipoCampoAlerta.seleccion:
        return _campoSeleccion(campo, id, espacioInferior: espacioInferior);
      case TipoCampoAlerta.cantidad:
        return _campoCantidad(campo, id);
      case TipoCampoAlerta.seleccionMultipleLibre:
        return _campoSeleccionMultipleLibre(campo, id);
      case TipoCampoAlerta.hora:
        return _campoTemporal(campo, id, soloHora: true);
      case TipoCampoAlerta.fechaYHora:
        return _campoTemporal(campo, id, soloHora: false);
    }
  }

  String? _validarTexto(CampoAlerta campo, String? valor) {
    if (!campo.obligatorio) return null;
    return valor == null || valor.trim().isEmpty
        ? 'Completa este campo.'
        : null;
  }

  Widget _campoSeleccion(
    CampoAlerta campo,
    String id, {
    double espacioInferior = 14,
  }) {
    return _campoDropdown(
      id: id,
      etiqueta: campo.etiqueta,
      opciones: campo.opciones,
      requerido: campo.obligatorio,
      espacioInferior: espacioInferior,
    );
  }

  Widget _campoDropdown({
    required String id,
    required String etiqueta,
    required List<String> opciones,
    required bool requerido,
    double espacioInferior = 14,
    FormFieldValidator<String>? validator,
    ValueChanged<String?>? alCambiar,
  }) {
    final clave = ValueKey(id);
    final ancla = _anclaCampo(clave);
    return _campoConEtiqueta(
      etiqueta,
      DropdownButtonFormField<String>(
        key: clave,
        initialValue: _selecciones[id],
        isExpanded: true,
        decoration: _decoracionCampo(),
        hint: const Text('Selecciona una opción'),
        validator:
            validator ??
            (valor) =>
                requerido && valor == null ? 'Selecciona una opción.' : null,
        items: opciones
            .map(
              (opcion) =>
                  DropdownMenuItem<String>(value: opcion, child: Text(opcion)),
            )
            .toList(),
        onChanged: (valor) {
          if (valor == null) return;
          setState(() => _selecciones[id] = valor);
          alCambiar?.call(valor);
        },
      ),
      requerido: requerido,
      claveAncla: ancla,
      espacioInferior: espacioInferior,
    );
  }

  Widget _campoCantidad(CampoAlerta campo, String id) {
    final formateador = TextInputFormatter.withFunction((anterior, nuevo) {
      final patron = campo.decimal
          ? RegExp(r'^\d*(\.\d*)?$')
          : RegExp(r'^\d*$');
      return patron.hasMatch(nuevo.text) ? nuevo : anterior;
    });
    final entrada = _campoTexto(
      id: id,
      etiqueta: campo.etiqueta,
      requerido: campo.obligatorio,
      teclado: TextInputType.numberWithOptions(decimal: campo.decimal),
      sufijo: campo.unidadFija,
      formateadores: [formateador],
      validator: (valor) => _validarCantidad(campo, id, valor),
    );

    if (campo.unidades == null) return entrada;
    final idUnidad = '$id:unidad';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        entrada,
        _campoDropdown(
          id: idUnidad,
          etiqueta: 'Unidad',
          opciones: campo.unidades!,
          requerido: _valor(id).isNotEmpty,
          validator: (valor) => _valor(id).isNotEmpty && valor == null
              ? 'Selecciona una opción.'
              : null,
        ),
      ],
    );
  }

  String? _validarCantidad(CampoAlerta campo, String id, String? valor) {
    final texto = valor?.trim() ?? '';
    if (texto.isEmpty) {
      return campo.obligatorio ? 'Completa este campo.' : null;
    }
    final cantidad = num.tryParse(texto);
    if (cantidad == null) return 'Ingresa un número válido.';
    if (cantidad < 0) return 'La cantidad no puede ser negativa.';
    if (campo.unidades != null && _selecciones['$id:unidad'] == null) {
      return 'Selecciona una opción.';
    }
    return null;
  }

  Widget _campoSeleccionMultipleLibre(CampoAlerta campo, String id) {
    final idEntrada = '$id:captura';
    final claveFormulario = ValueKey('$id:form');
    final ancla = _anclaCampo(claveFormulario);
    final focoEntrada = _foco(idEntrada);
    _focosPorClaveCampo[claveFormulario] = focoEntrada;
    return FormField<Set<String>>(
      key: claveFormulario,
      initialValue: Set<String>.of(_seleccionesMultiples[id] ?? const {}),
      validator: (valores) =>
          campo.obligatorio && (valores == null || valores.isEmpty)
          ? 'Completa este campo.'
          : null,
      builder: (estado) {
        final opcionesElegidas = _seleccionesMultiples[id] ?? <String>{};
        final controladorEntrada = _controlador(idEntrada);

        void agregarValor() {
          final texto = controladorEntrada.text.trim();
          if (texto.isEmpty) return;
          final elegidas = _seleccionesMultiples.putIfAbsent(
            id,
            () => <String>{},
          );
          elegidas.add(texto);
          controladorEntrada.clear();
          estado.didChange(Set<String>.of(elegidas));
        }

        return Padding(
          key: ancla,
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _etiquetaCampo(campo.etiqueta, requerido: campo.obligatorio),
              const SizedBox(height: 7),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controladorEntrada,
                      focusNode: focoEntrada,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => agregarValor(),
                      decoration: _decoracionCampo().copyWith(
                        errorText: estado.errorText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Agregar opción',
                    onPressed: agregarValor,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              if (opcionesElegidas.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: opcionesElegidas.map((opcion) {
                    return InputChip(
                      label: Text(opcion),
                      onDeleted: () {
                        opcionesElegidas.remove(opcion);
                        estado.didChange(Set<String>.of(opcionesElegidas));
                      },
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _campoTemporal(
    CampoAlerta campo,
    String id, {
    required bool soloHora,
  }) {
    final claveFormulario = ValueKey('$id:temporal');
    final ancla = _anclaCampo(claveFormulario);
    bool completo() => soloHora
        ? _fechasHoras.containsKey(id)
        : _fechasHoras.containsKey('$id:fecha') &&
              _fechasHoras.containsKey('$id:hora');

    return FormField<bool>(
      key: claveFormulario,
      validator: (_) =>
          campo.obligatorio && !completo() ? 'Completa este campo.' : null,
      builder: (estado) {
        final botonFecha = OutlinedButton.icon(
          onPressed: soloHora
              ? null
              : () async {
                  await _elegirFecha('$id:fecha');
                  if (mounted) estado.didChange(completo());
                },
          style: OutlinedButton.styleFrom(
            side: BorderSide(
              color: estado.errorText == null
                  ? ColoresApp.linea
                  : ColoresApp.rojo,
            ),
          ),
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          label: Text(
            soloHora
                ? 'Hora'
                : _fechasHoras.containsKey('$id:fecha')
                ? _formatearFecha(_fechasHoras['$id:fecha']!)
                : 'Elegir fecha',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        );
        final botonHora = OutlinedButton.icon(
          onPressed: () async {
            await _elegirHora(soloHora ? id : '$id:hora');
            if (mounted) estado.didChange(completo());
          },
          style: OutlinedButton.styleFrom(
            side: BorderSide(
              color: estado.errorText == null
                  ? ColoresApp.linea
                  : ColoresApp.rojo,
            ),
          ),
          icon: const Icon(Icons.access_time, size: 18),
          label: Text(
            soloHora
                ? _fechasHoras.containsKey(id)
                      ? _formatearHora(_fechasHoras[id]!)
                      : 'Elegir hora'
                : _fechasHoras.containsKey('$id:hora')
                ? _formatearHora(_fechasHoras['$id:hora']!)
                : 'Elegir hora',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        );

        return _campoConEtiqueta(
          campo.etiqueta,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (!soloHora) ...[
                    Expanded(child: botonFecha),
                    const SizedBox(width: 8),
                  ],
                  Expanded(child: botonHora),
                ],
              ),
              if (estado.errorText != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 12),
                  child: Text(
                    estado.errorText!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          requerido: campo.obligatorio,
          claveAncla: ancla,
        );
      },
    );
  }

  Future<void> _elegirFecha(String id) async {
    final hoy = DateTime.now();
    final fecha = await showDatePicker(
      context: context,
      initialDate: _fechasHoras[id] ?? hoy,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (fecha == null || !mounted) return;
    setState(() => _fechasHoras[id] = fecha);
  }

  Future<void> _elegirHora(String id) async {
    final actual = _fechasHoras[id];
    final hora = await showTimePicker(
      context: context,
      initialTime: actual == null
          ? TimeOfDay.now()
          : TimeOfDay.fromDateTime(actual),
    );
    if (hora == null || !mounted) return;
    setState(() {
      _fechasHoras[id] = DateTime(2000, 1, 1, hora.hour, hora.minute);
    });
  }

  String _valorCampo(CampoAlerta campo, String id) {
    switch (campo.tipo) {
      case TipoCampoAlerta.textoCorto:
      case TipoCampoAlerta.textoLargo:
        return _valor(id)
            .ifEmpty(campo.obligatorio ? 'Sin capturar' : 'No especificado');
      case TipoCampoAlerta.seleccion:
        return _selecciones[id] ??
            (campo.obligatorio ? 'Sin seleccionar' : 'No especificado');
      case TipoCampoAlerta.cantidad:
        final cantidad = _valor(id);
        if (cantidad.isEmpty) {
          return campo.obligatorio ? 'Sin capturar' : 'No especificado';
        }
        final unidad =
            campo.unidadFija ??
            (campo.unidades == null ? null : _selecciones['$id:unidad']);
        return unidad == null ? cantidad : '$cantidad $unidad';
      case TipoCampoAlerta.seleccionMultipleLibre:
        final valores = _seleccionesMultiples[id] ?? const <String>{};
        return valores.isEmpty
            ? campo.obligatorio
                  ? 'Sin capturar'
                  : 'No especificado'
            : valores.join(', ');
      case TipoCampoAlerta.hora:
        final hora = _fechasHoras[id];
        return hora == null
            ? campo.obligatorio
                  ? 'Sin capturar'
                  : 'No especificado'
            : _formatearHora(hora);
      case TipoCampoAlerta.fechaYHora:
        final fecha = _fechasHoras['$id:fecha'];
        final hora = _fechasHoras['$id:hora'];
        if (fecha == null && hora == null) {
          return campo.obligatorio ? 'Sin capturar' : 'No especificado';
        }
        return [
          if (fecha != null) _formatearFecha(fecha),
          if (hora != null) _formatearHora(hora),
        ].join(' · ');
    }
  }

  ReporteServicio _crearReporteDesdeFormulario() {
    final categoria = _categoriaSeleccionada!;
    final subcategoria = _subcategoriaSeleccionada!;
    final configuracion =
        ConfiguracionCamposAlerta.porCategoria[categoria]![subcategoria]!;
    final configuracionPersonas = ConfiguracionSeccionPersonas.para(
      categoria,
      subcategoria,
    );
    final camposFormulario = <String, String>{
      for (final campo in configuracion)
        if (!(configuracionPersonas?.camposReemplazados.contains(campo.id) ??
            false))
          campo.id: _valorCampo(
            campo,
            _idCampoEmergencia(categoria, subcategoria, campo.id),
          ),
    };
    camposFormulario.addAll(_camposPersonasEmergencia(categoria, subcategoria));
    if (categoria == 'INCENDIO' && subcategoria == 'Industrial') {
      String id(String campo) =>
          _idCampoEmergencia('INCENDIO', 'Industrial', campo);
      final instalacion = _selecciones[id('instalacion')];
      if (instalacion == 'Otro') {
        camposFormulario['instalacion_especificacion'] = _valor(
          id('instalacion_especificacion'),
        );
      }
      camposFormulario['observaciones_adicionales'] = _valor(
        id('observaciones_adicionales'),
      );
    }
    final detallesUbicacion = <String, String>{
      'Tipo de asentamiento':
          _selecciones['ubicacion:tipo_asentamiento'] ?? 'No especificado',
      'Nombre del asentamiento': _valor('ubicacion:colonia')
          .ifEmpty('No especificado'),
      'Calle': _valor('ubicacion:calle').ifEmpty('No especificado'),
      'Número': _valor('ubicacion:numero').ifEmpty('No especificado'),
      'Referencias adicionales': _valor('ubicacion:referencias')
          .ifEmpty('No especificado'),
    };
    final partesUbicacion = [
      detallesUbicacion['Calle']!,
      detallesUbicacion['Número']!,
      _textoAsentamiento().ifEmpty('No especificado'),
    ].where((parte) => parte != 'No especificado').toList();
    final datosSolicitante = {
      for (final entrada in _camposResumenSolicitante())
        entrada.key: entrada.value == 'Sin capturar'
            ? 'No especificado'
            : entrada.value,
    };
    final personal = <PersonalReporte>[];
    for (final unidad in _unidadesDisponibles.where(
      _unidadesSeleccionadas.contains,
    )) {
      final tripulacion = _tripulacionDe(unidad);
      final maquinistaId = tripulacion.maquinistaUsuarioId;
      final maquinista = maquinistaId == null
          ? null
          : _directorioGuardia.porId(maquinistaId);
      if (maquinista != null) {
        personal.add(
          PersonalReporte(
            usuarioId: maquinista.id,
            nombre: maquinista.usuario.nombre,
            funcion: 'Maquinista',
            unidad: unidad,
          ),
        );
      }
      final jefeId = tripulacion.jefeServicioUsuarioId;
      final jefe = jefeId == null ? null : _directorioGuardia.porId(jefeId);
      if (jefe != null) {
        personal.add(
          PersonalReporte(
            usuarioId: jefe.id,
            nombre: jefe.usuario.nombre,
            funcion: 'Jefe de servicio',
            unidad: unidad,
          ),
        );
      }
      for (final integrante in tripulacion.personalApoyo) {
        final funcion = integrante.funcion;
        if (funcion == null) continue;
        final perfil = integrante.usaCuenta && integrante.usuarioId != null
            ? _directorioGuardia.porId(integrante.usuarioId!)
            : null;
        final nombre = integrante.usaCuenta
            ? perfil?.usuario.nombre
            : integrante.nombreManual.trim();
        if (nombre == null || nombre.isEmpty) continue;
        personal.add(
          PersonalReporte(
            usuarioId: perfil?.id,
            esManual: !integrante.usaCuenta,
            nombre: nombre,
            funcion: funcion.etiqueta,
            unidad: unidad,
          ),
        );
      }
    }

    return ReporteServicio(
      id: ReportesRepositorio.instancia.crearId(),
      folio: '',
      categoria: categoria,
      subcategoria: subcategoria,
      camposFormulario: camposFormulario,
      ubicacion: partesUbicacion.isEmpty
          ? 'No especificado'
          : partesUbicacion.join(', '),
      detallesUbicacion: detallesUbicacion,
      solicitante:
          _etiquetasTipoSolicitante[_tipoSolicitante!] ?? _tipoSolicitante!,
      datosSolicitante: datosSolicitante,
      unidadesAsignadas: _unidadesDisponibles
          .where(_unidadesSeleccionadas.contains)
          .toList(),
      personal: personal,
      apoyoExterno: 'No especificado',
      cronologia: EventoCronologia.lineaInicial(DateTime.now()),
    );
  }

  String _formatearFecha(DateTime fecha) {
    final dia = fecha.day.toString().padLeft(2, '0');
    final mes = fecha.month.toString().padLeft(2, '0');
    return '$dia/$mes/${fecha.year}';
  }

  String _formatearHora(DateTime fecha) {
    final hora = fecha.hour.toString().padLeft(2, '0');
    final minuto = fecha.minute.toString().padLeft(2, '0');
    return '$hora:$minuto';
  }

  String? Function(String?) _validarObligatorio() {
    return (valor) =>
        valor == null || valor.trim().isEmpty ? 'Completa este campo.' : null;
  }

  String? _validarTelefono(String? valor, {required bool requerido}) {
    final texto = valor?.trim() ?? '';
    if (texto.isEmpty) return requerido ? 'Completa este campo.' : null;
    final digitos = texto.replaceAll(RegExp(r'\D'), '');
    return digitos.length >= 10 ? null : 'Ingresa un teléfono de 10 dígitos.';
  }

  bool _validarPasoActual() {
    switch (_pasoActual) {
      case 0:
        return _categoriaSeleccionada != null &&
            _subcategoriaSeleccionada != null;
      case 1:
        return _categoriaSeleccionada != null &&
            _subcategoriaSeleccionada != null;
      case 2:
        return true;
      case 3:
        return _tipoSolicitante != null;
      case 4:
        if (_unidadesSeleccionadas.isEmpty) return false;
        for (final unidad in _unidadesDisponibles) {
          if (!_unidadesSeleccionadas.contains(unidad)) continue;
          if (!_tripulacionValida(unidad)) return false;
        }
        return true;
      case 5:
        return _confirmacionMarcada;
      default:
        return false;
    }
  }

  BuildContext? _contextoErrorSinCampo() {
    switch (_pasoActual) {
      case 0:
        if (_categoriaSeleccionada == null) {
          return _claveTarjetasCategoria.currentContext;
        }
        if (_subcategoriaSeleccionada == null) {
          return _claveSubcategoria.currentContext;
        }
        return null;
      case 3:
        return _tipoSolicitante == null
            ? _claveSolicitante.currentContext
            : null;
      case 4:
        return _unidadesSeleccionadas.isEmpty
            ? _claveUnidades.currentContext
            : null;
      case 5:
        return !_confirmacionMarcada ? _claveConfirmacion.currentContext : null;
      default:
        return null;
    }
  }

  double _posicionVertical(BuildContext contexto) {
    final objeto = contexto.findRenderObject();
    if (objeto is RenderBox && objeto.hasSize) {
      return objeto.localToGlobal(Offset.zero).dy;
    }
    return double.infinity;
  }

  Future<void> _desplazarAlPrimerCampoInvalido(
    Set<FormFieldState<Object?>> camposInvalidos,
  ) async {
    final destinos = <({BuildContext contexto, FocusNode? foco})>[];
    for (final campo in camposInvalidos) {
      if (!campo.mounted) continue;
      final widgetCampo = campo.widget;
      final foco = _focosPorClaveCampo[widgetCampo.key];
      final contexto = _anclasPorClaveCampo[widgetCampo.key]?.currentContext;
      destinos.add((contexto: contexto ?? campo.context, foco: foco));
    }

    final contextoPersonalizado = _contextoErrorSinCampo();
    if (contextoPersonalizado != null && contextoPersonalizado.mounted) {
      destinos.add((contexto: contextoPersonalizado, foco: null));
    }
    if (destinos.isEmpty) return;

    destinos.sort(
      (a, b) =>
          _posicionVertical(a.contexto)
              .compareTo(_posicionVertical(b.contexto)),
    );
    final primerDestino = destinos.first;

    FocusManager.instance.primaryFocus?.unfocus();
    await Scrollable.ensureVisible(
      primerDestino.contexto,
      alignment: 0.16,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOutCubic,
    );
    if (mounted && primerDestino.contexto.mounted) {
      primerDestino.foco?.requestFocus();
    }
  }

  Future<void> _avanzar() async {
    if (_registrando) return;
    setState(() {
      _mostrarErrores = true;
      if (_pasoActual == 4 && _unidadesSeleccionadas.isNotEmpty) {
        for (final unidad in _unidadesDisponibles) {
          if (_unidadesSeleccionadas.contains(unidad) &&
              !_tripulacionValida(unidad)) {
            _unidadActiva = unidad;
            break;
          }
        }
      }
    });

    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;

    final camposInvalidos =
        _formKey.currentState?.validateGranularly() ??
        <FormFieldState<Object?>>{};
    if (camposInvalidos.isNotEmpty || !_validarPasoActual()) {
      await _desplazarAlPrimerCampoInvalido(camposInvalidos);
      return;
    }

    FocusScope.of(context).unfocus();
    if (_pasoActual == _titulosPasos.length - 1) {
      final repositorio = ReportesRepositorio.instancia;
      final reporte = _crearReporteDesdeFormulario();
      if (widget.registrar case final registrar?) {
        setState(() => _registrando = true);
        try {
          final folio = await registrar(reporte);
          if (!mounted) return;
          Navigator.of(context).pop(folio);
        } catch (error) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  error is ErrorAccesoSupabase
                      ? error.mensaje
                      : 'No se confirmó el registro. Reintenta el envío.',
                ),
              ),
            );
          }
        } finally {
          if (mounted) setState(() => _registrando = false);
        }
        return;
      }
      final usuario = Autenticacion.instancia.usuarioActual;
      if (usuario == null ||
          !repositorio.agregar(reporte, creadoPor: usuario)) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                usuario?.puedeCrearServicios == true
                    ? 'No se pudo registrar la alerta.'
                    : 'Solo Central puede registrar una alerta.',
              ),
            ),
          );
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              PantallaBitacora(reporte: repositorio.porId(reporte.id)!),
        ),
      );
      return;
    }

    setState(() {
      _pasoActual++;
      _mostrarErrores = false;
    });
    _irAlInicio();
  }

  void _anterior() {
    if (_pasoActual == 0 || _registrando) return;
    FocusScope.of(context).unfocus();
    setState(() {
      if (_pasoActual == _titulosPasos.length - 1) {
        _confirmacionMarcada = false;
      }
      _pasoActual--;
      _mostrarErrores = false;
    });
    _irAlInicio();
  }

  void _irAlInicio() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
    });
  }
}

extension _TextoNoVacio on String {
  String ifEmpty(String alternativa) => isEmpty ? alternativa : this;
}
