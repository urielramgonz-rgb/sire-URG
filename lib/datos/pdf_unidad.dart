import 'dart:convert';
import 'dart:typed_data';

part 'pdf_unidad_completo.dart';

typedef _Campo = (String clave, String etiqueta, int ancho);

enum FormatoPdfUnidad { completo, sobreimpresion }

class PdfUnidad {
  PdfUnidad(
    Map<String, String> datos, {
    FormatoPdfUnidad formato = FormatoPdfUnidad.sobreimpresion,
  }) : nombre = _nombre(datos, formato),
       bytes = formato == FormatoPdfUnidad.completo
           ? _generarCompleto(datos)
           : _generarSobreimpresion(datos);

  final String nombre;
  final Uint8List bytes;

  static String _nombre(Map<String, String> datos, FormatoPdfUnidad formato) {
    final referencia = [
      datos['folio'],
      datos['c4'],
    ].whereType<String>().where((valor) => valor.trim().isNotEmpty).firstOrNull;
    final partes = [
      formato == FormatoPdfUnidad.completo ? 'Reporte_completo' : 'Reporte',
      ?referencia,
      datos['unidad'] ?? '',
    ];
    final base = partes.join('_').replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return '$base.pdf';
  }

  static Uint8List _generarSobreimpresion(Map<String, String> datos) {
    final frente = _Cara(datos);
    frente.fila(90, 40, const [
      ('folio', 'Folio SIRE', 160),
      ('c4', 'Folio C4', 145),
      ('unidad', 'Unidad', 95),
      ('fecha', 'Fecha del reporte', 140),
    ]);
    frente.fila(162, 42, const [
      ('reporte', 'Hora del reporte', 108),
      ('salida', 'Salida de Central', 108),
      ('escena', 'Llegada a la escena', 108),
      ('disponible', 'Disponible', 108),
      ('regreso', 'Regreso a Central', 108),
    ]);
    frente.fila(236, 40, const [
      ('tipo', 'Tipo de servicio', 280),
      ('resultado', 'Resultado del servicio', 260),
    ]);
    frente.fila(276, 40, const [
      ('reporta', 'Quién reporta / medio', 300),
      ('telefono', 'Teléfono de contacto', 240),
    ]);
    frente.fila(316, 39, const [
      ('direccion', 'Dirección del solicitante', 540),
    ]);
    frente.fila(355, 50, const [
      ('ubicacion', 'Ubicación de la emergencia', 540),
    ]);
    frente.fila(405, 39, const [
      ('colonia', 'Colonia / comunidad', 175),
      ('municipio', 'Municipio / estado', 205),
      ('coordenadas', 'Coordenadas', 160),
    ]);
    frente.fila(444, 39, const [
      ('zona', 'Zona', 170),
      ('carretera', 'Carretera', 185),
      ('area', 'Área consumida', 185),
    ]);
    frente.fila(515, 40, const [
      ('jefe', 'Jefe de servicio', 270),
      ('maquinista', 'Maquinista', 270),
    ]);
    frente.fila(555, 40, const [
      ('personal', 'Personal de apoyo de la unidad', 540),
    ]);
    frente.fila(595, 49, const [
      ('corporaciones', 'Corporaciones de apoyo', 540),
    ]);
    frente.fila(644, 42, const [
      ('otras', 'Otras unidades que respondieron', 270),
      ('prehospitalario', 'Resultado prehospitalario', 270),
    ]);

    final reverso = _Cara(datos);
    reverso.fila(90, 37, const [
      ('folio', 'Folio SIRE', 190),
      ('c4', 'Folio C4', 190),
      ('unidad', 'Unidad', 160),
    ]);
    reverso.fila(158, 67, const [
      ('hechos', 'Descripción de los hechos y acciones realizadas', 540),
    ]);
    reverso.fila(225, 53, const [
      ('cierre', 'Cierre del servicio / motivo', 540),
    ]);
    reverso.fila(278, 54, const [
      ('afectados', 'Área y componentes afectados', 270),
      ('causa', 'Causa probable', 270),
    ]);
    reverso.fila(332, 42, const [
      ('personas', 'Datos de las personas afectadas', 540),
    ]);

    final anexos = _anexos(datos, {
      ...frente.excedentes,
      ...reverso.excedentes,
    });
    return _escribirPdf([frente.contenido, reverso.contenido, ...anexos]);
  }
}

class _Cara {
  _Cara(this.datos);

  final Map<String, String> datos;
  final contenido = StringBuffer();
  final excedentes = <String, String>{};

  void fila(int y, int alto, List<_Campo> campos) {
    var x = 36;
    for (final (clave, etiqueta, ancho) in campos) {
      final valor = datos[clave]?.trim() ?? '';
      final lineas = _lineas(valor, ancho - 16);
      final limite = 1 + (alto - 32) ~/ 13;
      if (lineas.length > limite) {
        excedentes[etiqueta] = valor;
        lineas[limite - 1] = '[Ver anexo]';
      }
      for (var i = 0; i < lineas.length && i < limite; i++) {
        _texto(contenido, x + 8, y + 19 + i * 13, lineas[i]);
      }
      x += ancho;
    }
  }
}

