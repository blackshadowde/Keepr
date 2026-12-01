// SPDX-License-Identifier: AGPL-3.0-or-later
// Nearby: the heart of it. Messages hop from phone to phone, wait for people
// who are out of range, and other Keepr phones can carry sealed notes for
// them. Runs on one thread; the Bluetooth side only hands it frames.
package app.keepr.chat.nearby

import java.util.UUID
import kotlin.math.ceil
import kotlin.math.ln
import kotlin.random.Random

/** Sends one frame on one Bluetooth link. */
internal fun interface Radio {
    fun write(link: String, frame: ByteArray): Boolean
}

/** The thread Nearby runs on, and the clock. */
internal interface Loop {
    fun now(): Long
    fun post(r: () -> Unit)
    fun later(ms: Long, r: () -> Unit)
}

internal class Identity(
    val noisePriv: ByteArray,
    val noisePub: ByteArray,
    val edPriv: ByteArray,
    val edPub: ByteArray,
    var nick: String,
) {
    val id = peerIdOf(noisePub)
    val idBytes = id.unhex()

    fun toMap(): Map<String, Any?> = mapOf(
        "np" to noisePriv.hex(), "ep" to edPriv.hex(), "nick" to nick,
    )

    companion object {
        fun make(nick: String): Identity {
            val np = Crypto.x25519Private()
            val ep = Crypto.edPrivate()
            return Identity(np, Crypto.x25519Public(np), ep, Crypto.edPublic(ep), nick)
        }

        fun from(m: Map<*, *>): Identity? = try {
            val np = (m["np"] as String).unhex()
            val ep = (m["ep"] as String).unhex()
            Identity(np, Crypto.x25519Public(np), ep, Crypto.edPublic(ep), m["nick"] as String)
        } catch (e: Exception) {
            null
        }
    }
}

internal class Peer(val id: String) {
    var noisePub: ByteArray? = null
    var edPub: ByteArray? = null
    var nick = ""
    var keepr = false
    var lastSeen = 0L
    var hops = 0
    var favourite = false
    var left = false
    var talked = false
    val links = LinkedHashSet<String>()
}

internal class Msg(
    val id: String,
    val chat: String,
    val from: String,
    var nick: String,
    val text: String,
    val ts: Long,
    val mine: Boolean,
) {
    var status = ""
    var hops = 0
    var carriers = 0
    var unread = false
    var keepr = true
}

internal class Out(val id: String, val peer: String, val kind: Int, val body: String, val created: Long) {
    var tries = 0
    var lastTry = 0L
    val couriers = LinkedHashSet<String>()
}

internal class Held(val frame: ByteArray, val to: String, val from: String, val until: Long, val id: String) {
    var sends = 0
    var lastSend = 0L
}

private class Session(val peer: String) {
    var hs: HandshakeXX? = null
    var started = 0L
    var spare: HandshakeXX? = null
    var spareStarted = 0L
    var send: ByteArray? = null
    var recv: ByteArray? = null
    var sendN = 0L
    var highest = -1L
    val recent = HashSet<Long>()
    var fails = 0
    val early = ArrayList<Pair<Packet, Int>>()
    val established get() = send != null
}

private class Assembly(val total: Int, val type: Int, val started: Long) {
    val parts = HashMap<Int, ByteArray>()
    var size = 0
}

