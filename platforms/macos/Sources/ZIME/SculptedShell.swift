import SwiftUI

private struct ShellPath: Shape {
  let shell: CandidateSkin.Shell

  func path(in rect: CGRect) -> Path {
    let w = rect.width
    let h = rect.height
    var path = Path()
    switch shell.form {
    case .rounded, .image:
      path = Path(roundedRect: rect, cornerRadius: min(16, h / 2))
    case .polygon:
      path.addLines(
        (shell.points ?? []).map {
          CGPoint(x: w * CGFloat($0[0]) / 100, y: h * CGFloat($0[1]) / 100)
        })
    case .hexagon, .inferno:
      let d = min(14, w / 5, h / 3)
      let ridge: CGFloat = shell.form == .inferno ? 5 : 0
      path.addLines([
        CGPoint(x: 0, y: h / 2), CGPoint(x: d, y: ridge),
        CGPoint(x: w / 2 - 20, y: ridge), CGPoint(x: w / 2, y: 0),
        CGPoint(x: w / 2 + 20, y: ridge), CGPoint(x: w - d, y: ridge),
        CGPoint(x: w, y: h / 2), CGPoint(x: w - d, y: h - ridge),
        CGPoint(x: w / 2 + 20, y: h - ridge), CGPoint(x: w / 2, y: h),
        CGPoint(x: w / 2 - 20, y: h - ridge), CGPoint(x: d, y: h - ridge),
      ])
    }
    path.closeSubpath()
    return path
  }
}

struct SculptedShell<Content: View>: View {
  let skin: CandidateSkin
  let shell: CandidateSkin.Shell
  let palette: M3Palette
  @ViewBuilder let content: () -> Content

  private var inferno: Bool { shell.form == .inferno }
  private var cap: CGFloat { CGFloat(shell.cap) }
  private var outline: ShellPath { ShellPath(shell: shell) }

  private func sliced(_ image: NSImage) -> some View {
    let n = min(CGFloat(shell.inset), max(0, (min(image.size.width, image.size.height) - 1) / 2))
    return Image(nsImage: image).resizable(
      capInsets: EdgeInsets(top: n, leading: n, bottom: n, trailing: n)).interpolation(skin.pixel ? .none : .medium)
  }

  @ViewBuilder private var backing: some View {
    ZStack {
      LinearGradient(
        colors: [palette.chassisTop, palette.chassisBottom, palette.chassisTop],
        startPoint: .top, endPoint: .bottom)
      if let image = skin.images["background"] { sliced(image) }
    }
    .mask {
      if shell.form == .image, let image = skin.images["mask"] {
        sliced(image)
      } else {
        outline.fill()
      }
    }
    .opacity(Double(skin.options.opacity ?? 100) / 100)
  }

  var body: some View {
    content()
      .padding(.horizontal, shell.form == .rounded ? 3 : 12)
      .padding(.vertical, inferno ? 5 : 0)
      .frame(minWidth: 76, minHeight: 38)
      .background { backing }
      .overlay {
        if let frame = skin.images["frame"] {
          sliced(frame).allowsHitTesting(false)
        } else if shell.form != .image || skin.images["mask"] == nil {
          outline.stroke(
            LinearGradient(
              colors: [palette.primary, palette.outlineVariant, palette.primary],
              startPoint: .top, endPoint: .bottom), lineWidth: 1.5
          )
          .allowsHitTesting(false)
          if inferno {
            outline.stroke(palette.candidateHighlightBorder, lineWidth: 0.7)
              .padding(3).allowsHitTesting(false)
            ForEach([false, true], id: \.self) { top in
              Rectangle().fill(palette.amber).frame(width: 6, height: 6)
                .overlay(Rectangle().stroke(palette.primary))
                .rotationEffect(.degrees(45))
                .padding(.vertical, 2)
                .frame(maxHeight: .infinity, alignment: top ? .top : .bottom)
                .allowsHitTesting(false)
            }
          }
        }
      }
      .padding(.horizontal, cap)
      .padding(.vertical, 1)
      .overlay {
        if cap > 0 {
          HStack(spacing: 0) {
            endpiece(left: true)
            Spacer(minLength: 0)
            endpiece(left: false)
          }.allowsHitTesting(false)
        }
      }
  }

  private func endpiece(left: Bool) -> some View {
    Group {
      if let image = skin.images[left ? "left" : "right"] {
        Image(nsImage: image).resizable().interpolation(skin.pixel ? .none : .medium).scaledToFit()
      } else if inferno {
        HornedCrest(palette: palette).scaleEffect(x: left ? 1 : -1, y: 1)
      }
    }
    .frame(width: cap + 14)
    .frame(maxHeight: min(96, (cap + 14) * 1.65))
  }
}

/// Mirrored metal facets share a fixed coordinate system, independent of word count.
private struct HornedCrest: View {
  let palette: M3Palette
  var body: some View {
    Canvas { ctx, size in
      let scale = min(size.width / 48, size.height / 76)
      ctx.translateBy(x: size.width / 2, y: size.height / 2)
      ctx.scaleBy(x: scale, y: scale)
      let brass = palette.candidateHighlightBorder
      let gold = palette.primary
      let dark = palette.chassisBottom
      for direction: CGFloat in [-1, 1] {
        var side = ctx
        side.scaleBy(x: direction, y: 1)
        func facet(_ points: [CGPoint], _ colors: [Color], _ edge: Color) {
          var p = Path()
          p.addLines(points)
          p.closeSubpath()
          side.fill(
            p,
            with: .linearGradient(
              Gradient(colors: colors), startPoint: points[0], endPoint: points[2]))
          side.stroke(p, with: .color(edge), lineWidth: 0.65)
        }
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        facet(
          [pt(5, -9), pt(14, -18), pt(20, -36), pt(22, -16), pt(16, 0), pt(6, 6)],
          [dark, brass, dark, gold], brass)
        facet([pt(19, -30), pt(18, -14), pt(9, -3), pt(14, -17)], [gold, brass, dark], brass)
        facet(
          [pt(0, -23), pt(13, -5), pt(19, -9), pt(13, 14), pt(0, 34)],
          [brass, dark, brass, dark], gold)
        facet(
          [pt(0, -14), pt(15, -3), pt(10, 14), pt(0, 27)], [dark, palette.chassisTop, dark], brass)
        facet([pt(0, 3), pt(17, -6), pt(11, 5), pt(4, 8)], [brass, dark], brass)
        facet([pt(3, 6), pt(12, 1), pt(9, 6), pt(5, 8)], [palette.amber, gold], palette.amber)
        facet([pt(0, 6), pt(4, 15), pt(0, 24)], [gold, dark], brass)
        facet(
          [pt(0, -16), pt(5, -7), pt(0, 1)], [gold, palette.amber, palette.candidateHighlightBg],
          gold)
      }
    }
  }
}
