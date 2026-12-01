// SPDX-License-Identifier: AGPL-3.0-or-later
// Nearby: how messages look on the air. The byte layout is bitchat's open
// format (its Android app is GPL-3.0, its protocol is public), so Keepr and
// bitchat phones understand each other.
package app.keepr.chat.nearby

import java.io.ByteArrayOutputStream
import java.util.zip.Deflater
import java.util.zip.Inflater

internal object T {
    const val ANNOUNCE = 0x01
    const val MESSAGE = 0x02
    const val LEAVE = 0x03
    const val HANDSHAKE = 0x10
    const val NOISE = 0x11
    const val FRAGMENT = 0x20
    const val SYNC = 0x21
    /** Keepr only: a sealed note other phones carry for someone out of range. */
    const val COURIER = 0x4B
}

/** What's inside an encrypted private packet. */
internal object P {
    const val PRIVATE = 0x01
    const val READ = 0x02
    const val DELIVERED = 0x03
}

internal const val MAX_TTL = 7
internal val BROADCAST = ByteArray(8) { 0xFF.toByte() }

internal fun ByteArray.hex(): String = joinToString("") { "%02x".format(it.toInt() and 0xFF) }

internal fun String.unhex(): ByteArray {
    val out = ByteArray(length / 2)
    for (i in out.indices) out[i] = substring(2 * i, 2 * i + 2).toInt(16).toByte()
    return out
}

internal fun peerIdOf(noisePub: ByteArray): String = Crypto.sha256(noisePub).copyOf(8).hex()

internal class Packet(
    val version: Int = 1,
    val type: Int,
    var ttl: Int,
    val timestamp: Long,
    val sender: ByteArray,
    val recipient: ByteArray? = null,
    val payload: ByteArray,
    var signature: ByteArray? = null,
    val route: List<ByteArray>? = null,
    /** The payload as it went on the air (maybe compressed), kept for signatures. */
    var wire: ByteArray? = null,
    var wireCompressed: Boolean = false,
) {
    val senderId get() = sender.hex()
    val recipientId get() = recipient?.hex()
    val isBroadcast get() = recipient == null || recipient.contentEquals(BROADCAST)

    fun copy(ttl: Int = this.ttl, signature: ByteArray? = this.signature) = Packet(
        version, type, ttl, timestamp, sender, recipient, payload, signature, route, wire, wireCompressed,
    )

    /** 16 bytes that name this packet everywhere (same as bitchat's sync id). */
    fun id(): ByteArray {
        val ts = ByteArray(8) { (timestamp ushr (8 * (7 - it))).toByte() }
        return Crypto.sha256(byteArrayOf(type.toByte()), sender, ts, payload).copyOf(16)
    }
}

internal object Wire {
    private const val MAX_PAYLOAD = 10 * 1024 * 1024
    const val FRAME = 512

    private fun limit(type: Int): Int = when (type) {
        T.NOISE -> MAX_PAYLOAD
        T.SYNC -> 8 * 1024
        T.FRAGMENT -> 1280
        T.ANNOUNCE, T.LEAVE, T.HANDSHAKE -> 4 * 1024
        T.COURIER -> 64 * 1024
        else -> 128 * 1024
    }

    /** Compress like bitchat does, so its older versions check our signatures the same. */
    fun prepare(p: Packet): Packet {
        if (p.wire != null) return p
        val d = p.payload
        var z: ByteArray? = null
        if (d.size >= 100) {
            val seen = BooleanArray(256)
            var unique = 0
            val denom = minOf(d.size, 256)
            var high = false
            for (b in d) {
                val i = b.toInt() and 0xFF
                if (!seen[i]) {
                    seen[i] = true; unique++
                    if (unique.toDouble() / denom >= 0.9) { high = true; break }
                }
            }
            if (!high) {
                val def = Deflater(Deflater.DEFAULT_COMPRESSION, true)
                def.setInput(d); def.finish()
                val out = ByteArrayOutputStream(d.size)
                val buf = ByteArray(1024)
                while (!def.finished()) out.write(buf, 0, def.deflate(buf))
                def.end()
                val c = out.toByteArray()
                if (c.isNotEmpty() && c.size < d.size) z = c
            }
        }
        if (z != null) { p.wire = z; p.wireCompressed = true } else { p.wire = d; p.wireCompressed = false }
        return p
    }

