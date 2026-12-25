package io.github.muhammadsaqibhanif.ai_read_along

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.os.Handler

// Android gives the sound to one app at a time ("audio focus").
// We ask for it before reading, and give it back at the end.
internal class SoundFocus(
    context: Context,
    private val mainThread: Handler,
    private val onLost: () -> Unit,
    private val onBack: () -> Unit,
) {
    private val manager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    // What we asked Android for. null = we have no open request.
    private var mode: ReadAlongAudioMode? = null
    private var request: AudioFocusRequest? = null // only from Android 8
    private var hasSound = false

    private val listener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_GAIN -> {
                hasSound = true
                onBack()
            }
            // Another app starts to play. Android will not tell us when it ends.
            AudioManager.AUDIOFOCUS_LOSS -> {
                release()
                onLost()
            }
            // Short: a phone call or a message sound. AUDIOFOCUS_GAIN comes later.
            else -> {
                hasSound = false
                onLost()
            }
        }
    }

    // False = we cannot read now, because of a phone call.
    fun take(newMode: ReadAlongAudioMode): Boolean {
        if (hasSound && newMode == mode) return true
        release()
        val kind = when (newMode) {
            ReadAlongAudioMode.PAUSE_OTHERS -> AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
            ReadAlongAudioMode.DUCK_OTHERS ->
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
            else -> return true // we do not ask
        }
        mode = newMode
        hasSound = ask(kind) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        if (hasSound) return true
        release()
        // New Android versions also say no to an app in the background.
        // Then we try to read, as if we had not asked.
        return !isInCall()
    }

    private fun ask(kind: Int): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            return manager.requestAudioFocus(listener, AudioManager.STREAM_MUSIC, kind)
        }
        val newRequest = AudioFocusRequest.Builder(kind)
            .setAudioAttributes(speechAttributes)
            // Two voices at the same time are hard to understand, so we pause.
            .setWillPauseWhenDucked(true)
            .setOnAudioFocusChangeListener(listener, mainThread)
            .build()
        request = newRequest
        return manager.requestAudioFocus(newRequest)
    }

    fun release() {
        if (mode == null) return
        mode = null
        hasSound = false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            manager.abandonAudioFocus(listener)
        } else {
            request?.let { manager.abandonAudioFocusRequest(it) }
            request = null
        }
    }

    // Also true for a call in another app, for example WhatsApp.
    private fun isInCall() = manager.mode in listOf(
        AudioManager.MODE_RINGTONE,
        AudioManager.MODE_IN_CALL,
        AudioManager.MODE_IN_COMMUNICATION,
    )

    companion object {
        val speechAttributes: AudioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
    }
}
