import 'package:flutter/material.dart';

import '../componentes/barra_superior.dart';
import '../componentes/widgets_comunes.dart';
import '../datos/autenticacion.dart';
import '../datos/repositorio_guardia_temporal.dart';
import '../modelos/usuario.dart';
import '../tema/colores_app.dart';

class PantallaGuardia extends StatefulWidget {
  const PantallaGuardia({super.key, this.directorio, this.operador});

  final RepositorioGuardiaTemporal? directorio;
  final Usuario? operador;

  @override
  State<PantallaGuardia> createState() => _PantallaGuardiaState();
}

class _PantallaGuardiaState extends State<PantallaGuardia> {
  RepositorioGuardiaTemporal get _directorio =>
      widget.directorio ?? RepositorioGuardiaTemporal.instancia;

  @override
  Widget build(BuildContext context) {
    final usuario = widget.operador ?? Autenticacion.instancia.usuarioActual;
    if (usuario?.puedeCrearServicios != true) {
      return Scaffold(
        backgroundColor: ColoresApp.fondo,
        body: SafeArea(
          child: Column(
            children: [
              const BarraSuperiorSire(
                titulo: 'Guardia del turno',
                mostrarAtras: true,
              ),
              const Expanded(
                child: Center(
                  child: Text(
                    'Solo Central puede administrar la guardia.',
                    style: TextStyle(color: ColoresApp.atenuado),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _directorio,
      builder: (context, _) {
        final perfiles = _directorio.perfiles;
        final enGuardia = _directorio.cantidadEnGuardia;
        return Scaffold(
          backgroundColor: ColoresApp.fondo,
          body: SafeArea(
            child: Column(
              children: [
                const BarraSuperiorSire(
                  titulo: 'Guardia del turno',
                  mostrarAtras: true,
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const CajaInfo(
                        'Las funciones vienen del perfil y solo '
                        'Administración puede cambiarlas. Central activa al '
                        'personal que está de guardia. La guardia se reinicia '
                        'al cerrar la app.',
                        fondo: ColoresApp.azulClaro,
                        colorTexto: ColoresApp.azulMarino,
                      ),
                      const SizedBox(height: 18),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          onPressed: enGuardia == 0
                              ? null
                              : () => _confirmarFinTurno(context),
                          icon: const Icon(Icons.logout),
                          label: const Text('Finalizar guardia'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'PERSONAL DE CAMPO',
                              style: TextStyle(
                                color: ColoresApp.atenuado,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                          ChipPanel(
                            texto: '$enGuardia EN GUARDIA',
                            colorTexto: ColoresApp.verdeAzulado,
                            colorFondo: ColoresApp.verdeAzuladoClaro,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (perfiles.isEmpty)
                        const Text(
                          'No hay cuentas activas con perfil de Bombero o '
                          'Maquinista.',
                          style: TextStyle(color: ColoresApp.atenuado),
                        ),
                      for (final perfil in perfiles) ...[
                        _TarjetaPerfilGuardia(
                          perfil: perfil,
                          alCambiarGuardia: (enGuardia) {
                            _directorio.cambiarEstadoGuardia(
                              perfil.id,
                              enGuardia,
                              usuario: usuario,
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmarFinTurno(BuildContext context) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('¿Finalizar la guardia?'),
        content: const Text(
          'Se quitará el estado de guardia a todo el personal activo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(contexto).pop(true),
            child: const Text('Finalizar'),
          ),
        ],
      ),
    );
    if (confirmar == true) {
      _directorio.finalizarTurno(
        usuario: widget.operador ?? Autenticacion.instancia.usuarioActual,
      );
    }
  }
}

class _TarjetaPerfilGuardia extends StatelessWidget {
  const _TarjetaPerfilGuardia({
    required this.perfil,
    required this.alCambiarGuardia,
  });

  final PerfilPersonalTemporal perfil;
  final ValueChanged<bool> alCambiarGuardia;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ColoresApp.linea, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            perfil.usuario.nombre,
            style: const TextStyle(
              color: ColoresApp.tinta,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '@${perfil.usuario.nombreUsuario}',
            style: const TextStyle(color: ColoresApp.atenuado, fontSize: 13),
          ),
          const SizedBox(height: 10),
          const Text(
            'Perfil',
            style: TextStyle(
              color: ColoresApp.azulMarino,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            children: perfil.funciones
                .map((funcion) => Chip(label: Text(funcion.etiqueta)))
                .toList(),
          ),
          const Divider(height: 18),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('En guardia'),
            subtitle: const Text('Disponible para recibir alertas.'),
            value: perfil.enGuardia,
            onChanged: alCambiarGuardia,
          ),
        ],
      ),
    );
  }
}
