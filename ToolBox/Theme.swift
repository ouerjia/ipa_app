import SwiftUI

enum T {
    static let accent = Color(red: 0.165, green: 0.341, blue: 0.839)
    static let accentLight = Color(red: 0.361, green: 0.545, blue: 1.0)
    static let accentDeep = Color(red: 0.09, green: 0.18, blue: 0.56)
    static var hero: LinearGradient {
        LinearGradient(colors: [accentLight, accent, accentDeep],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    static let strong = Color(red: 0.13, green: 0.62, blue: 0.42)
    static let fair = Color(red: 0.84, green: 0.60, blue: 0.04)
    static let weak = Color(red: 0.84, green: 0.27, blue: 0.27)
    static let purple = Color(red: 0.478, green: 0.353, blue: 0.973)
    static let orange = Color(red: 0.878, green: 0.396, blue: 0.235)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let page = Color(uiColor: .systemGroupedBackground)
}

struct Card<Content: View>: View {
    var padding: CGFloat
    let content: Content

    init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(T.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct SectionLabel: View {
    let text: String
    var trailing: String?

    init(_ text: String, trailing: String? = nil) {
        self.text = text
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .kerning(0.8)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing).font(.system(size: 11)).foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 2)
    }
}

struct EmojiBadge: View {
    let emoji: String
    var size: CGFloat = 42
    var tint: Color = T.accent

    init(_ emoji: String, size: CGFloat = 42, tint: Color = T.accent) {
        self.emoji = emoji
        self.size = size
        self.tint = tint
    }

    var body: some View {
        Text(emoji)
            .font(.system(size: size * 0.46))
            .frame(width: size, height: size)
            .background(tint.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: size / 3, style: .continuous))
    }
}

struct GradientButton: View {
    let title: String
    var enabled: Bool = true
    let action: () -> Void

    init(_ title: String, enabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.enabled = enabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(T.hero, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .opacity(enabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct GhostButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color(uiColor: .tertiarySystemFill),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct Pill: View {
    let text: String
    var color: Color = T.accent

    init(_ text: String, color: Color = T.accent) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(color.opacity(0.14), in: Capsule())
    }
}

struct SignalBars: View {
    let rssi: Int
    var color: Color = T.strong

    private var level: Int {
        if rssi >= -55 { return 4 }
        if rssi >= -68 { return 3 }
        if rssi >= -80 { return 2 }
        return 1
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(1...4, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1)
                    .fill(i <= level ? color : Color(uiColor: .quaternaryLabel))
                    .frame(width: 3, height: CGFloat(4 + i * 3))
            }
        }
        .frame(height: 16, alignment: .bottom)
    }
}

struct MiniAction: View {
    let title: String
    var filled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(filled ? Color.white : T.accent)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(filled ? T.accent : T.accent.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}