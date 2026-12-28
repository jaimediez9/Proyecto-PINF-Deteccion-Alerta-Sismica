package com.example.frontend

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        crearCanales()
    }

    /**
     * Canales de los avisos (RF-18). Desde Android 8 el sonido depende del canal.
     * Los identificadores tienen que coincidir con VARIANTES en src/emisor/src/index.js.
     */
    private fun crearCanales() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val gestor = getSystemService(NotificationManager::class.java)
        gestor.createNotificationChannel(
            NotificationChannel(
                "avisos_sonido", "Avisos con sonido", NotificationManager.IMPORTANCE_HIGH
            )
        )
        // IMPORTANCE_LOW: aparece en la bandeja, sin sonido ni vibración.
        gestor.createNotificationChannel(
            NotificationChannel(
                "avisos_silencio", "Avisos en silencio", NotificationManager.IMPORTANCE_LOW
            )
        )
    }
}
