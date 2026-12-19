package com.safedrive.safedrive_ai

import android.Manifest
import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.IBinder
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Foreground service for an active trip: visible notification plus
 * background location checks against cached OpenStreetMap speed
 * cameras. Camera/face monitoring is intentionally NOT claimed here:
 * Android restricts background camera use and Flutter's camera stream
 * is tied to the visible activity.
 */
class TripForegroundService : Service(), LocationListener {
    private var cameras: List<CameraPoint> = emptyList()
    private var alertedId: Int? = null
    private var alertedBand: Int? = null
    private var lastAlertAt = 0L

    data class CameraPoint(val id: Int, val lat: Double, val lon: Double)

    override fun onBind(intent: Intent?): IBinder? = null

    // Location permission is requested in Dart before the trip starts
    // and re-checked in startLocationUpdates(); startForeground must
    // still be called promptly or Android kills the service.
    @SuppressLint("MissingPermission", "ForegroundServicePermission")
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopLocationUpdates()
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_UPDATE -> {
                cameras = parseCameras(intent.getStringExtra(EXTRA_CAMERAS))
                updateNotification("الرحلة شغالة — تنبيهات الرادار مفعّلة")
                return START_STICKY
            }
        }
        cameras = parseCameras(intent?.getStringExtra(EXTRA_CAMERAS))
        createChannel()
        val notification = buildNotification(
            "الرحلة شغالة — SafeDrive بيراقب الرادار والموقع"
        )
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(
                NOTIFICATION_ID, notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        startLocationUpdates()
        return START_STICKY
    }

    override fun onDestroy() {
        stopLocationUpdates()
        super.onDestroy()
    }

    private fun hasLocationPermission(): Boolean =
        ContextCompat.checkSelfPermission(
            this, Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(
                this, Manifest.permission.ACCESS_COARSE_LOCATION
            ) == PackageManager.PERMISSION_GRANTED

    @SuppressLint("MissingPermission")
    private fun startLocationUpdates() {
        // Explicit inline permission check (also visible to lint):
        // without a location grant we only update the notification.
        val fineGranted = ContextCompat.checkSelfPermission(
            this, Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        val coarseGranted = ContextCompat.checkSelfPermission(
            this, Manifest.permission.ACCESS_COARSE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        if (!fineGranted && !coarseGranted) {
            updateNotification("الرحلة شغالة — إذن الموقع مطلوب لتنبيهات الرادار")
            return
        }
        val manager = getSystemService(LocationManager::class.java) ?: return
        try {
            if (manager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                manager.requestLocationUpdates(
                    LocationManager.GPS_PROVIDER, 3000L, 20f, this
                )
            }
            if (manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                manager.requestLocationUpdates(
                    LocationManager.NETWORK_PROVIDER, 5000L, 30f, this
                )
            }
        } catch (_: SecurityException) {
            updateNotification("الرحلة شغالة — إذن الموقع مطلوب لتنبيهات الرادار")
        }
    }

    private fun stopLocationUpdates() {
        try {
            getSystemService(LocationManager::class.java)?.removeUpdates(this)
        } catch (_: Exception) {
        }
    }

    override fun onLocationChanged(location: Location) {
        if (cameras.isEmpty()) return
        var nearest: CameraPoint? = null
        var nearestDistance = Double.MAX_VALUE
        for (camera in cameras) {
            val distance = haversine(
                location.latitude, location.longitude, camera.lat, camera.lon
            )
            if (distance < nearestDistance) {
                nearestDistance = distance
                nearest = camera
            }
        }
        val camera = nearest ?: return
        val meters = nearestDistance.roundToInt()
        // First alert at 1.5 km; repeat at 1 km, 500 m and 300 m.
        val band = listOf(1500, 1000, 500, 300)
            .lastOrNull { nearestDistance <= it }
        if (band != null) {
            updateNotification("⚠️ رادار على بعد $meters متر — هدّي والتزم بالسرعة")
            val now = System.currentTimeMillis()
            val newBand = alertedId != camera.id || alertedBand == null ||
                band < (alertedBand ?: Int.MAX_VALUE)
            // Audible only while driving with a decent fix.
            val speedKmh = if (location.hasSpeed()) location.speed * 3.6f else 0f
            val audible = speedKmh >= 15 && location.accuracy <= 60
            if (audible && (newBand || now - lastAlertAt > 180_000)) {
                alertedId = camera.id
                alertedBand = band
                lastAlertAt = now
                alert(band)
            }
        } else {
            updateNotification("الرحلة شغالة — أقرب رادار مسجل على بعد $meters متر")
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
    override fun onProviderEnabled(provider: String) {}
    override fun onProviderDisabled(provider: String) {}

    private fun alert(bandMeters: Int) {
        try {
            val distance = when (bandMeters) {
                1500 -> "كيلو ونص"
                1000 -> "كيلو"
                else -> "$bandMeters متر"
            }
            VoiceAlert.speak(this, "انتبه، في رادار بعد $distance")
        } catch (_: Exception) {
        }
        try {
            val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= 31) {
                getSystemService(VibratorManager::class.java)?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(VIBRATOR_SERVICE) as? Vibrator
            }
            if (Build.VERSION.SDK_INT >= 26) {
                vibrator?.vibrate(
                    VibrationEffect.createOneShot(500, VibrationEffect.DEFAULT_AMPLITUDE)
                )
            } else {
                @Suppress("DEPRECATION")
                vibrator?.vibrate(500)
            }
        } catch (_: Exception) {
        }
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < 26) return
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID, "رحلة SafeDrive", NotificationManager.IMPORTANCE_LOW
            ).apply { description = "تنبيهات الرحلة والرادار أثناء القيادة" }
        )
    }

    private fun buildNotification(text: String): Notification {
        val openIntent = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_map)
            .setContentTitle("SafeDrive AI — رحلة جارية")
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openIntent)
            .build()
    }

    // Foreground-service notification; POST_NOTIFICATIONS is requested
    // in Dart before the trip starts.
    @SuppressLint("MissingPermission")
    private fun updateNotification(text: String) {
        try {
            getSystemService(NotificationManager::class.java)
                .notify(NOTIFICATION_ID, buildNotification(text))
        } catch (_: Exception) {
        }
    }

    private fun parseCameras(json: String?): List<CameraPoint> {
        if (json.isNullOrBlank()) return emptyList()
        return try {
            val array = JSONArray(json)
            List(array.length()) { i ->
                val obj = array.getJSONObject(i)
                CameraPoint(
                    obj.optInt("id"), obj.getDouble("lat"), obj.getDouble("lon")
                )
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun haversine(lat1: Double, lon1: Double, lat2: Double, lon2: Double): Double {
        val earthRadius = 6371000.0
        val dLat = Math.toRadians(lat2 - lat1)
        val dLon = Math.toRadians(lon2 - lon1)
        val a = sin(dLat / 2) * sin(dLat / 2) +
            cos(Math.toRadians(lat1)) * cos(Math.toRadians(lat2)) *
            sin(dLon / 2) * sin(dLon / 2)
        return earthRadius * 2 * atan2(sqrt(a), sqrt(1 - a))
    }

    companion object {
        const val ACTION_START = "com.safedrive.safedrive_ai.START_TRIP"
        const val ACTION_UPDATE = "com.safedrive.safedrive_ai.UPDATE_CAMERAS"
        const val ACTION_STOP = "com.safedrive.safedrive_ai.STOP_TRIP"
        const val EXTRA_CAMERAS = "camerasJson"
        private const val CHANNEL_ID = "safedrive_trip"
        private const val NOTIFICATION_ID = 4101

        fun start(context: Context, camerasJson: String) {
            val intent = Intent(context, TripForegroundService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_CAMERAS, camerasJson)
            }
            ContextCompat.startForegroundService(context, intent)
        }

        fun update(context: Context, camerasJson: String) {
            val intent = Intent(context, TripForegroundService::class.java).apply {
                action = ACTION_UPDATE
                putExtra(EXTRA_CAMERAS, camerasJson)
            }
            try {
                context.startService(intent)
            } catch (_: Exception) {
                // Service not running yet; cameras will be sent on start.
            }
        }

        fun stop(context: Context) {
            val intent = Intent(context, TripForegroundService::class.java).apply {
                action = ACTION_STOP
            }
            try {
                context.startService(intent)
            } catch (_: Exception) {
                context.stopService(Intent(context, TripForegroundService::class.java))
            }
        }
    }
}
