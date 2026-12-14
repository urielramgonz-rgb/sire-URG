import 'package:flutter/material.dart';

import '../datos/guardar_pdf_nativo.dart'
    if (dart.library.js_interop) '../datos/guardar_pdf_web.dart';
import '../datos/pdf_unidad.dart';

Future<void> exportarPdfUnidad(
  BuildContext context,
  Map<String, String> datos,
) async {
  final formato = await showDialog<FormatoPdfUnidad>(
    context: context,
    builder: (dialogo) => SimpleDialog(
      title: const Text('Formato del PDF'),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.of(dialogo).pop(FormatoPdfUnidad.completo),
          child: const ListTile(
            leading: Icon(Icons.description_outlined),
            title: Text('Reporte completo'),
            subtitle: Text(
              'Para entregar, compartir o imprimir en papel blanco',
            ),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        SimpleDialogOption(
          onPressed: () =>
              Navigator.of(dialogo).pop(FormatoPdfUnidad.sobreimpresion),
          child: const ListTile(
            leading: Icon(Icons.print_outlined),
            title: Text('Sobreimpresión'),
            subtitle: Text('Para imprimir sobre la hoja preimpresa'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    ),
  );
  if (formato == null || !context.mounted) return;
  try {
    final pdf = PdfUnidad(datos, formato: formato);
    if (!await guardarPdf(pdf.nombre, pdf.bytes)) return;
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          formato == FormatoPdfUnidad.completo ? 'Reporte completo listo.' : 'PDF listo. Imprime las dos primeras páginas a tamaño real sobre la hoja preimpresa.',
        ),
      ),
    );
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No se pudo guardar el PDF de la unidad.')),
    );
  }
}
