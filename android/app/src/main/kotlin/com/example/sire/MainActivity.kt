package com.example.sire

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

class MainActivity : FlutterActivity() {
    private data class PdfPendiente(val bytes: ByteArray, val respuesta: MethodChannel.Result)

    private var pdfPendiente: PdfPendiente? = null
    private val elegirDestinoPdf = 410
    private var permisoGuardia: MethodChannel.Result? = null

    override fun onDestroy() {
        stopService(Intent(this, GuardiaService::class.java))
        super.onDestroy()
    }

    private fun iniciarGuardia(respuesta: MethodChannel.Result) {
        val avisos = getSystemService(android.app.NotificationManager::class.java)
        if (android.os.Build.VERSION.SDK_INT >= 24 && !avisos.areNotificationsEnabled()) {
            respuesta.success(false)
            return
        }
        try {
            val servicio = Intent(this, GuardiaService::class.java)
            if (android.os.Build.VERSION.SDK_INT >= 26) startForegroundService(servicio)
            else startService(servicio)
            respuesta.success(true)
        } catch (error: IllegalStateException) {
            respuesta.error("guardia_no_disponible", error.message, null)
        } catch (error: SecurityException) {
            respuesta.error("guardia_no_disponible", error.message, null)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 711) return
        val respuesta = permisoGuardia ?: return
        permisoGuardia = null
        if (grantResults.firstOrNull() == android.content.pm.PackageManager.PERMISSION_GRANTED) iniciarGuardia(respuesta)
        else respuesta.success(false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        // commit confirma que la cola está en disco antes de mostrar «guardado».
        MethodChannel(messenger, "sire/pendientes").setMethodCallHandler { llamada, respuesta ->
            val usuario = llamada.argument<String>("usuario")
            if (usuario == null || !usuario.matches(Regex("[a-zA-Z0-9_-]+"))) {
                respuesta.error("usuario_invalido", "No hay una cuenta para guardar los cambios.", null)
                return@setMethodCallHandler
            }
            val preferencias = getSharedPreferences("sire_pendientes", MODE_PRIVATE)
            when (llamada.method) {
                "leer" -> respuesta.success(preferencias.getString(usuario, null))
                "guardar" -> {
                    val datos = llamada.argument<String>("datos")
                    if (datos == null) {
                        respuesta.error("datos_invalidos", "No se recibieron los datos.", null)
                    } else {
                        Thread {
                            val guardado = runCatching {
                                preferencias.edit().putString(usuario, datos).commit()
                            }.getOrDefault(false)
                            runOnUiThread {
                                if (guardado) respuesta.success(null)
                                else respuesta.error("sin_espacio", "No se pudieron conservar los cambios en el celular.", null)
                            }
                        }.start()
                    }
                }
                else -> respuesta.notImplemented()
            }
        }
        MethodChannel(messenger, "sire/guardia").setMethodCallHandler { llamada, respuesta ->
            when (llamada.method) {
                "iniciar" -> {
                    val permiso = android.Manifest.permission.POST_NOTIFICATIONS
                    if (android.os.Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(permiso) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                        permisoGuardia = respuesta
                        requestPermissions(arrayOf(permiso), 711)
                    } else {
                        iniciarGuardia(respuesta)
                    }
                }
                "detener" -> {
                    stopService(Intent(this, GuardiaService::class.java))
                    respuesta.success(null)
                }
                "avisar" -> {
                    val folio = llamada.argument<String>("folio")
                    if (folio != null) GuardiaService.notificar(this, folio)
                    respuesta.success(null)
                }
                else -> respuesta.notImplemented()
            }
        }
        MethodChannel(messenger, "sire/archivos").setMethodCallHandler { llamada, respuesta ->
            if (llamada.method != "guardarPdf") {
                respuesta.notImplemented()
                return@setMethodCallHandler
            }
            val nombre = llamada.argument<String>("nombre")
            val bytes = llamada.argument<ByteArray>("bytes")
            if (nombre == null || bytes == null || pdfPendiente != null) {
                respuesta.error("pdf_no_disponible", "No se pudo iniciar el guardado.", null)
                return@setMethodCallHandler
            }
            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "application/pdf"
                putExtra(Intent.EXTRA_TITLE, nombre)
            }
            pdfPendiente = PdfPendiente(bytes, respuesta)
            try {
                startActivityForResult(intent, elegirDestinoPdf)
            } catch (_: android.content.ActivityNotFoundException) {
                pdfPendiente = null
                respuesta.error("pdf_no_disponible", "No hay un selector de archivos.", null)
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != elegirDestinoPdf) return
        val pendiente = pdfPendiente ?: return
        pdfPendiente = null
        val destino = data?.data
        if (resultCode != Activity.RESULT_OK || destino == null) {
            pendiente.respuesta.success(false)
            return
        }
        Thread {
            val error = runCatching {
                val salida = contentResolver.openOutputStream(destino, "wt")
                    ?: throw IOException("Destino no disponible")
                salida.use { it.write(pendiente.bytes) }
            }.exceptionOrNull()
            runOnUiThread {
                if (error == null) {
                    pendiente.respuesta.success(true)
                } else {
                    pendiente.respuesta.error("pdf_no_guardado", "No se pudo escribir el PDF.", null)
                }
            }
        }.start()
    }
}
