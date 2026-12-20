package io.github.muhammadsaqibhanif.ai_read_along

import android.speech.tts.TextToSpeech
import io.flutter.embedding.engine.plugins.FlutterPlugin
import java.util.Locale

// The plugin "takes the job" ReadAlongHostApi: it must have speak() and stop().
class AiReadAlongPlugin : FlutterPlugin, ReadAlongHostApi {
    private var tts: TextToSpeech? = null
    private var ready = false

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        // Tell Pigeon: "this class does the work".
        ReadAlongHostApi.setUp(binding.binaryMessenger, this)
        // Start Android's voice engine. The lambda runs when it is ready.
        tts = TextToSpeech(binding.applicationContext) { status ->
            ready = status == TextToSpeech.SUCCESS
        }
    }

    override fun speak(request: SpeakRequest) {
        val engine = tts ?: return
        if (!ready) return
        engine.language = Locale.forLanguageTag(request.languageTag)
        engine.speak(request.text, TextToSpeech.QUEUE_FLUSH, null, "ai_read_along")
    }

    override fun stop() {
        tts?.stop()
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        ReadAlongHostApi.setUp(binding.binaryMessenger, null)
        tts?.stop()
        tts?.shutdown()
        tts = null
    }
}