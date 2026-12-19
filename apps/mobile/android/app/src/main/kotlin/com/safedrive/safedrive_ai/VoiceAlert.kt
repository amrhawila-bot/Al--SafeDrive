package com.safedrive.safedrive_ai

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale

/**
 * Loud Arabic voice alerts ("انتبه، في رادار بعد كيلو ونص") on the
 * ALARM stream, after the one alert tone. Overlaps are dropped:
 * if a phrase is speaking, a new one is ignored instead of
 * stacking. If Arabic TTS is unavailable on the device, the tone
 * alone still fires (honest fallback, no fake voice claim).
 */
object VoiceAlert {
    private var tts: TextToSpeech? = null
    private var ready = false
    @Volatile private var speaking = false
    private val handler = Handler(Looper.getMainLooper())

    fun speak(context: Context, text: String, urgent: Boolean = false) {
        // Maximum alarm-stream volume is set in utter(); the one
        // alert tone plays first. Urgent drowsiness speech
        // interrupts a radar/hazard phrase and repeats once,
        // because a sleeping driver needs words, not a beep.
        AlertTone.playAlert(context)
        if (speaking && !urgent) return
        if (urgent) {
            try { tts?.stop() } catch (_: Exception) {}
        }
        speaking = true
        val spoken = if (urgent) "$text. $text" else text
        handler.postDelayed(
            { doSpeak(context, spoken) }, if (urgent) 250L else 1350L)
    }

    private fun doSpeak(context: Context, text: String) {
        val appContext = context.applicationContext
        val existing = tts
        if (existing != null && ready) {
            utter(appContext, existing, text)
            return
        }
        val engine = TextToSpeech(appContext) { status ->
            val created = tts
            if (status == TextToSpeech.SUCCESS && created != null) {
                val arabicEgypt = Locale.Builder()
                    .setLanguage("ar").setRegion("EG").build()
                val result = created.setLanguage(arabicEgypt)
                if (result == TextToSpeech.LANG_MISSING_DATA ||
                    result == TextToSpeech.LANG_NOT_SUPPORTED
                ) {
                    created.setLanguage(
                        Locale.Builder().setLanguage("ar").build())
                }
                created.setSpeechRate(0.95f)
                created.setPitch(1.0f)
                ready = true
                utter(appContext, created, text)
            } else {
                speaking = false
            }
        }
        tts = engine
    }

    private fun utter(context: Context, engine: TextToSpeech, text: String) {
        val audioManager =
            context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val previousVolume =
            audioManager?.getStreamVolume(AudioManager.STREAM_ALARM)
        try {
            val maxVolume =
                audioManager?.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            if (audioManager != null && maxVolume != null) {
                audioManager.setStreamVolume(
                    AudioManager.STREAM_ALARM, maxVolume, 0)
            }
            engine.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            engine.setOnUtteranceProgressListener(
                object : UtteranceProgressListener() {
                    override fun onStart(id: String?) {}
                    override fun onDone(id: String?) { finish() }
                    @Deprecated("Deprecated in Java")
                    override fun onError(id: String?) { finish() }
                    private fun finish() {
                        if (audioManager != null && previousVolume != null) {
                            try {
                                audioManager.setStreamVolume(
                                    AudioManager.STREAM_ALARM,
                                    previousVolume, 0)
                            } catch (_: Exception) {}
                        }
                        speaking = false
                    }
                }
            )
            val params = Bundle().apply {
                putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, 1.0f)
                putInt(
                    TextToSpeech.Engine.KEY_PARAM_STREAM,
                    AudioManager.STREAM_ALARM
                )
            }
            val result = engine.speak(
                text, TextToSpeech.QUEUE_FLUSH, params, "safedrive-alert")
            if (result != TextToSpeech.SUCCESS) speaking = false
        } catch (_: Exception) {
            speaking = false
        }
    }
}
