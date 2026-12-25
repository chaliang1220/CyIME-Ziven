import SwiftUI

/// Rheinmetall (莱茵金属) German Industrial Precision Design System:
/// anodized gunmetal chassis, brushed titanium panels, chamfered 1px steel edges,
/// steel-blue active state and signal-amber telemetry accents.
struct M3Palette {
    let isDark: Bool
    var skin: CandidateSkin? = nil

    var primary: Color {
        if let color = skin?.colors["gold"] { return color }
        return isDark ? Color(hex: 0x4D8DFF) : Color(hex: 0x1F4FAD)
    }
    var onPrimary: Color {
        if let color = skin?.colors["canvas"] { return color }
        return Color.white
    }
    var primaryContainer: Color {
        isDark ? Color(hex: 0x16263D) : Color(hex: 0xDCE7F8)
    }
    var onPrimaryContainer: Color {
        isDark ? Color(hex: 0xE3EEFF) : Color(hex: 0x0C2547)
    }
    /// Candidate highlight plate: high-contrast anodized gunmetal in light mode, machined titanium in dark mode.
    var candidateHighlightBg: Color {
        if let color = skin?.colors["selection"] { return color }
        return isDark ? Color(hex: 0x2A3644) : Color(hex: 0x1C2128)
    }
    var candidateHighlightFg: Color {
        if let color = skin?.colors["selectedInk"] { return color }
        return Color.white
    }
    var candidateHighlightBorder: Color {
        if let color = skin?.colors["edge"] { return color }
        return isDark ? Color(hex: 0x4D6078) : Color(hex: 0x1C2128)
    }
    var secondaryContainer: Color {
        isDark ? Color(hex: 0x1B2530) : Color(hex: 0xDFE5EC)
    }
    var onSecondaryContainer: Color {
        if let color = skin?.colors["ink"] { return color }
        return isDark ? Color(hex: 0xE8EEF4) : Color(hex: 0x10151B)
    }
    var surface: Color {
        isDark ? Color(hex: 0x0B0E12) : Color(hex: 0xE4E8EE)
    }
    var surfaceContainerLowest: Color {
        isDark ? Color(hex: 0x171D25) : Color(hex: 0xFAFBFD)
    }
    var surfaceContainerLow: Color {
        isDark ? Color(hex: 0x11161C) : Color(hex: 0xEEF2F6)
    }
    var surfaceContainer: Color {
        if let color = skin?.colors["panel"] { return color }
        return isDark ? Color(hex: 0x1B232C) : Color(hex: 0xE7ECF2)
    }
    var surfaceContainerHigh: Color {
        if let color = skin?.colors["well"] { return color }
        return isDark ? Color(hex: 0x222C38) : Color(hex: 0xDDE3EB)
    }
    var onSurface: Color {
        if let color = skin?.colors["ink"] { return color }
        return isDark ? Color(hex: 0xE8EEF4) : Color(hex: 0x10151B)
    }
    var onSurfaceVariant: Color {
        if let color = skin?.colors["muted"] { return color }
        return isDark ? Color(hex: 0x8B97A5) : Color(hex: 0x53606E)
    }
    var outlineVariant: Color {
        if let color = skin?.colors["border"] { return color }
        return isDark ? Color(hex: 0x2B3541) : Color(hex: 0xB6C0CC)
    }
    var steelHighlight: Color {
        isDark ? Color.white.opacity(0.10) : Color.white.opacity(0.85)
    }
    var error: Color {
        if let color = skin?.colors["error"] { return color }
        return isDark ? Color(hex: 0xF47067) : Color(hex: 0xC62828)
    }
    var success: Color {
        if let color = skin?.colors["success"] { return color }
        return isDark ? Color(hex: 0x3FB950) : Color(hex: 0x238636)
    }
    var amber: Color {
        if let color = skin?.colors["accent"] { return color }
        return isDark ? Color(hex: 0xF2A33A) : Color(hex: 0xD9820B)
    }
    var amberInk: Color {
        if let color = skin?.colors["accent"] { return color }
        return isDark ? Color(hex: 0xF5B45C) : Color(hex: 0x8A4B00)
    }
    var canvasTop: Color {
        isDark ? Color(hex: 0x0C1014) : Color(hex: 0xE7EBF1)
    }
    var canvasBottom: Color {
        isDark ? Color(hex: 0x07090C) : Color(hex: 0xD8DEE7)
    }
    var chassisTop: Color {
        if let color = skin?.colors["panel"] { return color }
        return isDark ? Color(hex: 0x171D25) : Color(hex: 0xFAFBFD)
    }
    var chassisBottom: Color {
        if let color = skin?.colors["canvas"] { return color }
        return isDark ? Color(hex: 0x11161C) : Color(hex: 0xEEF2F6)
    }
    var chassisBorder: Color {
        isDark ? Color(hex: 0x25303C) : Color(hex: 0xB6C0CC)
    }
    var panelWell: Color {
        if let color = skin?.colors["well"] { return color }
        return isDark ? Color(hex: 0x0E1318) : Color(hex: 0xE7ECF2)
    }
    var slot: Color {
        if let color = skin?.colors["border"] { return color }
        return isDark ? Color(hex: 0x222B35) : Color(hex: 0xCBD3DD)
    }
    var gridLine: Color {
        isDark ? Color(hex: 0xEEF3F8) : Color(hex: 0x10151B)
    }
    var logoTop: Color {
        isDark ? Color(hex: 0x699FFF) : Color(hex: 0x436BBA)
    }
    var logoBottom: Color {
        isDark ? Color(hex: 0x2D5294) : Color(hex: 0x122E64)
    }

