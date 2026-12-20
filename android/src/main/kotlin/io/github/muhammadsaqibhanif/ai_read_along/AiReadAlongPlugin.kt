package io.github.muhammadsaqibhanif.ai_read_along

import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.embedding.engine.plugins.FlutterPlugin
import java.util.Locale
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

// The plugin "takes the job" ReadAlongHostApi: it must have speak() and stop().
class AiReadAlongPlugin : FlutterPlugin, ReadAlongHostApi {
    private var tts: TextToSpeech? = null
    private var ready = false
    // The "phone line" back to Dart (word events go through it).
    private var flutterApi: ReadAlongFlutterApi? = null
    // Messages to Dart must be sent from the main thread.
    private val scope = CoroutineScope(Dispatchers.Main)

    // Android calls this while the voice speaks.
    private val listener = object : UtteranceProgressListener() {
        override fun onStart(utteranceId: String?) {}

        override fun onDone(utteranceId: String?) {
            scope.launch { runCatching { flutterApi?.onDone() } }
        }

        @Deprecated("Deprecated in Java")
        override fun onError(utteranceId: String?) {}

        override fun onRangeStart(utteranceId: String?, start: Int, end: Int, frame: Int) {
            scope.launch { runCatching { flutterApi?.onWordRange(start.toLong(), end.toLong()) } }
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        // Tell Pigeon: "this class does the work".
        ReadAlongHostApi.setUp(binding.binaryMessenger, this)
        flutterApi = ReadAlongFlutterApi(binding.binaryMessenger)
        // Start Android's voice engine. The lambda runs when it is ready.
        tts = TextToSpeech(binding.applicationContext) { status ->
            ready = status == TextToSpeech.SUCCESS
            if (ready) tts?.setOnUtteranceProgressListener(listener)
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
        scope.cancel()
        tts?.stop()
        tts?.shutdown()
        tts = null
        flutterApi = null
    }
}