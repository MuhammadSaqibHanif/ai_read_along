package io.github.muhammadsaqibhanif.ai_read_along

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import java.util.Locale

// The plugin "takes the job" ReadAlongHostApi: it does what Dart asks.
// ActivityAware = Flutter gives us the screen, so we can open the settings.
class AiReadAlongPlugin : FlutterPlugin, ActivityAware, ReadAlongHostApi {
    private var tts: TextToSpeech? = null

    // The screen of the app. null = the app has no screen now.
    private var activity: Activity? = null

    // Android needs a moment to start the voice engine. null = still starting.
    private var engineStatus: Int? = null

    // Work that came too early. We do it when the engine is ready.
    private val waiting = mutableListOf<() -> Unit>()

    // Changes on every speak and stop, so we can see that a waiting speak is old.
    private var turn = 0

    // The language of the newest speak, to explain an error.
    private var speakingLocale: Locale? = null

    // The "phone line" back to Dart (word events go through it).
    private var flutterApi: ReadAlongFlutterApi? = null

    // Shares the sound with other apps. null = the plugin is not attached.
    private var soundFocus: SoundFocus? = null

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
            sendError(utteranceId, "Android speech error $errorCode", errorCode)
    }

    private fun send(utteranceId: String?, event: (ReadAlongFlutterApi, Long) -> Unit) {
        val id = utteranceId?.toLongOrNull() ?: return
        mainThread.post { flutterApi?.let { event(it, id) } }
    }

    private fun sendError(utteranceId: String?, message: String, errorCode: Int? = null) =
        send(utteranceId) { api, id -> api.onError(id, reason(errorCode), message) {} }

    // Without the downloaded voice, Android tries the internet and can fail with
    // many different numbers. The useful answer is then: download the voice.
    private fun reason(errorCode: Int?): String {
        val engine = tts
        val locale = speakingLocale
        // Maybe this voice is gone. Without a number it was only a stop.
        if (errorCode != null) betterVoices.clear()
        return when {
            errorCode == TextToSpeech.ERROR_NOT_INSTALLED_YET -> "voice-not-installed"
            errorCode != null && engine != null && locale != null &&
                isDownloadMissing(voicesOf(engine), locale) -> "voice-not-installed"
            errorCode == TextToSpeech.ERROR_NETWORK ||
                errorCode == TextToSpeech.ERROR_NETWORK_TIMEOUT -> "no-internet"
            else -> "synthesis-failed"
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        // Tell Pigeon: "this class does the work".
        ReadAlongHostApi.setUp(binding.binaryMessenger, this)
        flutterApi = ReadAlongFlutterApi(binding.binaryMessenger)
        soundFocus = SoundFocus(
            binding.applicationContext,
            mainThread,
            onLost = { flutterApi?.onAudioLost {} },
            onBack = { flutterApi?.onAudioBack {} },
        )
        // Start Android's voice engine. The lambda runs when it is ready.
        tts = TextToSpeech(binding.applicationContext) { status ->
            // "post" = do it a bit later, because `tts` may not be set yet.
            mainThread.post {
                engineStatus = status
                tts?.setOnUtteranceProgressListener(listener)
                tts?.setAudioAttributes(SoundFocus.speechAttributes)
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
            engine.setPitch(request.pitch.toFloat()) // 1.0 = normal
            val sound = Bundle()
            sound.putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, request.volume.toFloat())
            val locale = Locale.forLanguageTag(request.languageTag)
            speakingLocale = locale
            val support = engine.setLanguage(locale)
            if (support >= TextToSpeech.LANG_AVAILABLE) {
                betterVoice(engine, request)?.let { engine.setVoice(it) }
            }
            val error = when {
                support == TextToSpeech.LANG_MISSING_DATA -> "voice-not-installed"
                support == TextToSpeech.LANG_NOT_SUPPORTED -> "language-not-supported"
                soundFocus?.take(request.audioMode) == false -> "audio-busy"
                engine.speak(
                    request.text,
                    TextToSpeech.QUEUE_FLUSH,
                    sound,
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

    // The voices we already looked for. The list of voices is long (over 400), so
    // we do not search it for every sentence. null = the phone's own choice is good.
    private val betterVoices = mutableMapOf<Pair<String, String?>, Voice?>()

    private fun betterVoice(engine: TextToSpeech, request: SpeakRequest): Voice? {
        val key = request.languageTag to request.voiceId
        // Not getOrPut: it would search again when the saved answer is null.
        if (key !in betterVoices) {
            betterVoices[key] = findBetterVoice(engine, request.voiceId)
        }
        return betterVoices[key]
    }

    // The voice that the app has chosen. Without one, we take an offline voice if
    // the phone wants to use the internet.
    private fun findBetterVoice(engine: TextToSpeech, voiceId: String?): Voice? {
        val here = voicesOf(engine).filter { isInstalled(it) }
        here.find { it.name == voiceId }?.let { return it }
        val normal = runCatching { engine.voice }.getOrNull() ?: return null
        if (!normal.isNetworkConnectionRequired) return null
        return here
            .filter { it.locale == normal.locale && !it.isNetworkConnectionRequired }
            .maxByOrNull { it.quality }
    }

    override fun isLanguageAvailable(
        languageTag: String,
        callback: (Result<Boolean>) -> Unit,
    ) = whenReady(callback) { engine ->
        val support = engine.isLanguageAvailable(Locale.forLanguageTag(languageTag))
        callback(Result.success(support >= TextToSpeech.LANG_AVAILABLE))
    }

    // isLanguageAvailable can say "yes" before the voice is on the phone.
    // So we also look at the list of voices.
    override fun voiceStatus(
        languageTag: String,
        callback: (Result<VoiceStatus>) -> Unit,
    ) = whenReady(callback) { engine ->
        betterVoices.clear() // maybe there are new voices now
        val locale = Locale.forLanguageTag(languageTag)
        val support = engine.isLanguageAvailable(locale)
        val status = when {
            support == TextToSpeech.LANG_MISSING_DATA -> VoiceStatus.NEEDS_DOWNLOAD
            support < TextToSpeech.LANG_AVAILABLE -> VoiceStatus.NOT_SUPPORTED
            isDownloadMissing(voicesOf(engine), locale) -> VoiceStatus.NEEDS_DOWNLOAD
            else -> VoiceStatus.READY
        }
        callback(Result.success(status))
    }

    // True if this language has offline voices, but none is downloaded.
    private fun isDownloadMissing(all: List<Voice>, locale: Locale): Boolean {
        val language = all.filter { it.locale.language == locale.language }
        // For "en-GB" look at the British voices, if there are any.
        val country = language.filter { it.locale.country == locale.country }
        val offline = country.ifEmpty { language }
            .filter { !it.isNetworkConnectionRequired }
        return offline.isNotEmpty() && offline.none { isInstalled(it) }
    }

    private fun isInstalled(voice: Voice) =
        TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in voice.features.orEmpty()

    // Some speech engines return null or crash here. Then the list is empty.
    private fun voicesOf(engine: TextToSpeech): List<Voice> =
        runCatching { engine.voices?.filterNotNull() }.getOrNull().orEmpty()

    override fun voices(callback: (Result<List<VoiceData>>) -> Unit) =
        whenReady(callback) { engine ->
            betterVoices.clear() // maybe there are new voices now
            val list = voicesOf(engine).map {
                VoiceData(
                    id = it.name,
                    name = it.name,
                    languageTag = it.locale.toLanguageTag(),
                    quality = it.quality.toLong(),
                    needsInternet = it.isNetworkConnectionRequired,
                    isInstalled = isInstalled(it),
                )
            }
            callback(Result.success(list))
        }

    // Opens the voice list of the speech engine, or else the phone settings.
    override fun openVoiceDownload(callback: (Result<Boolean>) -> Unit) =
        whenReady(callback) { engine ->
            val download = Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA)
                .setPackage(engine.defaultEngine)
            val settings = Intent("com.android.settings.TTS_SETTINGS")
            callback(Result.success(open(download) || open(settings)))
        }

    // False if this phone does not have the screen, or does not let us open it.
    private fun open(intent: Intent): Boolean {
        val screen = activity ?: return false
        return runCatching { screen.startActivity(intent) }.isSuccess
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    override fun maxInputLength(): Long = TextToSpeech.getMaxSpeechInputLength().toLong()

    override fun stop() {
        turn++
        tts?.stop()
    }

    override fun releaseAudio() {
        soundFocus?.release()
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        ReadAlongHostApi.setUp(binding.binaryMessenger, null)
        mainThread.removeCallbacksAndMessages(null)
        waiting.clear()
        tts?.stop()
        tts?.shutdown()
        tts = null
        soundFocus?.release()
        soundFocus = null
        flutterApi = null
    }
}
