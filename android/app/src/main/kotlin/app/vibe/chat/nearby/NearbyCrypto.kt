// SPDX-License-Identifier: AGPL-3.0-or-later
// Nearby: the keys and the Noise handshakes, so private chats nearby are
// readable only on the two phones. Follows the Noise spec (noiseprotocol.org)
// with the same choices as bitchat, so Keepr can talk to bitchat phones too.
package app.keepr.chat.nearby

import org.bouncycastle.crypto.modes.ChaCha20Poly1305
import org.bouncycastle.crypto.params.AEADParameters
import org.bouncycastle.crypto.params.Ed25519PrivateKeyParameters
import org.bouncycastle.crypto.params.Ed25519PublicKeyParameters
import org.bouncycastle.crypto.params.KeyParameter
import org.bouncycastle.crypto.signers.Ed25519Signer
import org.bouncycastle.math.ec.rfc7748.X25519
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

internal object Crypto {
    val random = SecureRandom()

    fun sha256(vararg parts: ByteArray): ByteArray {
        val md = MessageDigest.getInstance("SHA-256")
        parts.forEach { md.update(it) }
        return md.digest()
    }

    fun hmac(key: ByteArray, vararg data: ByteArray): ByteArray {
        val m = Mac.getInstance("HmacSHA256")
        m.init(SecretKeySpec(key, "HmacSHA256"))
        data.forEach { m.update(it) }
        return m.doFinal()
    }

    fun x25519Private(): ByteArray = ByteArray(32).also { X25519.generatePrivateKey(random, it) }

    fun x25519Public(priv: ByteArray): ByteArray =
        ByteArray(32).also { X25519.generatePublicKey(priv, 0, it, 0) }

    fun dh(priv: ByteArray, pub: ByteArray): ByteArray {
        require(pub.size == 32) { "bad key" }
        val out = ByteArray(32)
        check(X25519.calculateAgreement(priv, 0, pub, 0, out, 0)) { "bad key" }
        return out
    }

    fun edPrivate(): ByteArray = Ed25519PrivateKeyParameters(random).encoded

    fun edPublic(priv: ByteArray): ByteArray =
        Ed25519PrivateKeyParameters(priv, 0).generatePublicKey().encoded

    fun sign(priv: ByteArray, data: ByteArray): ByteArray {
        val s = Ed25519Signer()
        s.init(true, Ed25519PrivateKeyParameters(priv, 0))
        s.update(data, 0, data.size)
        return s.generateSignature()
    }

    fun verify(pub: ByteArray, data: ByteArray, sig: ByteArray): Boolean = try {
        if (pub.size != 32 || sig.size != 64) false else {
            val s = Ed25519Signer()
            s.init(false, Ed25519PublicKeyParameters(pub, 0))
            s.update(data, 0, data.size)
            s.verifySignature(sig)
        }
    } catch (e: Exception) {
        false
    }

    /** ChaCha20-Poly1305 with Noise's nonce: 4 zero bytes, then the counter little-endian. */
    fun aead(encrypt: Boolean, key: ByteArray, n: Long, ad: ByteArray, data: ByteArray): ByteArray {
        val nonce = ByteArray(12)
        for (i in 0 until 8) nonce[4 + i] = (n ushr (8 * i)).toByte()
        val c = ChaCha20Poly1305()
        c.init(encrypt, AEADParameters(KeyParameter(key), 128, nonce, ad))
        val out = ByteArray(c.getOutputSize(data.size))
        var len = c.processBytes(data, 0, data.size, out, 0)
        len += c.doFinal(out, len)
        return if (len == out.size) out else out.copyOf(len)
    }

    fun hkdf2(ck: ByteArray, ikm: ByteArray): Pair<ByteArray, ByteArray> {
        val t = hmac(ck, ikm)
        val a = hmac(t, byteArrayOf(1))
        val b = hmac(t, a, byteArrayOf(2))
        return a to b
    }
}

internal class CipherState(var k: ByteArray? = null) {
    var n = 0L

    fun encrypt(ad: ByteArray, p: ByteArray): ByteArray {
        val key = k ?: return p
        return Crypto.aead(true, key, n, ad, p).also { n++ }
    }

    fun decrypt(ad: ByteArray, c: ByteArray): ByteArray {
        val key = k ?: return c
        return Crypto.aead(false, key, n, ad, c).also { n++ }
    }
}

internal class Symmetric(name: String) {
    var h: ByteArray
    var ck: ByteArray
    val cs = CipherState()

    init {
        val b = name.toByteArray(Charsets.US_ASCII)
        h = if (b.size <= 32) b.copyOf(32) else Crypto.sha256(b)
        ck = h.copyOf()
    }

    fun mixHash(d: ByteArray) { h = Crypto.sha256(h, d) }

    fun mixKey(ikm: ByteArray) {
        val (a, b) = Crypto.hkdf2(ck, ikm)
        ck = a
        cs.k = b
        cs.n = 0
    }

    fun encryptAndHash(p: ByteArray): ByteArray = cs.encrypt(h, p).also { mixHash(it) }

