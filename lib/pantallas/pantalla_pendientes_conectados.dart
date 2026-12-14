import 'package:flutter/material.dart';

import '../datos/seguimiento_local.dart';
import '../tema/colores_app.dart';

class PantallaPendientesConectados extends StatelessWidget {
  const PantallaPendientesConectados({super.key, required this.seguimiento});
  final SeguimientoLocal seguimiento;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sincronización')),
    body: AnimatedBuilder(
      animation: seguimiento,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            seguimiento.enLinea
                ? 'Última comunicación confirmada'
                : 'Sin comunicación confirmada',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (seguimiento.aviso != null) Text(seguimiento.aviso!),
          Text('${seguimiento.pendientes} cambios pendientes de confirmación.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => seguimiento.sincronizar(),
            icon: const Icon(Icons.sync),
            label: const Text('Sincronizar ahora'),
          ),
          const SizedBox(height: 16),
          for (final envio in seguimiento.envios) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${envio['parametros']['p_unidad']} · ${_titulo(envio)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      envio['error'] == null
                          ? 'Guardado en este dispositivo. Pendiente de enviar.'
                          : 'Necesita revisión: ${envio['error']}',
                      style: TextStyle(
                        color: envio['error'] == null
                            ? ColoresApp.atenuado
                            : ColoresApp.rojo,
                      ),
                    ),
                    if (envio['error'] != null)
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: () async {
                              try {
                                await seguimiento.reintentar(envio['id'] as String);
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('No se pudo preparar el reintento. El envío sigue guardado.')),
                                  );
                                }
                              }
                            },
                            child: const Text('Reintentar'),
                          ),
                          TextButton(
                            onPressed: () async {
                              final quitar = await showDialog<bool>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  title: const Text(
                                    'Retirar este envío pendiente',
                                  ),
                                  content: const Text(
                                    'No se enviará este cambio. El informe que guardaste como borrador '
                                    'seguirá en el dispositivo. Los datos del servidor no se modificarán.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(c, false),
                                      child: const Text('Volver'),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(c, true),
                                      child: const Text('Retirar envío'),
                                    ),
                                  ],
                                ),
                              );
                              if (quitar == true) {
                                try {
                                  await seguimiento.descartar(
                                    envio['id'] as String,
                                  );
                                } catch (_) {
                                  if (context.mounted)
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'No se pudo retirar el envío.',
                                        ),
                                      ),
                                    );
                                }
                              }
                            },
                            child: const Text('Retirar envío'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
  String _titulo(Map<String, dynamic> envio) =>
      envio['funcion'] == 'registrar_marca_unidad'
      ? 'Marca de tiempo ${envio['parametros']['p_orden']}'
      : switch (envio['parametros']['p_accion']) {
          'terminar' => 'Informe terminado por Campo',
          'validar' => 'Validación de Central',
          _ => 'Informe de Campo',
        };
}
