package app.keepr.chat.nearby

import java.util.PriorityQueue

class VLoop : Loop {
    var t = 1_700_000_000_000L
    private var seq = 0L
    private class Job(val at: Long, val seq: Long, val r: () -> Unit)
    private val q = PriorityQueue<Job>(compareBy<Job>({ it.at }, { it.seq }))
    override fun now() = t
    override fun post(r: () -> Unit) { q.add(Job(t, seq++, r)) }
    override fun later(ms: Long, r: () -> Unit) { q.add(Job(t + ms, seq++, r)) }
    fun run(ms: Long) {
        val end = t + ms
        while (true) {
            val j = q.peek() ?: break
            if (j.at > end) break
            q.poll(); t = maxOf(t, j.at); j.r()
        }
        t = end
    }
}

internal class Phone(val name: String, val loop: VLoop, val net: Net) {
    val events = ArrayList<Map<String, Any?>>()
    val mesh = Mesh(Identity.make(name), Radio { link, frame -> net.write(this, link, frame) }, loop) { events.add(it) }
    val msgs get() = (mesh.snapshot()["messages"] as List<Map<String, Any?>>)
    val peers get() = (mesh.snapshot()["peers"] as List<Map<String, Any?>>)
    fun peer(o: Phone) = peers.firstOrNull { it["id"] == o.mesh.me.id }
}

internal class Net(val loop: VLoop) {
    val ends = HashMap<String, Pair<Phone, String>>() // link -> (other phone, other's link id)
    var frames = 0
    var drop = 0.0
    fun write(from: Phone, link: String, frame: ByteArray): Boolean {
        val (to, back) = ends["${from.name}:$link"] ?: return false
        require(frame.size <= 512) { "frame too big ${frame.size}" }
        frames++
        if (Math.random() < drop) return true
        loop.later(5) { to.mesh.onFrame(back, frame) }
        return true
    }
    fun connect(a: Phone, b: Phone) {
        val la = "to-${b.name}"; val lb = "to-${a.name}"
        ends["${a.name}:$la"] = b to lb; ends["${b.name}:$lb"] = a to la
        a.mesh.linkUp(la); b.mesh.linkUp(lb)
    }
    fun cut(a: Phone, b: Phone) {
        val la = "to-${b.name}"; val lb = "to-${a.name}"
        ends.remove("${a.name}:$la"); ends.remove("${b.name}:$lb")
        a.mesh.linkDown(la); b.mesh.linkDown(lb)
    }
}

fun check(ok: Boolean, what: String) { println((if (ok) "PASS " else "FAIL ") + what); if (!ok) failures++ }
var failures = 0

