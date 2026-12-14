import 'package:flutter/services.dart';

const _canal = MethodChannel('sire/pendientes');
Future<String?> leer(String usuario) =>
    _canal.invokeMethod<String>('leer', {'usuario': usuario});
Future<void> guardar(String usuario, String datos) =>
    _canal.invokeMethod<void>('guardar', {'usuario': usuario, 'datos': datos});