    static func forScheme(_ scheme: ColorScheme) -> M3Palette {
        M3Palette(isDark: scheme == .dark)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

// MARK: - Rheinmetall Industrial Hardware Components

/// Panel silhouette cut on the top-left and bottom-right corners, matching the desktop Hub.
struct ChamferShape: InsettableShape {
    var cut: CGFloat = 8
    var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let c = min(cut, min(r.width, r.height) * 0.45)
        var p = Path()
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> ChamferShape {
        var next = self
        next.insetAmount += amount
        return next
    }
}

/// 1px steel border, bright top rail and accent-cut chamfer diagonals.
struct RheinmetallPlateBorder: View {
    let m3: M3Palette
    var cut: CGFloat = 8
    var accent: Color? = nil

    var body: some View {
        let accentColor = accent ?? m3.primary
        ZStack {
            ChamferShape(cut: cut)
                .strokeBorder(m3.chassisBorder, lineWidth: 1)
            Canvas { context, size in
                var topEdge = Path()
                topEdge.move(to: CGPoint(x: cut + 1, y: 1))
                topEdge.addLine(to: CGPoint(x: size.width - 1, y: 1))
                context.stroke(topEdge, with: .color(m3.steelHighlight), lineWidth: 0.8)

                var cuts = Path()
                cuts.move(to: CGPoint(x: 1, y: cut + 1))
                cuts.addLine(to: CGPoint(x: cut * 0.55, y: 1))
                cuts.move(to: CGPoint(x: size.width - cut * 0.55, y: size.height - 1))
                cuts.addLine(to: CGPoint(x: size.width - 1, y: size.height - cut * 0.55))
                context.stroke(cuts, with: .color(accentColor.opacity(0.85)), lineWidth: 1.4)
            }
        }
        .allowsHitTesting(false)
    }
}

extension View {
    func rheinmetallPlate(
        _ m3: M3Palette,
        cut: CGFloat = 8,
        accent: Color? = nil,
        top: Color? = nil,
        bottom: Color? = nil
    ) -> some View {
        self
            .background(
                LinearGradient(
                    colors: [top ?? m3.chassisTop, bottom ?? m3.chassisBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(ChamferShape(cut: cut))
            .overlay(RheinmetallPlateBorder(m3: m3, cut: cut, accent: accent))
    }
}

/// Rule with a short accent segment at the trailing end, matching Hub card headers.
struct RheinmetallRule: View {
    let m3: M3Palette
    var accent: Color? = nil
    var accentWidth: CGFloat = 34

    var body: some View {
        HStack(spacing: 8) {
            Rectangle()
                .fill(m3.outlineVariant.opacity(0.45))
                .frame(height: 1)
            Rectangle()
                .fill(accent ?? m3.primary)
                .frame(width: accentWidth, height: 1)
        }
    }
}

/// Vertical amber + accent title marker used on Hub cards and HUD headers.
struct RheinmetallTitleMarker: View {
    let m3: M3Palette
    var accent: Color? = nil

    var body: some View {
        VStack(spacing: 2) {
            Rectangle()
                .fill(m3.amber.opacity(0.9))
                .frame(width: 3, height: 5)
            Rectangle()
                .fill(accent ?? m3.primary)
                .frame(width: 3, height: 10)
        }
    }
}

/// Compact telemetry status badge.
struct RheinmetallStatusBadge: View {
    let m3: M3Palette
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 5) {
            Rectangle()
                .fill(color)
                .frame(width: 5, height: 5)
            Text(text)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(ChamferShape(cut: 3).fill(color.opacity(0.12)))
        .overlay(ChamferShape(cut: 3).strokeBorder(color.opacity(0.5), lineWidth: 0.75))
    }
}

/// Diagonal signal-amber hazard stripe, matching the Hub sidebar rule.
struct RheinmetallHazardStripe: View {
    let color: Color
    var height: CGFloat = 2

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            context.fill(Path(rect), with: .color(Color.black.opacity(0.32)))
            var x = -size.height
            while x < size.width + size.height {
                var line = Path()
                line.move(to: CGPoint(x: x, y: size.height))
                line.addLine(to: CGPoint(x: x + size.height, y: 0))
                context.stroke(line, with: .color(color.opacity(0.82)), lineWidth: size.height)
                x += 10
            }
        }
        .frame(height: height)
        .clipped()
        .allowsHitTesting(false)
    }
}

/// Chamfered steel-blue Z plate with signal-amber square.
struct RheinmetallLogoMark: View {
    let m3: M3Palette
    var size: CGFloat = 22

    var body: some View {
        Canvas { context, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height
            let cut = w * 0.2

            var plate = Path()
            plate.move(to: CGPoint(x: cut * 0.55, y: 0))
            plate.addLine(to: CGPoint(x: w, y: 0))
            plate.addLine(to: CGPoint(x: w, y: h - cut))
            plate.addLine(to: CGPoint(x: w - cut, y: h))
            plate.addLine(to: CGPoint(x: 0, y: h))
            plate.addLine(to: CGPoint(x: 0, y: cut * 0.55))
            plate.closeSubpath()

            context.fill(
                plate,
                with: .linearGradient(
                    Gradient(colors: [m3.logoTop, m3.logoBottom]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: w, y: h)
                )
            )
            context.stroke(plate, with: .color(Color.white.opacity(0.35)), lineWidth: 1)

            var z = Path()
            z.move(to: CGPoint(x: w * 0.27, y: h * 0.27))
            z.addLine(to: CGPoint(x: w * 0.73, y: h * 0.27))
            z.addLine(to: CGPoint(x: w * 0.27, y: h * 0.73))
            z.addLine(to: CGPoint(x: w * 0.73, y: h * 0.73))
            context.stroke(
                z,
                with: .color(.white),
                style: StrokeStyle(lineWidth: w * 0.095, lineCap: .square, lineJoin: .miter)
            )

            let amberRect = CGRect(
                x: w - w * 0.27,
                y: h * 0.71,
                width: w * 0.15,
                height: h * 0.15
            )
            context.fill(Path(amberRect), with: .color(m3.amber))
        }
        .frame(width: size, height: size)
    }
}

/// Brushed titanium / anodized gunmetal canvas with tactical coordinate grid.
struct RheinmetallBackdrop: View {
    let m3: M3Palette

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            context.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(colors: [m3.canvasTop, m3.canvasBottom]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: size.width, y: size.height)
                )
            )

