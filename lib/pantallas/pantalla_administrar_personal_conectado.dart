import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../datos/acceso_supabase.dart';
import '../modelos/funcion_operativa.dart';
import '../modelos/usuario.dart';

const _funcionesOperativas = [
  FuncionOperativa.bombero,
  FuncionOperativa.maquinista,
];

class PantallaAdministrarPersonalConectado extends StatefulWidget {
  const PantallaAdministrarPersonalConectado({
    super.key,
    required this.acceso,
    required this.sesion,
  });

  final AccesoSupabase acceso;
  final SesionSupabase sesion;

  @override
  State<PantallaAdministrarPersonalConectado> createState() =>
      _PantallaAdministrarPersonalConectadoState();
}

class _PantallaAdministrarPersonalConectadoState
    extends State<PantallaAdministrarPersonalConectado> {
  late Future<List<CuentaOperativaSupabase>> _personal;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _personal = widget.acceso.listarPersonal(widget.sesion);
  }

  void _actualizar() {
    setState(() => _personal = widget.acceso.listarPersonal(widget.sesion));
  }

  Future<void> _alta() async {
    final creada = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogoNuevaCuenta(
        guardar: (usuario, nombre, pin, funcion) =>
            widget.acceso.crearCuentaOperativa(
              widget.sesion,
              usuario: usuario,
              nombreCompleto: nombre,
              pin: pin,
              funcion: funcion,
            ),
      ),
    );
    if (!mounted || creada != true) return;
    _mostrar('Cuenta creada.');
    _actualizar();
  }

  Future<void> _editarNombre(CuentaOperativaSupabase cuenta) async {
    var nombre = cuenta.nombreCompleto ?? '';
    final formulario = GlobalKey<FormState>();
    final nuevo = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nombre completo'),
        content: Form(
          key: formulario,
          child: TextFormField(
            initialValue: nombre,
            maxLength: 160,
            onChanged: (valor) => nombre = valor,
            validator: (valor) => valor == null || valor.trim().isEmpty
                ? 'Escribe el nombre completo.'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (formulario.currentState!.validate())
                Navigator.pop(context, nombre.trim());
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (!mounted || nuevo == null) return;
    setState(() => _ocupado = true);
    try {
      await widget.acceso.actualizarNombrePersonal(
        widget.sesion,
        cuenta,
        nuevo,
      );
      if (mounted) _actualizar();
    } catch (error) {
      if (mounted) _mostrar(_mensaje(error));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _asignarFuncion(CuentaOperativaSupabase cuenta) async {
    final funcion = await showDialog<FuncionOperativa>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Función operativa'),
        children: [
          for (final opcion in _funcionesOperativas)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, opcion),
              child: Text(opcion.etiqueta),
            ),
        ],
      ),
    );
    if (!mounted || funcion == null || funcion == cuenta.funcion) return;
    setState(() => _ocupado = true);
    try {
      await widget.acceso.asignarFuncionOperativa(
        widget.sesion,
        cuenta,
        funcion,
      );
      if (!mounted) return;
      _mostrar('Función actualizada.');
      _actualizar();
    } catch (error) {
      if (mounted) _mostrar(_mensaje(error));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _cambiarEstado(CuentaOperativaSupabase cuenta) async {
    final activa = !cuenta.activa;
    final accion = activa ? 'Reactivar' : 'Desactivar';
    final confirmada = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$accion cuenta'),
        content: Text(
          activa
              ? '${cuenta.usuario ?? 'Esta cuenta'} volverá a tener acceso a SIRE.'
              : '${cuenta.usuario ?? 'Esta cuenta'} perderá el acceso a SIRE.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(accion),
          ),
        ],
      ),
    );
    if (!mounted || confirmada != true) return;
    setState(() => _ocupado = true);
    try {
      await widget.acceso.cambiarEstadoCuenta(
        widget.sesion,
        cuenta,
        activa: activa,
      );
      if (!mounted) return;
      _mostrar(activa ? 'Cuenta reactivada.' : 'Cuenta desactivada.');
      _actualizar();
    } catch (error) {
      if (!mounted) return;
      _mostrar(_mensaje(error));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _mostrar(String mensaje) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensaje)));
  }

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Row(
              children: [
                Expanded(child: Text('Personal', style: estilo.headlineSmall)),
                IconButton(
                  tooltip: 'Actualizar personal',
                  onPressed: _ocupado ? null : _actualizar,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: _ocupado ? null : _alta,
                icon: const Icon(Icons.person_add_outlined),
                label: const Text('Nueva cuenta'),
              ),
            ),
            const SizedBox(height: 16),
            FutureBuilder(
              future: _personal,
              builder: (_, estado) {
                if (estado.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (estado.hasError) {
                  return Text(_mensaje(estado.error!));
                }
                final personal = estado.data!;
                if (personal.isEmpty) {
                  return const Text(
                    'Todavía no hay cuentas de Bombero o Maquinista.',
                  );
                }
                return Card(
                  child: Column(
                    children: [
                      for (final cuenta in personal)
                        ListTile(
                          title: Text(
                            cuenta.nombreCompleto ?? 'Nombre pendiente',
                          ),
                          subtitle: Text(
                            '${cuenta.usuario ?? 'Cuenta sin alias'} · ${cuenta.funcion?.etiqueta ?? 'Función sin asignar'}'
                            ' · ${cuenta.activa ? 'Activa' : 'Desactivada'}',
                          ),
                          trailing: PopupMenuButton<String>(
                            enabled: !_ocupado,
                            tooltip: 'Opciones de la cuenta',
                            onSelected: (opcion) => switch (opcion) {
                              'nombre' => _editarNombre(cuenta),
                              'funcion' => _asignarFuncion(cuenta),
                              _ => _cambiarEstado(cuenta),
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'nombre',
                                child: Text('Editar nombre'),
                              ),
                              const PopupMenuItem(
                                value: 'funcion',
                                child: Text('Cambiar función'),
                              ),
                              PopupMenuItem(
                                value: 'estado',
                                child: Text(
                                  cuenta.activa ? 'Desactivar' : 'Reactivar',
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

String _mensaje(Object error) => error is ErrorAccesoSupabase
    ? error.mensaje
    : 'No se pudo conectar con el servicio de administración.';

class _DialogoNuevaCuenta extends StatefulWidget {
  const _DialogoNuevaCuenta({required this.guardar});

  final Future<void> Function(
    String usuario,
    String nombre,
    String pin,
    FuncionOperativa funcion,
  )
  guardar;

  @override
  State<_DialogoNuevaCuenta> createState() => _DialogoNuevaCuentaState();
}

class _DialogoNuevaCuentaState extends State<_DialogoNuevaCuenta> {
  final _formulario = GlobalKey<FormState>();
  final _usuario = TextEditingController();
  final _nombre = TextEditingController();
  final _pin = TextEditingController();
  FuncionOperativa? _funcion;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _usuario.dispose();
    _nombre.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_guardando || !_formulario.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await widget.guardar(
        _usuario.text,
        _nombre.text.trim(),
        _pin.text,
        _funcion!,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = _mensaje(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_guardando,
    child: AlertDialog(
      title: const Text('Nueva cuenta'),
      content: Form(
        key: _formulario,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nombre,
                enabled: !_guardando,
                decoration: const InputDecoration(labelText: 'Nombre completo'),
                maxLength: 160,
                validator: (valor) => valor == null || valor.trim().isEmpty
                    ? 'Escribe el nombre completo.'
                    : null,
              ),
              TextFormField(
                controller: _usuario,
                enabled: !_guardando,
                decoration: const InputDecoration(
                  labelText: 'Nombre de usuario',
                ),
                autocorrect: false,
                maxLength: 20,
                validator: (valor) =>
                    RegExp(r'^[a-z0-9._-]{3,20}$')
                        .hasMatch(Usuario.normalizar(valor ?? ''))
                    ? null
                    : 'Usa de 3 a 20 letras, números, puntos o guiones.',
              ),
              DropdownButtonFormField<FuncionOperativa>(
                decoration: const InputDecoration(
                  labelText: 'Función operativa',
                ),
                items: [
                  for (final funcion in _funcionesOperativas)
                    DropdownMenuItem(
                      value: funcion,
                      child: Text(funcion.etiqueta),
                    ),
                ],
                onChanged: _guardando ? null : (funcion) => _funcion = funcion,
                validator: (funcion) =>
                    funcion == null ? 'Selecciona una función.' : null,
              ),
              TextFormField(
                controller: _pin,
                enabled: !_guardando,
                decoration: const InputDecoration(
                  labelText: 'PIN de 8 dígitos',
                ),
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: AccesoSupabase.longitudPin,
                validator: (valor) =>
                    valor?.length == AccesoSupabase.longitudPin
                    ? null
                    : 'Escribe 8 dígitos.',
              ),
              if (_error case final error?) Text(error),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Creando…' : 'Crear cuenta'),
        ),
      ],
    ),
  );
}
