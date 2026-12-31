import SwiftUI

enum Theme {
    static let navy = Color(red: 0.043, green: 0.106, blue: 0.227)     // كحلي
    static let navySoft = Color(red: 0.086, green: 0.180, blue: 0.353)
    static let gold = Color(red: 0.788, green: 0.596, blue: 0.180)     // ذهبي
    static let goldSoft = Color(red: 0.949, green: 0.871, blue: 0.671)
    static let turquoise = Color(red: 0.078, green: 0.702, blue: 0.596) // فيروزي
    static let ivory = Color(red: 0.980, green: 0.961, blue: 0.914)    // عاجي
    static let card = Color.white
    static let ink = Color(red: 0.102, green: 0.137, blue: 0.212)
    static let muted = Color(red: 0.400, green: 0.443, blue: 0.529)
    static let success = Color(red: 0.133, green: 0.620, blue: 0.357)
    static let danger = Color(red: 0.784, green: 0.224, blue: 0.220)
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.gold.opacity(0.35), lineWidth: 1))
            .shadow(color: Theme.navy.opacity(0.07), radius: 8, x: 0, y: 3)
    }
}

struct PrimaryButton: View {
    let title: String
    var symbol: String? = nil
    var enabled: Bool = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol) }
                Text(title).font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .foregroundStyle(.white)
            .background(enabled ? Theme.navy : Theme.muted.opacity(0.5))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .disabled(!enabled)
    }
}

struct SecondaryButton: View {
    let title: String
    var symbol: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol) }
                Text(title).font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .foregroundStyle(Theme.navy)
            .background(Theme.turquoise.opacity(0.14))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.turquoise.opacity(0.45), lineWidth: 1))
        }
    }
}

/// نص إنجليزي دائمًا LTR حتى داخل الواجهة العربية RTL
struct EnglishText: View {
    let text: String
    var font: Font = .body
    var color: Color = Theme.ink
    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, .leftToRight)
    }
}

struct LevelBadge: View {
    let level: CEFRLevel
    var body: some View {
        Text(level.rawValue)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 9).padding(.vertical, 4)
            .foregroundStyle(Theme.navy)
            .background(Theme.goldSoft)
            .clipShape(Capsule())
            .environment(\.layoutDirection, .leftToRight)
    }
}

struct ProgressRing: View {
    let fraction: Double
    let label: String
    var body: some View {
        ZStack {
            Circle().stroke(Theme.goldSoft, lineWidth: 9)
            Circle().trim(from: 0, to: max(0.001, min(1, fraction)))
                .stroke(Theme.turquoise, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(label).font(.headline).foregroundStyle(Theme.navy)
        }
        .frame(width: 86, height: 86)
    }
}

extension View {
    func appBackground() -> some View {
        background(Theme.ivory.ignoresSafeArea())
    }
}
