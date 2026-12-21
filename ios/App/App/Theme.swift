import SwiftUI

enum Palette {
    static let accent = Color(red: 0.36, green: 0.62, blue: 0.98)
    static let green = Color(red: 0.32, green: 0.78, blue: 0.55)
    static let amber = Color(red: 0.95, green: 0.68, blue: 0.27)
    static let red = Color(red: 0.95, green: 0.42, blue: 0.40)
}

/// Soft colored backdrop that Liquid Glass refracts. On older iOS versions it sits behind standard materials.
struct AppBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()
            RadialGradient(colors: [Palette.accent.opacity(scheme == .dark ? 0.42 : 0.30), .clear],
                           center: .topLeading, startRadius: 10, endRadius: 430).ignoresSafeArea()
            RadialGradient(colors: [Color.purple.opacity(scheme == .dark ? 0.34 : 0.20), .clear],
                           center: .bottomTrailing, startRadius: 10, endRadius: 470).ignoresSafeArea()
            RadialGradient(colors: [Color.cyan.opacity(scheme == .dark ? 0.20 : 0.14), .clear],
                           center: .center, startRadius: 10, endRadius: 380).ignoresSafeArea()
        }
    }
}

extension View {
    /// Liquid Glass card on iOS 26 and later; a frosted material card on older versions.
    @ViewBuilder func glassCard(cornerRadius: CGFloat = 26) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            self
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
                .shadow(color: .black.opacity(0.14), radius: 14, y: 6)
        }
    }
}

/// Capsule button that uses Liquid Glass on iOS 26 and a standard button before that.
struct LiquidButtonStyle: ButtonStyle {
    var prominent: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        Group {
            if #available(iOS 26.0, *) {
                if prominent {
                    configuration.label
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .contentShape(Capsule())
                        .glassEffect(.regular.tint(Palette.accent).interactive(), in: .capsule)
                } else {
                    configuration.label
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .contentShape(Capsule())
                        .glassEffect(.regular.interactive(), in: .capsule)
                }
            } else {
                configuration.label
                    .font(.subheadline.weight(prominent ? .semibold : .medium))
                    .foregroundStyle(prominent ? Color.white : Color.primary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .contentShape(Capsule())
                    .background(prominent ? Palette.accent : Color(.secondarySystemBackground), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            }
        }
        .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

struct GlassCard<Content: View>: View {
    var title: String?
    private let content: () -> Content

    init(_ title: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title).font(.headline)
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassCard()
    }
}

struct Tag: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Color.primary.opacity(0.07), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
    }
}

struct NoticeView: View {
    let notice: Notice

    private var icon: String {
        switch notice.kind {
        case .info: return "info.circle.fill"
        case .warn: return "exclamationmark.triangle.fill"
        case .err: return "xmark.octagon.fill"
        }
    }

    private var color: Color {
        switch notice.kind {
        case .info: return Palette.accent
        case .warn: return Palette.amber
        case .err: return Palette.red
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).foregroundStyle(color).font(.body)
            VStack(alignment: .leading, spacing: 2) {
                Text(notice.title).font(.subheadline.weight(.semibold))
                if !notice.body.isEmpty {
                    Text(notice.body).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 20)
    }
}

struct InfoRow: View {
    let key: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(key)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(width: 108, alignment: .leading)
            Text(value)
                .font(.system(.footnote, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
    }
}
