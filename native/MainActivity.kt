package com.dashavataram.dashavataram_planner

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.speech.RecognizerIntent
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

/** Voice notes, dictation and story narration, using only what Android already provides. */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var recorder: MediaRecorder? = null
    private var recordingFile: File? = null
    private var player: MediaPlayer? = null
    private var micResult: MethodChannel.Result? = null
    private var micNote: String? = null
    private var speechResult: MethodChannel.Result? = null
    private val main = Handler(Looper.getMainLooper())
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var narration = 0 // Marks messages from an earlier narration as stale.

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "planner/voice")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "record" -> askToRecord(call.arguments as String, result)
                    "stopRecording" -> result.success(finishRecording())
                    "play" -> {
                        play(call.arguments as String)
                        result.success(true)
                    }
                    "stopPlaying" -> {
                        stopPlaying()
                        result.success(true)
                    }
                    "delete" -> {
                        stopPlaying()
                        result.success(noteFile(call.arguments as String).delete())
                    }
                    "narrate" -> narrate(
                        call.argument<List<String>>("lines")!!,
                        call.argument<Int>("from")!!,
                        result
                    )
                    "stopNarration" -> {
                        narration++
                        tts?.stop()
                        result.success(true)
                    }
                    "installVoice" -> {
                        startActivity(Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA))
                        result.success(true)
                    }
                    "dictate" -> dictate(call.arguments as String, result)
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("voice", e.message, null)
            }
        }
    }

    // Kept out of Android's cloud backup: large audio could exceed its size
    // limit and stop the written diary from being backed up.
    private fun noteFile(id: String): File {
        require(id.matches(Regex("[0-9-]+"))) { "Bad note id" }
        val dir = File(noBackupFilesDir, "voice")
        dir.mkdirs()
        return File(dir, "$id.m4a")
    }

    private fun askToRecord(id: String, result: MethodChannel.Result) {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            startRecording(id)
            result.success(true)
        } else {
            micResult?.success(false)
            micResult = result
            micNote = id
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), MIC)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != MIC) return
        val result = micResult ?: return
        val id = micNote
        micResult = null
        micNote = null
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (!granted || id == null) {
            result.success(false)
            return
        }
        try {
            startRecording(id)
            result.success(true)
        } catch (e: Exception) {
            result.error("voice", e.message, null)
        }
    }

    private fun startRecording(id: String) {
        stopPlaying()
        finishRecording()
        val file = noteFile(id)
        @Suppress("DEPRECATION")
        val r = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(this) else MediaRecorder()
        try {
            r.setAudioSource(MediaRecorder.AudioSource.MIC)
            r.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            r.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            r.setAudioEncodingBitRate(64000)
            r.setAudioSamplingRate(44100)
            r.setOutputFile(file.absolutePath)
            r.prepare()
            r.start()
        } catch (e: Exception) {
            r.release()
            file.delete()
            throw e
        }
        recorder = r
        recordingFile = file
    }

    /** True when a playable recording was saved. */
    private fun finishRecording(): Boolean {
        val r = recorder ?: return false
        recorder = null
        val saved = try {
            r.stop()
            true
        } catch (e: RuntimeException) {
            // Android throws when stopped before any sound was captured.
            recordingFile?.delete()
            false
        }
        r.release()
        recordingFile = null
        return saved
    }

    private fun play(id: String) {
        stopPlaying()
        val p = MediaPlayer()
        player = p
        p.setDataSource(noteFile(id).absolutePath)
        p.setOnCompletionListener {
            stopPlaying()
            channel?.invokeMethod("playbackDone", null)
        }
        p.prepare()
        p.start()
    }

    private fun stopPlaying() {
        player?.release()
        player = null
    }

    private fun narrate(lines: List<String>, from: Int, result: MethodChannel.Result) {
        val ready = tts
        if (ready != null && ttsReady) {
            speak(ready, lines, from, result)
            return
        }
        tts = TextToSpeech(this) { status ->
            main.post {
                val engine = tts
                if (status == TextToSpeech.SUCCESS && engine != null) {
                    ttsReady = true
                    speak(engine, lines, from, result)
                } else {
                    result.error("noTelugu", "No text-to-speech engine", null)
                }
            }
        }
    }

    private fun speak(
        engine: TextToSpeech, lines: List<String>, from: Int, result: MethodChannel.Result
    ) {
        if (engine.setLanguage(Locale("te", "IN")) < TextToSpeech.LANG_AVAILABLE) {
            result.error("noTelugu", "No Telugu voice installed", null)
            return
        }
        engine.setSpeechRate(0.9f)
        narration++
        val run = narration
        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            private fun tell(method: String, value: Any?) {
                main.post { if (run == narration) channel?.invokeMethod(method, value) }
            }

            override fun onStart(utteranceId: String?) {
                val index = utteranceId?.toIntOrNull() ?: return
                tell("sentence", index)
            }

            override fun onDone(utteranceId: String?) {
                if (utteranceId == (lines.size - 1).toString()) tell("narrationDone", null)
            }

            @Deprecated("Deprecated in Android, but still required")
            override fun onError(utteranceId: String?) {
                tell("narrationDone", null)
            }
        })
        engine.stop()
        for (i in from until lines.size) {
            engine.speak(lines[i], TextToSpeech.QUEUE_ADD, null, i.toString())
        }
        result.success(true)
    }

    private fun dictate(language: String, result: MethodChannel.Result) {
        speechResult?.success(null)
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
            )
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
        speechResult = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, SPEECH)
        } catch (e: ActivityNotFoundException) {
            speechResult = null
            result.error("missing", "No speech recogniser on this phone", null)
        }
    }

    @Deprecated("Deprecated in Android, still what FlutterActivity supports")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != SPEECH) return
        val words = if (resultCode == Activity.RESULT_OK) {
            data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
        } else {
            null
        }
        speechResult?.success(words)
        speechResult = null
    }

    // Leaving the app ends the recording safely instead of losing it.
    override fun onStop() {
        if (recorder != null) {
            channel?.invokeMethod("recordingStopped", finishRecording())
        }
        if (player != null) {
            stopPlaying()
            channel?.invokeMethod("playbackDone", null)
        }
        super.onStop()
    }

    override fun onDestroy() {
        narration++
        tts?.shutdown()
        tts = null
        ttsReady = false
        super.onDestroy()
    }

    companion object {
        private const val MIC = 4101
        private const val SPEECH = 4102
    }
}
