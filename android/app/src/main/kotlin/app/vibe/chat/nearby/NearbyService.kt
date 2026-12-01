// SPDX-License-Identifier: AGPL-3.0-or-later
// Nearby on Android: a foreground service ("Nearby is on", with Stop) keeps
// the radio going when Keepr is closed; the app talks to it through
// keepr/nearby. Keys and messages are kept encrypted with a key that never
// leaves the phone's keystore.
package app.keepr.chat.nearby

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.bluetooth.BluetoothAdapter
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.Manifest
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import androidx.core.content.ContextCompat
import android.location.LocationManager
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.util.Log
import androidx.core.app.NotificationCompat
import app.keepr.chat.R
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal object Names {
    private val first = listOf(
        "quiet", "sunny", "blue", "red", "tall", "swift", "calm", "brave", "gentle", "lucky",
        "bright", "clever", "merry", "bold", "kind", "happy", "mellow", "nimble", "silent", "tiny",
        "wild", "witty", "cosy", "eager", "jolly", "keen", "lively", "rosy", "amber", "silver",
        "golden", "green", "violet", "misty", "snowy", "dusty", "velvet", "lazy", "early", "late",
    )
    private val second = listOf(
        "fox", "owl", "kite", "panda", "pine", "bear", "wolf", "lynx", "finch", "robin",
        "hare", "deer", "maple", "cedar", "birch", "wren", "lark", "moth", "bee", "tiger",
        "koala", "yak", "crane", "sparrow", "badger", "pony", "hedgehog", "raven", "comet", "fern",
        "willow", "aspen", "falcon", "gecko", "lemur", "bison", "pika", "quail", "tapir", "zebra",
    )

    fun random() = "${first.random()}-${second.random()}"
}

internal class NearbyStore(ctx: Context) {
    private val prefs = ctx.getSharedPreferences("keepr_nearby", Context.MODE_PRIVATE)
    private val file = File(ctx.filesDir, "nearby/state.bin")

    var wanted: Boolean
        get() = prefs.getBoolean("on", false)
        set(v) { prefs.edit().putBoolean("on", v).apply() }
    var stopOnLeave: Boolean
        get() = prefs.getBoolean("stop_on_leave", false)
        set(v) { prefs.edit().putBoolean("stop_on_leave", v).apply() }
    var others: Boolean
        get() = prefs.getBoolean("others", true)
        set(v) { prefs.edit().putBoolean("others", v).apply() }

    fun identity(): Identity? = prefs.getString("id", null)?.let { open(it) }?.let {
        try { Identity.from(fromJson(JSONObject(it)) as Map<*, *>) } catch (e: Exception) { null }
    }

    fun saveIdentity(i: Identity) {
        prefs.edit().putString("id", seal(JSONObject(i.toMap()).toString())).apply()
    }

    fun state(): Map<*, *>? = try {
        if (!file.exists()) null else open(file.readText())?.let { fromJson(JSONObject(it)) as? Map<*, *> }
    } catch (e: Exception) {
        null
    }

    fun saveState(m: Map<String, Any?>) {
        try {
            file.parentFile?.mkdirs()
            val tmp = File(file.parentFile, "state.tmp")
            tmp.writeText(seal(toJson(m).toString()))
            if (!tmp.renameTo(file)) { file.delete(); tmp.renameTo(file) }
        } catch (e: Exception) {
            Log.w("KeeprNearby", "save: $e")
        }
    }

    fun wipe() {
        prefs.edit().remove("id").apply()
        file.delete()
        try { KeyStore.getInstance("AndroidKeyStore").apply { load(null) }.deleteEntry(ALIAS) } catch (e: Exception) {}
    }

    private fun key(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (ks.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val g = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        g.init(
            KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build(),
        )
        return g.generateKey()
    }

    private fun seal(s: String): String {
        val c = Cipher.getInstance("AES/GCM/NoPadding")
        c.init(Cipher.ENCRYPT_MODE, key())
        return Base64.encodeToString(c.iv + c.doFinal(s.toByteArray(Charsets.UTF_8)), Base64.NO_WRAP)
    }

    private fun open(s: String): String? = try {
        val b = Base64.decode(s, Base64.NO_WRAP)
        val c = Cipher.getInstance("AES/GCM/NoPadding")
        c.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, b, 0, 12))
        String(c.doFinal(b, 12, b.size - 12), Charsets.UTF_8)
    } catch (e: Exception) {
        null
    }

    companion object {
        private const val ALIAS = "keepr_nearby"

        fun toJson(v: Any?): Any? = when (v) {
            null -> JSONObject.NULL
            is Map<*, *> -> JSONObject().also { o -> v.forEach { (k, x) -> o.put(k.toString(), toJson(x)) } }
            is Collection<*> -> JSONArray().also { a -> v.forEach { a.put(toJson(it)) } }
            else -> v
        }

        fun fromJson(v: Any?): Any? = when (v) {
            null, JSONObject.NULL -> null
            is JSONObject -> v.keys().asSequence().associateWith { fromJson(v.get(it)) }
            is JSONArray -> (0 until v.length()).map { fromJson(v.get(it)) }
            else -> v
        }
    }
}