    fun decryptAndHash(c: ByteArray): ByteArray {
        val p = cs.decrypt(h, c)
        mixHash(c)
        return p
    }

    fun split(): Pair<CipherState, CipherState> {
        val (a, b) = Crypto.hkdf2(ck, ByteArray(0))
        return CipherState(a) to CipherState(b)
    }
}

/** Noise XX: three messages, after which both sides know each other's key. */
internal class HandshakeXX(
    val initiator: Boolean,
    private val sPriv: ByteArray,
    private val sPub: ByteArray,
) {
    private val ss = Symmetric("Noise_XX_25519_ChaChaPoly_SHA256").also { it.mixHash(ByteArray(0)) }
    private var ePriv = ByteArray(0)
    private var ePub = ByteArray(0)
    private var re = ByteArray(0)
    var rs: ByteArray? = null
        private set
    var step = 0
        private set
    var send: CipherState? = null
        private set
    var recv: CipherState? = null
        private set
    val done get() = send != null

    private fun newE() {
        ePriv = Crypto.x25519Private()
        ePub = Crypto.x25519Public(ePriv)
    }

    fun write(payload: ByteArray = ByteArray(0)): ByteArray = when (step) {
        0 -> {
            check(initiator)
            newE(); ss.mixHash(ePub)
            (ePub + ss.encryptAndHash(payload)).also { step = 1 }
        }
        1 -> {
            check(!initiator)
            newE(); ss.mixHash(ePub)
            ss.mixKey(Crypto.dh(ePriv, re))
            val s = ss.encryptAndHash(sPub)
            ss.mixKey(Crypto.dh(sPriv, re))
            val p = ss.encryptAndHash(payload)
            (ePub + s + p).also { step = 2 }
        }
        2 -> {
            check(initiator)
            val s = ss.encryptAndHash(sPub)
            ss.mixKey(Crypto.dh(sPriv, re))
            val p = ss.encryptAndHash(payload)
            step = 3
            finish()
            s + p
        }
        else -> throw IllegalStateException("handshake over")
    }

    fun read(msg: ByteArray): ByteArray = when (step) {
        0 -> {
            check(!initiator && msg.size >= 32)
            re = msg.copyOf(32); ss.mixHash(re)
            ss.decryptAndHash(msg.copyOfRange(32, msg.size)).also { step = 1 }
        }
        1 -> {
            check(initiator && msg.size >= 96)
            re = msg.copyOf(32); ss.mixHash(re)
            ss.mixKey(Crypto.dh(ePriv, re))
            val s = ss.decryptAndHash(msg.copyOfRange(32, 80))
            rs = s
            ss.mixKey(Crypto.dh(ePriv, s))
            ss.decryptAndHash(msg.copyOfRange(80, msg.size)).also { step = 2 }
        }
        2 -> {
            check(!initiator && msg.size >= 64)
            val s = ss.decryptAndHash(msg.copyOfRange(0, 48))
            rs = s
            ss.mixKey(Crypto.dh(ePriv, s))
            val p = ss.decryptAndHash(msg.copyOfRange(48, msg.size))
            step = 3
            finish()
            p
        }
        else -> throw IllegalStateException("handshake over")
    }

    private fun finish() {
        val (a, b) = ss.split()
        if (initiator) { send = a; recv = b } else { send = b; recv = a }
    }
}

/**
 * Noise X, one way: a sealed note for someone who isn't in range, which other
 * phones carry. Only they can open it, and it proves who wrote it.
 */
internal object SealX {
    private const val NAME = "Noise_X_25519_ChaChaPoly_SHA256"

    fun seal(sPriv: ByteArray, sPub: ByteArray, rs: ByteArray, payload: ByteArray): ByteArray {
        val ss = Symmetric(NAME)
        ss.mixHash(ByteArray(0)); ss.mixHash(rs)
        val ePriv = Crypto.x25519Private()
        val ePub = Crypto.x25519Public(ePriv)
        ss.mixHash(ePub)
        ss.mixKey(Crypto.dh(ePriv, rs))
        val s = ss.encryptAndHash(sPub)
        ss.mixKey(Crypto.dh(sPriv, rs))
        return ePub + s + ss.encryptAndHash(payload)
    }

    /** The writer's key and the note, or null when it isn't for us. */
    fun open(sPriv: ByteArray, sPub: ByteArray, msg: ByteArray): Pair<ByteArray, ByteArray>? = try {
        if (msg.size < 96) null else {
            val ss = Symmetric(NAME)
            ss.mixHash(ByteArray(0)); ss.mixHash(sPub)
            val re = msg.copyOf(32)
            ss.mixHash(re)
            ss.mixKey(Crypto.dh(sPriv, re))
            val rs = ss.decryptAndHash(msg.copyOfRange(32, 80))
            ss.mixKey(Crypto.dh(sPriv, rs))
            rs to ss.decryptAndHash(msg.copyOfRange(80, msg.size))
        }
    } catch (e: Exception) {
        null
    }
}