internal class Mesh(
    val me: Identity,
    private val radio: Radio,
    private val loop: Loop,
    private val emit: (Map<String, Any?>) -> Unit,
) {
    companion object {
        const val EVERYONE = "everyone"
        const val STALE = 180_000L
        const val DAY = 86_400_000L
        const val SYNC_AGE = 6 * 3_600_000L
        private const val MAX_PRIVATE_BYTES = 240
    }

    private val peers = HashMap<String, Peer>()
    private val msgs = LinkedHashMap<String, Msg>()
    private val outbox = ArrayList<Out>()
    private val held = ArrayList<Held>()
    private val sessions = HashMap<String, Session>()
    private val seen = LinkedHashMap<String, Long>()
    private val assemblies = HashMap<String, Assembly>()
    private val links = LinkedHashSet<String>()
    private val linkPeer = HashMap<String, String>()
    private val announcedOn = HashSet<String>()
    private val syncMsgs = LinkedHashMap<String, Packet>()
    private val syncAnnounces = HashMap<String, Packet>()
    private val syncBusy = HashMap<String, Long>()

    var log: ((String) -> Unit)? = null
    /** Who we have a Bluetooth link with, for the radio to skip them when scanning. */
    @Volatile var linked: Set<String> = emptySet()
        private set
    var running = false
        private set
    var others = true
    var dirty = false
    private var lastAnnounce = 0L
    private var lastSync = 0L
    private var tickGen = 0

    // ---------------------------------------------------------------- life

    fun start() {
        if (running) return
        running = true
        val gen = ++tickGen
        announce()
        tick(gen)
    }

    fun stop() {
        if (!running) return
        if (links.isNotEmpty()) signAndSend(Packet(type = T.LEAVE, ttl = MAX_TTL, timestamp = loop.now(), sender = me.idBytes, payload = ByteArray(0)))
        running = false
        tickGen++
        links.clear(); linkPeer.clear(); announcedOn.clear()
        linked = emptySet()
        peers.values.forEach { it.links.clear() }
        sessions.clear()
        changed("peers")
    }

    private fun tick(gen: Int) {
        if (!running || gen != tickGen) return
        val now = loop.now()
        seen.entries.removeIf { now - it.value > 300_000L }
        while (seen.size > 10_000) seen.remove(seen.keys.first())
        assemblies.entries.removeIf { now - it.value.started > 30_000L }
        sessions.values.forEach { s ->
            if (s.hs != null && now - s.started > 20_000L) s.hs = null
            if (s.spare != null && now - s.spareStarted > 20_000L) s.spare = null
        }
        expireOutbox(now)
        if (held.removeIf { now > it.until }) dirty = true
        syncMsgs.entries.removeIf { now - it.value.timestamp > SYNC_AGE }
        syncAnnounces.entries.removeIf { now - it.value.timestamp > STALE }
        for (p in peers.values.toList()) if (reachable(p)) {
            if (outbox.any { it.peer == p.id }) flush(p.id)
            if (held.any { it.to == p.id }) deliverHeld(p.id)
        }
        if (now - lastAnnounce > 40_000L + Random.nextLong(10_000L)) announce()
        if (links.isNotEmpty() && now - lastSync > 15_000L) { lastSync = now; requestSync(null) }
        loop.later(2_000L) { tick(gen) }
    }

    // ------------------------------------------------------------ links

    fun linkUp(link: String) {
        if (!running) return
        links.add(link)
        loop.later(300L) { if (link in links) announce(link) }
        loop.later(5_000L) { if (link in links) requestSync(link) }
        changed("peers")
    }

    fun linkDown(link: String) {
        links.remove(link)
        announcedOn.remove(link)
        linkPeer.remove(link)?.let { peers[it]?.links?.remove(link) }
        linked = linkPeer.values.toSet()
        syncBusy.remove(link)
        changed("peers")
    }

    fun onFrame(link: String, frame: ByteArray) {
        if (!running) return
        val p = Wire.decode(frame) ?: return
        receive(p, link, null)
    }

    // ----------------------------------------------------------- receive

    private fun receive(p: Packet, link: String?, assembledHops: Int?) {
        val sender = p.senderId
        if (sender == me.id || p.sender.size != 8) return
        val id = p.id().hex()
        val freshAnnounce = p.type == T.ANNOUNCE && p.ttl >= MAX_TTL
        if (seen.containsKey(id) && !freshAnnounce) return
        if (!trusted(p)) return
        seen[id] = loop.now()
        val hops = assembledHops ?: (MAX_TTL - p.ttl).coerceIn(0, MAX_TTL)
        if (link != null && assembledHops == null && p.ttl >= MAX_TTL) bind(link, sender)
        peers[sender]?.let { if (p.type != T.LEAVE) it.lastSeen = maxOf(it.lastSeen, minOf(loop.now(), p.timestamp)) }
        when (p.type) {
            T.FRAGMENT -> fragment(p, link, hops)
            T.ANNOUNCE -> onAnnounce(p, link, hops)
            T.MESSAGE -> if (p.isBroadcast) onPublic(p, hops)
            T.LEAVE -> peers[sender]?.let { it.left = true; changed("peers") }
            T.HANDSHAKE -> if (p.recipientId == me.id) onHandshake(p)
            T.NOISE -> if (p.recipientId == me.id) onNoise(p, hops)
            T.SYNC -> if (link != null && assembledHops == null) onSync(p, link)
            T.COURIER -> onCourier(p, link)
        }
        if (assembledHops == null) relay(p, link)
    }

    /** Signed packets must check out; announcements, public messages and leaving must be signed. */
    private fun trusted(p: Packet): Boolean {
        val key: ByteArray? = if (p.type == T.ANNOUNCE) {
            val a = Announce.decode(p.payload) ?: return false
            if (peerIdOf(a.noisePub) != p.senderId) return false
            val known = peers[p.senderId]
            if (known?.edPub != null && !known.edPub.contentEquals(a.edPub)) return false
            a.edPub
        } else peers[p.senderId]?.edPub
        val sig = p.signature
        val mustSign = p.type == T.ANNOUNCE || p.type == T.MESSAGE || p.type == T.LEAVE
        if (sig == null) return !mustSign
        if (key == null) return !mustSign
        val data = Wire.signable(p) ?: return false
        return Crypto.verify(key, data, sig)
    }

    private fun bind(link: String, peer: String) {
        if (linkPeer[link] == peer) return
        linkPeer[link]?.let { peers[it]?.links?.remove(link) }
        linkPeer[link] = peer
        linked = linkPeer.values.toSet()
        peers.getOrPut(peer) { Peer(peer) }.links.add(link)
        changed("peers")
    }

    private fun fragment(p: Packet, link: String?, hops: Int) {
        val d = p.payload
        if (d.size < 14) return
        val fid = d.copyOf(8).hex()
        val index = ((d[8].toInt() and 0xFF) shl 8) or (d[9].toInt() and 0xFF)
        val total = ((d[10].toInt() and 0xFF) shl 8) or (d[11].toInt() and 0xFF)
        val type = d[12].toInt() and 0xFF
        if (total < 1 || index >= total || total > 2400) return
        val key = p.senderId + fid
        if (!assemblies.containsKey(key) && assemblies.size >= 128) return
        val a = assemblies.getOrPut(key) { Assembly(total, type, loop.now()) }
        if (a.total != total || a.type != type || a.parts.containsKey(index)) return
        val part = d.copyOfRange(13, d.size)
        if (a.size + part.size > 1_048_576) { assemblies.remove(key); return }
        a.parts[index] = part
        a.size += part.size
        if (a.parts.size < total) return
        assemblies.remove(key)
        val whole = ByteArray(a.size)
        var at = 0
        for (k in 0 until total) { val b = a.parts[k]!!; System.arraycopy(b, 0, whole, at, b.size); at += b.size }
        val inner = Wire.decode(whole) ?: return
        if (inner.type == T.FRAGMENT || inner.type != type) return
        receive(inner, link, hops)
    }

    // ---------------------------------------------------------------- relay

    private fun relay(p: Packet, from: String?) {
        if (p.ttl <= 0 || p.type == T.SYNC) return
        if (p.recipientId == me.id) return
        val net = peers.values.count { reachable(it) }
        if (p.ttl < 4 && net > 10) {
            val chance = when { net <= 30 -> 0.85; net <= 50 -> 0.7; net <= 100 -> 0.55; else -> 0.4 }
            if (Random.nextDouble() >= chance) return
        }
        var ttl = p.ttl - 1
        if (p.isBroadcast && links.size >= 6) ttl = minOf(ttl, 5)
        val out = p.copy(ttl = ttl)
        loop.later(10L + Random.nextLong(211L)) { if (running) transmit(out, from) }
    }

    /** Where a packet goes: straight to the person when they're close by, else onwards. */
    private fun targets(p: Packet, exclude: String?): List<String> {
        val to = p.recipientId
        if (to != null && !p.isBroadcast) {
            val direct = peers[to]?.links?.filter { it in links && it != exclude }
            if (!direct.isNullOrEmpty()) return listOf(direct.first())
        }
        val all = links.filter { it != exclude && (linkPeer[it] == null || linkPeer[it] != p.senderId) }
        if (all.size <= 4 || !p.isBroadcast) return all
        val n = minOf(all.size, ceil(ln(all.size.toDouble()) / ln(2.0)).toInt() + 1)
        return all.shuffled().take(n)
    }

    private fun transmit(p: Packet, exclude: String?, only: String? = null) {
        val to = if (only != null) listOf(only).filter { it in links } else targets(p, exclude)
        if (to.isEmpty()) return
        for (f in Wire.fragments(p)) {
            if (f !== p) seen[f.id().hex()] = loop.now()
            val frame = Wire.encode(f) ?: continue
            for (l in to) radio.write(l, frame)
        }
    }

    private fun signAndSend(p: Packet, only: String? = null) {
        Wire.prepare(p)
        Wire.signable(p)?.let { p.signature = Crypto.sign(me.edPriv, it) }
        seen[p.id().hex()] = loop.now()
        transmit(p, null, only)
    }

    // ------------------------------------------------------------- announce

    private fun announce(only: String? = null) {
        if (!running) return
        if (only == null) lastAnnounce = loop.now()
        val p = Packet(type = T.ANNOUNCE, ttl = MAX_TTL, timestamp = loop.now(), sender = me.idBytes,
            payload = Announce(me.nick, me.noisePub, me.edPub, true).encode())
        signAndSend(p, only)
        if (only != null) announcedOn.add(only)
        syncAnnounces[me.id] = p
    }

    private fun onAnnounce(p: Packet, link: String?, hops: Int) {
        val a = Announce.decode(p.payload) ?: return
        val peer = peers.getOrPut(p.senderId) { Peer(p.senderId) }
        if (peer.noisePub != null && !peer.noisePub.contentEquals(a.noisePub)) return
        val wasReachable = reachable(peer)
        peer.noisePub = a.noisePub
        peer.edPub = a.edPub
        peer.nick = cleanNick(a.nick).ifEmpty { "anon" }
        peer.keepr = a.keepr
        peer.left = false
        // an announcement passed on by a neighbour's catch-up is as old as it says
        peer.lastSeen = if (p.ttl > 0) loop.now() else maxOf(peer.lastSeen, minOf(loop.now(), p.timestamp))
        if (p.ttl > 0) peer.hops = hops
        val old = syncAnnounces[peer.id]
        if (old == null || old.timestamp <= p.timestamp) syncAnnounces[peer.id] = p.copy()
        if (link != null && p.ttl >= MAX_TTL && link !in announcedOn) announce(link)
        msgs.values.filter { it.from == peer.id && it.nick != peer.nick }.forEach { it.nick = peer.nick }
        if (peer.talked || peer.favourite) dirty = true
        changed("peers")
        if (!wasReachable) {
            outbox.filter { it.peer == peer.id }.forEach { it.lastTry = 0L }
            if (outbox.any { it.peer == peer.id }) flush(peer.id)
            if (held.any { it.to == peer.id }) deliverHeld(peer.id)
        }
        if (peer.keepr && peer.links.isNotEmpty()) depositAll()
    }

    fun reachable(p: Peer): Boolean =
        !p.left && p.noisePub != null && (p.links.isNotEmpty() || loop.now() - p.lastSeen < STALE)

    // --------------------------------------------------------------- public

    fun sendPublic(text: String) {
        val t = text.trim().take(2000)
        if (t.isEmpty() || !running) return
        val p = Packet(type = T.MESSAGE, ttl = MAX_TTL, timestamp = loop.now(), sender = me.idBytes,
            recipient = BROADCAST, payload = t.toByteArray(Charsets.UTF_8))
        signAndSend(p)
        syncMsgs[p.id().hex()] = p
        val m = Msg(p.id().hex(), EVERYONE, me.id, me.nick, t, p.timestamp, true).also { it.status = "sent" }
        add(m)
    }

    private fun onPublic(p: Packet, hops: Int) {
        val id = p.id().hex()
        syncMsgs[id] = p.copy()
        while (syncMsgs.size > 1000) syncMsgs.remove(syncMsgs.keys.first())
        if (msgs.containsKey(id)) return
        val peer = peers[p.senderId]
        val text = String(p.payload, Charsets.UTF_8).take(4000)
        val m = Msg(id, EVERYONE, p.senderId, peer?.nick ?: "anon", text, minOf(p.timestamp, loop.now()), false)
        m.hops = if (p.ttl == 0) 0 else hops
        m.unread = true
        m.keepr = peer?.keepr ?: false
        add(m)
    }

    // -------------------------------------------------------------- private

    fun sendPrivate(peer: String, text: String): List<String> {
        val t = text.trim()
        if (t.isEmpty()) return emptyList()
        val ids = ArrayList<String>()
        for (chunk in splitUtf8(t, MAX_PRIVATE_BYTES)) {
            val id = UUID.randomUUID().toString().uppercase()
            val m = Msg(id, peer, me.id, me.nick, chunk, loop.now(), true).also { it.status = "waiting" }
            add(m)
            outbox.add(Out(id, peer, P.PRIVATE, chunk, loop.now()))
            ids.add(id)
        }
        peers.getOrPut(peer) { Peer(peer) }.talked = true
        dirty = true
        flush(peer)
        return ids
    }

    fun markRead(chat: String) {
        var any = false
        for (m in msgs.values) if (m.chat == chat && m.unread) {
            m.unread = false
            any = true
            if (chat != EVERYONE && !m.mine) outbox.add(Out(UUID.randomUUID().toString(), chat, P.READ, m.id, loop.now()))
        }
        if (!any) return
        dirty = true
        if (chat != EVERYONE) flush(chat)
        changed("unread")
    }

    private fun flush(peer: String) {
        if (!running) return
        val items = outbox.filter { it.peer == peer }
        if (items.isEmpty()) return
        val s = sessions[peer]
        val p = peers[peer]
        if (p == null || !reachable(p)) {
            deposit(peer)
        } else if (s?.established == true) {
            val now = loop.now()
            for (o in items) {
                if (o.kind == P.PRIVATE) {
                    // again after 10 s, then less often, until it's ticked or a day has passed
                    val wait = if (o.tries < 8) 10_000L else minOf(300_000L, 10_000L shl minOf(o.tries - 8, 5))
                    if (o.tries > 0 && now - o.lastTry < wait) continue
                    val tlv = PrivateTlv.encode(o.id, o.body) ?: continue
                    if (!sendNoise(peer, P.PRIVATE, tlv)) continue
                    o.tries++
                    o.lastTry = now
                    msgs[o.id]?.let { if (it.status == "waiting" || it.status == "carried") status(it, "sent") }
                } else if (sendNoise(peer, o.kind, o.body.toByteArray(Charsets.UTF_8))) {
                    outbox.remove(o)
                }
            }
            dirty = true
        } else {
            startHandshake(peer)
        }
    }

    private fun expireOutbox(now: Long) {
        val gone = outbox.filter { now - it.created > DAY }
        if (gone.isEmpty()) return
        outbox.removeAll(gone.toSet())
        gone.filter { it.kind == P.PRIVATE }.forEach { o -> msgs[o.id]?.let { if (it.status != "delivered" && it.status != "read") status(it, "failed") } }
        dirty = true
    }

    private fun status(m: Msg, s: String) {
        m.status = s
        dirty = true
        emit(mapOf("kind" to "message", "message" to msgMap(m)))
    }

    private fun sendNoise(peer: String, kind: Int, data: ByteArray): Boolean {
        val s = sessions[peer] ?: return false
        val key = s.send ?: return false
        if (s.sendN >= 0xFFFFFFFFL) { sessions.remove(peer); return false }
        val n = s.sendN++
        val ct = Crypto.aead(true, key, n, ByteArray(0), byteArrayOf(kind.toByte()) + data)
        val payload = ByteArray(4) { (n ushr (8 * (3 - it))).toByte() } + ct
        signAndSend(Packet(type = T.NOISE, ttl = MAX_TTL, timestamp = loop.now(), sender = me.idBytes,
            recipient = peer.unhex(), payload = payload))
        return true
    }

    private fun onNoise(p: Packet, hops: Int) {
        val from = p.senderId
        val s = sessions[from]
        val key = s?.recv
        if (s == null || key == null) {
            // it can overtake the last handshake step on the way; keep it until then
            if (s != null && (s.hs != null || s.spare != null)) { if (s.early.size < 16) s.early.add(p to hops); return }
            if (peers[from]?.let { reachable(it) } == true) startHandshake(from)
            return
        }
        val d = p.payload
        if (d.size < 4 + 16) return
        val n = d.copyOf(4).fold(0L) { a, b -> (a shl 8) or (b.toLong() and 0xFF) }
        if (n + 1024 <= s.highest || s.recent.contains(n)) return
        val plain = try {
            Crypto.aead(false, key, n, ByteArray(0), d.copyOfRange(4, d.size))
        } catch (e: Exception) {
            log?.invoke("can't open from ${from.take(4)} n=$n")
            if (++s.fails >= 3) { sessions.remove(from); startHandshake(from) }
            return
        }
        s.fails = 0
        s.recent.add(n)
        if (n > s.highest) s.highest = n
        if (s.recent.size > 1100) s.recent.removeIf { it + 1024 <= s.highest }
        inner(from, plain, hops, p.timestamp, carried = false)
    }

    /** What arrived inside an encrypted or sealed packet. */
    private fun inner(from: String, plain: ByteArray, hops: Int, ts: Long, carried: Boolean) {
        if (plain.isEmpty()) return
        val body = plain.copyOfRange(1, plain.size)
        when (plain[0].toInt() and 0xFF) {
            P.PRIVATE -> {
                val (id, text) = PrivateTlv.decode(body) ?: return
                val peer = peers.getOrPut(from) { Peer(from) }
                peer.talked = true
                if (!msgs.containsKey(id)) {
                    val m = Msg(id, from, from, peer.nick.ifEmpty { "anon" }, text, minOf(ts, loop.now()), false)
                    m.hops = hops
                    m.unread = true
                    m.keepr = peer.keepr
                    m.status = if (carried) "carried" else ""
                    add(m)
                    emit(mapOf("kind" to "private", "message" to msgMap(m)))
                }
                if (carried) {
                    outbox.add(Out(UUID.randomUUID().toString(), from, P.DELIVERED, id, loop.now()))
                    flush(from)
                } else {
                    sendNoise(from, P.DELIVERED, id.toByteArray(Charsets.UTF_8))
                }
            }
            P.DELIVERED, P.READ -> {
                val id = String(body, Charsets.UTF_8)
                val m = msgs[id] ?: return
                if (!m.mine || m.chat != from) return
                outbox.removeAll { it.id == id }
                val s = if (plain[0].toInt() == P.READ) "read" else "delivered"
                if (m.status != "read") status(m, s)
            }
        }
    }

    // ------------------------------------------------------------ handshake

    private fun startHandshake(peer: String) {
        val s = sessions.getOrPut(peer) { Session(peer) }
        if (s.established) return
        if (s.hs != null && loop.now() - s.started < 20_000L) return
        val hs = HandshakeXX(true, me.noisePriv, me.noisePub)
        log?.invoke("handshake start ${peer.take(4)}")
        s.hs = hs
        s.started = loop.now()
        sendHandshake(peer, hs.write())
    }

    private fun sendHandshake(peer: String, msg: ByteArray) {
        signAndSend(Packet(type = T.HANDSHAKE, ttl = MAX_TTL, timestamp = loop.now(), sender = me.idBytes,
            recipient = peer.unhex(), payload = msg))
    }

    private fun onHandshake(p: Packet) {
        val from = p.senderId
        val msg = p.payload
        val s = sessions.getOrPut(from) { Session(from) }
        try {
            if (msg.size == 32) {
                val mine = s.hs
                if (mine != null && mine.initiator && mine.step == 1 && !s.established && me.id < from) return
                val hs = HandshakeXX(false, me.noisePriv, me.noisePub)
                hs.read(msg)
                val reply = hs.write()
                if (s.established) { s.spare = hs; s.spareStarted = loop.now() } else { s.hs = hs; s.started = loop.now() }
                sendHandshake(from, reply)
                return
            }
            val spare = s.spare
            if (spare != null && spare.step == 2 && msg.size < 96) {
                spare.read(msg)
                done(s, spare)
                return
            }
            val hs = s.hs ?: return
            if (hs.initiator && hs.step == 1 && msg.size >= 96) {
                hs.read(msg)
                val reply = hs.write()
                sendHandshake(from, reply)
                done(s, hs)
            } else if (!hs.initiator && hs.step == 2 && msg.size >= 64) {
                hs.read(msg)
                done(s, hs)
            }
        } catch (e: Exception) {
            log?.invoke("handshake failed ${from.take(4)} ${msg.size}: $e")
            s.hs = null
            s.spare = null
        }
    }

    private fun done(s: Session, hs: HandshakeXX) {
        val rs = hs.rs
        s.hs = null
        s.spare = null
        if (rs == null || peerIdOf(rs) != s.peer) return
        log?.invoke("secure with ${s.peer.take(4)}")
        s.send = hs.send?.k
        s.recv = hs.recv?.k
        s.sendN = 0
        s.highest = -1
        s.recent.clear()
        s.fails = 0
        val peer = peers.getOrPut(s.peer) { Peer(s.peer) }
        if (peer.noisePub == null) peer.noisePub = rs
        changed("peers")
        val early = s.early.toList()
        s.early.clear()
        early.forEach { (p, h) -> onNoise(p, h) }
        // let our last handshake step arrive first
        if (hs.initiator) loop.later(400L) { flush(s.peer) } else flush(s.peer)
    }

    // ------------------------------------------------------- store & forward

    /** Leave sealed notes with up to 3 Keepr phones close by, for someone out of range. */
    private fun deposit(peer: String) {
        val target = peers[peer] ?: return
        val rs = target.noisePub ?: return
        if (!target.keepr) return
        val couriers = links.mapNotNull { linkPeer[it] }.distinct()
            .mapNotNull { peers[it] }.filter { it.keepr && it.id != peer && it.links.isNotEmpty() }
        if (couriers.isEmpty()) return
        for (o in outbox.filter { it.peer == peer && it.kind == P.PRIVATE }) {
            for (c in couriers) {
                if (o.couriers.size >= 3) break
                if (c.id in o.couriers) continue
                val tlv = PrivateTlv.encode(o.id, o.body) ?: break
                val sealed = SealX.seal(me.noisePriv, me.noisePub, rs, byteArrayOf(P.PRIVATE.toByte()) + tlv)
                val p = Packet(type = T.COURIER, ttl = 0, timestamp = loop.now(), sender = me.idBytes,
                    recipient = peer.unhex(), payload = sealed)
                signAndSend(p, c.links.first())
                o.couriers.add(c.id)
            }
            msgs[o.id]?.let {
                if (it.carriers != o.couriers.size) {
                    it.carriers = o.couriers.size
                    if (it.status == "waiting" || it.status == "carried") status(it, if (o.couriers.isEmpty()) "waiting" else "carried")
                }
            }
        }
        dirty = true
    }

    private fun depositAll() {
        outbox.map { it.peer }.distinct().forEach { id ->
            val p = peers[id]
            if (p == null || !reachable(p)) deposit(id)
        }
    }

    private fun onCourier(p: Packet, link: String?) {
        if (p.recipientId == me.id) {
            val (rs, plain) = SealX.open(me.noisePriv, me.noisePub, p.payload) ?: return
            val from = peerIdOf(rs)
            if (from != p.senderId) return
            val peer = peers.getOrPut(from) { Peer(from) }
            if (peer.noisePub == null) peer.noisePub = rs
            inner(from, plain, 0, p.timestamp, carried = true)
            return
        }
        if (p.ttl != 0 || link == null || p.recipient == null) return
        if (p.signature == null || peers[p.senderId]?.edPub == null) return
        val to = p.recipientId!!
        if (p.payload.size > 16 * 1024 || held.size >= 200) return
        val fav = peers[p.senderId]?.favourite == true
        if (held.count { it.from == p.senderId } >= (if (fav) 5 else 2)) return
        val id = p.id().hex()
        if (held.any { it.id == id }) return
        val frame = Wire.encode(p, padding = false) ?: return
        held.add(Held(frame, to, p.senderId, loop.now() + DAY, id))
        dirty = true
        peers[to]?.let { if (reachable(it)) deliverHeld(to) }
    }

    private fun deliverHeld(peer: String) {
        val now = loop.now()
        val direct = peers[peer]?.links?.isNotEmpty() == true
        val due = held.filter { it.to == peer && (it.sends == 0 || now - it.lastSend > 300_000L) }
        for (h in due) {
            val p = Wire.decode(h.frame) ?: continue
            transmit(p.copy(ttl = MAX_TTL), null)
            h.sends++
            h.lastSend = now
            if (direct || h.sends >= 3) held.remove(h)
        }
        if (due.isNotEmpty()) dirty = true
    }

    // ------------------------------------------------------------------ sync

    private fun requestSync(only: String?) {
        if (!running || links.isEmpty()) return
        val ids = (syncAnnounces.values + syncMsgs.values.sortedByDescending { it.timestamp }).map { it.id() }
        val req = SyncFilter.build(ids)
        val p = Packet(type = T.SYNC, ttl = 0, timestamp = loop.now(), sender = me.idBytes, payload = SyncFilter.encodeReq(req))
        signAndSend(p, only)
    }

    private fun onSync(p: Packet, link: String) {
        val req = SyncFilter.decodeReq(p.payload) ?: return
        val now = loop.now()
        if (now - (syncBusy[link] ?: 0L) < 5_000L) return
        syncBusy[link] = now
        val set = SyncFilter.members(req)
        val missing = (syncAnnounces.values.sortedBy { it.timestamp } + syncMsgs.values.sortedBy { it.timestamp })
            .filter { it.senderId != p.senderId && !SyncFilter.has(req, set, it.id()) }
            .take(200)
        missing.forEachIndexed { i, pk ->
            loop.later(20L * i) { if (running && link in links) transmit(pk.copy(ttl = 0), null, link) }
        }
    }

    // ----------------------------------------------------------------- state

    fun setNick(nick: String) {
        val n = cleanNick(nick)
        if (n.isEmpty()) return
        me.nick = n
        dirty = true
        announce()
        changed("me")
    }

    fun setFavourite(peer: String, on: Boolean) {
        val p = peers.getOrPut(peer) { Peer(peer) }
        p.favourite = on
        dirty = true
        changed("peers")
    }

    fun deleteChat(chat: String) {
        msgs.values.removeIf { it.chat == chat }
        if (chat != EVERYONE) { outbox.removeAll { it.peer == chat }; peers[chat]?.talked = false }
        dirty = true
        changed("messages")
    }

    private fun add(m: Msg) {
        msgs[m.id] = m
        val inChat = msgs.values.filter { it.chat == m.chat }
        val cap = if (m.chat == EVERYONE) 1000 else 500
        if (inChat.size > cap) inChat.take(inChat.size - cap).forEach { msgs.remove(it.id) }
        if (m.chat != EVERYONE || m.mine) dirty = true
        emit(mapOf("kind" to "message", "message" to msgMap(m)))
    }

    private fun changed(what: String) = emit(mapOf("kind" to what))

    fun peerList(): List<Map<String, Any?>> = peers.values
        .filter { it.noisePub != null && (reachable(it) || it.favourite || it.talked) }
        .map { p ->
            mapOf(
                "id" to p.id, "nick" to p.nick.ifEmpty { "anon" }, "keepr" to p.keepr,
                "close" to p.links.isNotEmpty(), "hops" to p.hops, "here" to reachable(p),
                "lastSeen" to p.lastSeen, "favourite" to p.favourite,
                "secure" to (sessions[p.id]?.established == true),
            )
        }

    fun msgMap(m: Msg): Map<String, Any?> = mapOf(
        "id" to m.id, "chat" to m.chat, "from" to m.from, "nick" to m.nick, "text" to m.text,
        "ts" to m.ts, "mine" to m.mine, "status" to m.status, "hops" to m.hops,
        "carriers" to m.carriers, "unread" to m.unread, "keepr" to m.keepr,
    )

    fun snapshot(): Map<String, Any?> = mapOf(
        "on" to running,
        "me" to mapOf("id" to me.id, "nick" to me.nick),
        "links" to links.size,
        "peers" to peerList(),
        "messages" to msgs.values.map { msgMap(it) },
        "waiting" to outbox.filter { it.kind == P.PRIVATE }.groupBy { it.peer }.map { (peer, list) ->
            mapOf("peer" to peer, "nick" to (peers[peer]?.nick ?: "someone"), "count" to list.size,
                "carriers" to list.maxOf { it.couriers.size })
        },
        "carrying" to held.size,
    )

    /** What's kept between runs (keys are kept apart by the Android side). */
    fun save(): Map<String, Any?> = mapOf(
        "peers" to peers.values.filter { it.noisePub != null && (it.favourite || it.talked) }.map {
            mapOf("id" to it.id, "np" to it.noisePub!!.hex(), "ep" to it.edPub?.hex(), "nick" to it.nick,
                "keepr" to it.keepr, "fav" to it.favourite, "talked" to it.talked, "seen" to it.lastSeen, "hops" to it.hops)
        },
        "messages" to msgs.values.filter { it.chat != EVERYONE || it.mine || loop.now() - it.ts < SYNC_AGE }.map {
            msgMap(it)
        },
        "outbox" to outbox.map {
            mapOf("id" to it.id, "peer" to it.peer, "kind" to it.kind, "body" to it.body, "created" to it.created,
                "tries" to it.tries, "couriers" to it.couriers.toList())
        },
        "held" to held.map {
            mapOf("frame" to it.frame.hex(), "to" to it.to, "from" to it.from, "until" to it.until, "id" to it.id, "sends" to it.sends)
        },
    )

    fun restore(m: Map<*, *>) {
        try {
            (m["peers"] as? List<*>)?.forEach { x ->
                val e = x as? Map<*, *> ?: return@forEach
                val p = Peer(e["id"] as String)
                p.noisePub = (e["np"] as String).unhex()
                if (peerIdOf(p.noisePub!!) != p.id) return@forEach
                p.edPub = (e["ep"] as? String)?.unhex()
                p.nick = e["nick"] as? String ?: ""
                p.keepr = e["keepr"] == true
                p.favourite = e["fav"] == true
                p.talked = e["talked"] == true
                p.lastSeen = (e["seen"] as? Number)?.toLong() ?: 0L
                p.hops = (e["hops"] as? Number)?.toInt() ?: 0
                peers[p.id] = p
            }
            (m["messages"] as? List<*>)?.forEach { x ->
                val e = x as? Map<*, *> ?: return@forEach
                val g = Msg(e["id"] as String, e["chat"] as String, e["from"] as String, e["nick"] as? String ?: "",
                    e["text"] as? String ?: "", (e["ts"] as Number).toLong(), e["mine"] == true)
                g.status = e["status"] as? String ?: ""
                g.hops = (e["hops"] as? Number)?.toInt() ?: 0
                g.carriers = (e["carriers"] as? Number)?.toInt() ?: 0
                g.unread = e["unread"] == true
                g.keepr = e["keepr"] != false
                msgs[g.id] = g
            }
            (m["outbox"] as? List<*>)?.forEach { x ->
                val e = x as? Map<*, *> ?: return@forEach
                val o = Out(e["id"] as String, e["peer"] as String, (e["kind"] as Number).toInt(), e["body"] as String,
                    (e["created"] as Number).toLong())
                o.tries = (e["tries"] as? Number)?.toInt() ?: 0
                (e["couriers"] as? List<*>)?.forEach { c -> (c as? String)?.let { o.couriers.add(it) } }
                outbox.add(o)
            }
            (m["held"] as? List<*>)?.forEach { x ->
                val e = x as? Map<*, *> ?: return@forEach
                val h = Held((e["frame"] as String).unhex(), e["to"] as String, e["from"] as String,
                    (e["until"] as Number).toLong(), e["id"] as String)
                h.sends = (e["sends"] as? Number)?.toInt() ?: 0
                held.add(h)
            }
        } catch (e: Exception) {
            // a damaged save starts empty rather than stopping Nearby
        }
    }

    private fun cleanNick(n: String): String =
        n.filter { !it.isISOControl() }.trim().take(24)

    private fun splitUtf8(t: String, max: Int): List<String> {
        val out = ArrayList<String>()
        val sb = StringBuilder()
        var bytes = 0
        var i = 0
        while (i < t.length) {
            val cp = t.codePointAt(i)
            val s = String(Character.toChars(cp))
            val b = s.toByteArray(Charsets.UTF_8).size
            if (bytes + b > max) { out.add(sb.toString()); sb.setLength(0); bytes = 0 }
            sb.append(s); bytes += b
            i += Character.charCount(cp)
        }
        if (sb.isNotEmpty()) out.add(sb.toString())
        return out
    }
}