/** The one Nearby on this phone: its thread, the mesh, the radio. */
internal object KeeprNearby {
    private const val TAG = "KeeprNearby"
    const val NOTE_ID = 7311
    private const val CH_ON = "keepr_nearby"
    private const val CH_MSG = "keepr_nearby_messages"

    private val thread = HandlerThread("keepr-nearby").also { it.start() }
    val handler = Handler(thread.looper)
    private val main = Handler(Looper.getMainLooper())
    private var app: Context? = null
    private var store: NearbyStore? = null
    var mesh: Mesh? = null
        private set
    private var ble: NearbyBle? = null
    var error: String? = null
        private set
    @Volatile var sink: EventChannel.EventSink? = null
    @Volatile var viewing: String? = null
    private var lastNote = 0L
    @Volatile private var around = 0
    private var saverOn = false

    /** Runs [f] on Nearby's thread with everything loaded. */
    fun use(ctx: Context, f: (Mesh) -> Unit) {
        val c = ctx.applicationContext
        handler.post {
            try { f(load(c)) } catch (e: Exception) { Log.w(TAG, "nearby: $e") }
        }
    }

    private fun load(ctx: Context): Mesh {
        mesh?.let { return it }
        app = ctx
        val st = NearbyStore(ctx)
        store = st
        val id = st.identity() ?: Identity.make(Names.random()).also { st.saveIdentity(it) }
        val loop = object : Loop {
            override fun now() = System.currentTimeMillis()
            override fun post(r: () -> Unit) { handler.post(r) }
            override fun later(ms: Long, r: () -> Unit) { handler.postDelayed(r, ms) }
        }
        val m = Mesh(id, Radio { link, frame -> ble?.write(link, frame) ?: false }, loop) { e -> event(e) }
        st.state()?.let { m.restore(it) }
        m.others = st.others
        m.log = { Log.d(TAG, it) }
        mesh = m
        if (!saverOn) { saverOn = true; handler.postDelayed({ saver() }, 3_000L) }
        return m
    }

    private fun saver() {
        val m = mesh
        if (m != null && m.dirty) save()
        if (m != null) {
            ble?.let { b ->
                val pm = app?.getSystemService(Context.POWER_SERVICE) as? PowerManager
                val calm = b.linkCount == 0 && pm?.isInteractive == false
                if (calm != b.saving) { b.saving = calm; b.retune() }
            }
        }
        handler.postDelayed({ saver() }, 3_000L)
    }

    private fun save() {
        val m = mesh ?: return
        val st = store ?: return
        m.dirty = false
        st.saveIdentity(m.me)
        st.saveState(m.save())
    }

    /** Called by the service once it's in the foreground. */
    fun begin(ctx: Context) = use(ctx) { m ->
        if (m.running) return@use
        val b = NearbyBle(ctx.applicationContext, handler, m.me.id, { m.linked }, m::linkUp, m::linkDown, m::onFrame)
        val err = b.start()
        error = err
        if (err != null) {
            emit(mapOf("kind" to "error", "error" to err))
            return@use
        }
        ble = b
        m.start()
        emit(mapOf("kind" to "on"))
        note()
    }

    fun end() {
        handler.post {
            mesh?.stop()
            ble?.stop()
            ble = null
            save()
            emit(mapOf("kind" to "off"))
        }
    }

