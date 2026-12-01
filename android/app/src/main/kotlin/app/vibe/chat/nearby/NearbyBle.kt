// SPDX-License-Identifier: AGPL-3.0-or-later
// Nearby over Bluetooth: every phone both shows itself (advertises and
// accepts connections) and looks for others (scans and connects), so two
// phones find each other whoever starts first. Each write carries one frame.
package app.keepr.chat.nearby

import android.annotation.SuppressLint
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothGattServer
import android.bluetooth.BluetoothGattServerCallback
import android.bluetooth.BluetoothGattService
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.BluetoothStatusCodes
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanFilter
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.ParcelUuid
import android.util.Log
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

@SuppressLint("MissingPermission")
internal class NearbyBle(
    private val context: Context,
    private val handler: Handler,
    private val myId: String,
    private val linked: () -> Set<String>,
    private val up: (String) -> Unit,
    private val down: (String) -> Unit,
    private val frame: (String, ByteArray) -> Unit,
) : Radio {
    companion object {
        // the same service as bitchat, so both kinds of phone find each other
        val SERVICE: UUID = UUID.fromString("F47B5E2D-4A9E-4C5A-9B3F-8E1D2C3A4B5C")
        val CHAR: UUID = UUID.fromString("A1B2C3D4-E5F6-4A5B-8C9D-0E1F2A3B4C5D")
        val CCCD: UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")
        private const val TAG = "KeeprNearby"
        private const val MAX_CLIENTS = 8
    }

    private val manager = context.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager
    private var server: BluetoothGattServer? = null
    private var serverChar: BluetoothGattCharacteristic? = null
    private var advertising = false
    private var scanning = false
    @Volatile private var active = false
    private var gen = 0

    /** Scan less often when nothing is around and the screen is off. */
    @Volatile var saving = false

    private val clients = ConcurrentHashMap<String, BluetoothGatt>()
    private val clientChars = ConcurrentHashMap<String, BluetoothGattCharacteristic>()
    private val connecting = ConcurrentHashMap<String, Long>()
    private val subscribed = ConcurrentHashMap<String, BluetoothDevice>()
    private val queues = ConcurrentHashMap<String, Sender>()
    private val lastTry = ConcurrentHashMap<String, Long>()

    private class Sender(val link: String) {
        val q = ArrayDeque<ByteArray>()
        var busy = false
        var gen = 0
        var tries = 0
    }

    val linkCount get() = clientChars.size + subscribed.size

    fun start(): String? {
        val adapter = manager.adapter ?: return "no-bluetooth"
        if (!adapter.isEnabled) return "bluetooth-off"
        if (active) return null
        active = true
        gen++
        try { openServer() } catch (e: Exception) { Log.w(TAG, "server: $e") }
        try { advertise() } catch (e: Exception) { Log.w(TAG, "advertise: $e") }
        scanCycle(gen)
        return null
    }

    fun stop() {
        active = false
        gen++
        stopScan()
        try { if (advertising) manager.adapter?.bluetoothLeAdvertiser?.stopAdvertising(advCb) } catch (e: Exception) {}
        advertising = false
        for (g in clients.values) try { g.disconnect(); g.close() } catch (e: Exception) {}
        clients.clear(); clientChars.clear(); connecting.clear()
        for (d in subscribed.values) try { server?.cancelConnection(d) } catch (e: Exception) {}
        subscribed.clear()
        try { server?.close() } catch (e: Exception) {}
        server = null
        serverChar = null
        queues.clear()
    }

    /** Restart showing ourselves and scanning with the new battery setting. */
    fun retune() {
        if (!active) return
        try { if (advertising) manager.adapter?.bluetoothLeAdvertiser?.stopAdvertising(advCb) } catch (e: Exception) {}
        advertising = false
        try { advertise() } catch (e: Exception) {}
    }

    // ---------------------------------------------------------------- server

    private fun openServer() {
        val srv = manager.openGattServer(context, serverCb) ?: return
        val ch = BluetoothGattCharacteristic(
            CHAR,
            BluetoothGattCharacteristic.PROPERTY_READ or BluetoothGattCharacteristic.PROPERTY_WRITE or
                BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE or BluetoothGattCharacteristic.PROPERTY_NOTIFY,
            BluetoothGattCharacteristic.PERMISSION_READ or BluetoothGattCharacteristic.PERMISSION_WRITE,
        )
        ch.addDescriptor(BluetoothGattDescriptor(CCCD, BluetoothGattDescriptor.PERMISSION_READ or BluetoothGattDescriptor.PERMISSION_WRITE))
        val svc = BluetoothGattService(SERVICE, BluetoothGattService.SERVICE_TYPE_PRIMARY)
        svc.addCharacteristic(ch)
        srv.addService(svc)
        server = srv
        serverChar = ch
    }

    private val serverCb = object : BluetoothGattServerCallback() {
        override fun onConnectionStateChange(device: BluetoothDevice, status: Int, newState: Int) {
            if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                val link = "s:${device.address}"
                queues.remove(link)
                if (subscribed.remove(device.address) != null) handler.post { down(link) }
            }
        }

        override fun onCharacteristicWriteRequest(
            device: BluetoothDevice, requestId: Int, characteristic: BluetoothGattCharacteristic,
            preparedWrite: Boolean, responseNeeded: Boolean, offset: Int, value: ByteArray?,
        ) {
            if (responseNeeded) try { server?.sendResponse(device, requestId, BluetoothGatt.GATT_SUCCESS, 0, null) } catch (e: Exception) {}
            if (!active || characteristic.uuid != CHAR || value == null) return
            val link = "s:${device.address}"
            if (subscribed.putIfAbsent(device.address, device) == null) handler.post { up(link) }
            val data = value.copyOf()
            handler.post { frame(link, data) }
        }

        override fun onDescriptorWriteRequest(
            device: BluetoothDevice, requestId: Int, descriptor: BluetoothGattDescriptor,
            preparedWrite: Boolean, responseNeeded: Boolean, offset: Int, value: ByteArray?,
        ) {
            if (responseNeeded) try { server?.sendResponse(device, requestId, BluetoothGatt.GATT_SUCCESS, 0, null) } catch (e: Exception) {}
            if (!active || descriptor.uuid != CCCD || value == null) return
            val link = "s:${device.address}"
            if (value.contentEquals(BluetoothGattDescriptor.DISABLE_NOTIFICATION_VALUE)) {
                if (subscribed.remove(device.address) != null) handler.post { down(link) }
            } else if (subscribed.putIfAbsent(device.address, device) == null) {
                handler.post { up(link) }
            }
        }

        override fun onCharacteristicReadRequest(device: BluetoothDevice, requestId: Int, offset: Int, characteristic: BluetoothGattCharacteristic) {
            try { server?.sendResponse(device, requestId, BluetoothGatt.GATT_SUCCESS, 0, ByteArray(0)) } catch (e: Exception) {}
        }

        override fun onDescriptorReadRequest(device: BluetoothDevice, requestId: Int, offset: Int, descriptor: BluetoothGattDescriptor) {
            try { server?.sendResponse(device, requestId, BluetoothGatt.GATT_SUCCESS, 0, BluetoothGattDescriptor.DISABLE_NOTIFICATION_VALUE) } catch (e: Exception) {}
        }

        override fun onNotificationSent(device: BluetoothDevice, status: Int) = sent("s:${device.address}")
    }

    private val advCb = object : AdvertiseCallback() {
        override fun onStartSuccess(settingsInEffect: AdvertiseSettings?) { advertising = true }
        override fun onStartFailure(errorCode: Int) { Log.w(TAG, "advertise failed $errorCode") }
    }

    private fun advertise() {
        val adv = manager.adapter?.bluetoothLeAdvertiser ?: return
        val settings = AdvertiseSettings.Builder()
            .setAdvertiseMode(if (saving) AdvertiseSettings.ADVERTISE_MODE_LOW_POWER else AdvertiseSettings.ADVERTISE_MODE_BALANCED)
            .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_MEDIUM)
            .setConnectable(true)
            .setTimeout(0)
            .build()
        val data = AdvertiseData.Builder()
            .addServiceUuid(ParcelUuid(SERVICE))
            .setIncludeDeviceName(false)
            .setIncludeTxPowerLevel(false)
            .build()
        // our short id, so a phone already linked with us doesn't connect twice
        val response = AdvertiseData.Builder()
            .addServiceData(ParcelUuid(SERVICE), myId.unhex())
            .setIncludeDeviceName(false)
            .setIncludeTxPowerLevel(false)
            .build()
        adv.startAdvertising(settings, data, response, advCb)
    }

    // ---------------------------------------------------------------- client

    private val scanCb = object : ScanCallback() {
        override fun onScanResult(callbackType: Int, result: ScanResult) = found(result)
        override fun onBatchScanResults(results: MutableList<ScanResult>) { results.forEach { found(it) } }
        override fun onScanFailed(errorCode: Int) { Log.w(TAG, "scan failed $errorCode") }
    }

    private fun scanCycle(g: Int) {
        if (!active || g != gen) return
        val scanner = manager.adapter?.bluetoothLeScanner
        if (scanner != null && !scanning) {
            try {
                val filter = ScanFilter.Builder().setServiceUuid(ParcelUuid(SERVICE)).build()
                val settings = ScanSettings.Builder()
                    .setScanMode(if (saving) ScanSettings.SCAN_MODE_LOW_POWER else ScanSettings.SCAN_MODE_BALANCED)
                    .build()
                scanner.startScan(listOf(filter), settings, scanCb)
                scanning = true
            } catch (e: Exception) {
                Log.w(TAG, "scan: $e")
            }
        }
        val on = if (saving) 3_000L else 8_000L
        val off = if (saving) 27_000L else 2_000L
        handler.postDelayed({
            if (g == gen) {
                stopScan()
                handler.postDelayed({ scanCycle(g) }, off)
            }
        }, on)
    }

    private fun stopScan() {
        if (!scanning) return
        try { manager.adapter?.bluetoothLeScanner?.stopScan(scanCb) } catch (e: Exception) {}
        scanning = false
    }

    private fun found(r: ScanResult) {
        if (!active) return
        val dev = r.device ?: return
        val addr = dev.address ?: return
        if (clients.containsKey(addr) || connecting.containsKey(addr) || subscribed.containsKey(addr)) return
        val sd = r.scanRecord?.getServiceData(ParcelUuid(SERVICE))
        if (sd != null && sd.size >= 8) {
            val pid = sd.copyOf(8).hex()
            if (pid == myId || pid in linked()) return
        }
        if (clients.size + connecting.size >= MAX_CLIENTS || r.rssi < -95) return
        val now = System.currentTimeMillis()
        if (now - (lastTry[addr] ?: 0L) < 10_000L) return
        lastTry[addr] = now
        if (lastTry.size > 500) lastTry.clear()
        connect(dev)
    }

    private fun connect(dev: BluetoothDevice) {
        val addr = dev.address
        connecting[addr] = System.currentTimeMillis()
        val g = try {
            dev.connectGatt(context, false, clientCb(addr), BluetoothDevice.TRANSPORT_LE)
        } catch (e: Exception) {
            null
        }
        if (g == null) { connecting.remove(addr); return }
        handler.postDelayed({
            if (connecting.containsKey(addr) && !clientChars.containsKey(addr)) {
                connecting.remove(addr)
                clients.remove(addr)
                try { g.disconnect(); g.close() } catch (e: Exception) {}
            }
        }, 15_000L)
    }

    @Suppress("DEPRECATION")
    private fun clientCb(addr: String) = object : BluetoothGattCallback() {
        val link = "c:$addr"

        override fun onConnectionStateChange(gatt: BluetoothGatt, status: Int, newState: Int) {
            if (newState == BluetoothProfile.STATE_CONNECTED && status == BluetoothGatt.GATT_SUCCESS) {
                if (!active) { try { gatt.disconnect() } catch (e: Exception) {}; return }
                clients[addr] = gatt
                handler.postDelayed({ try { gatt.requestMtu(517) } catch (e: Exception) {} }, 200L)
            } else {
                val wasUp = clientChars.remove(addr) != null
                clients.remove(addr)
                connecting.remove(addr)
                queues.remove(link)
                try { gatt.close() } catch (e: Exception) {}
                if (wasUp) handler.post { down(link) }
            }
        }

        override fun onMtuChanged(gatt: BluetoothGatt, mtu: Int, status: Int) {
            if (status == BluetoothGatt.GATT_SUCCESS && mtu >= 185) {
                try { gatt.discoverServices() } catch (e: Exception) { gatt.disconnect() }
            } else {
                gatt.disconnect()
            }
        }

        override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
            val ch = gatt.getService(SERVICE)?.getCharacteristic(CHAR)
            val desc = ch?.getDescriptor(CCCD)
            if (status != BluetoothGatt.GATT_SUCCESS || ch == null || desc == null) { gatt.disconnect(); return }
            try {
                gatt.setCharacteristicNotification(ch, true)
                clientChars[addr] = ch
                val ok = if (Build.VERSION.SDK_INT >= 33) {
                    gatt.writeDescriptor(desc, BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE) == BluetoothStatusCodes.SUCCESS
                } else {
                    desc.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                    gatt.writeDescriptor(desc)
                }
                if (!ok) { clientChars.remove(addr); gatt.disconnect() }
            } catch (e: Exception) {
                clientChars.remove(addr)
                gatt.disconnect()
            }
        }

        override fun onDescriptorWrite(gatt: BluetoothGatt, descriptor: BluetoothGattDescriptor, status: Int) {
            if (descriptor.uuid != CCCD) return
            if (status != BluetoothGatt.GATT_SUCCESS) { clientChars.remove(addr); gatt.disconnect(); return }
            connecting.remove(addr)
            handler.post { up(link) }
        }

        override fun onCharacteristicChanged(gatt: BluetoothGatt, characteristic: BluetoothGattCharacteristic) {
            if (characteristic.uuid != CHAR) return
            val data = characteristic.value?.copyOf() ?: return
            handler.post { frame(link, data) }
        }

        override fun onCharacteristicWrite(gatt: BluetoothGatt, characteristic: BluetoothGattCharacteristic, status: Int) =
            sent(link)
    }

    // ------------------------------------------------------------------ send

    override fun write(link: String, frame: ByteArray): Boolean {
        if (!active) return false
        val s = queues.getOrPut(link) { Sender(link) }
        synchronized(s) {
            if (s.q.size > 300) return false
            s.q.addLast(frame)
        }
        pump(s)
        return true
    }

    private fun pump(s: Sender) {
        val data: ByteArray
        val g: Int
        synchronized(s) {
            if (s.busy || s.q.isEmpty()) return
            s.busy = true
            data = s.q.first()
            g = ++s.gen
        }
        val ok = try { send(s.link, data) } catch (e: Exception) { false }
        if (!ok) {
            // the stack is busy for a moment; try this frame again, then give up on it
            synchronized(s) {
                s.busy = false
                if (++s.tries > 5) { s.q.removeFirstOrNull(); s.tries = 0 }
            }
            if (queues[s.link] === s) handler.postDelayed({ pump(s) }, 25L)
            return
        }
        synchronized(s) { s.q.removeFirstOrNull(); s.tries = 0 }
        handler.postDelayed({
            var go = false
            synchronized(s) { if (s.gen == g && s.busy) { s.busy = false; go = true } }
            if (go) pump(s)
        }, 250L)
    }

    private fun sent(link: String) {
        val s = queues[link] ?: return
        synchronized(s) { s.busy = false }
        handler.post { pump(s) }
    }

    @Suppress("DEPRECATION")
    private fun send(link: String, data: ByteArray): Boolean {
        val addr = link.substring(2)
        return if (link.startsWith("c:")) {
            val g = clients[addr] ?: return false
            val c = clientChars[addr] ?: return false
            if (Build.VERSION.SDK_INT >= 33) {
                g.writeCharacteristic(c, data, BluetoothGattCharacteristic.WRITE_TYPE_NO_RESPONSE) == BluetoothStatusCodes.SUCCESS
            } else {
                c.writeType = BluetoothGattCharacteristic.WRITE_TYPE_NO_RESPONSE
                c.value = data
                g.writeCharacteristic(c)
            }
        } else {
            val srv = server ?: return false
            val ch = serverChar ?: return false
            val d = subscribed[addr] ?: return false
            if (Build.VERSION.SDK_INT >= 33) {
                srv.notifyCharacteristicChanged(d, ch, false, data) == BluetoothStatusCodes.SUCCESS
            } else {
                ch.value = data
                srv.notifyCharacteristicChanged(d, ch, false)
            }
        }
    }
}
