package io.github.muhammadsaqibhanif.ai_read_along

import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.embedding.engine.plugins.FlutterPlugin
import java.util.Locale

// The plugin "takes the job" ReadAlongHostApi: it does what Dart asks.
class AiReadAlongPlugin : FlutterPlugin, ReadAlongHostApi {
    private var tts: TextToSpeech? = null

    // Android needs a moment to start the voice engine. null = still starting.
    private var engineStatus: Int? = null

    // Work that came too early. We do it when the engine is ready.
    private val waiting = mutableListOf<() -> Unit>()

    // Changes on every speak and stop, so we can see that a waiting speak is old.
    private var turn = 0

    // The "phone line" back to Dart (word events go through it).
    private var flutterApi: ReadAlongFlutterApi? = null

    // Messages to Dart must be sent from the main thread.
    private val mainThread = Handler(Looper.getMainLooper())

    // Android calls this while the voice speaks.
    private val listener = object : UtteranceProgressListener() {
        override fun onStart(utteranceId: String?) {}

        override fun onDone(utteranceId: String?) =
            send(utteranceId) { api, id -> api.onDone(id) {} }

        override fun onRangeStart(utteranceId: String?, start: Int, end: Int, frame: Int) =
            send(utteranceId) { api, id ->
                api.onWordRange(id, start.toLong(), end.toLong()) {}
            }

        // After our own stop(), Dart ignores this id. So this error reaches
        // the app only when Android itself stopped the voice.
        override fun onStop(utteranceId: String?, interrupted: Boolean) =
            sendError(utteranceId, "Android stopped the voice")

        @Deprecated("Deprecated in Java")
        override fun onError(utteranceId: String?) =
            sendError(utteranceId, "Android speech error")

        override fun onError(utteranceId: String?, errorCode: Int) =
            sendError(utteranceId, "Android speech error $errorCode")
    }

    private fun send(utteranceId: String?, event: (ReadAlongFlutterApi, Long) -> Unit) {
        val id = utteranceId?.toLongOrNull() ?: return
        mainThread.post { flutterApi?.let { event(it, id) } }
    }

    private fun sendError(utteranceId: String?, message: String) =
        send(utteranceId) { api, id -> api.onError(id, "synthesis-failed", message) {} }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        // Tell Pigeon: "this class does the work".
        ReadAlongHostApi.setUp(binding.binaryMessenger, this)
        flutterApi = ReadAlongFlutterApi(binding.binaryMessenger)
        // Start Android's voice engine. The lambda runs when it is ready.
        tts = TextToSpeech(binding.applicationContext) { status ->
            // "post" = do it a bit later, because `tts` may not be set yet.
            mainThread.post {
                engineStatus = status
                tts?.setOnUtteranceProgressListener(listener)
                val work = waiting.toList()
                waiting.clear()
                work.forEach { it() }
            }
        }
    }

    // Does the work now, or later when the engine is ready.
    private fun <T> whenReady(
        callback: (Result<T>) -> Unit,
        work: (TextToSpeech) -> Unit,
    ) {
        if (engineStatus == null) {
            waiting.add { whenReady(callback, work) }
            return
        }
        val engine = tts
        if (engineStatus != TextToSpeech.SUCCESS || engine == null) {
            callback(Result.failure(FlutterError("engine-unavailable", "No speech engine")))
            return
        }
        work(engine)
    }

    override fun speak(request: SpeakRequest, callback: (Result<Unit>) -> Unit) {
        val myTurn = ++turn
        whenReady(callback) { engine ->
            // A stop or a newer speak came while we waited: do nothing.
            if (myTurn != turn) {
                callback(Result.success(Unit))
                return@whenReady
            }
            engine.setSpeechRate(request.speed.toFloat()) // 1.0 = normal
            val support = engine.setLanguage(Locale.forLanguageTag(request.languageTag))
            val error = when {
                support == TextToSpeech.LANG_MISSING_DATA -> "voice-not-installed"
                support == TextToSpeech.LANG_NOT_SUPPORTED -> "language-not-supported"
                engine.speak(
                    request.text,
                    TextToSpeech.QUEUE_FLUSH,
                    null,
                    request.utteranceId.toString(),
                ) != TextToSpeech.SUCCESS -> "synthesis-failed"
                else -> null
            }
            if (error == null) {
                callback(Result.success(Unit))
            } else {
                callback(Result.failure(FlutterError(error, "Cannot speak ${request.languageTag}")))
            }
        }
    }

    override fun isLanguageAvailable(
        languageTag: String,
        callback: (Result<Boolean>) -> Unit,
    ) = whenReady(callback) { engine ->
        val support = engine.isLanguageAvailable(Locale.forLanguageTag(languageTag))
        callback(Result.success(support >= TextToSpeech.LANG_AVAILABLE))
    }

    override fun maxInputLength(): Long = TextToSpeech.getMaxSpeechInputLength().toLong()

    override fun stop() {
        turn++
        tts?.stop()
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        ReadAlongHostApi.setUp(binding.binaryMessenger, null)
        mainThread.removeCallbacksAndMessages(null)
        waiting.clear()
        tts?.stop()
        tts?.shutdown()
        tts = null
        flutterApi = null
    }
}
