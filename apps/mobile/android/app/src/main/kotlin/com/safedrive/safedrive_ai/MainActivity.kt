package com.safedrive.safedrive_ai

import androidx.health.connect.client.PermissionController
import com.safedrive.ai.HealthConnectManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

// FlutterFragmentActivity (FragmentActivity -> ComponentActivity) provides
// registerForActivityResult used below; plain FlutterActivity does not.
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
                    else -> result.notImplemented()
                }
            }
    }
}