            let radius = max(size.width, size.height) * 0.55
            context.fill(
                Path(rect),
                with: .radialGradient(
                    Gradient(colors: [m3.primary.opacity(0.10), m3.primary.opacity(0)]),
                    center: CGPoint(x: size.width * 0.82, y: -size.height * 0.12),
                    startRadius: 0,
                    endRadius: radius
                )
            )

            let minorPath = Path { p in
                var x: CGFloat = 0
                while x <= size.width {
                    if x.truncatingRemainder(dividingBy: 160) >= 1 {
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: size.height))
                    }
                    x += 40
                }
                var y: CGFloat = 0
                while y <= size.height {
                    if y.truncatingRemainder(dividingBy: 160) >= 1 {
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    y += 40
                }
            }
            context.stroke(minorPath, with: .color(m3.gridLine.opacity(0.07)), lineWidth: 0.7)

            let majorPath = Path { p in
                var x: CGFloat = 0
                while x <= size.width {
                    p.move(to: CGPoint(x: x, y: 0))
                    p.addLine(to: CGPoint(x: x, y: size.height))
                    x += 160
                }
                var y: CGFloat = 0
                while y <= size.height {
                    p.move(to: CGPoint(x: 0, y: y))
                    p.addLine(to: CGPoint(x: size.width, y: y))
                    y += 160
                }
            }
            context.stroke(majorPath, with: .color(m3.gridLine.opacity(0.11)), lineWidth: 0.8)

            let tickPath = Path { p in
                var x: CGFloat = 160
                while x < size.width {
                    var y: CGFloat = 160
                    while y < size.height {
                        p.move(to: CGPoint(x: x - 3, y: y))
                        p.addLine(to: CGPoint(x: x + 3, y: y))
                        p.move(to: CGPoint(x: x, y: y - 3))
                        p.addLine(to: CGPoint(x: x, y: y + 3))
                        y += 160
                    }
                    x += 160
                }
            }
            context.stroke(tickPath, with: .color(m3.gridLine.opacity(0.20)), lineWidth: 1)
        }
        .allowsHitTesting(false)
    }
}

