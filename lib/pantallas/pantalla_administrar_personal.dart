import 'package:flutter/material.dart';

import '../componentes/barra_superior.dart';
import '../componentes/widgets_comunes.dart';
import '../datos/autenticacion.dart';
import '../modelos/funcion_operativa.dart';
import '../modelos/usuario.dart';
import '../tema/colores_app.dart';

class PantallaAdministrarPersonal extends StatelessWidget {
  const PantallaAdministrarPersonal({super.key});

  @override
  Widget build(BuildContext context) {
    final autenticacion = Autenticacion.instancia;
    return AnimatedBuilder(
      animation: autenticacion,
      builder: (context, _) {
        final administrador = autenticacion.usuarioActual;
        if (administrador?.puedeAdministrarPersonal != true) {
          return Scaffold(
            backgroundColor: ColoresApp.fondo,
            body: SafeArea(
              child: Column(
                children: [
                  const BarraSuperiorSire(
                    titulo: 'Administrar perfiles',
                    mostrarAtras: true,
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'Se requiere el rol de Administrador.',
                        style: TextStyle(color: ColoresApp.atenuado),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final cuentas = autenticacion.usuariosCampoRegistrados;
        return Scaffold(
          backgroundColor: ColoresApp.fondo,
          body: SafeArea(
            child: Column(
              children: [
                const BarraSuperiorSire(
                  titulo: 'Administrar perfiles',
                  mostrarAtras: true,
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const CajaInfo(
                        'Asigna a cada cuenta las funciones Bombero o '
                        'Maquinista. Puede tener ambas. Las otras funciones '
                        'se capturan manualmente en la tripulación del reporte.',
                        fondo: ColoresApp.azulClaro,
                        colorTexto: ColoresApp.azulMarino,
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'CUENTAS DE CAMPO',
                        style: TextStyle(
                          color: ColoresApp.atenuado,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (cuentas.isEmpty)
                        const Text(
                          'No hay cuentas de Campo registradas.',
                          style: TextStyle(color: ColoresApp.atenuado),
                        ),
                      for (final cuenta in cuentas) ...[
                        _TarjetaPerfilOperativo(
                          cuenta: cuenta,
                          alCambiarFuncion: (funcion, seleccionada) {
                            final funciones = Set.of(cuenta.funciones);
                            if (seleccionada) {
                              funciones.add(funcion);
                            } else {
                              funciones.remove(funcion);
                            }
                            final guardado =
                                autenticacion.asignarFuncionesOperativas(
                                  nombreUsuario: cuenta.nombreUsuario,
                                  funciones: funciones,
                                  administrador: administrador,
                                );
                            if (!guardado) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'No se pudieron actualizar las funciones.',
                                  ),
                                ),
                              );
                            }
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
}

class _TarjetaPerfilOperativo extends StatelessWidget {
  const _TarjetaPerfilOperativo({
    required this.cuenta,
    required this.alCambiarFuncion,
  });

  final Usuario cuenta;
  final void Function(FuncionOperativa funcion, bool seleccionada)
  alCambiarFuncion;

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
          Row(
            children: [
              Expanded(
                child: Text(
                  cuenta.nombre,
                  style: const TextStyle(
                    color: ColoresApp.tinta,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ChipPanel(
                texto: cuenta.activo ? 'ACTIVA' : 'INACTIVA',
                colorTexto: cuenta.activo
                    ? ColoresApp.verdeAzulado
                    : ColoresApp.atenuado,
                colorFondo: cuenta.activo
                    ? ColoresApp.verdeAzuladoClaro
                    : ColoresApp.fondo,
              ),
            ],
          ),
          Text(
            '@${cuenta.nombreUsuario}',
            style: const TextStyle(color: ColoresApp.atenuado, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            children: [
              for (final funcion in const [
                FuncionOperativa.bombero,
                FuncionOperativa.maquinista,
              ])
                FilterChip(
                  label: Text(funcion.etiqueta),
                  selected: cuenta.funciones.contains(funcion),
                  onSelected: (seleccionada) =>
                      alCambiarFuncion(funcion, seleccionada),
                ),
            ],
          ),
          if (cuenta.funciones.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'Sin función asignada: no aparecerá en la guardia ni podrá '
                'atender reportes.',
                style: TextStyle(color: ColoresApp.atenuado, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }
}
