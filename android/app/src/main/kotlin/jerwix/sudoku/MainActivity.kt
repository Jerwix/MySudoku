package jerwix.sudoku

import android.media.AudioAttributes
import android.media.SoundPool
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pool: SoundPool? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val sounds = SoundPool.Builder().setMaxStreams(3).setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        ).build()
        pool = sounds
        val ids = intArrayOf(R.raw.tap, R.raw.place, R.raw.solved).map { sounds.load(this, it, 1) }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sudoku").setMethodCallHandler { call, result ->
            when (call.method) {
                "filesDir" -> result.success(filesDir.path)
                "awake" -> {
                    val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                    if (call.arguments as Boolean) window.addFlags(flag) else window.clearFlags(flag)
                    result.success(null)
                }
                "sound" -> {
                    sounds.play(ids[call.arguments as Int], 1f, 1f, 1, 0, 1f)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        pool?.release()
        pool = null
        super.onDestroy()
    }
}
