package com.example.sire

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder

class GuardiaService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(710, aviso("Guardia activa", "SIRE está escuchando asignaciones.", false))
        return START_NOT_STICKY
    }

    companion object {
        fun notificar(activity: MainActivity, folio: String) {
            val manager = activity.getSystemService(NotificationManager::class.java)
            manager.notify(folio.hashCode(), activity.aviso("Nueva asignación SIRE", folio, true))
        }
    }
}

private fun android.content.Context.aviso(titulo: String, texto: String, alerta: Boolean): Notification {
    val canal = if (alerta) "sire_asignaciones" else "sire_guardia"
    val manager = getSystemService(NotificationManager::class.java)
    val builder = if (Build.VERSION.SDK_INT >= 26) {
        manager.createNotificationChannel(NotificationChannel(
            canal, if (alerta) "Asignaciones de SIRE" else "Guardia de SIRE",
            if (alerta) NotificationManager.IMPORTANCE_HIGH else NotificationManager.IMPORTANCE_LOW
        ))
        Notification.Builder(this, canal)
    } else {
        @Suppress("DEPRECATION")
        Notification.Builder(this).setPriority(if (alerta) Notification.PRIORITY_HIGH else Notification.PRIORITY_LOW)
    }
    val abrir = Intent(this, MainActivity::class.java)
        .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
    return builder.setSmallIcon(android.R.drawable.ic_dialog_info)
        .setContentTitle(titulo)
        .setContentText(texto)
        .setVisibility(Notification.VISIBILITY_PRIVATE)
        .setContentIntent(PendingIntent.getActivity(this, 0, abrir, PendingIntent.FLAG_IMMUTABLE))
        .setOngoing(!alerta)
        .setAutoCancel(alerta)
        .build()
}
