package app.keepr.chat

import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint

import android.content.Context
import app.keepr.chat.nearby.NearbyChannel
import android.os.Build

class MainActivity : FlutterFragmentActivity() {

    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(base)
    }

    /** Floating call window (picture-in-picture) while a call is on. */
    fun enterCallPip(): Boolean {
        return try {
            enterPictureInPictureMode(
                android.app.PictureInPictureParams.Builder()
                    .setAspectRatio(android.util.Rational(9, 16))
                    .build()
            )
        } catch (_: Throwable) {
            false
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (VibeSystemNative.callActive) enterCallPip()
    }

    override fun onPostCreate(savedInstanceState: android.os.Bundle?) {
        super.onPostCreate(savedInstanceState)
        // photos and videos dragged in from other apps
        VibeDropNative.attach(this)
        // Block screenshots, set before the screen first shows
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        blockScreenshots(prefs.getBoolean("flutter.chat.keepr.block_screenshots", false))
    }

    /** Block screenshots (Settings > Security & sign-in): screenshots and
     *  screen recordings of Keepr come out blank, and so does its preview
     *  in recent apps. */
    fun blockScreenshots(on: Boolean) {
        val flag = android.view.WindowManager.LayoutParams.FLAG_SECURE
        if (on) window.addFlags(flag) else window.clearFlags(flag)
    }

    override fun onResume() {
        super.onResume()
        current = this
        NearbyChannel.checkOpen(intent)
        VibeDropNative.silenceDesktopDrop(this)
        requestHighRefreshRate()
    }

    // Ask Android for the highest refresh rate (90/120 Hz) at the current
    // resolution instead of letting the system pick 60 Hz.
    @Suppress("DEPRECATION")
    fun requestHighRefreshRate() {
        try {
            val display = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                this.display
            } else {
                windowManager.defaultDisplay
            } ?: return
            val current = display.mode
            val best = display.supportedModes
                .filter {
                    it.physicalWidth == current.physicalWidth &&
                        it.physicalHeight == current.physicalHeight
                }
                .let { modes ->
                    // in a call the slowest smooth rate (60 Hz) will do
                    val calm = modes.filter { it.refreshRate >= 59f }
                    if (calmScreen && calm.isNotEmpty()) calm.minByOrNull { it.refreshRate }
                    else {
                        // a tablet's many pixels don't fit 144 times a
                        // second: a steady 120 looks smoother than skipping
                        val big = current.physicalWidth.toLong() *
                            current.physicalHeight > 4_000_000L
                        val fit = modes.filter { !big || it.refreshRate <= 121f }
                        (fit.ifEmpty { modes }).maxByOrNull { it.refreshRate }
                    }
                } ?: return
            val params = window.attributes
            params.preferredDisplayModeId = best.modeId
            // some phones go by the rate rather than the mode
            params.preferredRefreshRate = best.refreshRate
            window.attributes = params
        } catch (_: Throwable) {
        }
    }

    override fun onDestroy() {
        if (current === this) current = null
        super.onDestroy()
    }

    /** Android's "save to" picker (Google Drive, OneDrive, phone) for the backup file. */
    fun pickBackupPlace(name: String) {
        try {
            val i = android.content.Intent(android.content.Intent.ACTION_CREATE_DOCUMENT)
                .addCategory(android.content.Intent.CATEGORY_OPENABLE)
                .setType("application/octet-stream")
                .putExtra(android.content.Intent.EXTRA_TITLE, name)
            @Suppress("DEPRECATION")
            startActivityForResult(i, PICK_BACKUP)
        } catch (_: Throwable) {
            VibeBackupNative.picked(this, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: android.content.Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == PICK_BACKUP) {
            VibeBackupNative.picked(this, if (resultCode == RESULT_OK) data?.data else null)
        }
    }

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        NearbyChannel.checkOpen(intent)
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        return provideEngine(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // do nothing, because the engine was been configured in provideEngine
    }

    // Leaving with Back keeps the app running, so coming back is instant
    // and pushes keep using the same engine.
    override fun createFlutterFragment(): FlutterFragment =
        super.createFlutterFragment().apply {
            arguments?.putBoolean("destroy_engine_with_fragment", false)
        }

    companion object {
        private const val PICK_BACKUP = 4711
        var current: MainActivity? = null
        /** A call is on: no need for 90 or 120 Hz. */
        @Volatile var calmScreen = false
        var engine: FlutterEngine? = null
        fun provideEngine(context: Context): FlutterEngine {
            engine?.let { return it }
            // The engine outlives any one screen (Android rebuilds the
            // screen on theme / colour changes), so it must not hold on to
            // the first Activity: use the app context.
            val app = context.applicationContext
            VibeSystemNative.installCrashRecorder(app)
            val eng = FlutterEngine(app, emptyArray(), true, false)
            eng.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
                override fun onPreEngineRestart() {}
                override fun onEngineWillDestroy() {
                    if (engine === eng) engine = null
                }
            })
            VibeUpdater.register(context, eng)
            VibeBackupNative.register(context, eng)
            VibeSystemNative.register(context, eng)
            VibeDropNative.register(eng)
            NearbyChannel.register(context, eng)
            // revives Keepr every 15 min if the phone stopped it
            VibeCheckWorker.schedule(app)
            engine = eng
            return eng
        }

        /** The app's engine, started if needed: UnifiedPush pushes run in
         *  it instead of in an engine of their own. */
        fun provideRunningEngine(context: Context): FlutterEngine {
            engine?.let { return it }
            val eng = provideEngine(context)
            eng.localizationPlugin.sendLocalesToFlutter(
                context.resources.configuration
            )
            eng.dartExecutor.executeDartEntrypoint(DartEntrypoint.createDefault())
            return eng
        }
    }
}
