package com.kingzcheung.xime.clipboard.sync

import java.net.Inet4Address
import java.net.InetAddress
import java.net.URI
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.Base64
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

/** The Mac signs its actual listening endpoint. No credentials travel in the probe. */
internal object MacLanProof {
    private val random = SecureRandom()
    private val originPattern = Regex("""http://([0-9]{1,3}(?:\.[0-9]{1,3}){3}):([0-9]{1,5})""")

    fun localOrigin(url: String): Boolean {
        val parts = originPattern.matchEntire(url) ?: return false
        val ip = parts.groupValues[1]
        val port = parts.groupValues[2].toInt()
        if (port !in 1..65535 || url != "http://$ip:$port") return false
        val address = runCatching { InetAddress.getByName(ip) }.getOrNull() ?: return false
        return address is Inet4Address && address.hostAddress == ip &&
            (address.isSiteLocalAddress || address.isLinkLocalAddress)
    }

    fun nonce(): String = ByteArray(32).also(random::nextBytes).joinToString("") { "%02x".format(it) }

    fun valid(origin: String, code: String, nonce: String, proof: String?): Boolean {
        if (!localOrigin(origin) || code.length !in 16..128 || proof?.length != 44 ||
            !nonce.matches(Regex("[0-9a-f]{64}"))) return false
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(code.toByteArray(), "HmacSHA256"))
        val expected = mac.doFinal("zime-lan-v1\n$nonce\n${URI(origin).authority}".toByteArray())
        val actual = runCatching { Base64.getDecoder().decode(proof) }.getOrNull() ?: return false
        return MessageDigest.isEqual(expected, actual)
    }
}