fun main() {
    // crypto
    val a = Identity.make("a"); val b = Identity.make("b")
    val i = HandshakeXX(true, a.noisePriv, a.noisePub); val r = HandshakeXX(false, b.noisePriv, b.noisePub)
    val m1 = i.write(); r.read(m1); val m2 = r.write(); i.read(m2); val m3 = i.write(); r.read(m3)
    check(m1.size == 32 && m2.size == 96 && m3.size == 64, "XX sizes ${m1.size} ${m2.size} ${m3.size}")
    check(i.send!!.k.contentEquals(r.recv!!.k) && i.recv!!.k.contentEquals(r.send!!.k), "XX keys match")
    check(i.rs.contentEquals(b.noisePub) && r.rs.contentEquals(a.noisePub), "XX learns keys")
    val sealed = SealX.seal(a.noisePriv, a.noisePub, b.noisePub, "hi".toByteArray())
    val opened = SealX.open(b.noisePriv, b.noisePub, sealed)
    check(opened != null && opened.first.contentEquals(a.noisePub) && String(opened.second) == "hi", "SealX roundtrip")
    check(SealX.open(a.noisePriv, a.noisePub, sealed) == null, "SealX wrong key refused")

    // wire
    val p = Packet(type = T.MESSAGE, ttl = 7, timestamp = 123456789L, sender = a.idBytes, recipient = BROADCAST,
        payload = "hello hello hello hello hello hello hello hello hello hello hello hello hello hello hello hello hello hello".toByteArray())
    Wire.prepare(p); p.signature = Crypto.sign(a.edPriv, Wire.signable(p)!!)
    val enc = Wire.encode(p)!!
    val dec = Wire.decode(enc)!!
    check(dec.wireCompressed && String(dec.payload) == String(p.payload), "compressed roundtrip, ${enc.size} bytes")
    check(Crypto.verify(a.edPub, Wire.signable(dec.copy(ttl = 3))!!, dec.signature!!), "signature survives ttl change")
    val big = Packet(type = T.NOISE, ttl = 7, timestamp = 1L, sender = a.idBytes, recipient = b.idBytes,
        payload = ByteArray(3000).also { Crypto.random.nextBytes(it) })
    val frags = Wire.fragments(big)
    check(frags.size > 1 && frags.all { Wire.encode(it)!!.size <= 512 }, "fragments fit: ${frags.size}")
    val ids = List(300) { Crypto.sha256(byteArrayOf(it.toByte(), (it shr 8).toByte())).copyOf(16) }
    val req = SyncFilter.decodeReq(SyncFilter.encodeReq(SyncFilter.build(ids)))!!
    val set = SyncFilter.members(req)
    check(ids.count { SyncFilter.has(req, set, it) } >= 220, "sync filter keeps most ids (${ids.count { SyncFilter.has(req, set, it) }})")
    val other = List(300) { Crypto.sha256(byteArrayOf(9, it.toByte(), (it shr 8).toByte())).copyOf(16) }
    check(other.count { SyncFilter.has(req, set, it) } < 15, "sync filter false positives low (${other.count { SyncFilter.has(req, set, it) }})")

    // mesh: A - B - C in a line
    val loop = VLoop(); val net = Net(loop)
    val A = Phone("A", loop, net); val B = Phone("B", loop, net); val C = Phone("C", loop, net)
    listOf(A, B, C).forEach { ph -> if (System.getenv("NEARBY_LOG") != null) ph.mesh.log = { println("  [${ph.name} ${loop.t % 100000}] $it") }; ph.mesh.start() }
    net.connect(A, B); net.connect(B, C)
    loop.run(8_000)
    check(A.peer(C)?.get("here") == true && A.peer(C)?.get("close") == false, "A sees C through B: ${A.peer(C)}")
    check(A.peer(B)?.get("close") == true, "A has B close by")
    A.mesh.sendPublic("hello everyone")
    loop.run(2_000)
    val got = C.msgs.firstOrNull { it["text"] == "hello everyone" }
    check(got != null && got["hops"] == 1, "public reaches C via 1 phone: $got")
    A.mesh.sendPrivate(C.mesh.me.id, "secret for C")
    loop.run(5_000)
    check(C.msgs.any { it["text"] == "secret for C" && it["chat"] == A.mesh.me.id }, "private reaches C")
    check(A.msgs.first { it["text"] == "secret for C" }["status"] == "delivered", "A sees delivered: ${A.msgs.first { it["text"] == "secret for C" }["status"]}")
    check(B.msgs.none { it["text"] == "secret for C" }, "B can't read it")
    C.mesh.markRead(A.mesh.me.id)
    loop.run(3_000)
    check(A.msgs.first { it["text"] == "secret for C" }["status"] == "read", "A sees read")
    val long = (1..120).joinToString(" ") { "word$it" }
    A.mesh.sendPrivate(C.mesh.me.id, long)
    loop.run(5_000)
    val parts = C.msgs.filter { (it["text"] as String).startsWith("word") || (it["text"] as String).contains("word") }
    check(parts.size >= 3 && parts.joinToString(" ") { it["text"] as String }.replace("  ", " ").length >= long.length - 5, "long private split in ${parts.size}")
    val bigPublic = "x".repeat(1500)
    A.mesh.sendPublic(bigPublic)
    loop.run(3_000)
    check(C.msgs.any { it["text"] == bigPublic }, "big public message in fragments reaches C")

    // late joiner gets history through sync
    val D = Phone("D", loop, net); D.mesh.start(); net.connect(D, C)
    loop.run(25_000)
    check(D.msgs.any { it["text"] == "hello everyone" }, "D gets earlier public messages by sync")
    if (D.msgs.none { it["text"] == "hello everyone" }) { println("D peers: ${D.peers}"); println("D msgs: ${D.msgs.map { it["text"].toString().take(12) }}"); println("C msgs: ${C.msgs.map { it["text"].toString().take(12) }}") }

    // store and forward: C walks away, A writes, B carries, C meets B later
    net.cut(B, C); net.cut(D, C)
    loop.run(200_000) // C goes stale for A
    check(A.peer(C)?.get("here") == false, "C out of range for A")
    A.mesh.sendPrivate(C.mesh.me.id, "while you were away")
    loop.run(3_000)
    val w = A.msgs.first { it["text"] == "while you were away" }
    check(w["status"] == "carried" && w["carriers"] == 1, "A leaves it with B: $w")
    net.cut(A, B)
    loop.run(10_000)
    net.connect(B, C)
    loop.run(10_000)
    check(C.msgs.any { it["text"] == "while you were away" && it["status"] == "carried" }, "C gets the carried message")
    net.connect(A, B)
    loop.run(20_000)
    check(A.msgs.first { it["text"] == "while you were away" }["status"] == "delivered", "A learns it arrived: ${A.msgs.first { it["text"] == "while you were away" }["status"]}")

    // both start a private chat at once, four phones in a line, some frames lost
    val loop2 = VLoop(); val net2 = Net(loop2)
    val E = Phone("E", loop2, net2); val F = Phone("F", loop2, net2); val G = Phone("G", loop2, net2); val H = Phone("H", loop2, net2)
    listOf(E, F, G, H).forEach { it.mesh.start() }
    net2.connect(E, F); net2.connect(F, G); net2.connect(G, H)
    loop2.run(10_000)
    check(E.peer(H)?.get("hops") == 2, "E sees H two phones away: ${E.peer(H)?.get("hops")}")
    E.mesh.sendPrivate(H.mesh.me.id, "from E"); H.mesh.sendPrivate(E.mesh.me.id, "from H")
    loop2.run(15_000)
    check(H.msgs.any { it["text"] == "from E" } && E.msgs.any { it["text"] == "from H" }, "crossing handshakes both arrive")
    net2.drop = 0.15
    repeat(5) { E.mesh.sendPrivate(H.mesh.me.id, "lossy $it") }
    loop2.run(240_000)
    check((0 until 5).all { n -> H.msgs.any { it["text"] == "lossy $n" } }, "with 15% lost frames all arrive: ${(0 until 5).count { n -> H.msgs.any { it["text"] == "lossy $n" } }}")
    check((0 until 5).all { n -> E.msgs.first { it["text"] == "lossy $n" }["status"] == "delivered" || E.msgs.first { it["text"] == "lossy $n" }["status"] == "read" }, "and are ticked delivered")
    runInterop()
    // save and restore
    val saved = A.mesh.save()
    val A2 = Mesh(A.mesh.me, Radio { _, _ -> true }, loop) {}
    A2.restore(saved)
    check((A2.snapshot()["messages"] as List<*>).size == A.msgs.size, "restore keeps messages")
    println("frames: ${net.frames}")
    if (failures > 0) { println("$failures FAILED"); System.exit(1) } else println("ALL PASSED")
}
