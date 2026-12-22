import CryptoKit
import Foundation
import zlib

/// 跨端同步二进制信封（与 Android `SyncEnvelope.kt` 字节级完全互通）：
/// - 自动 Gzip 压缩（RFC 1952，>256B 时启用，纯文本 userdb 压缩率 ~75%+）
/// - 可选端到端加密（当用户填写加密口令时启用 AES-256-GCM，格式：`ZIMEENC1` + 12B Nonce + Ciphertext + 16B Tag）
/// - 下载时自动嗅探魔数，无缝兼容旧版明文 JSON 与仅 Gzip 文件。
enum SyncEnvelope {
    private static let magic = Data("ZIMEENC1".utf8) // 8 bytes
    private static let keyPrefix = "zime-e2ee-v1:"

    static func encode(_ plain: Data, passphrase: String) throws -> Data {
        let trimmedPass = passphrase.trimmingCharacters(in: .whitespacesAndNewlines)
        let compressed: Data
        if plain.count > 256, let gz = gzipCompress(plain), gz.count < plain.count {
            compressed = gz
        } else {
            compressed = plain
        }
        if trimmedPass.isEmpty {
            return compressed
        }
        let key = deriveKey(trimmedPass)
        let nonce = AES.GCM.Nonce()
        let sealed = try AES.GCM.seal(compressed, using: key, nonce: nonce)
        var out = Data(capacity: magic.count + 12 + sealed.ciphertext.count + sealed.tag.count)
        out.append(magic)
        out.append(contentsOf: nonce)
        out.append(sealed.ciphertext)
        out.append(sealed.tag)
        return out
    }

    static func decode(_ raw: Data, passphrase: String) throws -> Data {
        let trimmedPass = passphrase.trimmingCharacters(in: .whitespacesAndNewlines)
        let payload: Data
        if raw.count >= magic.count + 12 + 16, raw.prefix(magic.count) == magic {
            guard !trimmedPass.isEmpty else {
                throw NSError(domain: "ZIME.SyncEnvelope", code: -2,
                              userInfo: [NSLocalizedDescriptionKey: "云端数据已端到端加密，请先填写同步加密口令"])
            }
            let nonceBytes = raw[magic.count..<(magic.count + 12)]
            let ctAndTag = raw[(magic.count + 12)...]
            guard ctAndTag.count >= 16 else {
                throw NSError(domain: "ZIME.SyncEnvelope", code: -3,
                              userInfo: [NSLocalizedDescriptionKey: "云端加密数据损坏"])
            }
            let ciphertext = ctAndTag.dropLast(16)
            let tag = ctAndTag.suffix(16)
            let key = deriveKey(trimmedPass)
            do {
                let box = try AES.GCM.SealedBox(
                    nonce: try AES.GCM.Nonce(data: nonceBytes),
                    ciphertext: ciphertext,
                    tag: tag
                )
                payload = try AES.GCM.open(box, using: key)
            } catch {
                throw NSError(domain: "ZIME.SyncEnvelope", code: -4,
                              userInfo: [NSLocalizedDescriptionKey: "同步加密口令错误，无法解密云端数据"])
            }
        } else {
            payload = raw
        }

        if payload.count >= 2, payload[payload.startIndex] == 0x1F, payload[payload.index(after: payload.startIndex)] == 0x8B {
            guard let unzipped = gzipDecompress(payload) else {
                throw NSError(domain: "ZIME.SyncEnvelope", code: -5,
                              userInfo: [NSLocalizedDescriptionKey: "云端 Gzip 压缩数据解压失败"])
            }
            return unzipped
        }
        return payload
    }

    private static func deriveKey(_ passphrase: String) -> SymmetricKey {
        let digest = SHA256.hash(data: Data((keyPrefix + passphrase).utf8))
        return SymmetricKey(data: digest)
    }

    // MARK: - Standard RFC 1952 Gzip via system libz

    private static func gzipCompress(_ data: Data) -> Data? {
        guard !data.isEmpty else { return data }
        var stream = z_stream()
        let initStatus = deflateInit2_(
            &stream,
            Z_DEFAULT_COMPRESSION,
            Z_DEFLATED,
            MAX_WBITS + 16, // gzip header + trailer
            8,
            Z_DEFAULT_STRATEGY,
            ZLIB_VERSION,
            Int32(MemoryLayout<z_stream>.size)
        )
        guard initStatus == Z_OK else { return nil }
        defer { deflateEnd(&stream) }

        var output = Data()
        let chunkSize = 16384
        var buffer = [UInt8](repeating: 0, count: chunkSize)

        let ok = data.withUnsafeBytes { (rawPtr: UnsafeRawBufferPointer) -> Bool in
            guard let base = rawPtr.bindMemory(to: Bytef.self).baseAddress else { return false }
            stream.next_in = UnsafeMutablePointer(mutating: base)
            stream.avail_in = uInt(data.count)
            var status: Int32 = Z_OK
            repeat {
                status = buffer.withUnsafeMutableBufferPointer { bufPtr in
                    stream.next_out = bufPtr.baseAddress
                    stream.avail_out = uInt(chunkSize)
                    let res = deflate(&stream, Z_FINISH)
                    let produced = chunkSize - Int(stream.avail_out)
                    if produced > 0, let p = bufPtr.baseAddress {
                        output.append(p, count: produced)
                    }
                    return res
                }
            } while status == Z_OK
            return status == Z_STREAM_END
        }
        return ok ? output : nil
    }

    private static func gzipDecompress(_ data: Data) -> Data? {
        guard !data.isEmpty else { return data }
        var stream = z_stream()
        let initStatus = inflateInit2_(
            &stream,
            MAX_WBITS + 32, // auto-detect gzip / zlib
            ZLIB_VERSION,
            Int32(MemoryLayout<z_stream>.size)
        )
        guard initStatus == Z_OK else { return nil }
        defer { inflateEnd(&stream) }

        var output = Data()
        let chunkSize = 32768
        var buffer = [UInt8](repeating: 0, count: chunkSize)

        let ok = data.withUnsafeBytes { (rawPtr: UnsafeRawBufferPointer) -> Bool in
            guard let base = rawPtr.bindMemory(to: Bytef.self).baseAddress else { return false }
            stream.next_in = UnsafeMutablePointer(mutating: base)
            stream.avail_in = uInt(data.count)
            var status: Int32 = Z_OK
            repeat {
                status = buffer.withUnsafeMutableBufferPointer { bufPtr in
                    stream.next_out = bufPtr.baseAddress
                    stream.avail_out = uInt(chunkSize)
                    let res = inflate(&stream, Z_NO_FLUSH)
                    let produced = chunkSize - Int(stream.avail_out)
                    if produced > 0, let p = bufPtr.baseAddress {
                        output.append(p, count: produced)
                    }
                    return res
                }
            } while status == Z_OK
            return status == Z_STREAM_END
        }
        return ok ? output : nil
    }
}
