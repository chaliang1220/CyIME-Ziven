package com.kingzcheung.xime.settings

import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.zip.GZIPInputStream
import java.util.zip.GZIPOutputStream
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * 跨端同步二进制信封（与 macOS `SyncEnvelope.swift` 字节级完全互通）：
 * - 自动 Gzip 压缩（RFC 1952，>256B 时启用，纯文本 userdb 压缩率 ~75%+）
 * - 可选端到端加密（当用户填写加密口令时启用 AES-256-GCM，格式：`ZIMEENC1` + 12B Nonce + Ciphertext + 16B Tag）
 * - 下载时自动嗅探魔数，无缝兼容旧版明文 JSON 与仅 Gzip 文件。
 */
internal object SyncEnvelope {
    private val MAGIC = "ZIMEENC1".toByteArray(Charsets.US_ASCII) // 8 bytes
    private const val KEY_PREFIX = "zime-e2ee-v1:"
    private const val NONCE_LEN = 12
    private const val TAG_BITS = 128
    private val random = SecureRandom()

    fun encode(plain: ByteArray, passphrase: String): ByteArray {
        val trimmedPass = passphrase.trim()
        val compressed = if (plain.size > 256) {
            val gz = gzipCompress(plain)
            if (gz.size < plain.size) gz else plain
        } else {
            plain
        }
        if (trimmedPass.isEmpty()) return compressed

        val key = deriveKey(trimmedPass)
        val nonce = ByteArray(NONCE_LEN).also { random.nextBytes(it) }
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key, GCMParameterSpec(TAG_BITS, nonce))
        val ctAndTag = cipher.doFinal(compressed)

        val out = ByteArray(MAGIC.size + NONCE_LEN + ctAndTag.size)
        System.arraycopy(MAGIC, 0, out, 0, MAGIC.size)
        System.arraycopy(nonce, 0, out, MAGIC.size, NONCE_LEN)
        System.arraycopy(ctAndTag, 0, out, MAGIC.size + NONCE_LEN, ctAndTag.size)
        return out
    }

    fun decode(raw: ByteArray, passphrase: String): ByteArray {
        val trimmedPass = passphrase.trim()
        val payload = if (hasMagic(raw)) {
            if (trimmedPass.isEmpty()) {
                error("云端数据已端到端加密，请先填写同步加密口令")
            }
            if (raw.size < MAGIC.size + NONCE_LEN + 16) {
                error("云端加密数据损坏")
            }
            val nonce = raw.copyOfRange(MAGIC.size, MAGIC.size + NONCE_LEN)
            val ctAndTag = raw.copyOfRange(MAGIC.size + NONCE_LEN, raw.size)
            val key = deriveKey(trimmedPass)
            try {
                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(TAG_BITS, nonce))
                cipher.doFinal(ctAndTag)
            } catch (_: Exception) {
                error("同步加密口令错误，无法解密云端数据")
            }
        } else {
            raw
        }

        return if (payload.size >= 2 && payload[0] == 0x1F.toByte() && payload[1] == 0x8B.toByte()) {
            gzipDecompress(payload)
        } else {
            payload
        }
    }

    private fun hasMagic(data: ByteArray): Boolean {
        if (data.size < MAGIC.size) return false
        for (i in MAGIC.indices) {
            if (data[i] != MAGIC[i]) return false
        }
        return true
    }

    private fun deriveKey(passphrase: String): SecretKeySpec {
        val digest = MessageDigest.getInstance("SHA-256")
            .digest((KEY_PREFIX + passphrase).toByteArray(Charsets.UTF_8))
        return SecretKeySpec(digest, "AES")
    }

    private fun gzipCompress(data: ByteArray): ByteArray {
        val bos = ByteArrayOutputStream(data.size / 2)
        GZIPOutputStream(bos).use { it.write(data) }
        return bos.toByteArray()
    }

    private fun gzipDecompress(data: ByteArray): ByteArray {
        return GZIPInputStream(ByteArrayInputStream(data)).use { it.readBytes() }
    }
}
