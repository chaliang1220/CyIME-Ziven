import SwiftUI

/// Rheinmetall (莱茵金属) German Industrial Precision Design System:
/// Anodized gunmetal chassis, brushed titanium surfaces, crisp 1px metallic chamfers,
/// and high-contrast Signal Amber (#F59E0B) telemetry accents.
struct M3Palette {
    let isDark: Bool

    var primary: Color {
        isDark ? Color(hex: 0x3B82F6) : Color(hex: 0x1E40AF)
    }
    var onPrimary: Color {
        Color.white
    }
    var primaryContainer: Color {
        isDark ? Color(hex: 0x1E293B) : Color(hex: 0xE2E8F0)
    }
    var onPrimaryContainer: Color {
        isDark ? Color(hex: 0xE2E8F0) : Color(hex: 0x0F172A)
    }
    /// Candidate highlight plate: high-contrast anodized gunmetal in light mode, machined titanium in dark mode.
    var candidateHighlightBg: Color {
        isDark ? Color(hex: 0x2B333E) : Color(hex: 0x1C2128)
    }
    var candidateHighlightFg: Color {
        Color.white
    }
    var candidateHighlightBorder: Color {
        isDark ? Color(hex: 0x4B5768) : Color(hex: 0x1C2128)
    }
    var secondaryContainer: Color {
        isDark ? Color(hex: 0x222830) : Color(hex: 0xE2E6EC)
    }
    var onSecondaryContainer: Color {
        isDark ? Color(hex: 0xE6EDF3) : Color(hex: 0x181C20)
    }
    var surface: Color {
        isDark ? Color(hex: 0x0F1215) : Color(hex: 0xECEFF3)
    }
    var surfaceContainerLowest: Color {
        isDark ? Color(hex: 0x0A0C0E) : Color(hex: 0xF5F7FA)
    }
    var surfaceContainerLow: Color {
        isDark ? Color(hex: 0x15191E) : Color(hex: 0xF8F9FB)
    }
    var surfaceContainer: Color {
        isDark ? Color(hex: 0x1B2026) : Color(hex: 0xE6EAF0)
    }
    var surfaceContainerHigh: Color {
        isDark ? Color(hex: 0x242B33) : Color(hex: 0xD8DEE6)
    }
    var onSurface: Color {
        isDark ? Color(hex: 0xE6EDF3) : Color(hex: 0x14181D)
    }
    var onSurfaceVariant: Color {
        isDark ? Color(hex: 0x8B949E) : Color(hex: 0x4E5763)
    }
    var outlineVariant: Color {
        isDark ? Color(hex: 0x323A44) : Color(hex: 0xBDC5CF)
    }
    var steelHighlight: Color {
        isDark ? Color(hex: 0x45505E).opacity(0.65) : Color.white.opacity(0.85)
    }
    var error: Color {
        isDark ? Color(hex: 0xF85149) : Color(hex: 0xDC2626)
    }
    var success: Color {
        isDark ? Color(hex: 0x2EA043) : Color(hex: 0x15803D)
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
                    Rectangle()
                        .fill(m3.primary)
                        .frame(width: 3, height: 13)
                    Text(title)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .tracking(0.4)
                        .foregroundStyle(m3.onSurface)
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [m3.surfaceContainer, m3.surfaceContainerLow],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [m3.steelHighlight, m3.outlineVariant.opacity(0.6)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
    }
}

struct M3FilledButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let m3 = M3Palette.forScheme(colorScheme)
        configuration.label
            .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
            .foregroundStyle(isEnabled ? m3.onPrimary : m3.onSurface.opacity(0.35))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isEnabled ? m3.primary.opacity(configuration.isPressed ? 0.82 : 1.0) : m3.surfaceContainerHigh)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(isEnabled ? Color.white.opacity(0.22) : m3.outlineVariant.opacity(0.5), lineWidth: 0.75)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct M3TonalButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let m3 = M3Palette.forScheme(colorScheme)
        configuration.label
            .font(.system(size: 12.5, weight: .medium, design: .monospaced))
            .foregroundStyle(isEnabled ? m3.onSecondaryContainer : m3.onSurface.opacity(0.35))
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isEnabled ? m3.surfaceContainerHigh.opacity(configuration.isPressed ? 0.75 : 1.0) : m3.surfaceContainer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(m3.outlineVariant, lineWidth: 0.85)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct M3OutlinedButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let m3 = M3Palette.forScheme(colorScheme)
        configuration.label
            .font(.system(size: 12, weight: .medium, design: .monospaced))
            .foregroundStyle(isEnabled ? m3.primary : m3.onSurface.opacity(0.35))
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(configuration.isPressed ? m3.primary.opacity(0.14) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(isEnabled ? m3.primary.opacity(0.55) : m3.outlineVariant.opacity(0.5), lineWidth: 1)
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
                                .fill(m3.primary)
                                .frame(width: 4, height: 4)
                        }
                        Text(label(option))
                            .font(.system(size: 12, weight: selected ? .semibold : .regular, design: .monospaced))
                    }
                    .foregroundStyle(selected ? m3.onPrimaryContainer : m3.onSurfaceVariant)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(selected ? m3.primaryContainer : m3.surfaceContainerLowest)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(selected ? m3.primary.opacity(0.75) : m3.outlineVariant.opacity(0.75), lineWidth: 0.85)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}