    fun encode(p: Packet, padding: Boolean = true): ByteArray? {
        if (p.payload.size > MAX_PAYLOAD) return null
        prepare(p)
        val v2 = p.version >= 2
        val wire = p.wire!!
        val compressed = p.wireCompressed
        val route = if (v2) p.route?.takeIf { it.isNotEmpty() } else null
        val routeCount = minOf(route?.size ?: 0, 255)
        val sizeField = if (compressed) (if (v2) 4 else 2) else 0
        val dataSize = wire.size + sizeField
        if (!v2 && (dataSize > 0xFFFF || p.payload.size > 0xFFFF)) return null
        val sig = p.signature
        val header = if (v2) 16 else 14
        val unpadded = header + 8 + (if (p.recipient != null) 8 else 0) +
            (if (routeCount > 0) 1 + routeCount * 8 else 0) + dataSize + (if (sig != null) 64 else 0)
        var total = unpadded
        if (padding) {
            val block = listOf(256, 512, 1024, 2048).firstOrNull { unpadded + 16 <= it } ?: unpadded
            if (block - unpadded in 1..255) total = block
        }
        val out = ByteArray(total)
        var i = 0
        out[i++] = p.version.toByte(); out[i++] = p.type.toByte(); out[i++] = p.ttl.toByte()
        for (k in 7 downTo 0) out[i++] = (p.timestamp ushr (8 * k)).toByte()
        var flags = 0
        if (p.recipient != null) flags = flags or 1
        if (sig != null) flags = flags or 2
        if (compressed) flags = flags or 4
        if (routeCount > 0) flags = flags or 8
        out[i++] = flags.toByte()
        if (v2) for (k in 3 downTo 0) out[i++] = (dataSize ushr (8 * k)).toByte()
        else { out[i++] = (dataSize ushr 8).toByte(); out[i++] = dataSize.toByte() }
        System.arraycopy(p.sender, 0, out, i, minOf(8, p.sender.size)); i += 8
        p.recipient?.let { System.arraycopy(it, 0, out, i, minOf(8, it.size)); i += 8 }
        if (routeCount > 0) {
            out[i++] = routeCount.toByte()
            for (k in 0 until routeCount) {
                val hop = route!![k]
                System.arraycopy(hop, 0, out, i, minOf(8, hop.size)); i += 8
            }
        }
        if (compressed) {
            val n = p.payload.size
            if (v2) for (k in 3 downTo 0) out[i++] = (n ushr (8 * k)).toByte()
            else { out[i++] = (n ushr 8).toByte(); out[i++] = n.toByte() }
        }
        System.arraycopy(wire, 0, out, i, wire.size); i += wire.size
        if (sig != null) { System.arraycopy(sig, 0, out, i, minOf(64, sig.size)); i += 64 }
        if (total > i) out.fill((total - i).toByte(), i, total)
        return out
    }

    /** What the signature covers: the packet with no signature and TTL 0. */
    fun signable(p: Packet): ByteArray? = encode(p.copy(ttl = 0, signature = null), padding = true)

    fun decode(data: ByteArray): Packet? = decodeCore(data) ?: run {
        val un = unpad(data)
        if (un === data) null else decodeCore(un)
    }

    private fun unpad(d: ByteArray): ByteArray {
        if (d.isEmpty()) return d
        val n = d.last().toInt() and 0xFF
        if (n <= 0 || n > d.size) return d
        for (k in d.size - n until d.size) if (d[k] != d.last()) return d
        return d.copyOfRange(0, d.size - n)
    }

