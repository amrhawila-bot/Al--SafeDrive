package com.safedrive.safedrive_ai

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.media.AudioManager
import android.media.ToneGenerator
import androidx.health.connect.client.PermissionController
import com.safedrive.ai.HealthConnectManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class MainActivity : FlutterFragmentActivity() {
    private val healthManager by lazy { HealthConnectManager(applicationContext) }
    private var pendingPermissionResult: MethodChannel.Result? = null

    private val permissionLauncher =
        registerForActivityResult(
            PermissionController.createRequestPermissionResultContract()
        ) { _ ->
            val result = pendingPermissionResult
            pendingPermissionResult = null
            if (result != null) {
                CoroutineScope(Dispatchers.Main).launch {
                    result.success(healthManager.permissionState())
                }
            }
        }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Accelerometer stream (m/s^2 incl. gravity) for after-the-fact
        // pothole/bump detection. No permission needed on Android.
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "safedrive/accelerometer")
            .setStreamHandler(object : EventChannel.StreamHandler {
                private var listener: SensorEventListener? = null
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    val manager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
                    val sensor = manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
                    if (sensor == null) {
                        events.error("unavailable", "no accelerometer", null)
                        return
                    }
                    listener = object : SensorEventListener {
                        override fun onSensorChanged(event: SensorEvent) {
                            events.success(listOf(
                                event.values[0].toDouble(),
                                event.values[1].toDouble(),
                                event.values[2].toDouble(),
                            ))
                        }
                        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
                    }
                    manager.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_GAME)
                }
                override fun onCancel(arguments: Any?) {
                    val manager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
                    listener?.let { manager.unregisterListener(it) }
                    listener = null
                }
            })
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "safedrive/trip_service")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        TripForegroundService.start(
                            this, call.argument<String>("camerasJson") ?: "[]"
                        )
                        result.success(true)
                    }
                    "updateCameras" -> {
                        TripForegroundService.update(
                            this, call.argument<String>("camerasJson") ?: "[]"
                        )
                        result.success(true)
                    }
                    "stop" -> {
                        TripForegroundService.stop(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "safedrive/alert")
            .setMethodCallHandler { call, result ->
                if (call.method == "beep") {
                    try {
                        ToneGenerator(AudioManager.STREAM_ALARM, 100)
                            .startTone(ToneGenerator.TONE_CDMA_ALERT_CALL_GUARD, 900)
                    } catch (_: Exception) { }
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "safedrive/dial")
            .setMethodCallHandler { call, result ->
                if (call.method == "dial") {
                    val number = call.argument<String>("number") ?: ""
                    try {
                        startActivity(Intent(Intent.ACTION_DIAL,
                            Uri.parse("tel:$number")))
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "safedrive/health")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> CoroutineScope(Dispatchers.Main).launch {
                        result.success(
                            mapOf(
                                "availability" to healthManager.availability(),
                                "permission" to healthManager.permissionState(),
                                "platform" to "android",
                            )
                        )
                    }
                    "requestPermissions" -> {
                        if (healthManager.availability() != "available") {
                            result.success("denied")
                        } else {
                            pendingPermissionResult = result
                            permissionLauncher.launch(
                                HealthConnectManager.READ_PERMISSIONS
                            )
                        }
                    }
                    "readLatest" -> {
                        val hours = (call.argument<Number>("hours"))?.toLong() ?: 24L
                        CoroutineScope(Dispatchers.Main).launch {
                            val readings = withContext(Dispatchers.IO) {
                                healthManager.readLatest(hours)
                            }
                            result.success(readings)
                        }
                    }
                    "openSamsungHealth" -> {
                        val intent = packageManager.getLaunchIntentForPackage(
                            "com.sec.android.app.shealth")
                        if (intent != null) {
                            startActivity(intent)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    "openHealthSettings" -> {
                        val intents = mutableListOf<Intent>()
                        if (Build.VERSION.SDK_INT >= 34) {
                            // String literal avoids compile/lint API-level issues
                            // on older compileSdk while keeping the same action.
                            intents += Intent("android.settings.HEALTH_CONNECT_SETTINGS")
                        }
                        intents += Intent("androidx.health.ACTION_HEALTH_CONNECT_SETTINGS")
                        intents += Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:$packageName"))
                        var opened = false
                        for (intent in intents) {
                            try { startActivity(intent); opened = true; break }
                            catch (_: Exception) { }
                        }
                        result.success(opened)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
