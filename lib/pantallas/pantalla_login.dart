import 'package:flutter/material.dart';

import '../datos/acceso_supabase.dart';
import '../datos/autenticacion.dart';
import '../tema/colores_app.dart';
import 'pantalla_panel_central.dart';
import 'pantalla_panel_campo.dart';
import 'pantalla_panel_conectado.dart';
import 'pantalla_administrar_personal.dart';
import 'pantalla_registro.dart';
import 'pantalla_seguridad.dart';

class PantallaLogin extends StatefulWidget {
  const PantallaLogin({super.key, this.accesoSupabase});

  final AccesoSupabase? accesoSupabase;

  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  final _usuarioController = TextEditingController();
  final _pinController = TextEditingController();
  bool _enviando = false;

  @override
  void dispose() {
    _usuarioController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _iniciarSesion() {
    final resultado = Autenticacion.instancia.iniciarSesion(
      _usuarioController.text,
      _pinController.text,
    );
    // El PIN nunca se conserva después de intentar acceder.
    _pinController.clear();

    final usuario = resultado.usuario;
    if (usuario == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(resultado.mensaje ?? 'No se pudo iniciar sesión.'),
            backgroundColor: ColoresApp.rojo,
          ),
        );
      return;
    }

    final Widget destino = usuario.puedeCrearServicios
        ? const PantallaPanelCentral()
        : usuario.puedeAdministrarPersonal
        ? const PantallaAdministrarPersonal()
        : const PantallaPanelCampo();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => destino));
  }

  Future<void> _ingresar() async {
    final acceso = widget.accesoSupabase;
    if (acceso == null) {
      _iniciarSesion();
      return;
    }
    if (_enviando) return;
    setState(() => _enviando = true);
    try {
      final solicitud = acceso.iniciarSesion(
        _usuarioController.text,
        _pinController.text,
      );
      _pinController.clear();
      final sesion = await solicitud;
      if (!mounted) {
        await acceso.cerrarSesion(sesion);
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              PantallaPanelConectado(acceso: acceso, sesion: sesion),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final mensaje = error is ErrorAccesoSupabase
          ? error.mensaje
          : 'No se pudo conectar con Supabase. Intenta de nuevo.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mensaje), backgroundColor: ColoresApp.rojo),
      );
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            const _Encabezado(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _EtiquetaCampo('Nombre de usuario'),
                    const SizedBox(height: 8),
                    _CajaEntrada(controlador: _usuarioController),
                    const SizedBox(height: 22),
                    const _EtiquetaCampo('PIN'),
                    const SizedBox(height: 8),
                    _CajaEntrada(
                      controlador: _pinController,
                      ocultar: true,
                      longitud: widget.accesoSupabase == null
                          ? Autenticacion.longitudPin
                          : AccesoSupabase.longitudPin,
                      alEnviar: _ingresar,
                    ),
                    const SizedBox(height: 28),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ColoresApp.azulMarino,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(58),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _enviando ? null : _ingresar,
                      child: Text(
                        _enviando ? 'INGRESANDO…' : 'INGRESAR',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    if (widget.accesoSupabase == null) ...[
                      const SizedBox(height: 10),
                      TextButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PantallaSeguridad(),
                          ),
                        ),
                        icon: const Icon(Icons.lock_reset_outlined),
                        label: const Text('Cambiar PIN'),
                        style: TextButton.styleFrom(
                          foregroundColor: ColoresApp.azulMarino,
                        ),
                      ),
                      const SizedBox(height: 4),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PantallaRegistro(),
                          ),
                        ),
                        icon: const Icon(Icons.person_add_alt_1_outlined),
                        label: const Text('CREAR CUENTA'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ColoresApp.azulMarino,
                          minimumSize: const Size.fromHeight(50),
                          side: const BorderSide(color: ColoresApp.azulMarino),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Cuentas de demostración: urielrg / 1234 '
                        'y juan.gonzalez / 5678',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: ColoresApp.atenuado,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(32, 40, 32, 36),
      color: ColoresApp.azulMarino,
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.add, color: ColoresApp.rojo, size: 44),
          ),
          const SizedBox(height: 14),
          const Text(
            'SIRE',
            style: TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Sistema de Registro de Emergencias',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFD7E4EC), fontSize: 15),
          ),
          const SizedBox(height: 4),
          const Text(
            'Bomberos y Paramédicos SMA',
            style: TextStyle(
              color: Color(0xFF8FC5E8),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _EtiquetaCampo extends StatelessWidget {
  final String texto;
  const _EtiquetaCampo(this.texto);

  @override
  Widget build(BuildContext context) {
    return Text(
      texto,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.bold,
        color: ColoresApp.atenuado,
      ),
    );
  }
}

class _CajaEntrada extends StatelessWidget {
  final TextEditingController controlador;
  final bool ocultar;
  final int? longitud;
  final VoidCallback? alEnviar;

  const _CajaEntrada({
    required this.controlador,
    this.ocultar = false,
    this.longitud,
    this.alEnviar,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controlador,
      obscureText: ocultar,
      autocorrect: false,
      enableSuggestions: !ocultar,
      keyboardType: ocultar ? TextInputType.number : TextInputType.text,
      maxLength: longitud,
      onSubmitted: alEnviar == null ? null : (_) => alEnviar!(),
      style: const TextStyle(fontSize: 18, color: ColoresApp.tinta),
      decoration: InputDecoration(
        isDense: true,
        counterText: ocultar ? '' : null,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ColoresApp.linea, width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ColoresApp.azulMarino, width: 2),
        ),
      ),
    );
  }
}
