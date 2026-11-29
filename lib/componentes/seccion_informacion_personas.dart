import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tema/colores_app.dart';
import 'widgets_formulario.dart';

/// Sección reutilizable para capturar condiciones y cantidades de personas.
/// Cada bloque se puede habilitar por separado para adaptarlo a cada emergencia.
class SeccionInformacionPersonas extends StatelessWidget {
  const SeccionInformacionPersonas({
    super.key,
    required this.mostrarAtrapadas,
    required this.mostrarLesionadas,
    required this.respuestaAtrapadas,
    required this.respuestaLesionadas,
    required this.cantidadAtrapadas,
    required this.cantidadLesionadas,
    this.claveCantidadAtrapadas,
    this.claveCantidadLesionadas,
    this.focoCantidadAtrapadas,
    this.focoCantidadLesionadas,
    this.claveRespuestaAtrapadas,
    this.claveRespuestaLesionadas,
    this.anclaRespuestaAtrapadas,
    this.anclaRespuestaLesionadas,
    this.anclaCantidadAtrapadas,
    this.anclaCantidadLesionadas,
    required this.cantidadAtrapadasDesconocida,
    required this.cantidadLesionadasDesconocida,
    required this.alCambiarAtrapadas,
    required this.alCambiarLesionadas,
    required this.alCambiarDesconocidaAtrapadas,
    required this.alCambiarDesconocidaLesionadas,
    required this.validarCantidadAtrapadas,
    required this.validarCantidadLesionadas,
  });

  final bool mostrarAtrapadas;
  final bool mostrarLesionadas;
  final String? respuestaAtrapadas;
  final String? respuestaLesionadas;
  final TextEditingController cantidadAtrapadas;
  final TextEditingController cantidadLesionadas;
  final Key? claveCantidadAtrapadas;
  final Key? claveCantidadLesionadas;
  final FocusNode? focoCantidadAtrapadas;
  final FocusNode? focoCantidadLesionadas;
  final Key? claveRespuestaAtrapadas;
  final Key? claveRespuestaLesionadas;
  final GlobalKey? anclaRespuestaAtrapadas;
  final GlobalKey? anclaRespuestaLesionadas;
  final GlobalKey? anclaCantidadAtrapadas;
  final GlobalKey? anclaCantidadLesionadas;
  final bool cantidadAtrapadasDesconocida;
  final bool cantidadLesionadasDesconocida;
  final ValueChanged<String?> alCambiarAtrapadas;
  final ValueChanged<String?> alCambiarLesionadas;
  final ValueChanged<bool> alCambiarDesconocidaAtrapadas;
  final ValueChanged<bool> alCambiarDesconocidaLesionadas;
  final FormFieldValidator<String> validarCantidadAtrapadas;
  final FormFieldValidator<String> validarCantidadLesionadas;

  @override
  Widget build(BuildContext context) {
    if (!mostrarAtrapadas && !mostrarLesionadas) return const SizedBox.shrink();
    final bloques = <Widget>[
      if (mostrarAtrapadas)
        _BloquePersonas(
          etiqueta: '¿Hay personas atrapadas?',
          etiquetaCantidad: 'Número de personas atrapadas',
          respuesta: respuestaAtrapadas,
          controlador: cantidadAtrapadas,
          claveCantidad: claveCantidadAtrapadas,
          focoCantidad: focoCantidadAtrapadas,
          claveRespuesta: claveRespuestaAtrapadas,
          anclaRespuesta: anclaRespuestaAtrapadas,
          anclaCantidad: anclaCantidadAtrapadas,
          cantidadDesconocida: cantidadAtrapadasDesconocida,
          alCambiarRespuesta: alCambiarAtrapadas,
          alCambiarCantidadDesconocida: alCambiarDesconocidaAtrapadas,
          validador: validarCantidadAtrapadas,
        ),
      if (mostrarLesionadas)
        _BloquePersonas(
          etiqueta: '¿Hay personas lesionadas?',
          etiquetaCantidad: 'Número de personas lesionadas',
          respuesta: respuestaLesionadas,
          controlador: cantidadLesionadas,
          claveCantidad: claveCantidadLesionadas,
          focoCantidad: focoCantidadLesionadas,
          claveRespuesta: claveRespuestaLesionadas,
          anclaRespuesta: anclaRespuestaLesionadas,
          anclaCantidad: anclaCantidadLesionadas,
          cantidadDesconocida: cantidadLesionadasDesconocida,
          alCambiarRespuesta: alCambiarLesionadas,
          alCambiarCantidadDesconocida: alCambiarDesconocidaLesionadas,
          validador: validarCantidadLesionadas,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var indice = 0; indice < bloques.length; indice++)
          Padding(
            padding: EdgeInsets.only(
              bottom: indice == bloques.length - 1 ? 0 : 14,
            ),
            child: bloques[indice],
          ),
      ],
    );
  }
}