/// Native NSTextView editor without visible scrollers or system chrome, used inside steel wells.
struct IndustrialTextEditor: NSViewRepresentable {
    @Binding var text: String
    var fontSize: CGFloat
    var textColor: Color

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.backgroundColor = .clear
        scroll.hasVerticalScroller = false
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder

        let textView = NSTextView()
        textView.drawsBackground = false
        textView.backgroundColor = .clear
        textView.isRichText = false
        textView.isEditable = true
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        textView.font = .systemFont(ofSize: fontSize)
        textView.textColor = NSColor(textColor)
        textView.insertionPointColor = NSColor(textColor)
        textView.string = text
        textView.delegate = context.coordinator
        context.coordinator.textView = textView
        scroll.documentView = textView
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scroll.documentView as? NSTextView else { return }
        if textView.string != text {
            textView.string = text
        }
        let nsColor = NSColor(textColor)
        textView.font = .systemFont(ofSize: fontSize)
        textView.textColor = nsColor
        textView.insertionPointColor = nsColor
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: IndustrialTextEditor
        weak var textView: NSTextView?

        init(_ parent: IndustrialTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            if parent.text != textView.string {
                parent.text = textView.string
            }
        }
    }
}

struct M3Card<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String?
    @ViewBuilder let content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        let m3 = M3Palette.forScheme(colorScheme)
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                HStack(spacing: 8) {
                    VStack(spacing: 2) {
                        Rectangle()
                            .fill(m3.amber.opacity(0.9))
                            .frame(width: 3, height: 5)
                        Rectangle()
                            .fill(m3.primary)
                            .frame(width: 3, height: 9)
                    }
                    Text(title)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .tracking(0.4)
                        .foregroundStyle(m3.onSurface)
                }
                RheinmetallRule(m3: m3)
            }
            content
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .rheinmetallPlate(m3, cut: 9)
    }
}

