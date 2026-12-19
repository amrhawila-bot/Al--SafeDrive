package com.safedrive.safedrive_ai

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.MediaPlayer
import java.io.File
import kotlin.math.PI
import kotlin.math.sin

/**
 * THE single SafeDrive alert tone. Every warning (drowsiness,
 * radar, pothole, seatbelt) plays this exact same loud tone so the
 * driver learns one sound, never a confusing mix.
 *
 * Played on the ALARM stream (audible even when media volume is
 * low / phone is on vibrate for media) at full amplitude: three
 * clear 1000 Hz pulses over ~1.2s. The alarm stream volume is
 * raised to max for the alert and restored afterwards.
 */
object AlertTone {
    @Volatile private var playing = false
    const val PREFS = "safedrive_alert"
    const val KEY_CUSTOM_PATH = "custom_sound_path"
    const val KEY_CUSTOM_NAME = "custom_sound_name"

    fun customSoundFile(context: Context): File? {
        val path = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_CUSTOM_PATH, null) ?: return null
        val file = File(path)
        return if (file.exists() && file.length() > 0) file else null
    }

    /** Custom user sound if set and playable, else the one default tone. */
    fun playAlert(context: Context) {
        val file = customSoundFile(context)
        if (file == null) { play(context); return }
        if (playing) return
        playing = true
        Thread {
            val audioManager =
                context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            val previousVolume =
                audioManager?.getStreamVolume(AudioManager.STREAM_ALARM)
            var player: MediaPlayer? = null
            try {
                val maxVolume =
                    audioManager?.getStreamMaxVolume(AudioManager.STREAM_ALARM)
                if (audioManager != null && maxVolume != null) {
                    audioManager.setStreamVolume(
                        AudioManager.STREAM_ALARM, maxVolume, 0)
                }
                player = MediaPlayer().apply {
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(
                                AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build())
                    setDataSource(file.absolutePath)
                    prepare()
                    start()
                }
                // Cap at 6s so a full song cannot become the alert.
                val capMs = minOf(player.duration.coerceAtLeast(0), 6000)
                Thread.sleep(capMs.toLong() + 100)
            } catch (_: Exception) {
                playing = false
                play(context) // fallback: default loud tone
                return@Thread
            } finally {
                try { player?.stop() } catch (_: Exception) {}
                try { player?.release() } catch (_: Exception) {}
                if (audioManager != null && previousVolume != null) {
                    try {
                        audioManager.setStreamVolume(
                            AudioManager.STREAM_ALARM, previousVolume, 0)
                    } catch (_: Exception) {}
                }
                playing = false
            }
        }.start()
    }

    fun play(context: Context) {
        if (playing) return
        playing = true
        Thread {
            var track: AudioTrack? = null
            val audioManager =
                context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            val previousVolume =
                audioManager?.getStreamVolume(AudioManager.STREAM_ALARM)
            try {
                val maxVolume =
                    audioManager?.getStreamMaxVolume(AudioManager.STREAM_ALARM)
                if (audioManager != null && maxVolume != null) {
                    audioManager.setStreamVolume(
                        AudioManager.STREAM_ALARM, maxVolume, 0
                    )
                }
                val sampleRate = 44100
                val durationSec = 1.2
                val totalSamples = (sampleRate * durationSec).toInt()
                val buffer = ShortArray(totalSamples)
                // Three pulses of the same 1000 Hz tone:
                // on 0.00-0.30, off, on 0.45-0.75, off, on 0.90-1.20
                for (i in 0 until totalSamples) {
                    val t = i.toDouble() / sampleRate
                    val inPulse = (t < 0.30) ||
                        (t in 0.45..0.75) || (t >= 0.90)
                    if (!inPulse) continue
                    // Short fade at pulse edges to avoid clicks.
                    val phaseInPulse = when {
                        t < 0.30 -> t
                        t in 0.45..0.75 -> t - 0.45
                        else -> t - 0.90
                    }
                    val envelope = minOf(1.0, phaseInPulse / 0.02) *
                        minOf(1.0, (0.30 - phaseInPulse) / 0.02)
                    val sample = sin(2 * PI * 1000.0 * t) * envelope
                    buffer[i] = (sample * Short.MAX_VALUE * 0.95).toInt()
                        .toShort()
                }
                track = AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setSampleRate(sampleRate)
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build()
                    )
                    .setBufferSizeInBytes(buffer.size * 2)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()
                track.write(buffer, 0, buffer.size)
                track.play()
                Thread.sleep((durationSec * 1000).toLong() + 100)
            } catch (_: Exception) {
                // Never crash the trip for a sound failure; vibration
                // and the visual banner still fire.
            } finally {
                try { track?.stop() } catch (_: Exception) {}
                try { track?.release() } catch (_: Exception) {}
                if (audioManager != null && previousVolume != null) {
                    try {
                        audioManager.setStreamVolume(
                            AudioManager.STREAM_ALARM, previousVolume, 0
                        )
                    } catch (_: Exception) {}
                }
                playing = false
            }
        }.start()
    }
}
