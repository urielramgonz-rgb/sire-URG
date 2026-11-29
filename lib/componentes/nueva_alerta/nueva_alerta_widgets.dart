part of '../../pantallas/pantalla_nueva_alerta.dart';

class _IndicadorProgreso extends StatelessWidget {
  const _IndicadorProgreso({required this.pasoActual, required this.titulos});

  final int pasoActual;
  final List<String> titulos;

  @override
  Widget build(BuildContext context) {
    final total = titulos.length;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'PASO ${pasoActual + 1} DE $total',
                style: const TextStyle(
                  color: ColoresApp.azulMarino,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: .5,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  titulos[pasoActual],
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ColoresApp.atenuado,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (pasoActual + 1) / total,
              minHeight: 7,
              backgroundColor: ColoresApp.fondo,
              color: ColoresApp.azulMarino,
            ),
          ),
        ],
      ),
    );
  }
}

class _DropdownSire<T> extends StatelessWidget {
  const _DropdownSire({
    required this.valor,
    required this.sugerencia,
    required this.opciones,
    required this.alCambiar,
    this.claveCampo,
    this.mostrarError = false,
    this.habilitado = true,
  });

  final T? valor;
  final String sugerencia;
  final List<MapEntry<T, String>> opciones;
  final ValueChanged<T?> alCambiar;
  final Key? claveCampo;
  final bool mostrarError;
  final bool habilitado;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: claveCampo,
      padding: EdgeInsets.zero,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: habilitado ? Colors.white : ColoresApp.fondo,
          border: Border.all(
            color: mostrarError ? ColoresApp.rojo : ColoresApp.linea,
            width: 1.5,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            isExpanded: true,
            value: valor,
            hint: Text(sugerencia),
            icon: const Icon(
              Icons.arrow_drop_down,
              color: ColoresApp.azulMarino,
            ),
            style: const TextStyle(fontSize: 17, color: ColoresApp.tinta),
            onChanged: habilitado ? alCambiar : null,
            items: opciones
                .map(
                  (opcion) => DropdownMenuItem<T>(
                    value: opcion.key,
                    child: Text(opcion.value),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }
}

class _TarjetaCategoria extends StatelessWidget {
  const _TarjetaCategoria({
    required this.titulo,
    required this.icono,
    required this.seleccionada,
    required this.alTocar,
  });

  final String titulo;
  final IconData icono;
  final bool seleccionada;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: alTocar,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 88),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: seleccionada ? ColoresApp.azulClaro : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: seleccionada ? ColoresApp.azulMarino : ColoresApp.linea,
              width: seleccionada ? 2 : 1.5,
            ),
          ),
          child: Row(
            children: [
              Icon(icono, color: ColoresApp.azulMarino, size: 26),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(
                    color: ColoresApp.azulMarino,
                    fontSize: 12.5,
                    fontWeight: seleccionada
                        ? FontWeight.bold
                        : FontWeight.w600,
                  ),
                ),
              ),
              if (seleccionada)
                const Icon(
                  Icons.check_circle,
                  color: ColoresApp.azulMarino,
                  size: 18,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TarjetaUnidadTripulacion extends StatelessWidget {
  const _TarjetaUnidadTripulacion({
    required this.unidad,
    required this.estado,
    required this.seleccionada,
    required this.activa,
    required this.alAbrir,
    required this.alAlternar,
  });

  final String unidad;
  final String estado;
  final bool seleccionada;
  final bool activa;
  final VoidCallback alAbrir;
  final VoidCallback alAlternar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$unidad, $estado',
      selected: seleccionada,
      child: Container(
        constraints: const BoxConstraints(minHeight: 76),
        decoration: BoxDecoration(
          color: activa ? ColoresApp.azulClaro : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: activa ? ColoresApp.azulMarino : ColoresApp.linea,
            width: activa ? 2 : 1.5,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: alAbrir,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        unidad,
                        style: const TextStyle(
                          color: ColoresApp.azulMarino,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        estado,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: seleccionada && estado == 'Personal registrado'
                              ? ColoresApp.verde
                              : ColoresApp.atenuado,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Checkbox(
              value: seleccionada,
              onChanged: (_) => alAlternar(),
              activeColor: ColoresApp.rojo,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}

class _ResumenEmergencia extends StatelessWidget {
  const _ResumenEmergencia({required this.categoria, required this.subtipo});

  final String categoria;
  final String subtipo;

  static const Map<String, IconData> _iconosSubcategoria = {
    'Industrial': Icons.precision_manufacturing_outlined,
    'Comercio': Icons.storefront_outlined,
    'Casa habitación': Icons.home_outlined,
    'Transporte': Icons.local_shipping_outlined,
    'Pastizal': Icons.grass,
    'Agrícola': Icons.agriculture_outlined,
    'Basura': Icons.delete_outline,
    'Bodega': Icons.inventory_2_outlined,
    'Automovilístico': Icons.directions_car_outlined,
    'Montaña': Icons.terrain_outlined,
    'Acuático': Icons.water_drop_outlined,
    'BREC': Icons.search_outlined,
    'Zanjas': Icons.construction_outlined,
    'Cuevas': Icons.landscape_outlined,
    'RIT': Icons.local_fire_department_outlined,
    'Aéreos': Icons.flight_outlined,
    'Acuáticos': Icons.directions_boat_outlined,
    'Ferroviarios': Icons.train_outlined,
    'Choque': Icons.car_crash_outlined,
    'Volcadura': Icons.car_repair_outlined,
    'Salida de camino': Icons.alt_route_outlined,
    'Fuga': Icons.opacity_outlined,
    'Derrame': Icons.water_drop_outlined,
    'Explosión': Icons.bolt_outlined,
    'Incendio': Icons.local_fire_department_outlined,
    'Tóxico/Infeccioso': Icons.coronavirus_outlined,
    'Radioactivo': Icons.science_outlined,
    'Corrosivo': Icons.warning_amber_outlined,
    'Sismo': Icons.vibration,
    'Suelo inestable': Icons.terrain_outlined,
    'Inundación': Icons.water_outlined,
    'Tormentas': Icons.thunderstorm_outlined,
    'Cables': Icons.electrical_services_outlined,
    'Enjambres': Icons.pest_control_outlined,
    'Interrupción de servicios': Icons.power_off_outlined,
    'Concentración masiva': Icons.groups_outlined,
    'Animales peligrosos': Icons.pets_outlined,
    'Otro': Icons.more_horiz,
  };

  @override
  Widget build(BuildContext context) {
    final nombreCategoria = categoria.isEmpty
        ? categoria
        : '${categoria[0]}${categoria.substring(1).toLowerCase()}';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'CLASIFICACIÓN DE LA EMERGENCIA',
            style: TextStyle(
              color: ColoresApp.azulMarino,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: .45,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                _iconosCategoria[categoria] ?? Icons.category_outlined,
                color: ColoresApp.azulMarino,
                size: 22,
              ),
              const SizedBox(width: 6),
              Flexible(
                flex: 4,
                child: Text(
                  nombreCategoria,
                  style: const TextStyle(
                    color: ColoresApp.azulMarino,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(
                  Icons.chevron_right,
                  color: ColoresApp.atenuado,
                  size: 22,
                ),
              ),
              Icon(
                _iconosSubcategoria[subtipo] ?? Icons.category_outlined,
                color: ColoresApp.azulMarino,
                size: 22,
              ),
              const SizedBox(width: 6),
              Flexible(
                flex: 5,
                child: Text(
                  subtipo,
                  style: const TextStyle(
                    color: ColoresApp.azulMarino,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TarjetaResumenPaso extends StatelessWidget {
  const _TarjetaResumenPaso({required this.titulo, required this.datos});

  final String titulo;
  final List<MapEntry<String, String>> datos;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ColoresApp.fondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColoresApp.linea),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            titulo,
            style: const TextStyle(
              color: ColoresApp.azulMarino,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < datos.length; i++) ...[
            if (i > 0) const Divider(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    datos[i].key,
                    style: const TextStyle(
                      color: ColoresApp.atenuado,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Text(
                    datos[i].value,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      color: ColoresApp.tinta,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _NavegacionPasos extends StatelessWidget {
  const _NavegacionPasos({
    required this.puedeRetroceder,
    required this.esUltimoPaso,
    required this.alRetroceder,
    required this.alContinuar,
  });

  final bool puedeRetroceder;
  final bool esUltimoPaso;
  final VoidCallback alRetroceder;
  final VoidCallback alContinuar;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: ColoresApp.linea)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Row(
            children: [
              Expanded(
                child: BotonSire(
                  etiqueta: 'Anterior',
                  color: ColoresApp.azulPetroleo,
                  icono: Icons.arrow_back,
                  conBorde: true,
                  altura: 52,
                  tamanoFuente: 14,
                  alPresionar: puedeRetroceder ? alRetroceder : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BotonSire(
                  etiqueta: esUltimoPaso
                      ? 'Registrar y ver bitácora'
                      : 'Continuar',
                  color: ColoresApp.azulPetroleo,
                  icono: Icons.arrow_forward,
                  iconoAlFinal: true,
                  altura: 52,
                  tamanoFuente: esUltimoPaso ? 12.5 : 14,
                  alPresionar: alContinuar,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectorPrioridad extends StatelessWidget {
  const _SelectorPrioridad({
    required this.prioridadActual,
    required this.alSeleccionar,
  });

  final PrioridadServicio prioridadActual;
  final ValueChanged<PrioridadServicio> alSeleccionar;

  @override
  Widget build(BuildContext context) {
    const opciones = PrioridadServicio.values;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: ColoresApp.linea, width: 2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            for (final opcion in opciones)
              Expanded(
                child: InkWell(
                  onTap: () => alSeleccionar(opcion),
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    color: _obtenerColorFondo(opcion),
                    child: Text(
                      opcion.etiqueta,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: opcion == prioridadActual
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: opcion == prioridadActual
                            ? Colors.white
                            : ColoresApp.tinta,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Color _obtenerColorFondo(PrioridadServicio opcion) {
    if (opcion != prioridadActual) return Colors.white;
    switch (opcion) {
      case PrioridadServicio.baja:
        return ColoresApp.verde;
      case PrioridadServicio.media:
        return ColoresApp.ambar;
      case PrioridadServicio.alta:
        return ColoresApp.rojo;
    }
  }
}