class _BloquePersonas extends StatelessWidget {
  const _BloquePersonas({
    required this.etiqueta,
    required this.etiquetaCantidad,
    required this.respuesta,
    required this.controlador,
    this.claveCantidad,
    this.focoCantidad,
    this.claveRespuesta,
    this.anclaRespuesta,
    this.anclaCantidad,
    required this.cantidadDesconocida,
    required this.alCambiarRespuesta,
    required this.alCambiarCantidadDesconocida,
    required this.validador,
  });

  final String etiqueta;
  final String etiquetaCantidad;
  final String? respuesta;
  final TextEditingController controlador;
  final Key? claveCantidad;
  final FocusNode? focoCantidad;
  final Key? claveRespuesta;
  final GlobalKey? anclaRespuesta;
  final GlobalKey? anclaCantidad;
  final bool cantidadDesconocida;
  final ValueChanged<String?> alCambiarRespuesta;
  final ValueChanged<bool> alCambiarCantidadDesconocida;
  final FormFieldValidator<String> validador;

  @override
  Widget build(BuildContext context) {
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
          EtiquetaCampo(etiqueta, color: ColoresApp.tinta),
          const SizedBox(height: 7),
          Padding(
            key: anclaRespuesta,
            padding: EdgeInsets.zero,
            child: DropdownButtonFormField<String>(
              key: claveRespuesta ?? ValueKey('$etiqueta:respuesta'),
              initialValue: respuesta,
              decoration: _decoracion(),
              hint: const Text('Selecciona una opción'),
              items: const ['Sí', 'No', 'Desconocido']
                  .map(
                    (opcion) =>
                        DropdownMenuItem(value: opcion, child: Text(opcion)),
                  )
                  .toList(),
              validator: (valor) =>
                  valor == null ? 'Selecciona una opción.' : null,
              onChanged: alCambiarRespuesta,
            ),
          ),
          if (respuesta == 'Sí') ...[
            const SizedBox(height: 10),
            EtiquetaCampo(etiquetaCantidad, color: ColoresApp.tinta),
            const SizedBox(height: 7),
            Padding(
              key: anclaCantidad,
              padding: EdgeInsets.zero,
              child: TextFormField(
                key: claveCantidad ?? ValueKey('$etiqueta:cantidad'),
                controller: controlador,
                focusNode: focoCantidad,
                enabled: !cantidadDesconocida,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: false,
                  signed: false,
                ),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: validador,
                decoration: _decoracion().copyWith(
                  filled: cantidadDesconocida,
                  fillColor: cantidadDesconocida ? Colors.white : null,
                  disabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                      color: ColoresApp.linea,
                      width: 1,
                    ),
                  ),
                ),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Cantidad desconocida'),
                value: cantidadDesconocida,
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (valor) {
                  if (valor != null) alCambiarCantidadDesconocida(valor);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _decoracion() {
    return InputDecoration(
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
}
