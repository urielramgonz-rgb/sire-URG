import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tema/colores_app.dart';

/// Título de sección en mayúsculas pequeñas (ej. "SERVICIOS ACTIVOS").
class EtiquetaSeccion extends StatelessWidget {
  final String texto;

  const EtiquetaSeccion(this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      texto,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: ColoresApp.atenuado,
        letterSpacing: .5,
      ),
    );
  }
}

/// Etiqueta que va arriba de un campo o grupo de opciones.
class EtiquetaCampo extends StatelessWidget {
  final String texto;
  final Color color;

  const EtiquetaCampo(
    this.texto, {
    super.key,
    this.color = ColoresApp.atenuado,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      texto,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color),
    );
  }
}

/// Campo de texto que acepta valor inicial o texto de ayuda. [etiqueta]
/// muestra una etiqueta azul al final.
class CampoTextoSire extends StatelessWidget {
  final Key? fieldKey;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final String? valorInicial;
  final String? hintText;
  final FocusNode? focusNode;
  final bool ocultarTexto;
  final bool habilitado;
  final String? etiqueta;
  final FormFieldValidator<String>? validator;
  final TextInputType keyboardType;
  final int maxLines;
  final List<TextInputFormatter>? inputFormatters;

  const CampoTextoSire({
    super.key,
    this.fieldKey,
    this.controller,
    this.onChanged,
    this.valorInicial,
    this.hintText,
    this.focusNode,
    this.ocultarTexto = false,
    this.habilitado = true,
    this.etiqueta,
    this.validator,
    this.keyboardType = TextInputType.text,
    this.maxLines = 1,
    this.inputFormatters,
  }) : assert(controller == null || valorInicial == null),
       assert(valorInicial == null || hintText == null);

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: fieldKey,
      controller: controller,
      focusNode: focusNode,
      initialValue: controller == null ? valorInicial : null,
      onChanged: onChanged,
      obscureText: ocultarTexto,
      enabled: habilitado,
      validator: validator,
      keyboardType: keyboardType,
      maxLines: maxLines,
      inputFormatters: inputFormatters,
      style: TextStyle(
        fontSize: 18,
        color: habilitado ? ColoresApp.tinta : Colors.black38,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        isDense: true,
        filled: !habilitado,
        fillColor: habilitado ? null : Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        suffix: etiqueta == null
            ? null
            : Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: ColoresApp.azulClaro,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  etiqueta!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: ColoresApp.azul,
                  ),
                ),
              ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ColoresApp.linea),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ColoresApp.linea, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ColoresApp.linea, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: ColoresApp.azulMarino,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ColoresApp.rojo, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ColoresApp.rojo, width: 1.5),
        ),
      ),
    );
  }
}

/// Agrupa visualmente un campo con la casilla que describe su estado.
class BloqueCampoConCasilla extends StatelessWidget {
  const BloqueCampoConCasilla({
    super.key,
    required this.contenido,
    required this.textoCasilla,
    required this.seleccionado,
    required this.alCambiar,
    this.colorFondo,
  });

  final Widget contenido;
  final String textoCasilla;
  final bool seleccionado;
  final ValueChanged<bool> alCambiar;
  final Color? colorFondo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      decoration: BoxDecoration(
        color: colorFondo ?? ColoresApp.fondo,
        border: Border.all(color: ColoresApp.bordeBloque, width: 1.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          contenido,
          Material(
            color: Colors.transparent,
            child: CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(textoCasilla),
              value: seleccionado,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (valor) {
                if (valor != null) alCambiar(valor);
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Opción tipo "chip" (seleccionada o no). Sólo visual.
class ChipOpcion extends StatelessWidget {
  final String etiqueta;
  final bool seleccionado;
  final Color colorSeleccionado;

  const ChipOpcion(
    this.etiqueta, {
    super.key,
    this.seleccionado = false,
    this.colorSeleccionado = ColoresApp.azulMarino,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
      decoration: BoxDecoration(
        color: seleccionado ? colorSeleccionado : Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: seleccionado ? colorSeleccionado : ColoresApp.linea,
          width: 2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (seleccionado)
            const Icon(Icons.check, size: 18, color: Colors.white),
          if (seleccionado) const SizedBox(width: 6),
          Text(
            etiqueta,
            style: TextStyle(
              fontSize: 16,
              fontWeight: seleccionado ? FontWeight.bold : FontWeight.normal,
              color: seleccionado ? Colors.white : ColoresApp.tinta,
            ),
          ),
        ],
      ),
    );
  }
}