List<StringBuffer> _anexos(
  Map<String, String> datos,
  Map<String, String> campos,
) {
  final paginas = <StringBuffer>[];
  var y = 760;
  for (final campo in campos.entries) {
    final lineas = [campo.key, ..._lineas(campo.value, 524), ''];
    for (final linea in lineas) {
      if (y > 735) {
        final pagina = StringBuffer();
        paginas.add(pagina);
        _texto(pagina, 44, 38, 'Anexo de la hoja de servicio');
        final referencia = [
          datos['folio'],
          datos['c4'],
          datos['unidad'],
        ].whereType<String>().where((valor) => valor.isNotEmpty).join(' / ');
        y = 55;
        for (final parte in _lineas(referencia, 524).take(2)) {
          _texto(pagina, 44, y, parte);
          y += 13;
        }
        y += 16;
      }
      _texto(paginas.last, 44, y, linea);
      y += 13;
    }
  }
  return paginas;
}

List<String> _lineas(String texto, double limite, {int tamano = 10}) {
  final anchoMaximo = limite * 10 / tamano;
  final lineas = <String>[];
  for (final parrafo in _textoImprimible(texto).split('\n')) {
    final palabras = parrafo.trim().split(RegExp(r'\s+'));
    var linea = '';
    var ancho = 0.0;
    for (final palabra in palabras) {
      final anchoPalabra = _ancho(palabra);
      if (linea.isNotEmpty && ancho + 3 + anchoPalabra > anchoMaximo) {
        lineas.add(linea);
        linea = '';
        ancho = 0;
      }
      if (linea.isNotEmpty) {
        linea += ' ';
        ancho += 3;
      }
      for (final letra in palabra.split('')) {
        final medida = _ancho(letra);
        if (ancho + medida > anchoMaximo) {
          lineas.add(linea);
          linea = '';
          ancho = 0;
        }
        linea += letra;
        ancho += medida;
      }
    }
    lineas.add(linea);
  }
  return lineas;
}

// Cotas de ancho en puntos para Helvetica de 10 pt.
double _ancho(String texto) {
  var puntos = 0.0;
  for (final letra in texto.split('')) {
    puntos += switch (letra) {
      ' ' || 'i' || 'l' || 'í' || '.' || ',' || ':' || '!' || '|' => 3,
      'm' ||
      'w' ||
      'M' ||
      'W' ||
      '@' ||
      '%' ||
      'Æ' ||
      'æ' ||
      '¼' ||
      '½' ||
      '¾' => 10.2,
      _ => 7.9,
    };
  }
  return puntos;
}

// PDF usa WinAnsi para Helvetica. Los caracteres fuera de ese repertorio
// quedan representados por su código Unicode.
const _winAnsi = '€\u0000‚ƒ„…†‡ˆ‰Š‹Œ\u0000Ž\u0000\u0000‘’“”•–—˜™š›œ\u0000žŸ';

String _textoImprimible(String valor) =>
    valor.replaceAll('\r\n', '\n').replaceAll('\r', '\n').runes.map((codigo) {
      if (codigo == 9) return ' ';
      final letra = String.fromCharCode(codigo);
      if (codigo == 10 ||
          (codigo >= 32 && codigo <= 126) ||
          (codigo >= 160 && codigo <= 255) ||
          (codigo > 255 && _winAnsi.contains(letra))) {
        return letra;
      }
      return '[U+${codigo.toRadixString(16).toUpperCase()}]';
    }).join();

void _texto(
  StringBuffer buffer,
  int x,
  int y,
  String texto, {
  int tamano = 10,
  bool negrita = false,
  String color = '0.10 0.15 0.21',
}) {
  if (texto.isEmpty) return;
  final hex = _textoImprimible(texto).codeUnits.map((codigo) {
    final byte = codigo <= 255
        ? codigo
        : 128 + _winAnsi.indexOf(String.fromCharCode(codigo));
    return byte.toRadixString(16).padLeft(2, '0');
  }).join();
  buffer.writeln(
    'BT /${negrita ? 'F2' : 'F1'} $tamano Tf $color rg '
    '1 0 0 1 $x ${792 - y - tamano} Tm <$hex> Tj ET',
  );
}

Uint8List _escribirPdf(List<StringBuffer> paginas) {
  final objetos = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Count ${paginas.length} /Kids '
        '[${List.generate(paginas.length, (i) => '${5 + 2 * i} 0 R').join(' ')}] >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    for (var i = 0; i < paginas.length; i++) ...[
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
          '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents ${6 + 2 * i} 0 R >>',
      '<< /Length ${paginas[i].length} >>\nstream\n${paginas[i]}endstream',
    ],
  ];
  final salida = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (final (i, objeto) in objetos.indexed) {
    offsets.add(salida.length);
    salida.writeln('${i + 1} 0 obj\n$objeto\nendobj');
  }
  final inicioXref = salida.length;
  salida.writeln('xref\n0 ${objetos.length + 1}\n0000000000 65535 f ');
  for (final offset in offsets) {
    salida.writeln('${offset.toString().padLeft(10, '0')} 00000 n ');
  }
  salida.writeln(
    'trailer\n<< /Size ${objetos.length + 1} /Root 1 0 R >>\n'
    'startxref\n$inicioXref\n%%EOF',
  );
  return Uint8List.fromList(ascii.encode(salida.toString()));
}
