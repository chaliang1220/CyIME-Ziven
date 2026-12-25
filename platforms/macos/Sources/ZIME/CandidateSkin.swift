import ImageIO
import SwiftUI

/// The Hub publishes a validated snapshot by atomic rename. Check once per composition.
struct CandidateSkin {
  private(set) var colors: [String: Color]
  private var voiceColors = [String: Color]()

  var forVoice: CandidateSkin {
    var copy = self
    copy.colors.merge(voiceColors) { _, override in override }
    return copy
  }
  let cut: CGFloat
  let pixel: Bool
  let gothic: Bool

  struct Options: Decodable {
    var floating: Bool?
    var glow: Bool?
    var underline: Bool?
    var font: String?
    var preeditFont: String?
    var spacing: Int?
    var padding: Int?
    var opacity: Int?
    var orientation: String?
  }
  struct Shell: Decodable {
    enum Form: String, Decodable { case inferno, rounded, hexagon, polygon, image }
    let form: Form
    let cap: Int
    let inset: Int
    let points: [[Int]]?

    var valid: Bool {
      guard (0...64).contains(cap), (0...16).contains(inset) else { return false }
      guard form == .polygon else { return true }
      guard let points, (3...32).contains(points.count) else { return false }
      return points.allSatisfy { $0.count == 2 && $0.allSatisfy { (0...100).contains($0) } }
    }
  }
  let shell: Shell?
  let options: Options
  let images: [String: NSImage]

  private static func decode(_ data: Data) -> NSImage? {
    guard data.count <= 262144, data.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]),
      let source = CGImageSourceCreateWithData(data as CFData, nil),
      let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let width = props[kCGImagePropertyPixelWidth] as? Int,
      let height = props[kCGImagePropertyPixelHeight] as? Int,
      (1...1024).contains(width), (1...1024).contains(height),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { return nil }
    return NSImage(cgImage: image, size: .zero)
  }

  private struct Manifest: Decodable {
    let version: Int
    let voice: [String: String]?
    let shell: Shell?
    let candidate: Options?
    let images: [String: Data]?
    let colors: [String: String]
    let cut: Int
    let ornament: String
  }

  init?(_ data: Data) {
    guard let skin = try? JSONDecoder().decode(Manifest.self, from: data),
      (1...3).contains(skin.version), (0...10).contains(skin.cut),
      ["plain", "gothic", "pixel"].contains(skin.ornament)
    else { return nil }
    var palette = [String: Color]()
    for key in [
      "canvas", "panel", "well", "border", "ink", "muted", "gold",
      "accent", "selection", "selectionEnd", "selectedInk", "edge",
    ] {
      guard let hex = skin.colors[key], hex.count == 6, hex.allSatisfy({ $0.isHexDigit }),
        let value = UInt32(hex, radix: 16)
      else { return nil }
      palette[key] = Color(hex: value)
    }
    shell = skin.version == 3 ? skin.shell : nil
    if skin.version == 3 && shell?.valid != true { return nil }
    if skin.version >= 2 {
      guard let config = skin.candidate,
        (0...16).contains(config.spacing ?? 4),
        (4...20).contains(config.padding ?? 10),
        (50...100).contains(config.opacity ?? 100)
      else { return nil }
      options = config
      var decoded = [String: NSImage]()
      for key in ["background", "selection", "frame", "previous", "next", "left", "right", "mask"] {
        if let data = skin.images?[key] { decoded[key] = Self.decode(data) }
      }
      images = decoded
    } else {
      options = Options()
      images = [:]
    }
    for (key, hex) in skin.voice ?? [:] {
      guard hex.count == 6, hex.allSatisfy({ $0.isHexDigit }),
        let value = UInt32(hex, radix: 16) else { continue }
      voiceColors[key] = Color(hex: value)
    }
    colors = palette
    cut = CGFloat(skin.cut)
    pixel = skin.ornament == "pixel"
    gothic = skin.ornament == "gothic"
  }
}

final class CandidateSkinCache {
  private var inode: UInt64?
  private var skin: CandidateSkin?

  func current() -> CandidateSkin? {
    let url = URL(fileURLWithPath: AppPaths.userDataDir).appendingPathComponent("active-skin.json")
    let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
    let next = attrs?[.systemFileNumber] as? UInt64
    if next != inode {
      inode = next
      skin = nil
      if attrs?[.type] as? FileAttributeType == .typeRegular,
        let size = attrs?[.size] as? Int, size <= 3_145_728,
        let data = try? Data(contentsOf: url)
      {
        skin = CandidateSkin(data)
      }
    }
    return skin
  }
}

struct SkinFrame: View {
  let skin: CandidateSkin

  var body: some View {
    let plate = ChamferShape(cut: skin.cut)
    let gold = skin.colors["gold"] ?? Color.yellow
    let edge = skin.colors["edge"] ?? gold
    ZStack {
      if let image = skin.images["frame"] {
        let n = min(12, max(0, (min(image.size.width, image.size.height) - 1) / 2))
        Image(nsImage: image)
          .resizable(capInsets: EdgeInsets(top: n, leading: n, bottom: n, trailing: n))
          .interpolation(skin.pixel ? .none : .medium)
      } else {
        plate.strokeBorder(edge, lineWidth: 1)
        if skin.gothic {
          plate.inset(by: 2.5).strokeBorder(gold.opacity(0.46), lineWidth: 0.6)
          ForEach([false, true], id: \.self) { top in
            HStack(spacing: 0) {
              Rectangle().fill(
                LinearGradient(colors: [.clear, gold], startPoint: .leading, endPoint: .trailing))
              Rectangle().fill(skin.colors["accent"] ?? gold)
                .frame(width: 5, height: 5).overlay(Rectangle().stroke(gold))
                .rotationEffect(.degrees(45))
              Rectangle().fill(
                LinearGradient(colors: [gold, .clear], startPoint: .leading, endPoint: .trailing))
            }
            .frame(width: 56, height: 1)
            .padding(.vertical, 3)
            .frame(maxHeight: .infinity, alignment: top ? .top : .bottom)
          }
        }
      }
    }.allowsHitTesting(false)
  }
}

struct EmberGlow: View {
  let accent: Color
  let cut: CGFloat
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 18, paused: reduceMotion)) { time in
      let phase = reduceMotion ? 0 : sin(time.date.timeIntervalSinceReferenceDate * 3)
      ChamferShape(cut: cut)
        .strokeBorder(
          LinearGradient(colors: [.clear, accent], startPoint: .top, endPoint: .bottom),
          lineWidth: 2
        )
        .shadow(color: accent, radius: 3 + phase)
        .opacity(0.7 + phase * 0.25)
    }.allowsHitTesting(false)
  }
}
