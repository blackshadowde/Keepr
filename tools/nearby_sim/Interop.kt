package app.keepr.chat.nearby
import com.bitchat.android.noise.southernstorm.protocol.HandshakeState
import com.bitchat.android.noise.southernstorm.protocol.CipherState as BC

fun their(role: Int, priv: ByteArray): HandshakeState {
    val h = HandshakeState("Noise_XX_25519_ChaChaPoly_SHA256", role)
    h.localKeyPair.setPrivateKey(priv, 0); h.start(); return h
}
fun w(h: HandshakeState): ByteArray { val b = ByteArray(512); val n = h.writeMessage(b, 0, null, 0, 0); return b.copyOf(n) }
fun r(h: HandshakeState, m: ByteArray) { h.readMessage(m, 0, m.size, ByteArray(512), 0) }
fun theirEnc(c: BC, n: Long, d: ByteArray): ByteArray { c.setNonce(n); val out = ByteArray(d.size + 16); val l = c.encryptWithAd(null, d, 0, out, 0, d.size); return out.copyOf(l) }
fun theirDec(c: BC, n: Long, d: ByteArray): ByteArray { c.setNonce(n); val out = ByteArray(d.size); val l = c.decryptWithAd(null, d, 0, out, 0, d.size); return out.copyOf(l) }
fun ok(b: Boolean, s: String) { println((if (b) "PASS " else "FAIL ") + s); if (!b) failures++ }

fun runInterop() {
    val a = Identity.make("a"); val b = Identity.make("b")
    // they start, we answer
    val ti = their(HandshakeState.INITIATOR, a.noisePriv)
    val mr = HandshakeXX(false, b.noisePriv, b.noisePub)
    mr.read(w(ti)); r(ti, mr.write()); mr.read(w(ti))
    ok(ti.action == HandshakeState.SPLIT && mr.done, "bitchat starts, Keepr answers")
    val pair = ti.split()
    ok(Crypto.aead(false, mr.recv!!.k!!, 5, ByteArray(0), theirEnc(pair.sender, 5, "hey".toByteArray())).decodeToString() == "hey", "their message opens here")
    ok(theirDec(pair.receiver, 9, Crypto.aead(true, mr.send!!.k!!, 9, ByteArray(0), "yo".toByteArray())).decodeToString() == "yo", "our message opens there")
    // we start, they answer
    val mi = HandshakeXX(true, a.noisePriv, a.noisePub)
    val tr = their(HandshakeState.RESPONDER, b.noisePriv)
    r(tr, mi.write()); mi.read(w(tr)); r(tr, mi.write())
    ok(tr.action == HandshakeState.SPLIT && mi.done, "Keepr starts, bitchat answers")
    val p2 = tr.split()
    ok(theirDec(p2.receiver, 0, Crypto.aead(true, mi.send!!.k!!, 0, ByteArray(0), "ok".toByteArray())).decodeToString() == "ok", "keys agree both ways")
    val rk = ByteArray(32); tr.remotePublicKey.getPublicKey(rk, 0)
    ok(rk.contentEquals(a.noisePub), "they learn our key")
}