    private fun decodeCore(raw: ByteArray): Packet? {
        try {
            if (raw.size < 22) return null
            var i = 0
            fun u8() = raw[i++].toInt() and 0xFF
            val version = u8()
            if (version != 1 && version != 2) return null
            val v2 = version == 2
            val type = u8()
            val ttl = u8()
            var ts = 0L
            repeat(8) { ts = (ts shl 8) or u8().toLong() }
            val flags = u8()
            val hasRecipient = flags and 1 != 0
            val hasSig = flags and 2 != 0
            val compressed = flags and 4 != 0
            val hasRoute = v2 && flags and 8 != 0
            var len = 0L
            if (v2) repeat(4) { len = (len shl 8) or u8().toLong() } else repeat(2) { len = (len shl 8) or u8().toLong() }
            if (len > MAX_PAYLOAD) return null
            val max = limit(type)
            var need = i + 8 + len + (if (hasRecipient) 8 else 0) + (if (hasSig) 64 else 0)
            if (hasRoute) {
                val at = i + 8 + (if (hasRecipient) 8 else 0)
                if (raw.size <= at) return null
                need += 1 + (raw[at].toInt() and 0xFF) * 8
            }
            if (raw.size < need) return null
            val sender = raw.copyOfRange(i, i + 8); i += 8
            val recipient = if (hasRecipient) raw.copyOfRange(i, i + 8).also { i += 8 } else null
            var route: List<ByteArray>? = null
            if (hasRoute) {
                val n = u8()
                if (n > 0) route = List(n) { raw.copyOfRange(i + it * 8, i + it * 8 + 8) }
                i += n * 8
            }
            val payload: ByteArray
            var wire: ByteArray
            if (compressed) {
                val fl = if (v2) 4 else 2
                if (len < fl) return null
                var orig = 0L
                repeat(fl) { orig = (orig shl 8) or u8().toLong() }
                if (orig <= 0 || orig > max) return null
                val zl = (len - fl).toInt()
                if (zl <= 0 || orig > zl.toLong() * 1032) return null
                wire = raw.copyOfRange(i, i + zl); i += zl
                payload = inflate(wire, orig.toInt()) ?: return null
            } else {
                if (len > max) return null
                payload = raw.copyOfRange(i, i + len.toInt()); i += len.toInt()
                wire = payload
            }
            val sig = if (hasSig) raw.copyOfRange(i, i + 64) else null
            return Packet(version, type, ttl, ts, sender, recipient, payload, sig, route, wire, compressed)
        } catch (e: Exception) {
            return null
        }
    }

    private fun inflate(z: ByteArray, size: Int): ByteArray? = try {
        val inf = Inflater(true)
        inf.setInput(z)
        val out = ByteArray(size)
        var n = 0
        while (n < size && !inf.finished()) {
            val r = inf.inflate(out, n, size - n)
            if (r == 0 && (inf.needsInput() || inf.needsDictionary())) break
            n += r
        }
        inf.end()
        if (n == size) out else null
    } catch (e: Exception) {
        null
    }

    // Fragments: big packets go out in pieces that fit one Bluetooth write.

    fun fragments(p: Packet): List<Packet> {
        val full = encode(p, padding = false) ?: return emptyList()
        if (full.size <= FRAME) return listOf(p)
        val v2 = p.route != null
        val overhead = (if (v2) 16 else 14) + 8 + (if (p.recipient != null) 8 else 0) +
            (if (v2) 1 + p.route!!.size * 8 else 0) + 13 + 16
        val chunk = minOf(FRAME - overhead, 469)
        val id = ByteArray(8).also { Crypto.random.nextBytes(it) }
        val total = (full.size + chunk - 1) / chunk
        if (total > 0xFFFF) return emptyList()
        return List(total) { k ->
            val part = full.copyOfRange(k * chunk, minOf(full.size, (k + 1) * chunk))
            val pl = ByteArray(13 + part.size)
            System.arraycopy(id, 0, pl, 0, 8)
            pl[8] = (k ushr 8).toByte(); pl[9] = k.toByte()
            pl[10] = (total ushr 8).toByte(); pl[11] = total.toByte()
            pl[12] = p.type.toByte()
            System.arraycopy(part, 0, pl, 13, part.size)
            Packet(if (v2) 2 else 1, T.FRAGMENT, p.ttl, p.timestamp, p.sender, p.recipient, pl, null, p.route)
        }
    }
}

