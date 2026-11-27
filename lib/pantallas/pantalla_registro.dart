import 'package:flutter/material.dart';

import '../componentes/barra_superior.dart';
import '../datos/autenticacion.dart';
import '../tema/colores_app.dart';
import 'pantalla_panel_campo.dart';

class PantallaRegistro extends StatefulWidget {
  const PantallaRegistro({super.key});

  @override
  State<PantallaRegistro> createState() => _PantallaRegistroState();
}

class _PantallaRegistroState extends State<PantallaRegistro> {
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  final _usuarioController = TextEditingController();
  final _pinController = TextEditingController();
  final _confirmarPinController = TextEditingController();
  final _telefonoController = TextEditingController();
  final _correoController = TextEditingController();
  bool _mostrarPin = false;
  bool _mostrarConfirmacion = false;

  @override
  void dispose() {
    _nombreController.dispose();
    _usuarioController.dispose();
    _pinController.dispose();
    _confirmarPinController.dispose();
    _telefonoController.dispose();
    _correoController.dispose();
    super.dispose();
  }

  void _registrar() {
    if (!_formKey.currentState!.validate()) return;

    final resultado = Autenticacion.instancia.registrar(
      nombreCompleto: _nombreController.text,
      nombreUsuario: _usuarioController.text,
      pin: _pinController.text,
      telefono: _telefonoController.text,
      correoElectronico: _correoController.text,
    );
    if (resultado.usuario == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(resultado.mensaje ?? 'No se pudo crear la cuenta.'),
            backgroundColor: ColoresApp.rojo,
          ),
        );
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const PantallaPanelCampo()),
      (_) => false,
    );
  }

  String? _validarNombre(String? valor) {
    if (valor == null || valor.trim().length < 2) {
      return 'Escribe tu nombre completo.';
    }
    return null;
  }

  String? _validarUsuario(String? valor) {
    final usuario = (valor ?? '').trim();
    if (usuario.isEmpty) return 'Elige un nombre de usuario.';
    if (!RegExp(r'^[a-zA-Z0-9._-]{3,20}$').hasMatch(usuario)) {
      return 'Usa de 3 a 20 letras, números, punto, guion o guion bajo.';
    }
    return null;
  }

  String? _validarPin(String? valor) {
    if (valor == null || !RegExp(r'^\d{4}$').hasMatch(valor)) {
      return 'El PIN debe tener exactamente 4 dígitos.';
    }
    return null;
  }

  String? _validarTelefono(String? valor) {
    final telefono = (valor ?? '').trim();
    final digitos = telefono.replaceAll(RegExp(r'\D'), '').length;
    if (!RegExp(r'^\+?[0-9\s().-]{7,20}$').hasMatch(telefono) ||
        digitos < 7 ||
        digitos > 15) {
      return 'Escribe un teléfono válido.';
    }
    return null;
  }

  String? _validarCorreo(String? valor) {
    final correo = (valor ?? '').trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(correo)) {
      return 'Escribe un correo electrónico válido.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColoresApp.fondo,
      body: SafeArea(
        child: Column(
          children: [
            const BarraSuperiorSire(titulo: 'Crear cuenta', mostrarAtras: true),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: ColoresApp.linea),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Regístrate en SIRE',
                              style: TextStyle(
                                color: ColoresApp.tinta,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Completa tus datos para crear una cuenta.',
                              style: TextStyle(color: ColoresApp.atenuado),
                            ),
                            const SizedBox(height: 22),
                            _CampoRegistro(
                              etiqueta: 'Nombre completo',
                              controlador: _nombreController,
                              icono: Icons.person_outline,
                              teclado: TextInputType.name,
                              capitalizacion: TextCapitalization.words,
                              sugerencias: const [AutofillHints.name],
                              validar: _validarNombre,
                            ),
                            const SizedBox(height: 14),
                            _CampoRegistro(
                              etiqueta: 'Nombre de usuario',
                              controlador: _usuarioController,
                              icono: Icons.alternate_email,
                              sugerencias: const [AutofillHints.newUsername],
                              validar: _validarUsuario,
                            ),
                            const SizedBox(height: 14),
                            _CampoRegistro(
                              etiqueta: 'PIN de 4 dígitos',
                              controlador: _pinController,
                              icono: Icons.lock_outline,
                              teclado: TextInputType.number,
                              ocultar: !_mostrarPin,
                              validar: _validarPin,
                              sufijo: IconButton(
                                tooltip: _mostrarPin
                                    ? 'Ocultar PIN'
                                    : 'Mostrar PIN',
                                onPressed: () =>
                                    setState(() => _mostrarPin = !_mostrarPin),
                                icon: Icon(
                                  _mostrarPin
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            _CampoRegistro(
                              etiqueta: 'Confirmar PIN',
                              controlador: _confirmarPinController,
                              icono: Icons.lock_outline,
                              teclado: TextInputType.number,
                              ocultar: !_mostrarConfirmacion,
                              validar: (valor) => valor != _pinController.text
                                  ? 'Los PIN no coinciden.'
                                  : null,
                              sufijo: IconButton(
                                tooltip: _mostrarConfirmacion
                                    ? 'Ocultar PIN'
                                    : 'Mostrar PIN',
                                onPressed: () => setState(
                                  () => _mostrarConfirmacion =
                                      !_mostrarConfirmacion,
                                ),
                                icon: Icon(
                                  _mostrarConfirmacion
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            _CampoRegistro(
                              etiqueta: 'Teléfono',
                              controlador: _telefonoController,
                              icono: Icons.phone_outlined,
                              teclado: TextInputType.phone,
                              sugerencias: const [
                                AutofillHints.telephoneNumber,
                              ],
                              validar: _validarTelefono,
                            ),
                            const SizedBox(height: 14),
                            _CampoRegistro(
                              etiqueta: 'Correo electrónico',
                              controlador: _correoController,
                              icono: Icons.email_outlined,
                              teclado: TextInputType.emailAddress,
                              capitalizacion: TextCapitalization.none,
                              sugerencias: const [AutofillHints.email],
                              validar: _validarCorreo,
                            ),
                            const SizedBox(height: 18),
                            const Text(
                              'Las cuentas nuevas se crean como personal de '
                              'Campo sin unidad asignada. Los datos de esta '
                              'demo solo permanecen mientras la app está abierta.',
                              style: TextStyle(
                                color: ColoresApp.atenuado,
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton.icon(
                              onPressed: _registrar,
                              icon: const Icon(Icons.person_add_alt_1),
                              label: const Text('CREAR CUENTA'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: ColoresApp.azulMarino,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(54),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                textStyle: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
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
}

class _CampoRegistro extends StatelessWidget {
  const _CampoRegistro({
    required this.etiqueta,
    required this.controlador,
    required this.icono,
    required this.validar,
    this.teclado = TextInputType.text,
    this.capitalizacion = TextCapitalization.none,
    this.sugerencias,
    this.ocultar = false,
    this.sufijo,
  });

  final String etiqueta;
  final TextEditingController controlador;
  final IconData icono;
  final String? Function(String?) validar;
  final TextInputType teclado;
  final TextCapitalization capitalizacion;
  final Iterable<String>? sugerencias;
  final bool ocultar;
  final Widget? sufijo;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controlador,
    validator: validar,
    keyboardType: teclado,
    textCapitalization: capitalizacion,
    obscureText: ocultar,
    autocorrect: false,
    enableSuggestions: !ocultar,
    autofillHints: sugerencias,
    maxLength: etiqueta.contains('PIN') ? 4 : null,
    decoration: InputDecoration(
      labelText: etiqueta,
      prefixIcon: Icon(icono),
      suffixIcon: sufijo,
      counterText: '',
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(11)),
    ),
  );
}
