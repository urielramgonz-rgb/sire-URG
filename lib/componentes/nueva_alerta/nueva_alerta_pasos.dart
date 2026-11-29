part of '../../pantallas/pantalla_nueva_alerta.dart';

extension _PantallaNuevaAlertaPasos on _PantallaNuevaAlertaState {
  Widget _contenidoPaso() {
    switch (_pasoActual) {
      case 0:
        return _pasoTipoEmergencia();
      case 1:
        return _pasoDetalles();
      case 2:
        return _pasoReporteYUbicacion();
      case 3:
        return _pasoUnidadesYPrioridad();
      case 4:
        return _pasoResumen();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _pasoTipoEmergencia() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tituloSeccion(Icons.emergency_outlined, 'Tipo de emergencia'),
        const Text(
          'Selecciona una categoría y después el subtipo del servicio.',
          style: TextStyle(color: ColoresApp.atenuado, height: 1.4),
        ),
        const SizedBox(height: 18),
        const EtiquetaCampo('Categoría'),
        const SizedBox(height: 10),
        Padding(
          key: _claveTarjetasCategoria,
          padding: EdgeInsets.zero,
          child: Container(
            padding: _mostrarErrores && _categoriaSeleccionada == null
                ? const EdgeInsets.all(4)
                : EdgeInsets.zero,
            decoration: _mostrarErrores && _categoriaSeleccionada == null
                ? BoxDecoration(
                    border: Border.all(color: ColoresApp.rojo, width: 1.5),
                    borderRadius: BorderRadius.circular(14),
                  )
                : null,
            child: _construirTarjetasCategoria(),
          ),
        ),
        if (_mostrarErrores && _categoriaSeleccionada == null)
          _errorSeleccion('Selecciona una opción.'),
        const SizedBox(height: 18),
        _campoConEtiqueta('Subcategoría', _construirDropdownSubcategoria()),
        if (_mostrarErrores &&
            _categoriaSeleccionada != null &&
            _subcategoriaSeleccionada == null)
          _errorSeleccion('Selecciona una opción.'),
      ],
    );
  }

  Widget _pasoDetalles() {
    final categoria = _categoriaSeleccionada;
    final subtipo = _subcategoriaSeleccionada;
    if (categoria == null || subtipo == null) {
      return _aviso('Regresa al paso anterior y selecciona una emergencia.');
    }

    final campos =
        ConfiguracionCamposAlerta.porCategoria[categoria]?[subtipo] ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tituloSeccion(Icons.assignment_outlined, 'Detalles de la emergencia'),
        _ResumenEmergencia(categoria: categoria, subtipo: subtipo),
        const SizedBox(height: 16),
        for (final campo in campos) ...[
          categoria == 'INCENDIO' && subtipo == 'Industrial'
              ? _construirCampoIndustrial(campo)
              : _construirCampoAlerta(
                  campo,
                  _idCampoEmergencia(categoria, subtipo, campo.id),
                ),
          if (categoria == 'INCENDIO' &&
              subtipo == 'Industrial' &&
              campo.id == 'propagacion')
            _seccionPersonasIndustrial(),
        ],
        if (categoria == 'INCENDIO' && subtipo == 'Industrial')
          ..._seccionIndustrial(),
      ],
    );
  }

  Widget _construirCampoIndustrial(CampoAlerta campo) {
    final id = _idCampoEmergencia('INCENDIO', 'Industrial', campo.id);
    final especificacion = _idCampoEmergencia(
      'INCENDIO',
      'Industrial',
      'instalacion_especificacion',
    );
    final editor = campo.id == 'instalacion'
        ? _campoDropdown(
            id: id,
            etiqueta: campo.etiqueta,
            opciones: campo.opciones,
            requerido: campo.obligatorio,
            espacioInferior: 0,
            alCambiar: (valor) {
              if (valor != 'Otro') _limpiarValor(especificacion);
            },
          )
        : _construirCampoAlerta(
            campo,
            id,
            colorFondoCasilla: campo.id == 'materiales' ? Colors.white : null,
            espacioInferior: 0,
          );
    if (campo.id == 'materiales') return editor;
    if (campo.id != 'instalacion') return _bloqueCampoIndustrial(editor);
    return _bloqueCampoIndustrial(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          editor,
          if (_selecciones[id] == 'Otro')
            _campoTexto(
              id: especificacion,
              etiqueta: 'Especifique el tipo de instalación',
              requerido: true,
              espacioInferior: 0,
              validator: (valor) => valor == null || valor.trim().isEmpty
                  ? 'Completa este campo.'
                  : null,
            ),
        ],
      ),
    );
  }

  Widget _bloqueCampoIndustrial(Widget campo) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: ColoresApp.bordeBloque, width: 1.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: campo,
    );
  }

  Widget _seccionPersonasIndustrial() {
    final atrapadas = _idCampoEmergencia(
      'INCENDIO',
      'Industrial',
      'personas_atrapadas',
    );
    final lesionadas = _idCampoEmergencia(
      'INCENDIO',
      'Industrial',
      'personas_lesionadas',
    );
    final claveCantidadAtrapadas = ValueKey('$atrapadas:cantidad');
    final claveCantidadLesionadas = ValueKey('$lesionadas:cantidad');
    final claveRespuestaAtrapadas = ValueKey('$atrapadas:respuesta');
    final claveRespuestaLesionadas = ValueKey('$lesionadas:respuesta');
    final anclaCantidadAtrapadas = _anclaCampo(claveCantidadAtrapadas);
    final anclaCantidadLesionadas = _anclaCampo(claveCantidadLesionadas);
    final anclaRespuestaAtrapadas = _anclaCampo(claveRespuestaAtrapadas);
    final anclaRespuestaLesionadas = _anclaCampo(claveRespuestaLesionadas);
    _focosPorClaveCampo[claveCantidadAtrapadas] = _foco('$atrapadas:cantidad');
    _focosPorClaveCampo[claveCantidadLesionadas] = _foco(
      '$lesionadas:cantidad',
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SeccionInformacionPersonas(
        mostrarAtrapadas: true,
        mostrarLesionadas: true,
        respuestaAtrapadas: _selecciones[atrapadas],
        respuestaLesionadas: _selecciones[lesionadas],
        cantidadAtrapadas: _controlador('$atrapadas:cantidad'),
        cantidadLesionadas: _controlador('$lesionadas:cantidad'),
        claveCantidadAtrapadas: claveCantidadAtrapadas,
        claveCantidadLesionadas: claveCantidadLesionadas,
        claveRespuestaAtrapadas: claveRespuestaAtrapadas,
        claveRespuestaLesionadas: claveRespuestaLesionadas,
        anclaCantidadAtrapadas: anclaCantidadAtrapadas,
        anclaCantidadLesionadas: anclaCantidadLesionadas,
        anclaRespuestaAtrapadas: anclaRespuestaAtrapadas,
        anclaRespuestaLesionadas: anclaRespuestaLesionadas,
        focoCantidadAtrapadas: _foco('$atrapadas:cantidad'),
        focoCantidadLesionadas: _foco('$lesionadas:cantidad'),
        cantidadAtrapadasDesconocida:
            _selecciones['$atrapadas:cantidad_desconocida'] == 'Sí',
        cantidadLesionadasDesconocida:
            _selecciones['$lesionadas:cantidad_desconocida'] == 'Sí',
        alCambiarAtrapadas: (valor) =>
            _cambiarRespuestaPersonas(atrapadas, valor),
        alCambiarLesionadas: (valor) =>
            _cambiarRespuestaPersonas(lesionadas, valor),
        alCambiarDesconocidaAtrapadas: (valor) =>
            _cambiarCantidadDesconocida(atrapadas, valor),
        alCambiarDesconocidaLesionadas: (valor) =>
            _cambiarCantidadDesconocida(lesionadas, valor),
        validarCantidadAtrapadas: (valor) =>
            _validarCantidadPersonas(valor, '$atrapadas:cantidad_desconocida'),
        validarCantidadLesionadas: (valor) =>
            _validarCantidadPersonas(valor, '$lesionadas:cantidad_desconocida'),
      ),
    );
  }

  List<Widget> _seccionIndustrial() {
    final observaciones = _idCampoEmergencia(
      'INCENDIO',
      'Industrial',
      'observaciones_adicionales',
    );
    return [
      _bloqueCampoIndustrial(
        _campoTexto(
          id: observaciones,
          etiqueta: 'Observaciones adicionales',
          multilinea: true,
          espacioInferior: 0,
        ),
      ),
    ];
  }

  // ignore: invalid_use_of_protected_member
  void _cambiarRespuestaPersonas(String id, String? valor) {
    // ignore: invalid_use_of_protected_member
    setState(() {
      if (valor == null) return;
      _selecciones[id] = valor;
      if (valor != 'Sí') {
        _limpiarValor('$id:cantidad');
        _selecciones.remove('$id:cantidad_desconocida');
      }
    });
  }

  // ignore: invalid_use_of_protected_member
  void _cambiarCantidadDesconocida(String id, bool desconocida) {
    // ignore: invalid_use_of_protected_member
    setState(() {
      _selecciones['$id:cantidad_desconocida'] = desconocida ? 'Sí' : 'No';
      _controlador('$id:cantidad').text = desconocida ? 'Desconocido' : '';
    });
  }

  String? _validarCantidadPersonas(String? valor, String idDesconocida) {
    if (_selecciones[idDesconocida.replaceFirst(':cantidad_desconocida', '')] !=
        'Sí') {
      return null;
    }
    if (_selecciones[idDesconocida] == 'Sí') return null;
    final texto = valor?.trim() ?? '';
    if (texto.isEmpty) return null;
    final cantidad = int.tryParse(texto);
    if (cantidad == null || cantidad <= 0) {
      return 'Ingresa un número.';
    }
    return null;
  }

  void _limpiarValor(String id) {
    _controladores[id]?.clear();
    _selecciones.remove('$id:desconocido');
  }

  Widget _pasoReporteYUbicacion() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tituloSeccion(Icons.person_outline, 'Folio y datos del reporte'),
        _bloqueReporte(
          _campoTexto(
            id: 'general:folio',
            etiqueta: 'Folio C4',
            espacioInferior: 0,
            validator: _validarFolio,
          ),
        ),
        _bloqueReporte(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _campoConEtiqueta(
                '¿Quién reporta?',
                _construirDropdownSolicitante(),
                espacioInferior: 0,
              ),
              if (_mostrarErrores && _tipoSolicitante == null)
                _errorSeleccion('Selecciona una opción.'),
              if (_tipoSolicitante != null) const SizedBox(height: 10),
              KeyedSubtree(
                key: ValueKey('solicitante_$_tipoSolicitante'),
                child: _construirCamposSolicitante(),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Divider(
            height: 1,
            thickness: 1.25,
            color: ColoresApp.bordeBloque,
          ),
        ),
        _tituloSeccion(
          Icons.location_on_outlined,
          'Ubicación de la emergencia',
        ),
        _bloqueReporte(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _campoTexto(
                id: 'ubicacion:colonia',
                etiqueta: 'Colonia',
                requerido: true,
                validator: _validarObligatorio(),
              ),
              _campoTexto(
                id: 'ubicacion:calle',
                etiqueta: 'Calle',
                requerido: true,
                validator: _validarObligatorio(),
              ),
              _campoTexto(
                id: 'ubicacion:numero',
                etiqueta: 'Número (exterior/interior)',
                teclado: TextInputType.streetAddress,
                espacioInferior: 0,
              ),
            ],
          ),
        ),
        _campoTexto(
          id: 'ubicacion:referencias',
          etiqueta: 'Datos adicionales',
          multilinea: true,
        ),
      ],
    );
  }

  Widget _bloqueReporte(Widget contenido) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: ColoresApp.bordeBloque, width: 1.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: contenido,
    );
  }

  Widget _construirCamposSolicitante() {
    switch (_tipoSolicitante) {
      case 'c4':
        return Column(
          children: [
            _campoTexto(
              id: 'solicitante:c4_nombre',
              etiqueta: 'Nombre del reportante',
            ),
            _campoTexto(
              id: 'solicitante:c4_telefono',
              etiqueta: 'Teléfono del reportante',
              teclado: TextInputType.phone,
              espacioInferior: 0,
              validator: (valor) => _validarTelefono(valor, requerido: false),
            ),
          ],
        );
      case 'elemento_BYP':
        return Column(
          children: [
            _campoTexto(
              id: 'solicitante:byp_nombre',
              etiqueta: 'Nombre completo',
              requerido: true,
              validator: _validarObligatorio(),
            ),
            _campoTexto(
              id: 'solicitante:byp_telefono',
              etiqueta: 'Teléfono',
              teclado: TextInputType.phone,
              requerido: true,
              espacioInferior: 0,
              validator: (valor) => _validarTelefono(valor, requerido: true),
            ),
          ],
        );
      case 'persona':
        return Column(
          children: [
            _campoTexto(
              id: 'solicitante:civil_nombre',
              etiqueta: 'Nombre del reportante',
              requerido: true,
              validator: _validarObligatorio(),
            ),
            _campoTexto(
              id: 'solicitante:civil_telefono',
              etiqueta: 'Teléfono del reportante',
              teclado: TextInputType.phone,
              requerido: true,
              espacioInferior: 0,
              validator: (valor) => _validarTelefono(valor, requerido: true),
            ),
          ],
        );
      case 'compañia_Gas':
        return Column(
          children: [
            _campoTexto(
              id: 'solicitante:gas_compania',
              etiqueta: 'Nombre de la compañía',
            ),
            _campoTexto(
              id: 'solicitante:gas_habla',
              etiqueta: 'Nombre del operador',
            ),
            _campoTexto(
              id: 'solicitante:gas_reporto',
              etiqueta: 'Nombre del reportante',
            ),
            _campoTexto(
              id: 'solicitante:gas_telefono',
              etiqueta: 'Teléfono del reportante',
              teclado: TextInputType.phone,
              espacioInferior: 0,
              validator: (valor) => _validarTelefono(valor, requerido: false),
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _pasoUnidadesYPrioridad() {
    final unidadActiva = _unidadActiva;
    final tripulacionActiva = unidadActiva == null
        ? null
        : _tripulacionDe(unidadActiva);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tituloSeccion(Icons.local_shipping_outlined, 'Unidades que responden'),
        const Text(
          'Selecciona las unidades que responderán. Toca una tarjeta para abrir su tripulación.',
          style: TextStyle(color: ColoresApp.atenuado, height: 1.4),
        ),
        const SizedBox(height: 16),
        Padding(
          key: _claveUnidades,
          padding: EdgeInsets.zero,
          child: Container(
            padding: _mostrarErrores && _unidadesSeleccionadas.isEmpty
                ? const EdgeInsets.all(4)
                : EdgeInsets.zero,
            decoration: _mostrarErrores && _unidadesSeleccionadas.isEmpty
                ? BoxDecoration(
                    border: Border.all(color: ColoresApp.rojo, width: 1.5),
                    borderRadius: BorderRadius.circular(14),
                  )
                : null,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columnas = constraints.maxWidth >= 620 ? 3 : 2;
                final anchoTarjeta =
                    (constraints.maxWidth - (columnas - 1) * 10) / columnas;

                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _unidadesDisponibles.map((unidad) {
                    final seleccionada = _unidadesSeleccionadas.contains(
                      unidad,
                    );
                    final tripulacion = _tripulacionesPorUnidad[unidad];
                    final estado = !seleccionada
                        ? 'No seleccionada'
                        : tripulacion?.completa == true
                        ? 'Personal registrado'
                        : 'Pendiente';

                    return SizedBox(
                      width: anchoTarjeta,
                      child: _TarjetaUnidadTripulacion(
                        unidad: unidad,
                        estado: estado,
                        seleccionada: seleccionada,
                        activa: unidadActiva == unidad,
                        alAbrir: () {
                          if (!seleccionada) {
                            _cambiarSeleccionUnidad(unidad);
                          } else {
                            // ignore: invalid_use_of_protected_member
                            setState(() => _unidadActiva = unidad);
                          }
                        },
                        alAlternar: () => _cambiarSeleccionUnidad(unidad),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ),
        if (_mostrarErrores && _unidadesSeleccionadas.isEmpty)
          _errorSeleccion('Selecciona una opción.'),
        if (unidadActiva != null && tripulacionActiva != null) ...[
          const SizedBox(height: 20),
          KeyedSubtree(
            key: ValueKey('tripulacion_$unidadActiva'),
            child: _formularioTripulacion(unidadActiva, tripulacionActiva),
          ),
        ] else ...[
          const SizedBox(height: 20),
          const CajaInfo(
            'Selecciona una unidad para registrar su tripulación.',
            fondo: ColoresApp.azulClaro,
            colorTexto: ColoresApp.azulMarino,
          ),
        ],
        const SizedBox(height: 24),
        _tituloSeccion(Icons.flag_outlined, 'Prioridad'),
        _SelectorPrioridad(
          prioridadActual: _prioridadSeleccionada,
          alSeleccionar: (prioridad) {
            // ignore: invalid_use_of_protected_member
            setState(() => _prioridadSeleccionada = prioridad);
          },
        ),
      ],
    );
  }

  Widget _campoNombreTripulante({
    required String id,
    required String etiqueta,
    required String valor,
    required ValueChanged<String> alCambiar,
  }) {
    final clave = ValueKey(id);
    final foco = _foco(id);
    final ancla = _anclaCampo(clave);
    _focosPorClaveCampo[clave] = foco;
    return _campoConEtiqueta(
      etiqueta,
      TextFormField(
        key: clave,
        initialValue: valor.isEmpty ? null : valor,
        focusNode: foco,
        onChanged: alCambiar,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        validator: _validarObligatorio(),
        decoration: _decoracionCampo(),
      ),
      requerido: true,
      claveAncla: ancla,
    );
  }

  Widget _pasoResumen() {
    final categoriaResumen = <MapEntry<String, String>>[
      MapEntry('Categoría', _categoriaSeleccionada ?? 'Sin seleccionar'),
      MapEntry('Subcategoría', _subcategoriaSeleccionada ?? 'Sin seleccionar'),
    ];
    final categoria = _categoriaSeleccionada;
    final subtipo = _subcategoriaSeleccionada;
    final configuracion = categoria == null || subtipo == null
        ? const <CampoAlerta>[]
        : ConfiguracionCamposAlerta.porCategoria[categoria]?[subtipo] ??
              const <CampoAlerta>[];
    final detalles = configuracion
        .map(
          (campo) => MapEntry(
            campo.etiqueta,
            _valorCampo(
              campo,
              _idCampoEmergencia(categoria!, subtipo!, campo.id),
            ),
          ),
        )
        .toList();
    if (categoria == 'INCENDIO' && subtipo == 'Industrial') {
      String id(String campo) =>
          _idCampoEmergencia('INCENDIO', 'Industrial', campo);
      final instalacion = _selecciones[id('instalacion')];
      if (instalacion == 'Otro') {
        detalles.add(
          MapEntry(
            'Especifique el tipo de instalación',
            _valor(id('instalacion_especificacion')).ifEmpty('Sin capturar'),
          ),
        );
      }
      for (final bloque in [
        (
          'personas_atrapadas',
          'Personas atrapadas',
          'Cantidad de personas atrapadas',
        ),
        (
          'personas_lesionadas',
          'Personas lesionadas',
          'Cantidad de personas lesionadas',
        ),
      ]) {
        final respuesta = _selecciones[id(bloque.$1)] ?? 'Sin seleccionar';
        detalles.add(MapEntry(bloque.$2, respuesta));
        if (respuesta == 'Sí') {
          final desconocida =
              _selecciones['${id(bloque.$1)}:cantidad_desconocida'] == 'Sí';
          final cantidad = _valor('${id(bloque.$1)}:cantidad');
          detalles.add(
            MapEntry(
              bloque.$3,
              desconocida
                  ? 'Cantidad desconocida'
                  : cantidad.ifEmpty('Pendiente de completar'),
            ),
          );
        }
      }
      detalles.add(
        MapEntry(
          'Observaciones adicionales',
          _valor(id('observaciones_adicionales')).ifEmpty('No especificado'),
        ),
      );
    }

    final reporte = <MapEntry<String, String>>[
      MapEntry('Folio C4', _valor('general:folio').ifEmpty('Sin folio')),
      MapEntry(
        'Quién reporta',
        _tipoSolicitante == null
            ? 'Sin seleccionar'
            : _etiquetasTipoSolicitante[_tipoSolicitante] ?? _tipoSolicitante!,
      ),
      ..._camposResumenSolicitante(),
    ];
    final ubicacion = [
      MapEntry('Colonia', _valor('ubicacion:colonia').ifEmpty('Sin capturar')),
      MapEntry('Calle', _valor('ubicacion:calle').ifEmpty('Sin capturar')),
      MapEntry('Número', _valor('ubicacion:numero').ifEmpty('No especificado')),
      MapEntry(
        'Referencias',
        _valor('ubicacion:referencias').ifEmpty('No especificado'),
      ),
    ];
    final resumenTripulaciones = _unidadesDisponibles
        .where(_unidadesSeleccionadas.contains)
        .map((unidad) {
          final tripulacion = _tripulacionDe(unidad);
          return _TarjetaResumenPaso(
            titulo: 'Tripulación de $unidad',
            datos: [
              MapEntry(
                'Maquinista',
                tripulacion.maquinista.trim().ifEmpty('Sin capturar'),
              ),
              MapEntry(
                'Jefe de servicio',
                tripulacion.jefeServicio.trim().ifEmpty('Sin capturar'),
              ),
              if (tripulacion.personalApoyo.isEmpty)
                const MapEntry('Personal de apoyo', 'Ninguno agregado')
              else
                for (var i = 0; i < tripulacion.personalApoyo.length; i++)
                  MapEntry(
                    tripulacion.personalApoyo[i].rangoFuncion ?? 'Sin rango',
                    tripulacion.personalApoyo[i].nombreCompleto.trim().ifEmpty(
                      'Sin capturar',
                    ),
                  ),
            ],
          );
        })
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tituloSeccion(Icons.fact_check_outlined, 'Revisa la alerta'),
        _TarjetaResumenPaso(titulo: 'Categoría', datos: categoriaResumen),
        _TarjetaResumenPaso(
          titulo: 'Detalles de la emergencia',
          datos: detalles,
        ),
        _TarjetaResumenPaso(titulo: 'Reporte', datos: reporte),
        _TarjetaResumenPaso(titulo: 'Ubicación', datos: ubicacion),
        ...resumenTripulaciones,
        _TarjetaResumenPaso(
          titulo: 'Despacho',
          datos: [
            MapEntry(
              'Unidades',
              _unidadesSeleccionadas.isEmpty
                  ? 'Ninguna seleccionada'
                  : _unidadesDisponibles
                        .where(_unidadesSeleccionadas.contains)
                        .join(', '),
            ),
            MapEntry('Prioridad', _prioridadSeleccionada.etiqueta),
          ],
        ),
        const SizedBox(height: 12),
        Padding(
          key: _claveConfirmacion,
          padding: EdgeInsets.zero,
          child: Container(
            padding: _mostrarErrores && !_confirmacionMarcada
                ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
                : EdgeInsets.zero,
            decoration: _mostrarErrores && !_confirmacionMarcada
                ? BoxDecoration(
                    border: Border.all(color: ColoresApp.rojo, width: 1.5),
                    borderRadius: BorderRadius.circular(10),
                  )
                : null,
            child: CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _confirmacionMarcada,
              onChanged: (valor) {
                // ignore: invalid_use_of_protected_member
                setState(() => _confirmacionMarcada = valor ?? false);
              },
              title: const Text(
                'Confirmo que revisé los datos del reporte.',
                style: TextStyle(color: ColoresApp.tinta, fontSize: 14),
              ),
            ),
          ),
        ),
        if (_mostrarErrores && !_confirmacionMarcada)
          _errorSeleccion('Completa este campo.'),
        const SizedBox(height: 8),
        const CajaInfo(
          'Al confirmar se abrirá la bitácora. Esta pantalla no transmite la alerta a las unidades.',
          fondo: ColoresApp.azulClaro,
          colorTexto: ColoresApp.azulMarino,
        ),
      ],
    );
  }

  Widget _construirTarjetasCategoria() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnas = constraints.maxWidth >= 580 ? 3 : 2;
        const separacion = 12.0;
        final ancho =
            (constraints.maxWidth - (separacion * (columnas - 1))) / columnas;
        return Wrap(
          spacing: separacion,
          runSpacing: separacion,
          children: ConfiguracionCamposAlerta.porCategoria.keys.map((
            categoria,
          ) {
            return SizedBox(
              width: ancho,
              child: _TarjetaCategoria(
                titulo: categoria,
                icono: _iconosCategoria[categoria]!,
                seleccionada: _categoriaSeleccionada == categoria,
                alTocar: () => _seleccionarCategoria(categoria),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _construirDropdownSubcategoria() {
    final subcategorias =
        ConfiguracionCamposAlerta.porCategoria[_categoriaSeleccionada]?.keys
            .toList() ??
        const <String>[];
    return _DropdownSire<String>(
      valor: _subcategoriaSeleccionada,
      sugerencia: 'Selecciona una opción',
      opciones: subcategorias.map((valor) => MapEntry(valor, valor)).toList(),
      claveCampo: _claveSubcategoria,
      mostrarError:
          _mostrarErrores &&
          _categoriaSeleccionada != null &&
          _subcategoriaSeleccionada == null,
      habilitado: _categoriaSeleccionada != null,
      alCambiar: _seleccionarSubcategoria,
    );
  }

  Widget _construirDropdownSolicitante() {
    return _DropdownSire<String>(
      valor: _tipoSolicitante,
      sugerencia: 'Selecciona una opción',
      opciones: _etiquetasTipoSolicitante.entries
          .map((entrada) => MapEntry(entrada.key, entrada.value))
          .toList(),
      claveCampo: _claveSolicitante,
      mostrarError: _mostrarErrores && _tipoSolicitante == null,
      // ignore: invalid_use_of_protected_member
      alCambiar: (valor) => setState(() => _tipoSolicitante = valor),
    );
  }

  Widget _campoTexto({
    required String id,
    required String etiqueta,
    String? sugerencia,
    bool requerido = false,
    bool multilinea = false,
    bool habilitado = true,
    double espacioInferior = 14,
    TextInputType teclado = TextInputType.text,
    String? sufijo,
    List<TextInputFormatter>? formateadores,
    FormFieldValidator<String>? validator,
  }) {
    final clave = ValueKey(id);
    final foco = _foco(id);
    final ancla = _anclaCampo(clave);
    _focosPorClaveCampo[clave] = foco;
    return _campoConEtiqueta(
      etiqueta,
      CampoTextoSire(
        fieldKey: clave,
        controller: _controlador(id),
        focusNode: foco,
        hintText: sugerencia,
        validator: validator,
        keyboardType: teclado,
        habilitado: habilitado,
        maxLines: multilinea ? 3 : 1,
        etiqueta: sufijo,
        inputFormatters: formateadores,
      ),
      requerido: requerido,
      espacioInferior: espacioInferior,
      claveAncla: ancla,
    );
  }

  InputDecoration _decoracionCampo() {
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

  Widget _tituloSeccion(IconData icono, String titulo) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: ColoresApp.azulClaro,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icono, size: 19, color: ColoresApp.azulMarino),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              titulo,
              style: const TextStyle(
                color: ColoresApp.azulMarino,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _campoConEtiqueta(
    String etiqueta,
    Widget campo, {
    bool requerido = false,
    double espacioInferior = 14,
    GlobalKey? claveAncla,
  }) {
    return Padding(
      key: claveAncla,
      padding: EdgeInsets.only(bottom: espacioInferior),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _etiquetaCampo(etiqueta, requerido: requerido),
          const SizedBox(height: 7),
          campo,
        ],
      ),
    );
  }

  Widget _etiquetaCampo(String etiqueta, {required bool requerido}) {
    return Text(
      etiqueta,
      semanticsLabel: requerido ? '$etiqueta, obligatorio' : null,
      style: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: ColoresApp.tinta,
      ),
    );
  }

  Widget _errorSeleccion(String texto) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      child: Text(
        texto,
        style: const TextStyle(color: ColoresApp.rojo, fontSize: 12),
      ),
    );
  }

  Widget _aviso(String texto) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: CajaInfo(
        texto,
        fondo: ColoresApp.ambarClaro,
        colorTexto: ColoresApp.ambarOscuro,
      ),
    );
  }
}
