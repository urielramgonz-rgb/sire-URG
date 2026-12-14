import 'package:flutter/material.dart';

import '../tema/colores_app.dart';
import '../componentes/widgets_comunes.dart';
import '../componentes/widgets_formulario.dart';
import '../componentes/barra_superior.dart';
import '../datos/autenticacion.dart';
import '../datos/repositorio_guardia_temporal.dart';
import '../datos/repositorio_reportes.dart';
import '../modelos/enums.dart';
import '../modelos/reporte_servicio.dart';
import 'pantalla_nueva_alerta.dart';
import 'pantalla_guardia.dart';
import 'pantalla_sincronizacion.dart';
import 'pantalla_bitacora.dart';
import 'pantalla_administrar_personal.dart';
import 'pantalla_seguridad.dart';

/// S2 · Panel de servicios (Perfil Central / Radio-operador).
class PantallaPanelCentral extends StatelessWidget {
  const PantallaPanelCentral({super.key});

  void _abrir(BuildContext context, Widget pantalla) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => pantalla));
  }

  @override
  Widget build(BuildContext context) {
    final repositorio = ReportesRepositorio.instancia;
    final guardia = RepositorioGuardiaTemporal.instancia;
    return AnimatedBuilder(
      animation: Listenable.merge([repositorio, guardia]),
      builder: (context, _) {
        final reportes = repositorio.reportesParaCentral;
        final activos = reportes.where((reporte) => !reporte.cerrado).toList();
        final finalizados = reportes
            .where((reporte) => reporte.cerrado)
            .toList();
        final usuario = Autenticacion.instancia.usuarioActual;
        return Scaffold(
          backgroundColor: ColoresApp.fondo,
          body: SafeArea(
            child: Column(
              children: [
                BarraSuperiorSire(
                  titulo: 'Panel Central',
                  widgetFinal: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const ChipConexion(enLinea: true),
                      IconButton(
                        tooltip: 'Seguridad y sesión',
                        onPressed: () => _abrir(
                          context,
                          const PantallaSeguridad(sesionActiva: true),
                        ),
                        icon: const Icon(Icons.manage_accounts_outlined),
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text(
                        '${usuario?.nombre ?? 'Radio-operador'} · Central SMA',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: ColoresApp.tinta,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (usuario?.puedeAdministrarPersonal == true) ...[
                        Card(
                          color: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(
                              color: ColoresApp.linea,
                              width: 1.5,
                            ),
                          ),
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: ColoresApp.azulClaro,
                              child: Icon(
                                Icons.admin_panel_settings_outlined,
                                color: ColoresApp.azulMarino,
                              ),
                            ),
                            title: const Text(
                              'Administrar perfiles',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: const Text(
                              'Asignar funciones a cuentas de Campo',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _abrir(
                              context,
                              const PantallaAdministrarPersonal(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Card(
                        color: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(
                            color: ColoresApp.linea,
                            width: 1.5,
                          ),
                        ),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: ColoresApp.azulClaro,
                            child: Icon(
                              Icons.groups_outlined,
                              color: ColoresApp.azulMarino,
                            ),
                          ),
                          title: const Text(
                            'Administrar guardia',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${guardia.cantidadEnGuardia} personas en guardia',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _abrir(context, const PantallaGuardia()),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          EtiquetaSeccion('SERVICIOS ACTIVOS'),
                          ChipPanel(
                            texto: 'CENTRAL',
                            colorTexto: ColoresApp.azul,
                            colorFondo: ColoresApp.azulClaro,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (activos.isEmpty)
                        const Text(
                          'No hay servicios activos.',
                          style: TextStyle(color: ColoresApp.atenuado),
                        ),
                      for (final reporte in activos) ...[
                        if (reporte.folio == '0154')
                          _TarjetaServicioCentral(
                            reporte: reporte,
                            alAbrir: () => _abrir(
                              context,
                              PantallaBitacora(reporte: reporte),
                            ),
                          )
                        else
                          _FilaServicio(
                            punto: _colorEstado(reporte.estado),
                            titulo:
                                '${reporte.referenciaVisible} · ${reporte.subcategoria}',
                            subtitulo:
                                '${reporte.categoria} · ${reporte.unidadesTexto} · ${reporte.estado}',
                            colorSubtitulo: _colorEstado(reporte.estado),
                            alPresionar: () => _abrir(
                              context,
                              PantallaBitacora(reporte: reporte),
                            ),
                          ),
                        const SizedBox(height: 10),
                      ],
                      if (finalizados.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const EtiquetaSeccion('FINALIZADOS'),
                        const SizedBox(height: 12),
                        for (final reporte in finalizados) ...[
                          _FilaServicio(
                            punto: _colorEstado(reporte.estado),
                            titulo:
                                '${reporte.referenciaVisible} · ${reporte.subcategoria}',
                            subtitulo:
                                '${reporte.categoria} · ${reporte.unidadesTexto} · ${reporte.estado}',
                            colorSubtitulo: _colorEstado(reporte.estado),
                            alPresionar: () => _abrir(
                              context,
                              PantallaBitacora(reporte: reporte),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                      const SizedBox(height: 20),
                      _BotonNuevaAlerta(
                        alPresionar: () =>
                            _abrir(context, const PantallaNuevaAlerta()),
                      ),
                    ],
                  ),
                ),
                PestanasInferioresPanel(
                  etiquetaActiva: 'Servicios',
                  colorActivo: ColoresApp.azulMarino,
                  alSincronizar: () =>
                      _abrir(context, const PantallaSincronizacion()),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

Color _colorEstado(EstadoServicio estado) {
  switch (estado) {
    case EstadoServicio.enAtencion:
    case EstadoServicio.enEscena:
    case EstadoServicio.enTraslado:
      return ColoresApp.verde;
    case EstadoServicio.enCamino:
      return ColoresApp.azul;
    case EstadoServicio.finalizado:
      return ColoresApp.atenuado;
    case EstadoServicio.asignada:
      return ColoresApp.ambarOscuro;
  }
}

class _TarjetaServicioCentral extends StatelessWidget {
  const _TarjetaServicioCentral({required this.reporte, required this.alAbrir});

  final ReporteServicio reporte;
  final VoidCallback alAbrir;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: alAbrir,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: ColoresApp.azul, width: 2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${reporte.referenciaVisible} · ${reporte.subcategoria}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: ColoresApp.tinta,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, color: ColoresApp.atenuado),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${reporte.categoria} · ${reporte.unidadesTexto} · ${reporte.estado}',
              style: const TextStyle(fontSize: 14, color: ColoresApp.atenuado),
            ),
            const SizedBox(height: 6),
            const Text(
              'Ver bitácora',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: ColoresApp.azul,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilaServicio extends StatelessWidget {
  const _FilaServicio({
    required this.punto,
    required this.titulo,
    required this.subtitulo,
    required this.colorSubtitulo,
    required this.alPresionar,
  });

  final Color punto;
  final String titulo;
  final String subtitulo;
  final Color colorSubtitulo;
  final VoidCallback alPresionar;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: alPresionar,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: punto, shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: ColoresApp.tinta,
                    ),
                  ),
                  Text(
                    subtitulo,
                    style: TextStyle(fontSize: 13, color: colorSubtitulo),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BotonNuevaAlerta extends StatelessWidget {
  final VoidCallback alPresionar;

  const _BotonNuevaAlerta({required this.alPresionar});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: ColoresApp.azul,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(64),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: alPresionar,
      child: const Text(
        '+ NUEVA ALERTA',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );
  }
}
