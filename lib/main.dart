import 'package:flutter/material.dart';

import 'datos/acceso_supabase.dart';
import 'pantallas/pantalla_login.dart';
import 'pantallas/pantalla_splash.dart';
import 'tema/colores_app.dart';

void main() {
  const clave = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ivuzkchrieyyayejyroi.supabase.co',
  );
  final acceso = clave.isEmpty
      ? null
      : AccesoSupabase(url: Uri.parse(url), clavePublica: clave);
  runApp(AplicacionSire(accesoSupabase: acceso));
}

class AplicacionSire extends StatelessWidget {
  const AplicacionSire({super.key, this.accesoSupabase});

  final AccesoSupabase? accesoSupabase;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SIRE',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        colorScheme: ColorScheme.fromSeed(seedColor: ColoresApp.azulMarino),
      ),
      home: accesoSupabase == null
          ? const PantallaSplash()
          : PantallaLogin(accesoSupabase: accesoSupabase),
    );
  }
}