    /** Bluetooth and location allowed; Android ends the app if the service starts without them. */
    fun allowed(ctx: Context): Boolean {
        val need = if (Build.VERSION.SDK_INT >= 31) {
            listOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_ADVERTISE,
                Manifest.permission.BLUETOOTH_CONNECT, Manifest.permission.ACCESS_FINE_LOCATION)
        } else {
            listOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }
        return need.all { ContextCompat.checkSelfPermission(ctx, it) == PackageManager.PERMISSION_GRANTED }
    }

    fun turnOn(ctx: Context): Boolean {
        val c = ctx.applicationContext
        NearbyStore(c).wanted = true
        if (!allowed(c)) {
            error = "permissions"
            return false
        }
        error = null
        c.startForegroundService(Intent(c, NearbyService::class.java))
        return true
    }

    fun turnOff(ctx: Context) {
        val c = ctx.applicationContext
        NearbyStore(c).wanted = false
        end()
        c.stopService(Intent(c, NearbyService::class.java))
    }

    /** Bluetooth was switched off or back on while Nearby is on. */
    fun bluetooth(ctx: Context, on: Boolean) = use(ctx) { m ->
        if (!on) {
            m.stop(); ble?.stop(); ble = null
            error = "bluetooth-off"
            emit(mapOf("kind" to "error", "error" to "bluetooth-off"))
            note()
        } else if (NearbyStore(ctx).wanted && !m.running) {
            error = null
            begin(ctx)
        }
    }

    fun wipe(ctx: Context) = use(ctx) { m ->
        val was = m.running
        m.stop(); ble?.stop(); ble = null
        store?.wipe()
        mesh = null
        val fresh = load(ctx.applicationContext)
        if (was) begin(ctx)
        emit(mapOf("kind" to "wiped", "id" to fresh.me.id))
    }

    private fun event(e: Map<String, Any?>) {
        emit(e)
        when (e["kind"]) {
            "private" -> (e["message"] as? Map<*, *>)?.let { message(it) }
            "peers" -> {
                around = mesh?.peerList()?.count { it["here"] == true } ?: 0
                val now = System.currentTimeMillis()
                if (now - lastNote > 5_000L) { lastNote = now; note() }
            }
        }
    }

    private fun emit(e: Map<String, Any?>) {
        if (sink == null) return
        main.post { try { sink?.success(e) } catch (x: Exception) {} }
    }

    // ---------------------------------------------------------- notifications

    private fun channels(ctx: Context) {
        val nm = ctx.getSystemService(NotificationManager::class.java) ?: return
        if (nm.getNotificationChannel(CH_ON) == null) {
            nm.createNotificationChannel(NotificationChannel(CH_ON, "Nearby is on", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Shown while Nearby chats over Bluetooth"
                setShowBadge(false)
            })
        }
        if (nm.getNotificationChannel(CH_MSG) == null) {
            nm.createNotificationChannel(NotificationChannel(CH_MSG, "Nearby messages", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Private messages from phones around you"
            })
        }
    }

    private fun openApp(ctx: Context): PendingIntent? {
        val i = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName) ?: return null
        i.putExtra("keepr_nearby", true)
        i.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        return PendingIntent.getActivity(ctx, 7312, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }

    fun notification(ctx: Context): Notification {
        channels(ctx)
        val text = when {
            error == "bluetooth-off" -> "Bluetooth is off"
            around == 0 -> "Looking for phones around you"
            around == 1 -> "1 phone around you"
            else -> "$around phones around you"
        }
        val stop = PendingIntent.getService(
            ctx, 7313, Intent(ctx, NearbyService::class.java).setAction(NearbyService.STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return NotificationCompat.Builder(ctx, CH_ON)
            .setSmallIcon(R.drawable.notifications_icon)
            .setContentTitle("Nearby is on")
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setContentIntent(openApp(ctx))
            .addAction(0, "Stop", stop)
            .build()
    }

    private fun note() {
        val c = app ?: return
        if (mesh?.running != true && error == null) return
        try {
            c.getSystemService(NotificationManager::class.java)?.notify(NOTE_ID, notification(c))
        } catch (e: Exception) {}
    }

    private fun message(m: Map<*, *>) {
        val c = app ?: return
        val chat = m["chat"] as? String ?: return
        if (viewing == chat) return
        if (m["keepr"] == false && store?.others == false) return
        channels(c)
        val note = NotificationCompat.Builder(c, CH_MSG)
            .setSmallIcon(R.drawable.notifications_icon)
            .setContentTitle("${m["nick"]} (Nearby)")
            .setContentText(m["text"] as? String ?: "")
            .setAutoCancel(true)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE)
            .setContentIntent(openApp(c))
            .build()
        try {
            c.getSystemService(NotificationManager::class.java)?.notify(chat.hashCode(), note)
        } catch (e: Exception) {}
    }

    /** A Nearby notification was tapped. */
    fun open(): Boolean {
        if (sink == null) return false
        emit(mapOf("kind" to "open"))
        return true
    }

    fun clearNote(ctx: Context, chat: String) {
        try { ctx.getSystemService(NotificationManager::class.java)?.cancel(chat.hashCode()) } catch (e: Exception) {}
    }
}

class NearbyService : Service() {
    companion object {
        const val STOP = "app.keepr.chat.nearby.STOP"
    }

