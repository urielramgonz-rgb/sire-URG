import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../componentes/exportar_pdf_unidad.dart';
import '../datos/acceso_supabase.dart';
import '../datos/datos_pdf_unidad.dart';
import '../datos/repositorio_guardia_temporal.dart';
import '../modelos/usuario.dart';
import 'pantalla_administrar_personal_conectado.dart';
import 'pantalla_login.dart';
import 'pantalla_guardia.dart';
import 'pantalla_nueva_alerta.dart';
import 'campo_conectado_widgets.dart';
import '../componentes/barra_superior.dart';
import '../componentes/widgets_comunes.dart';
import '../tema/colores_app.dart';
import '../datos/seguimiento_local.dart';
import '../datos/almacen_local.dart';
import 'pantalla_informe_conectado.dart';
import 'pantalla_pendientes_conectados.dart';

class PantallaPanelConectado extends StatefulWidget {
  const PantallaPanelConectado({
    super.key,
    required this.acceso,
    required this.sesion,
    this.almacen,
  });

  final AccesoSupabase acceso;
  final SesionSupabase sesion;
  final AlmacenLocal? almacen;

  @override
  State<PantallaPanelConectado> createState() => _PantallaPanelConectadoState();
}

class _PantallaPanelConectadoState extends State<PantallaPanelConectado>
    with WidgetsBindingObserver {
  final _incidentes = ValueNotifier<Future<List<Map<String, dynamic>>>>(
    Future.value([]),
  );
  StreamSubscription<void>? _cambios;
  Timer? _actualizacionPendiente;
  bool _consultando = false;
  bool _consultaPendiente = false;
  late final SeguimientoLocal _seguimiento;
  Timer? _reintentoLocal;
  static const _canalGuardia = MethodChannel('sire/guardia');
  bool _guardiaActiva = false;
  bool _cambiandoGuardia = false;

  Future<void> _cambiarGuardia() async {
    setState(() => _cambiandoGuardia = true);
    try {
      if (_guardiaActiva) {
        await _canalGuardia.invokeMethod<void>('detener');
        if (mounted) setState(() => _guardiaActiva = false);
      } else {
        final activa =
            await _canalGuardia.invokeMethod<bool>('iniciar') ?? false;
        if (!mounted) return;
        setState(() => _guardiaActiva = activa);
        if (!activa) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Habilita las notificaciones para activar la guardia.',
              ),
            ),
          );
        }
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo cambiar el modo de guardia.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _cambiandoGuardia = false);
    }
  }

  Future<void> _avisarAsignacion(String folio) async {
    try {
      await _canalGuardia.invokeMethod<void>('avisar', {'folio': folio});
    } on PlatformException catch (error) {
      debugPrint('Aviso de guardia: ${error.code}');
    }
  }

  Set<String>? _asignaciones;
  bool _cerrando = false;
  bool _cargandoGuardia = false;
  final _guardia = RepositorioGuardiaTemporal.conectado();

  Future<void> _abrirCentral({required bool nuevaAlerta}) async {
    if (_cargandoGuardia || widget.sesion.rol != RolUsuario.central) return;
    setState(() => _cargandoGuardia = true);
    try {
      final personal = await widget.acceso.listarPersonalCentral(widget.sesion);
      if (!mounted) return;
      _guardia.actualizarPersonalConectado([
        for (final cuenta in personal)
          if (cuenta.activa &&
              cuenta.funcion != null &&
              (cuenta.nombreCompleto?.trim().isNotEmpty ?? false))
            Usuario(
              nombreUsuario: cuenta.id,
              nombre: cuenta.nombreCompleto!,
              correoElectronico: '',
              telefono: '',
              rol: RolUsuario.campo,
              funciones: {cuenta.funcion!},
            ),
      ]);
      final operador = Usuario(
        nombreUsuario: widget.sesion.nombreUsuario,
        nombre: widget.sesion.nombreUsuario,
        correoElectronico: '',
        telefono: '',
        rol: RolUsuario.central,
      );
      if (nuevaAlerta) {
        final id = AccesoSupabase.nuevoIdIncidente();
        final folio = await Navigator.of(context).push<String>(
          MaterialPageRoute(
            builder: (_) => PantallaNuevaAlerta(
              directorio: _guardia,
              operador: operador,
              registrar: (reporte) async {
                final fila = await widget.acceso.registrarIncidente(
                  widget.sesion,
                  reporte,
                  idIncidente: id,
                );
                return fila['folio_sire'] as String;
              },
            ),
          ),
        );
        if (mounted && folio != null) {
          _actualizar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Incidente registrado: $folio')),
          );
        }
      } else {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) =>
                PantallaGuardia(directorio: _guardia, operador: operador),
          ),
        );
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ErrorAccesoSupabase
                  ? error.mensaje
                  : 'No se pudo cargar el personal.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _cargandoGuardia = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _actualizacionPendiente?.cancel();
    unawaited(_cambios?.cancel());
    _incidentes.dispose();
    _guardia.dispose();
    _reintentoLocal?.cancel();
    _seguimiento.removeListener(_cambioLocal);
    _seguimiento.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _seguimiento = SeguimientoLocal(
      widget.acceso,
      widget.sesion,
      almacen: widget.almacen,
    );
    _seguimiento.addListener(_cambioLocal);
    if (widget.sesion.rol != RolUsuario.administrador) {
      WidgetsBinding.instance.addObserver(this);
      unawaited(
        _seguimiento.iniciar().then((_) {
          if (!mounted) return;
          _actualizar();
          unawaited(_seguimiento.sincronizar());
        }),
      );
      _reintentoLocal = Timer.periodic(const Duration(seconds: 20), (_) {
        if (!_cerrando) unawaited(_seguimiento.sincronizar());
      });
      _cambios = widget.acceso.observarIncidentes(widget.sesion).listen((_) {
        _actualizacionPendiente?.cancel();
        _actualizacionPendiente = Timer(
          const Duration(milliseconds: 200),
          _actualizar,
        );
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _actualizar();
      unawaited(_seguimiento.sincronizar());
    }
  }

  void _cambioLocal() {
    if (!mounted || _cerrando) return;
    _incidentes.value = Future.value(_seguimiento.incidentes);
    setState(() {});
  }

  void _abrirPendientes() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PantallaPendientesConectados(seguimiento: _seguimiento),
    ),
  );

  Future<void> _salir() async {
    setState(() => _cerrando = true);
    _seguimiento.pausar();
    _reintentoLocal?.cancel();
    _actualizacionPendiente?.cancel();
    await _cambios?.cancel();
    try {
      if (_guardiaActiva) {
        await _canalGuardia.invokeMethod<void>('detener');
        _guardiaActiva = false;
      }
    } on PlatformException catch (error) {
      debugPrint('Cierre de guardia: ${error.code}');
    }
    try {
      await widget.acceso.cerrarSesion(widget.sesion);
    } catch (_) {
      // La salida del dispositivo funciona aunque se pierda la conexión.
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PantallaLogin(accesoSupabase: widget.acceso),
      ),
    );
  }

  void _actualizar() {
    if (!mounted || _cerrando || widget.sesion.rol == RolUsuario.administrador)
      return;
    if (_consultando) {
      _consultaPendiente = true;
      return;
    }
    _consultando = true;
    _incidentes.value = _seguimiento
        .actualizar()
        .then((filas) {
          if (mounted && !_cerrando) _mostrarAsignacionesNuevas(filas);
          return filas;
        })
        .whenComplete(() {
          _consultando = false;
          if (_consultaPendiente) {
            _consultaPendiente = false;
            if (mounted) scheduleMicrotask(_actualizar);
          }
        });
  }

  void _mostrarAsignacionesNuevas(List<Map<String, dynamic>> filas) {
    final id = widget.sesion.idUsuario;
    if (widget.sesion.rol != RolUsuario.campo || id == null) return;
    final nuevas = <String>{};
    final avisos = <Map<String, dynamic>>[];
    for (final incidente in filas) {
      final unidades = (incidente['incidente_unidades'] as List)
          .cast<Map<String, dynamic>>();
      for (final unidad in unidades) {
        if (unidad['jefe_id'] != id && unidad['maquinista_id'] != id) continue;
        final clave = "${incidente['id']}:${unidad['unidad']}";
        nuevas.add(clave);
        if (_asignaciones != null && !_asignaciones!.contains(clave)) {
          avisos.add(incidente);
        }
      }
    }
    _asignaciones = nuevas;
    if (avisos.isEmpty) return;
    if (_guardiaActiva &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      final folios = avisos
          .map((incidente) => incidente['folio_sire'] as String)
          .toSet();
      for (final folio in folios) {
        unawaited(_avisarAsignacion(folio));
      }
    }
    final incidente = avisos.first;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Nueva asignación: ${incidente['folio_sire']}'),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: 'Ver',
          onPressed: () => _abrirIncidente(incidente),
        ),
      ),
    );
  }

  void _abrirIncidente(Map<String, dynamic> incidente) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _FlujoIncidente(
          incidente: incidente,
          incidentes: _incidentes,
          sesion: widget.sesion,
          seguimiento: _seguimiento,
        ),
      ),
    );
  }

  Future<void> _capturarFolio(Map<String, dynamic> incidente) async {
    var folio = '';
    final clave = GlobalKey<FormState>();
    final valor = await showDialog<String>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Registrar folio C4'),
        content: Form(
          key: clave,
          child: TextFormField(
            decoration: const InputDecoration(labelText: 'Folio C4'),
            onChanged: (texto) => folio = texto.trim(),
            validator: (texto) => folio.isEmpty ? 'Escribe el folio C4.' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (clave.currentState!.validate()) Navigator.pop(dialogo, folio);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (valor == null || !mounted) return;
    try {
      await widget.acceso.registrarFolioC4(
        widget.sesion,
        incidente['id'] as String,
        valor,
      );
      if (mounted) _actualizar();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ErrorAccesoSupabase
                  ? error.mensaje
                  : 'No se confirmó el folio C4.',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rol = widget.sesion.rol;
    return Scaffold(
      backgroundColor: rol == RolUsuario.campo ? ColoresApp.fondo : null,
      bottomNavigationBar: rol == RolUsuario.campo
          ? SafeArea(
              top: false,
              child: PestanasInferioresPanel(
                etiquetaActiva: 'Mi Servicio',
                colorActivo: ColoresApp.verdeAzulado,
                alSincronizar: _abrirPendientes,
              ),
            )
          : null,
      appBar: AppBar(
        backgroundColor: rol == RolUsuario.campo ? ColoresApp.azulMarino : null,
        foregroundColor: rol == RolUsuario.campo ? Colors.white : null,
        title: Text(rol == RolUsuario.campo ? 'Mi Panel' : rol.etiqueta),
        actions: [
          if (rol == RolUsuario.central)
            IconButton(
              tooltip: 'Envíos pendientes',
              onPressed: _abrirPendientes,
              icon: Badge(
                isLabelVisible: _seguimiento.pendientes > 0,
                label: Text('${_seguimiento.pendientes}'),
                child: const Icon(Icons.sync),
              ),
            ),
          if (rol == RolUsuario.central)
            IconButton(
              tooltip: 'Guardia del turno',
              onPressed: _cargandoGuardia || _cerrando
                  ? null
                  : () => _abrirCentral(nuevaAlerta: false),
              icon: const Icon(Icons.groups_outlined),
            ),
          if (rol != RolUsuario.administrador)
            IconButton(
              tooltip: 'Actualizar incidentes',
              onPressed: _actualizar,
              icon: const Icon(Icons.refresh),
            ),
          if (rol == RolUsuario.campo &&
              !kIsWeb &&
              defaultTargetPlatform == TargetPlatform.android)
            IconButton(
              tooltip: _guardiaActiva
                  ? 'Desactivar guardia'
                  : 'Activar guardia',
              onPressed: _cambiandoGuardia || _cerrando
                  ? null
                  : _cambiarGuardia,
              icon: Icon(
                _guardiaActiva
                    ? Icons.notifications_active
                    : Icons.notifications_none,
              ),
            ),
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: _cerrando || _cambiandoGuardia ? null : _salir,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      floatingActionButton: rol == RolUsuario.central
          ? FloatingActionButton.extended(
              onPressed: _cargandoGuardia || _cerrando
                  ? null
                  : () => _abrirCentral(nuevaAlerta: true),
              icon: const Icon(Icons.add),
              label: const Text('Nueva alerta'),
            )
          : null,
      body: rol == RolUsuario.administrador
          ? PantallaAdministrarPersonalConectado(
              acceso: widget.acceso,
              sesion: widget.sesion,
            )
          : ValueListenableBuilder(
              valueListenable: _incidentes,
              builder: (context, futuro, _) => FutureBuilder(
                future: futuro,
                builder: (context, estado) {
                  if (estado.connectionState != ConnectionState.done &&
                      !estado.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (estado.hasError) {
                    final error = estado.error;
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          error is ErrorAccesoSupabase
                              ? error.mensaje
                              : 'No se pudo consultar Supabase.',
                        ),
                      ),
                    );
                  }
                  final incidentes = estado.data!;
                  if (rol == RolUsuario.campo) {
                    return CuerpoCampoConectado(
                      sesion: widget.sesion,
                      incidentes: incidentes,
                      alAbrir: _abrirIncidente,
                    );
                  }
                  if (incidentes.isEmpty) {
                    return const Center(
                      child: Text('No hay incidentes disponibles.'),
                    );
                  }
                  return ListView.builder(
                    itemCount: incidentes.length,
                    itemBuilder: (context, indice) {
                      final incidente = incidentes[indice];
                      final unidades = (incidente['incidente_unidades'] as List)
                          .cast<Map<String, dynamic>>();
                      final nombres = unidades
                          .map((unidad) => unidad['unidad'])
                          .join(', ');
                      final folioC4 = incidente['folio_c4'];
                      return ListTile(
                        title: Text(incidente['folio_sire'] as String),
                        subtitle: Text(
                          [
                            if (folioC4 != null) 'Folio C4 $folioC4',
                            if (nombres.isNotEmpty) nombres,
                          ].join(' · '),
                        ),
                        trailing: rol == RolUsuario.central && folioC4 == null
                            ? TextButton(
                                onPressed: () => _capturarFolio(incidente),
                                child: const Text('Registrar C4'),
                              )
                            : const Icon(Icons.chevron_right),
                        onTap: () => _abrirIncidente(incidente),
                      );
                    },
                  );
                },
              ),
            ),
    );
  }
}

class _FlujoIncidente extends StatefulWidget {
  const _FlujoIncidente({
    required this.incidente,
    required this.incidentes,
    required this.sesion,
    required this.seguimiento,
  });
  final Map<String, dynamic> incidente;
  final ValueNotifier<Future<List<Map<String, dynamic>>>> incidentes;
  final SesionSupabase sesion;
  final SeguimientoLocal seguimiento;

  @override
  State<_FlujoIncidente> createState() => _FlujoIncidenteState();
}

class _FlujoIncidenteState extends State<_FlujoIncidente> {
  int _pestana = 0;
  String? _unidad;
  bool _guardando = false;

  Future<void> _marcar(Map<String, dynamic> unidad, int orden) async {
    final momento = DateTime.now().toUtc();
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Registrar ${_etapas[orden - 1]}'),
        content: Text(
          'Se conservará la hora ${_formatearMarca(context, momento.toIso8601String())}, '
          'aunque el envío se complete después.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Registrar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    await _guardar(
      () => widget.seguimiento.encolar('registrar_marca_unidad', {
        'p_incidente_id': widget.incidente['id'],
        'p_unidad': unidad['unidad'],
        'p_orden': orden,
        'p_ocurrio_en': momento.toIso8601String(),
      }),
    );
  }

  Future<void> _guardar(Future<void> Function() accion) async {
    if (_guardando) return;
    setState(() => _guardando = true);
    try {
      await accion();
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cambio guardado en el dispositivo. Se enviará al servidor.',
            ),
          ),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ErrorAccesoSupabase
                  ? e.mensaje
                  : 'No se pudo guardar el cambio.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _validar(Map<String, dynamic> unidad) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Validar informe de la unidad'),
        content: const Text(
          'Confirma que revisaste el informe. Después de la validación no se podrá editar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Validar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    await _guardar(
      () => widget.seguimiento.encolar('aplicar_operacion_unidad', {
        'p_operacion_id': AccesoSupabase.nuevoIdIncidente(),
        'p_accion': 'validar',
        'p_incidente_id': widget.incidente['id'],
        'p_unidad': unidad['unidad'],
        'p_datos': {'revision': informeDeUnidad(unidad)['revision']},
      }),
    );
  }

  static const _etapas = [
    'Salida de Central',
    'Llegada a la escena',
    'Disponible',
    'Regreso a Central',
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: Column(
        children: [
          BarraSuperiorSire(
            titulo: 'Servicio ${widget.incidente['folio_sire']}',
            mostrarAtras: true,
          ),
          PestanasServicio(
            indiceActivo: _pestana,
            alSeleccionar: (indice) => setState(() => _pestana = indice),
          ),
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: widget.incidentes,
              builder: (context, futuro, _) => FutureBuilder(
                future: futuro,
                builder: (context, estado) {
                  final actual = estado.data
                      ?.where((fila) => fila['id'] == widget.incidente['id'])
                      .firstOrNull;
                  if (estado.hasData && actual == null) {
                    return const Center(
                      child: Text('El incidente ya no está disponible.'),
                    );
                  }
                  if (estado.hasError) {
                    return const Center(
                      child: Text('No se pudo actualizar el incidente.'),
                    );
                  }
                  final visible = actual ?? widget.incidente;
                  final unidades = unidadesDeIncidente(visible);
                  if (unidades.isEmpty) {
                    return const Center(
                      child: Text('Todavía no hay unidades visibles.'),
                    );
                  }
                  final unidad =
                      unidades
                          .where((u) => u['unidad'] == _unidad)
                          .firstOrNull ??
                      unidades
                          .where(
                            (u) => unidadAsignada(u, widget.sesion.idUsuario),
                          )
                          .firstOrNull ??
                      unidades.first;
                  final datos = datosPdfDeUnidadConectada(
                    visible,
                    unidad,
                    unidades,
                  );
                  final asignado = unidadAsignada(
                    unidad,
                    widget.sesion.idUsuario,
                  );
                  final marcas = {
                    for (final marca in unidad['marcas_unidad'] as List? ?? [])
                      marca['orden'] as int: marca['ocurrio_en'] as String,
                  };
                  final informe = informeDeUnidad(unidad);
                  final editable =
                      asignado &&
                      widget.sesion.rol == RolUsuario.campo &&
                      informe['validado_en'] == null &&
                      widget.seguimiento.disponible;
                  final siguiente = [
                    1,
                    2,
                    3,
                    4,
                  ].where((n) => !marcas.containsKey(n)).firstOrNull;
                  final pendientes = widget.seguimiento.tienePendientes(
                    visible['id'] as String,
                    unidad['unidad'] as String,
                  );
                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (estado.connectionState != ConnectionState.done)
                        const LinearProgressIndicator(),
                      if (!widget.seguimiento.enLinea || pendientes)
                        CajaInfo(
                          pendientes
                              ? 'Hay cambios guardados en este dispositivo pendientes de confirmación.'
                              : 'Sin actualización del servidor. Puedes guardar los registros en este dispositivo.',
                          fondo: ColoresApp.ambarClaro,
                          colorTexto: ColoresApp.ambarOscuro,
                        ),
                      if (widget.seguimiento.aviso != null)
                        Text(
                          widget.seguimiento.aviso!,
                          style: const TextStyle(color: ColoresApp.rojo),
                        ),
                      if (widget.sesion.rol == RolUsuario.campo)
                        const EtiquetaRol.campo()
                      else
                        const EtiquetaRol.central(),
                      const SizedBox(height: 16),
                      if (unidades.length > 1) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final opcion in unidades)
                              ChoiceChip(
                                label: Text('${opcion['unidad']}'),
                                selected: opcion['unidad'] == unidad['unidad'],
                                onSelected: (_) => setState(
                                  () => _unidad = opcion['unidad'] as String,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: ColoresApp.fondo,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              datos['tipo']!.isEmpty
                                  ? 'Servicio'
                                  : datos['tipo']!,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Unidad ${unidad['unidad']} · ${estadoInforme(unidad)}',
                            ),
                            const SizedBox(height: 8),
                            Text(
                              datos['ubicacion']!.isEmpty
                                  ? 'Ubicación pendiente'
                                  : datos['ubicacion']!,
                            ),
                            const SizedBox(height: 12),
                            Text('Jefe de servicio: ${_dato(datos, 'jefe')}'),
                            Text('Maquinista: ${_dato(datos, 'maquinista')}'),
                            const SizedBox(height: 8),
                            if (widget.sesion.rol == RolUsuario.campo)
                              Text(
                                asignado
                                    ? 'Asignado a esta unidad'
                                    : 'Observador · Solo consulta',
                                style: const TextStyle(
                                  color: ColoresApp.verdeAzulado,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_pestana == 0) ...[
                        if (editable && siguiente != null) ...[
                          BotonSire(
                            etiqueta:
                                'REGISTRAR ${_etapas[siguiente - 1].toUpperCase()}',
                            icono: Icons.touch_app_outlined,
                            alPresionar: _guardando
                                ? null
                                : () => _marcar(unidad, siguiente),
                          ),
                          const SizedBox(height: 16),
                        ],
                        for (var i = 0; i < _etapas.length; i++)
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: marcas[i + 1] != null
                                  ? ColoresApp.verdeClaro
                                  : ColoresApp.fondo,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  marcas[i + 1] != null
                                      ? Icons.check_circle
                                      : Icons.schedule,
                                  color: marcas[i + 1] != null
                                      ? ColoresApp.verde
                                      : ColoresApp.atenuado,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _etapas[i],
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _formatearMarca(context, marcas[i + 1]),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const CajaInfo(
                          'Los tiempos se registran en orden. La hora original se conserva al sincronizar.',
                          fondo: ColoresApp.azulClaro,
                          colorTexto: ColoresApp.azul,
                        ),
                      ] else ...[
                        if (editable) ...[
                          BotonSire(
                            etiqueta: 'CAPTURAR INFORME',
                            icono: Icons.edit_outlined,
                            alPresionar: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PantallaInformeConectado(
                                  seguimiento: widget.seguimiento,
                                  incidente: visible,
                                  unidad: unidad,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        ConsultaInformeConectado(datos: datos),
                        if (widget.sesion.rol == RolUsuario.central &&
                            informe['terminado_en'] != null &&
                            informe['validado_en'] == null)
                          BotonSire(
                            etiqueta: 'VALIDAR INFORME DE ESTA UNIDAD',
                            alPresionar: _guardando || pendientes
                                ? null
                                : () => _validar(unidad),
                          ),
                      ],
                      const SizedBox(height: 20),
                      BotonSire(
                        etiqueta: 'PDF DEL REPORTE',
                        icono: Icons.picture_as_pdf_outlined,
                        alPresionar: pendientes
                            ? null
                            : () => exportarPdfUnidad(context, datos),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    ),
  );

  String _dato(Map<String, String> datos, String clave) =>
      datos[clave]?.isNotEmpty == true ? datos[clave]! : 'Sin registrar';

  String _formatearMarca(BuildContext context, String? valor) {
    final hora = valor == null ? null : DateTime.tryParse(valor)?.toLocal();
    if (hora == null) return 'Pendiente';
    final fecha = MaterialLocalizations.of(context).formatCompactDate(hora);
    return '$fecha · ${TimeOfDay.fromDateTime(hora).format(context)}';
  }
}
