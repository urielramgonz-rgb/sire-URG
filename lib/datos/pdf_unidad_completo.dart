part of 'pdf_unidad.dart';

Uint8List _generarCompleto(Map<String, String> datos) {
  final reporte = _ReporteCompleto(datos);
  reporte.seccion('Identificación del incidente', [
    [
      ('folio', 'Folio SIRE'),
      ('c4', 'Folio C4'),
      ('unidad', 'Unidad'),
      ('fecha', 'Fecha del reporte'),
    ],
    [('tipo', 'Tipo de servicio'), ('resultado', 'Resultado del servicio')],
  ], incluirVacios: true);
  reporte.seccion('Cronología de la unidad', [
    [
      ('reporte', 'Aviso'),
      ('salida', 'Salida'),
      ('escena', 'En escena'),
      ('disponible', 'Disponible'),
      ('regreso', 'En Central'),
    ],
  ], incluirVacios: true);
  reporte.seccion('Ubicación y solicitante', [
    [('ubicacion', 'Lugar de la emergencia'), ('reporta', 'Quién reporta')],
    [
      ('colonia', 'Colonia o comunidad'),
      ('municipio', 'Municipio y estado'),
      ('coordenadas', 'Coordenadas'),
    ],
    [('zona', 'Zona'), ('carretera', 'Carretera')],
    [
      ('telefono', 'Teléfono de contacto'),
      ('direccion', 'Dirección del solicitante'),
    ],
  ]);
  reporte.seccion('Tripulación y apoyos', [
    [('jefe', 'Jefe de servicio'), ('maquinista', 'Maquinista')],
    [
      ('personal', 'Personal de apoyo'),
      ('otras', 'Otras unidades que respondieron'),
    ],
    [('corporaciones', 'Corporaciones, unidades y personal de apoyo')],
  ]);
  reporte.seccion('Informe de campo', [
    [('hechos', 'Hechos y acciones realizadas')],
    [('cierre', 'Cierre del servicio y motivo, si corresponde')],
    [('prehospitalario', 'Resultado prehospitalario')],
    [
      ('afectados', 'Área afectada'),
      ('area', 'Área consumida'),
      ('causa', 'Causa probable'),
    ],
    [('personas', 'Datos de las personas afectadas')],
  ]);
  return reporte.terminar();
}

class _ReporteCompleto {
  _ReporteCompleto(this.datos) {
    _paginaNueva();
  }

  static const _margen = 42;
  static const _anchoPagina = 528;
  static const _fondo = '0.95 0.96 0.97';
  static const _azul = '0.10 0.19 0.28';
  static const _atenuado = '0.30 0.36 0.42';
  static const _rojo = '0.65 0.16 0.20';
  static const _limite = 730;

  final Map<String, String> datos;
  final _paginas = <StringBuffer>[];
  int _y = 0;

  StringBuffer get _pagina => _paginas.last;
  String _valor(String clave) => datos[clave]?.trim() ?? '';

  void _paginaNueva() {
    _paginas.add(StringBuffer());
    final primera = _paginas.length == 1;
    _rectangulo(42, 30, 20, 3, _rojo);
    _texto(
      _pagina,
      42,
      40,
      'BOMBEROS Y PARAMÉDICOS SMA  /  SIRE',
      tamano: 9,
      negrita: true,
      color: _atenuado,
    );
    _texto(
      _pagina,
      42,
      56,
      'Reporte de servicio por unidad',
      tamano: primera ? 27 : 18,
      negrita: true,
      color: _azul,
    );
    _y = primera ? 96 : 88;
  }

  void seccion(
    String titulo,
    List<List<(String, String)>> filas, {
    bool incluirVacios = false,
  }) {
    final visibles = [
      for (final fila in filas)
        [
          for (final (clave, etiqueta) in fila)
            if (incluirVacios || _valor(clave).isNotEmpty)
              (etiqueta, _valor(clave)),
        ],
    ].where((fila) => fila.isNotEmpty);
    if (visibles.isEmpty) return;
    for (final (indice, fila) in visibles.indexed) {
      final ancho = _anchoPagina ~/ fila.length;
      final campos = [
        for (final (etiqueta, valor) in fila)
          (
            _lineas(etiqueta, ancho - 22, tamano: 9),
            _lineas(valor.isEmpty ? 'Sin registro' : valor, ancho - 22),
          ),
      ];
      final altoEtiqueta =
          campos.map((c) => c.$1.length).reduce((a, b) => a > b ? a : b) * 11;
      final altoFijo = altoEtiqueta + 12;
      var restantes = campos
          .map((c) => c.$2.length)
          .reduce((a, b) => a > b ? a : b);
      var desde = 0;
      if (indice == 0) {
        if (_y + 21 + altoFijo + 13 > _limite) _paginaNueva();
        _encabezado(titulo);
      }
      while (restantes > 0) {
        if (_y + altoFijo + 13 > _limite) {
          _paginaNueva();
          _encabezado(titulo);
        }
        final capacidad = (_limite - _y - altoFijo) ~/ 13;
        final cantidad = restantes < capacidad ? restantes : capacidad;
        final altura = altoFijo + cantidad * 13;
        _rectangulo(_margen, _y, _anchoPagina, altura - 2, _fondo);
        for (final (i, (etiquetas, valores)) in campos.indexed) {
          if (desde >= valores.length) continue;
          final x = _margen + i * ancho + 11;
          for (final (j, texto) in etiquetas.indexed) {
            _texto(
              _pagina,
              x,
              _y + 5 + j * 11,
              texto,
              tamano: 9,
              negrita: true,
              color: _atenuado,
            );
          }
          for (final (j, texto) in valores.skip(desde).take(cantidad).indexed) {
            _texto(_pagina, x, _y + 6 + altoEtiqueta + j * 13, texto);
          }
        }
        _y += altura;
        desde += cantidad;
        restantes -= cantidad;
      }
    }
    _y += 10;
  }

  void _encabezado(String titulo) {
    _texto(_pagina, 42, _y, titulo, tamano: 13, negrita: true, color: _azul);
    _y += 21;
  }

  void _rectangulo(int x, int y, int ancho, int alto, String color) {
    _pagina.writeln('$color rg $x ${792 - y - alto} $ancho $alto re f');
  }

  Uint8List terminar() {
    final referencia = [
      if (_valor('folio').isNotEmpty) 'Folio SIRE ${_valor('folio')}',
      if (_valor('unidad').isNotEmpty) 'Unidad ${_valor('unidad')}',
    ].join('  /  ');
    for (final (i, pagina) in _paginas.indexed) {
      pagina.writeln('0.83 0.86 0.89 RG 0.5 w 42 45 m 570 45 l S');
      _texto(
        pagina,
        42,
        755,
        _lineas(referencia, 420, tamano: 8).first,
        tamano: 8,
        color: _atenuado,
      );
      _texto(
        pagina,
        505,
        755,
        'Página ${i + 1} de ${_paginas.length}',
        tamano: 8,
        color: _atenuado,
      );
    }
    return _escribirPdf(_paginas);
  }
}