    private var btWatch: BroadcastReceiver? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == STOP) {
            KeeprNearby.turnOff(this)
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }
        // restarted by Android after being stopped: only come back if still wanted
        if (intent == null && !NearbyStore(this).wanted) {
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            startForeground(KeeprNearby.NOTE_ID, KeeprNearby.notification(this), ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE)
        } catch (e: Exception) {
            // not allowed right now (no permission, or started from the background)
            Log.w("KeeprNearby", "foreground: $e")
            stopSelf()
            return START_NOT_STICKY
        }
        if (btWatch == null) {
            btWatch = object : BroadcastReceiver() {
                override fun onReceive(c: Context, i: Intent) {
                    when (i.getIntExtra(BluetoothAdapter.EXTRA_STATE, -1)) {
                        BluetoothAdapter.STATE_OFF -> KeeprNearby.bluetooth(c, false)
                        BluetoothAdapter.STATE_ON -> KeeprNearby.bluetooth(c, true)
                    }
                }
            }
            ContextCompat.registerReceiver(this, btWatch, IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED), ContextCompat.RECEIVER_NOT_EXPORTED)
        }
        KeeprNearby.begin(this)
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        if (NearbyStore(this).stopOnLeave) {
            KeeprNearby.turnOff(this)
            stopSelf()
        }
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        btWatch?.let { try { unregisterReceiver(it) } catch (e: Exception) {} }
        btWatch = null
        KeeprNearby.end()
        super.onDestroy()
    }
}

/** keepr/nearby: what the app asks of Nearby, and keepr/nearby/events back. */
object NearbyChannel {
    @Volatile private var openAsked = false

    /** Keepr was opened from a Nearby notification: show Nearby. */
    fun checkOpen(intent: Intent?) {
        if (intent?.getBooleanExtra("keepr_nearby", false) != true) return
        intent.removeExtra("keepr_nearby")
        if (!KeeprNearby.open()) openAsked = true
    }

    fun register(context: Context, engine: FlutterEngine) {
        val app = context.applicationContext
        val main = Handler(Looper.getMainLooper())
        EventChannel(engine.dartExecutor.binaryMessenger, "keepr/nearby/events").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { KeeprNearby.sink = events }
            override fun onCancel(arguments: Any?) { KeeprNearby.sink = null }
        })
        MethodChannel(engine.dartExecutor.binaryMessenger, "keepr/nearby").setMethodCallHandler { call, result ->
            fun reply(v: Any?) = main.post { result.success(v) }
            val st = NearbyStore(app)
            when (call.method) {
                "state" -> KeeprNearby.use(app) { m ->
                    reply(m.snapshot() + mapOf(
                        "wanted" to st.wanted, "stopOnLeave" to st.stopOnLeave, "others" to st.others,
                        "error" to KeeprNearby.error,
                        // some phones find nothing over Bluetooth while Location is off
                        "locationOff" to ((app.getSystemService(Context.LOCATION_SERVICE) as? LocationManager)?.isLocationEnabled == false),
                    ))
                }
                "start" -> result.success(KeeprNearby.turnOn(app))
                "stop" -> { KeeprNearby.turnOff(app); result.success(true) }
                "sendPublic" -> KeeprNearby.use(app) { m -> m.sendPublic(call.argument<String>("text") ?: ""); reply(true) }
                "sendPrivate" -> KeeprNearby.use(app) { m ->
                    reply(m.sendPrivate(call.argument<String>("peer") ?: "", call.argument<String>("text") ?: ""))
                }
                "markRead" -> {
                    val chat = call.argument<String>("chat") ?: ""
                    KeeprNearby.clearNote(app, chat)
                    KeeprNearby.use(app) { m -> m.markRead(chat); reply(true) }
                }
                "viewing" -> { KeeprNearby.viewing = call.argument<String>("chat"); result.success(true) }
                "setNick" -> KeeprNearby.use(app) { m -> m.setNick(call.argument<String>("nick") ?: ""); reply(m.me.nick) }
                "randomName" -> result.success(Names.random())
                "takeOpen" -> { result.success(openAsked); openAsked = false }
                "setFavourite" -> KeeprNearby.use(app) { m ->
                    m.setFavourite(call.argument<String>("peer") ?: "", call.argument<Boolean>("on") == true); reply(true)
                }
                "setStopOnLeave" -> { st.stopOnLeave = call.argument<Boolean>("on") == true; result.success(true) }
                "setOthers" -> {
                    val on = call.argument<Boolean>("on") != false
                    st.others = on
                    KeeprNearby.use(app) { m -> m.others = on; reply(true) }
                }
                "deleteChat" -> KeeprNearby.use(app) { m -> m.deleteChat(call.argument<String>("chat") ?: ""); reply(true) }
                "wipe" -> { KeeprNearby.wipe(app); result.success(true) }
                else -> result.notImplemented()
            }
        }
        // Nearby was on when Keepr last ran: bring it back
        if (NearbyStore(app).wanted) {
            try { KeeprNearby.turnOn(app) } catch (e: Exception) { Log.w("KeeprNearby", "resume: $e") }
        }
    }
}
