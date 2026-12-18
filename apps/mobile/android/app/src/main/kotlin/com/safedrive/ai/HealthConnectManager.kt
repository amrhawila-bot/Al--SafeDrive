package com.safedrive.ai

import android.content.Context
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.OxygenSaturationRecord
import androidx.health.connect.client.records.SkinTemperatureRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import java.time.Duration
import java.time.Instant

/**
 * Phase 2: Android Health Connect bridge (read-only).
 * APIs per official docs: developer.android.com/health-and-fitness/health-connect
 * Wearable data is contextual evidence only, never a diagnosis.
 * Registration: see MainActivity snippet in android/README.md.
 * Permissions must be declared in AndroidManifest.xml (snippet in README).
 */
class HealthConnectManager(private val context: Context) {

    companion object {
        val READ_PERMISSIONS: Set<String> = setOf(
            HealthPermission.getReadPermission(HeartRateRecord::class),
            HealthPermission.getReadPermission(StepsRecord::class),
            HealthPermission.getReadPermission(SleepSessionRecord::class),
            HealthPermission.getReadPermission(OxygenSaturationRecord::class),
            HealthPermission.getReadPermission(SkinTemperatureRecord::class),
        )
    }

    /** available | unavailable | update_required */
    fun availability(): String =
        when (HealthConnectClient.getSdkStatus(context)) {
            HealthConnectClient.SDK_AVAILABLE -> "available"
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED ->
                "update_required"
            else -> "unavailable"
        }

    private fun clientOrNull(): HealthConnectClient? =
        if (availability() == "available") HealthConnectClient.getOrCreate(context)
        else null

    /** Actual recording device from record metadata, when the
     *  writing app supplied it. Nulls stay null — never invented. */
    private fun deviceFields(
        rec: androidx.health.connect.client.records.Record
    ): Map<String, Any?> {
        val device = rec.metadata.device
        return mapOf(
            "deviceManufacturer" to device?.manufacturer,
            "deviceModel" to device?.model,
            "deviceType" to device?.type,
        )
    }

    suspend fun grantedPermissions(): Set<String> =
        clientOrNull()?.permissionController?.getGrantedPermissions() ?: emptySet()

    /** granted only if every requested read permission is granted. */
    suspend fun permissionState(): String {
        val granted = grantedPermissions()
        return when {
            granted.isNotEmpty() -> "granted" // partial grant: read granted types only
            else -> "not_requested"
        }
    }

    /**
     * Latest reading per type within [hours]. Types without permission,
     * without data, or unsupported on the device are simply absent —
     * values are never fabricated. Skin temperature is feature-gated on
     * some devices; failures for one type do not fail the whole read.
     */
    suspend fun readLatest(hours: Long = 24): List<Map<String, Any?>> {
        val client = clientOrNull() ?: return emptyList()
        val granted = grantedPermissions()
        val end = Instant.now()
        val range = TimeRangeFilter.between(end.minus(Duration.ofHours(hours)), end)
        val out = mutableListOf<Map<String, Any?>>()

        suspend fun <T : androidx.health.connect.client.records.Record> latest(
            type: kotlin.reflect.KClass<T>,
            permission: String,
            extract: (T) -> Map<String, Any?>?,
        ) {
            if (permission !in granted) return
            try {
                val resp = client.readRecords(
                    ReadRecordsRequest(recordType = type, timeRangeFilter = range)
                )
                resp.records.mapNotNull(extract)
                    .maxByOrNull { it["timestampMs"] as Long }
                    ?.let(out::add)
            } catch (e: Exception) {
                // Unsupported/denied type: absent, not fabricated.
            }
        }

        latest(HeartRateRecord::class,
            HealthPermission.getReadPermission(HeartRateRecord::class)) { rec ->
            rec.samples.maxByOrNull { it.time }?.let { s ->
                mapOf(
                    "type" to "heart_rate", "value" to s.beatsPerMinute.toDouble(),
                    "unit" to "bpm", "timestampMs" to s.time.toEpochMilli(),
                    "source" to "health_connect",
                    "origin" to rec.metadata.dataOrigin.packageName,
                ) + deviceFields(rec)
            }
        }
        latest(StepsRecord::class,
            HealthPermission.getReadPermission(StepsRecord::class)) { rec ->
            mapOf(
                "type" to "steps", "value" to rec.count.toDouble(),
                "unit" to "count", "timestampMs" to rec.endTime.toEpochMilli(),
                "source" to "health_connect",
                "origin" to rec.metadata.dataOrigin.packageName,
            ) + deviceFields(rec)
        }
        latest(SleepSessionRecord::class,
            HealthPermission.getReadPermission(SleepSessionRecord::class)) { rec ->
            val minutes = Duration.between(rec.startTime, rec.endTime).toMinutes()
            mapOf(
                "type" to "sleep_minutes", "value" to minutes.toDouble(),
                "unit" to "min", "timestampMs" to rec.endTime.toEpochMilli(),
                "source" to "health_connect",
                "origin" to rec.metadata.dataOrigin.packageName,
            ) + deviceFields(rec)
        }
        latest(OxygenSaturationRecord::class,
            HealthPermission.getReadPermission(OxygenSaturationRecord::class)) { rec ->
            mapOf(
                "type" to "spo2", "value" to rec.percentage.value,
                "unit" to "%", "timestampMs" to rec.time.toEpochMilli(),
                "source" to "health_connect",
                "origin" to rec.metadata.dataOrigin.packageName,
            ) + deviceFields(rec)
        }
        latest(SkinTemperatureRecord::class,
            HealthPermission.getReadPermission(SkinTemperatureRecord::class)) { rec ->
            // Baseline may be null; without it only deltas exist, which we
            // do not present as an absolute temperature.
            val baseline = rec.baseline ?: return@latest null
            mapOf(
                "type" to "skin_temperature",
                "value" to baseline.inCelsius,
                "unit" to "°C", "timestampMs" to rec.endTime.toEpochMilli(),
                "source" to "health_connect",
                "origin" to rec.metadata.dataOrigin.packageName,
            ) + deviceFields(rec)
        }
        return out
    }
}