/** Who someone is: name, keys, and (for Keepr phones) a small mark. */
internal class Announce(
    val nick: String,
    val noisePub: ByteArray,
    val edPub: ByteArray,
    val keepr: Boolean,
    val extra: List<Pair<Int, ByteArray>> = emptyList(),
) {
    fun encode(): ByteArray {
        val o = ByteArrayOutputStream()
        fun tlv(t: Int, v: ByteArray) { o.write(t); o.write(v.size); o.write(v) }
        tlv(0x01, nick.toByteArray(Charsets.UTF_8).let { if (it.size > 255) it.copyOf(255) else it })
        tlv(0x02, noisePub)
        tlv(0x03, edPub)
        if (keepr) tlv(KEEPR_TLV, byteArrayOf(1))
        return o.toByteArray()
    }

    companion object {
        const val KEEPR_TLV = 0x4B

        fun decode(d: ByteArray): Announce? {
            var i = 0
            var nick: String? = null
            var noise: ByteArray? = null
            var ed: ByteArray? = null
            var keepr = false
            while (i + 2 <= d.size) {
                val t = d[i].toInt() and 0xFF
                val l = d[i + 1].toInt() and 0xFF
                i += 2
                if (i + l > d.size) return null
                val v = d.copyOfRange(i, i + l)
                i += l
                when (t) {
                    0x01 -> nick = String(v, Charsets.UTF_8)
                    0x02 -> noise = v
                    0x03 -> ed = v
                    KEEPR_TLV -> keepr = true
                }
            }
            return if (nick != null && noise != null && ed != null) Announce(nick, noise, ed, keepr) else null
        }
    }
}

/** A private message inside the encryption: its id and text (each up to 255 bytes). */
internal object PrivateTlv {
    fun encode(id: String, text: String): ByteArray? {
        val a = id.toByteArray(Charsets.UTF_8)
        val b = text.toByteArray(Charsets.UTF_8)
        if (a.size > 255 || b.size > 255) return null
        return byteArrayOf(0, a.size.toByte()) + a + byteArrayOf(1, b.size.toByte()) + b
    }

    fun decode(d: ByteArray): Pair<String, String>? {
        var i = 0
        var id: String? = null
        var text: String? = null
        while (i + 2 <= d.size) {
            val t = d[i].toInt() and 0xFF
            val l = d[i + 1].toInt() and 0xFF
            i += 2
            if (i + l > d.size) return null
            val v = String(d, i, l, Charsets.UTF_8)
            i += l
            when (t) { 0 -> id = v; 1 -> text = v; else -> return null }
        }
        return if (id != null && text != null) id to text else null
    }
}

/** Asking neighbours for what we missed: a compact set (Golomb-coded) of what we have. */
internal object SyncFilter {
    class Req(val p: Int, val m: Long, val data: ByteArray)

    fun encodeReq(r: Req): ByteArray {
        val o = ByteArrayOutputStream()
        fun tlv(t: Int, v: ByteArray) { o.write(t); o.write(v.size ushr 8); o.write(v.size and 0xFF); o.write(v) }
        tlv(1, byteArrayOf(r.p.toByte()))
        val m = minOf(r.m, 0xFFFFFFFFL)
        tlv(2, ByteArray(4) { (m ushr (8 * (3 - it))).toByte() })
        tlv(3, r.data)
        return o.toByteArray()
    }