struct M3FilledButtonStyle: ButtonStyle {
    var palette: M3Palette? = nil
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let m3 = palette ?? M3Palette.forScheme(colorScheme)
        let shape = ChamferShape(cut: m3.skin?.pixel == true ? 0 : 4)
        configuration.label
            .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
            .foregroundStyle(isEnabled ? m3.onPrimary : m3.onSurface.opacity(0.35))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                shape.fill(
                    LinearGradient(
                        colors: isEnabled
                            ? [
                                m3.primary.opacity(configuration.isPressed ? 0.82 : 1.0),
                                m3.primary.opacity(configuration.isPressed ? 0.70 : 0.84)
                            ]
                            : [m3.surfaceContainerHigh, m3.surfaceContainerHigh],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            )
            .overlay(
                shape.strokeBorder(
                    isEnabled ? Color.white.opacity(0.24) : m3.outlineVariant.opacity(0.5),
                    lineWidth: 0.85
                )
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct M3TonalButtonStyle: ButtonStyle {
    var palette: M3Palette? = nil
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let m3 = palette ?? M3Palette.forScheme(colorScheme)
        let shape = ChamferShape(cut: m3.skin?.pixel == true ? 0 : 4)
        configuration.label
            .font(.system(size: 12.5, weight: .medium, design: .monospaced))
            .foregroundStyle(isEnabled ? m3.onSecondaryContainer : m3.onSurface.opacity(0.35))
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background(
                shape.fill(
                    isEnabled
                        ? (configuration.isPressed ? m3.surfaceContainer : m3.surfaceContainerHigh)
                        : m3.surfaceContainer
                )
            )
            .overlay(
                shape.strokeBorder(m3.outlineVariant, lineWidth: 0.85)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct M3OutlinedButtonStyle: ButtonStyle {
    var palette: M3Palette? = nil
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let m3 = palette ?? M3Palette.forScheme(colorScheme)
        let shape = ChamferShape(cut: m3.skin?.pixel == true ? 0 : 4)
        configuration.label
            .font(.system(size: 12, weight: .medium, design: .monospaced))
            .foregroundStyle(isEnabled ? m3.primary : m3.onSurface.opacity(0.35))
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                shape.fill(configuration.isPressed ? m3.primary.opacity(0.14) : Color.clear)
            )
            .overlay(
                shape.strokeBorder(
                    isEnabled ? m3.primary.opacity(0.55) : m3.outlineVariant.opacity(0.5),
                    lineWidth: 1
                )
            )
    }
}

struct M3SegmentedChips<Option: Identifiable & Hashable>: View {
    @Environment(\.colorScheme) private var colorScheme
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String

    var body: some View {
        let m3 = M3Palette.forScheme(colorScheme)
        HStack(spacing: 6) {
            ForEach(options) { option in
                let selected = option == selection
                Button {
                    withAnimation(.easeInOut(duration: 0.12)) {
                        selection = option
                    }
                } label: {
                    HStack(spacing: 5) {
                        if selected {
                            Rectangle()
                                .fill(m3.amber)
                                .frame(width: 4, height: 4)
                        }
                        Text(label(option))
                            .font(.system(size: 12, weight: selected ? .semibold : .regular, design: .monospaced))
                    }
                    .foregroundStyle(selected ? m3.onPrimaryContainer : m3.onSurfaceVariant)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        ChamferShape(cut: 3)
                            .fill(selected ? m3.primaryContainer : m3.surfaceContainerLowest)
                    )
                    .overlay(
                        ChamferShape(cut: 3)
                            .strokeBorder(
                                selected ? m3.primary.opacity(0.75) : m3.outlineVariant.opacity(0.75),
                                lineWidth: 0.85
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}
