import SwiftUI

/// قواعد التصميم الصارمة (2027-01-01):
/// لون أساسي واحد (الكحلي، هوية التطبيق) + درجات رمادي وعاجي،
/// خط نظام واحد، مسافات ثابتة من سلّم واحد، ألوان مسطحة بلا
/// تدرّج ولا توهّج. الأخضر والأحمر وظيفيان فقط: صواب/خطأ وتسجيل.
enum Theme {
    static let navy = Color(red: 0.043, green: 0.106, blue: 0.227) // الأساسي الوحيد
    static let ivory = Color(red: 0.980, green: 0.961, blue: 0.914) // خلفية الصفحة
    static let card = Color.white
    static let surfaceMuted = Color(red: 0.929, green: 0.918, blue: 0.890) // رمادي دافئ فاتح
    static let line = Color(red: 0.839, green: 0.827, blue: 0.792) // حدود رمادية
    static let ink = Color(red: 0.102, green: 0.137, blue: 0.212)
    static let muted = Color(red: 0.400, green: 0.443, blue: 0.529)
    static let success = Color(red: 0.133, green: 0.620, blue: 0.357) // وظيفي: صحيح
    static let danger = Color(red: 0.784, green: 0.224, blue: 0.220) // وظيفي: خطأ/تسجيل

    /// سلّم مسافات واحد لكل الشاشات: 4 / 8 / 12 / 16
    enum Space {
        static let page: CGFloat = 16      // حشوة الشاشة
        static let section: CGFloat = 16   // بين البطاقات
        static let card: CGFloat = 16      // داخل البطاقة
        static let inner: CGFloat = 12     // داخل الصناديق الداخلية
        static let row: CGFloat = 8        // بين العناصر المتجاورة
    }
    enum Radius {
        static let card: CGFloat = 16
        static let inner: CGFloat = 12
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(Theme.Space.card)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(Theme.line, lineWidth: 1))
    }
}

struct PrimaryButton: View {
    let title: String
    var symbol: String? = nil
    var enabled: Bool = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.row) {
                if let symbol { Image(systemName: symbol) }
                Text(title).font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Theme.Space.inner)
            .foregroundStyle(.white)
            .background(enabled ? Theme.navy : Theme.muted.opacity(0.5))
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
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
            HStack(spacing: Theme.Space.row) {
                if let symbol { Image(systemName: symbol) }
                Text(title).font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Theme.Space.inner)
            .foregroundStyle(Theme.navy)
            .background(Theme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous)
                .stroke(Theme.line, lineWidth: 1))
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

/// صورة حقيقية (أصل مولّد أصلي داخل التطبيق) بدل أيقونة بديلة
struct PhotoView: View {
    let name: String
    let accessibilityLabel: String
    var body: some View {
        Image(name)
            .resizable()
            .scaledToFill()
            .aspectRatio(16 / 9, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
            .accessibilityLabel(accessibilityLabel)
    }
}

/// شارة مستوى وظيفية (A2…C2) بلون أساسي واحد على رمادي فاتح
struct LevelBadge: View {
    let level: CEFRLevel
    var body: some View {
        Text(level.rawValue)
            .font(.caption.weight(.bold))
            .padding(.horizontal, Theme.Space.inner).padding(.vertical, 4)
            .foregroundStyle(Theme.navy)
            .background(Theme.surfaceMuted)
            .clipShape(Capsule())
            .environment(\.layoutDirection, .leftToRight)
    }
}

extension View {
    func appBackground() -> some View {
        background(Theme.ivory.ignoresSafeArea())
    }
}