    fun decodeReq(d: ByteArray): Req? {
        var i = 0
        var p: Int? = null
        var m: Long? = null
        var data: ByteArray? = null
        while (i + 3 <= d.size) {
            val t = d[i].toInt() and 0xFF
            val l = ((d[i + 1].toInt() and 0xFF) shl 8) or (d[i + 2].toInt() and 0xFF)
            i += 3
            if (i + l > d.size) return null
            val v = d.copyOfRange(i, i + l)
            i += l
            when (t) {
                1 -> if (l == 1) p = v[0].toInt() and 0xFF
                2 -> if (l == 4) m = v.fold(0L) { a, b -> (a shl 8) or (b.toLong() and 0xFF) }
                3 -> { if (l > 1024) return null; data = v }
            }
        }
        val pp = p ?: return null
        val mm = m ?: return null
        if (pp < 1 || mm <= 0) return null
        return Req(pp, mm, data ?: return null)
    }

    fun h64(id: ByteArray): Long {
        val d = Crypto.sha256(id)
        var x = 0L
        for (k in 0 until 8) x = (x shl 8) or (d[k].toLong() and 0xFF)
        return x and Long.MAX_VALUE
    }

    fun build(ids: List<ByteArray>, maxBytes: Int = 256, fpr: Double = 0.01): Req {
        val p = Math.ceil(Math.log(1.0 / fpr.coerceIn(0.000001, 0.25)) / Math.log(2.0)).toInt().coerceAtLeast(1)
        val cap = ((maxBytes * 8) / (p + 2)).coerceAtLeast(1)
        var n = minOf(ids.size, cap)
        val hashes = ids.take(n).map { h64(it) }
        fun enc(n: Int): Pair<Long, ByteArray> {
            val m = (n.toLong() shl p).coerceAtLeast(1)
            if (n == 0) return m to ByteArray(0)
            val vals = hashes.take(n).map { val v = it % m; if (v == 0L) 1L else v }.distinct().sorted()
            val bits = BitWriter()
            var prev = 0L
            for (v in vals) {
                val x = v - prev
                prev = v
                val q = (x - 1) ushr p
                val r = (x - 1) and ((1L shl p) - 1)
                repeat(q.toInt()) { bits.bit(1) }
                bits.bit(0)
                for (k in p - 1 downTo 0) bits.bit(((r ushr k) and 1L).toInt())
            }
            return m to bits.bytes()
        }
        var (m, data) = enc(n)
        while (data.size > maxBytes && n > 0) {
            n = n * 9 / 10
            val e = enc(n); m = e.first; data = e.second
        }
        return Req(p, m, data)
    }

    fun members(r: Req): Set<Long> {
        if (r.p < 1 || r.p > 32 || r.m <= 1) return emptySet()
        val out = HashSet<Long>()
        val d = r.data
        var byte = 0
        var bit = 0
        fun read(): Int? {
            if (byte >= d.size) return null
            val b = ((d[byte].toInt() and 0xFF) ushr (7 - bit)) and 1
            if (++bit == 8) { bit = 0; byte++ }
            return b
        }
        var acc = 0L
        while (byte < d.size) {
            var q = 0L
            var end = false
            while (true) {
                val b = read()
                if (b == null) { end = true; break }
                if (b == 1) q++ else break
            }
            if (end) break
            var r2 = 0L
            for (k in 0 until r.p) { val b = read() ?: return out; r2 = (r2 shl 1) or b.toLong() }
            acc += (q shl r.p) + r2 + 1
            if (acc >= r.m) break
            out.add(acc)
        }
        return out
    }

    fun has(r: Req, set: Set<Long>, id: ByteArray): Boolean {
        val v = h64(id) % r.m
        return set.contains(if (v == 0L) 1L else v)
    }

    private class BitWriter {
        val o = ByteArrayOutputStream()
        var cur = 0
        var n = 0
        fun bit(b: Int) {
            cur = (cur shl 1) or (b and 1)
            if (++n == 8) { o.write(cur); cur = 0; n = 0 }
        }
        fun bytes(): ByteArray {
            if (n > 0) { o.write(cur shl (8 - n)); cur = 0; n = 0 }
            return o.toByteArray()
        }
    }
}
