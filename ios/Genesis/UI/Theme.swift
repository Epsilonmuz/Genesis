import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    // The Genesis web palette
    static let gBg = Color(hex: 0x060D16)
    static let gCard = Color(hex: 0x0D1A27)
    static let gCard2 = Color(hex: 0x112334)
    static let gLine = Color(hex: 0x22384A)
    static let gInk = Color(hex: 0xE3F1F6)
    static let gQuiet = Color(hex: 0x9FB3C2)
    static let gFaint = Color(hex: 0x62798B)
    static let gMint = Color(hex: 0x6FE3C8)
    static let gGold = Color(hex: 0xFFCE71)
    static let gLav = Color(hex: 0xB9A4FF)
    static let gCoral = Color(hex: 0xFF8A8A)

    static func family(_ f: Int32) -> Color {
        Color(hue: Double(familyHue(f)), saturation: 0.72, brightness: 1)
    }
}

/// Frosted dark panel used for every floating card.
struct Glass: ViewModifier {
    var radius: CGFloat = 18
    func body(content: Content) -> some View {
        content
            .background(Color.gBg.opacity(0.55), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Color.gLine.opacity(0.9), lineWidth: 0.75))
    }
}

extension View {
    func glass(_ radius: CGFloat = 18) -> some View { modifier(Glass(radius: radius)) }
}

/// Small caps label like the web page's section headings.
struct Eyebrow: View {
    var text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .tracking(1.6)
            .foregroundStyle(Color.gFaint)
    }
}

/// EPSILON wordmark with its wave underline.
struct EpsilonMark: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("EPSILON")
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(3)
                .foregroundStyle(Color.gQuiet)
            Wave().stroke(Color.gMint.opacity(0.8), lineWidth: 1).frame(width: 44, height: 3)
        }
    }

    struct Wave: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: r.midY))
            let steps = 24
            for i in 1...steps {
                let x = r.minX + r.width * CGFloat(i) / CGFloat(steps)
                let y = r.midY + sin(CGFloat(i) / CGFloat(steps) * .pi * 4) * r.height / 2
                p.addLine(to: CGPoint(x: x, y: y))
            }
            return p
        }
    }
}

extension Double {
    var compact: String {
        if self >= 1_000_000_000 { return String(format: "%.1fB", self / 1_000_000_000) }
        if self >= 1_000_000 { return String(format: "%.1fM", self / 1_000_000) }
        if self >= 10_000 { return String(format: "%.0fk", self / 1_000) }
        if self >= 1_000 { return String(format: "%.1fk", self / 1_000) }
        return String(format: "%.0f", self)
    }
}
