import 'package:flutter/services.dart';

const _canal = MethodChannel('sire/archivos');

Future<bool> guardarPdf(String nombre, Uint8List bytes) async =>
    await _canal.invokeMethod<bool>('guardarPdf', {
      'nombre': nombre,
      'bytes': bytes,
    }) ??
    false;
