import Foundation
import Vision
import CoreGraphics
import ImageIO

public enum ScreenOCRError: LocalizedError {
    case cancelled
    case imageLoadFailed
    case noTextDetected
    case recognitionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .cancelled: return "已取消截屏"
        case .imageLoadFailed: return "无法读取截屏图像"
        case .noTextDetected: return "未识别到文字"
        case .recognitionFailed(let msg): return "OCR 识别失败：\(msg)"
        }
    }
}

/// Offline OCR engine powered by macOS Apple Vision (Neural Engine accelerated, zh-Hans / zh-Hant / en-US).
public enum ScreenOCRService {
    public static func recognizeText(
        fromImageAt url: URL,
        languages: [String] = ["zh-Hans", "zh-Hant", "en-US"]
    ) throws -> String {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw ScreenOCRError.imageLoadFailed
        }
        return try recognizeText(from: cgImage, languages: languages)
    }

    public static func recognizeText(
        from cgImage: CGImage,
        languages: [String] = ["zh-Hans", "zh-Hant", "en-US"]
    ) throws -> String {
        var recognizedLines: [String] = []
        var requestError: Error?

        let request = VNRecognizeTextRequest { req, err in
            if let err {
                requestError = err
                return
            }
            guard let observations = req.results as? [VNRecognizedTextObservation] else { return }
            for obs in observations {
                if let candidate = obs.topCandidates(1).first {
                    let line = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !line.isEmpty {
                        recognizedLines.append(line)
                    }
                }
            }
        }
        request.recognitionLevel = .accurate
        request.recognitionLanguages = languages
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            throw ScreenOCRError.recognitionFailed(error.localizedDescription)
        }

        if let requestError {
            throw ScreenOCRError.recognitionFailed(requestError.localizedDescription)
        }

        let joined = recognizedLines.joined(separator: "\n")
        if joined.isEmpty {
            throw ScreenOCRError.noTextDetected
        }
        return joined
    }

    /// Launches macOS interactive region screenshot (`screencapture -i`) and runs offline OCR.
    public static func captureInteractiveAndRecognize(
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("cyime-ocr-\(UUID().uuidString).png")
            defer { try? FileManager.default.removeItem(at: tempURL) }

            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            proc.arguments = ["-i", "-x", tempURL.path]

            do {
                try proc.run()
                proc.waitUntilExit()
            } catch {
                DispatchQueue.main.async {
                    completion(.failure(ScreenOCRError.recognitionFailed(error.localizedDescription)))
                }
                return
            }

            guard proc.terminationStatus == 0,
                  FileManager.default.fileExists(atPath: tempURL.path) else {
                DispatchQueue.main.async {
                    completion(.failure(ScreenOCRError.cancelled))
                }
                return
            }

            do {
                let text = try recognizeText(fromImageAt: tempURL)
                DispatchQueue.main.async {
                    completion(.success(text))
                }
            } catch {
                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }
    }
}
