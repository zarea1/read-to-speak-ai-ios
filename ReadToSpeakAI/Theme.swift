import SwiftUI
import UIKit

/// هوية Read to Speak AI (v1.4.0) — موحّدة مع الموقع المنشور:
/// بترولي عميق #0B4F5C ودرجاته #07333D/#0E6B7A/#E1EEF0 على عاجي
/// دافئ #FAF7F0 ورمادي دافئ #F0EBE0/#E2DCCF/#5F6E75، وذهبي
/// #C9A227 داخل اللوجو فقط. خط نظام واحد (SF)، مسافات 4/8/12/16،
/// أنصاف أقطار 12/16، ألوان مسطحة بلا تدرّج ولا توهّج. الأخضر
/// والأحمر والكهرماني وظيفية فقط: صواب/خطأ/تسجيل/تنبيه. اللوجو:
/// كتاب مفتوح عاجي وأعمدة صوت ذهبية/بترولية على مربع بترولي داكن
/// — «اقرأ فتتحدث» في علامة واحدة.
enum Theme {
    /// Adaptive colour: light identity unchanged (#0B4F5C on #FAF7F0),
    /// dark mode uses the same petrol accent lightened for contrast on
    /// a deep petrol-charcoal background. One accent in both modes.
    private static func adaptive(light: (Double, Double, Double),
                                 dark: (Double, Double, Double)) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: rgb.0 / 255, green: rgb.1 / 255,
                           blue: rgb.2 / 255, alpha: 1)
        })
    }
    static let primary = adaptive(light: (11, 79, 92), dark: (94, 184, 198))     // #0B4F5C الأساسي الوحيد
    static let primaryDark = adaptive(light: (7, 51, 61), dark: (7, 51, 61))  // #07333D مربع اللوجو
    static let primaryLight = adaptive(light: (14, 107, 122), dark: (120, 205, 218)) // #0E6B7A
    static let primarySurface = adaptive(light: (225, 238, 240), dark: (18, 58, 66)) // #E1EEF0
    static let background = adaptive(light: (250, 247, 240), dark: (13, 27, 31)) // #FAF7F0 عاجي دافئ
    /// اسم قديم للخلفية/الحقول الداخلية، يبقى متوافقًا مع كل الشاشات
    static let ivory = background
    static let card = adaptive(light: (255, 255, 255), dark: (22, 42, 47))
    static let surfaceMuted = adaptive(light: (240, 235, 224), dark: (30, 52, 57)) // #F0EBE0
    static let line = adaptive(light: (226, 220, 207), dark: (48, 74, 80))     // #E2DCCF
    static let ink = adaptive(light: (23, 38, 45), dark: (238, 244, 242))         // #17262D
    static let muted = adaptive(light: (95, 110, 117), dark: (168, 186, 190))     // #5F6E75
    /// الذهبي داخل اللوجو فقط — لا يُستخدم في أي سطح أو نص أو زر
    static let logoGold = Color(red: 201 / 255, green: 162 / 255, blue: 39 / 255)  // #C9A227
    static let success = adaptive(light: (23, 114, 69), dark: (92, 199, 141))
    static let danger = adaptive(light: (180, 35, 24), dark: (255, 138, 122))
    static let dangerSurface = adaptive(light: (253, 240, 239), dark: (66, 30, 28))
    static let successSurface = adaptive(light: (231, 243, 236), dark: (20, 58, 40))
    /// Text/icon colour on a filled primary surface in either mode.
    static let onPrimary = adaptive(light: (255, 255, 255), dark: (7, 38, 45))

    /// سلّم مسافات واحد لكل الشاشات: 4 / 8 / 12 / 16
    enum Space {
        static let page: CGFloat = 16
        static let section: CGFloat = 16
        static let card: CGFloat = 16
        static let inner: CGFloat = 12
        static let row: CGFloat = 8
    }
    enum Radius {
        static let card: CGFloat = 16
        static let inner: CGFloat = 12
    }
    /// ارتفاع لمس أدنى موحّد للأزرار والحقول
    static let controlHeight: CGFloat = 52
    static let chipHeight: CGFloat = 44
}

// MARK: - الشعار

/// اللوجو بنفس هندسة `logo.svg` في الموقع حرفيًا (مساحة 64×64):
/// مربع بترولي داكن بزوايا 16، كتاب مفتوح عاجي عريض، وأعمدة صوت
/// ذهبية (يسار) وبترولية (يمين) ترتفع من الصفحتين، وعمود فقري
/// بترولي داكن. نفس العلامة في أيقونة التطبيق وشاشة بداية النظام
/// وشاشة البداية داخل التطبيق وترويسة كل تبويب وبطاقة «حول».
struct LogoMark: View {
    var size: CGFloat = 44

    var body: some View {
        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 64
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * s, y: y * s)
            }
            // المربع البترولي الداكن
            let tile = CGRect(x: 2 * s, y: 2 * s, width: 60 * s, height: 60 * s)
            context.fill(Path(roundedRect: tile, cornerRadius: 16 * s),
                         with: .color(Theme.primaryDark))
            // الكتاب المفتوح العاجي
            var book = Path()
            book.move(to: pt(32, 24))
            book.addCurve(to: pt(15, 20), control1: pt(27.5, 20.6), control2: pt(22, 19.2))
            book.addLine(to: pt(15, 47))
            book.addCurve(to: pt(32, 51), control1: pt(22, 46.2), control2: pt(27.5, 47.6))
            book.addCurve(to: pt(49, 47), control1: pt(36.5, 47.6), control2: pt(42, 46.2))
            book.addLine(to: pt(49, 20))
            book.addCurve(to: pt(32, 24), control1: pt(42, 19.2), control2: pt(36.5, 20.6))
            book.closeSubpath()
            context.fill(book, with: .color(Theme.background))
            // العمود الفقري
            var spine = Path()
            spine.move(to: pt(32, 24))
            spine.addLine(to: pt(32, 51))
            context.stroke(spine, with: .color(Theme.primaryDark),
                           style: StrokeStyle(lineWidth: 3 * s))
            // أعمدة الصوت: ذهبية يسارًا وبترولية يمينًا
            for (x, y, w, h, color) in [(CGFloat(19), CGFloat(33), CGFloat(4), CGFloat(8), Theme.logoGold),
                                        (CGFloat(25), CGFloat(28), CGFloat(4), CGFloat(13), Theme.logoGold),
                                        (CGFloat(37), CGFloat(30), CGFloat(4), CGFloat(11), Theme.primary),
                                        (CGFloat(43), CGFloat(34), CGFloat(4), CGFloat(7), Theme.primary)] {
                let rect = CGRect(x: x * s, y: y * s, width: w * s, height: h * s)
                context.fill(Path(roundedRect: rect, cornerRadius: 2 * s),
                             with: .color(color))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// بلاطة الشعار كما تظهر في الترويسة والبطاقات — اللوجو نفسه
/// بمربعه البترولي الداكن، بلا طبقة إضافية خلفه.
struct LogoTile: View {
    var size: CGFloat = 40
    var body: some View {
        LogoMark(size: size)
    }
}

/// ترويسة العلامة في شريط التنقل لكل تبويب رئيسي
struct BrandTitle: View {
    let subtitle: String
    var body: some View {
        HStack(spacing: Theme.Space.row) {
            LogoTile(size: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text("Read to Speak AI")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.ink)
                    .environment(\.layoutDirection, .leftToRight)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Read to Speak AI — \(subtitle)")
    }
}

extension View {
    /// ترويسة موحدة بالشعار لشاشات التبويبات الرئيسية
    func brandToolbar(_ subtitle: String) -> some View {
        toolbar {
            ToolbarItem(placement: .principal) {
                BrandTitle(subtitle: subtitle)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    /// حقل إدخال موحّد: ارتفاع لمس ثابت وحد واضح واتجاه حسب اللغة
    func appField(english: Bool = false) -> some View {
        self
            .padding(.horizontal, Theme.Space.inner)
            .padding(.vertical, Theme.Space.inner)
            .frame(minHeight: Theme.controlHeight)
            .background(Theme.background)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous)
                .stroke(Theme.line, lineWidth: 1))
            .environment(\.layoutDirection, english ? .leftToRight : .rightToLeft)
    }

    func appBackground() -> some View {
        background(Theme.background.ignoresSafeArea())
    }
}

/// شاشة البداية داخل التطبيق كما في الموقع: اللوجو والاسم وعبارة
/// «من القراءة إلى التحدث» وسطر وصف، على العاجي الدافئ.
/// الحركة الوحيدة في التطبيق كله هي ظهور هذه الشاشة واختفاؤها.
struct SplashView: View {
    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: Theme.Space.section) {
                LogoMark(size: 104)
                VStack(spacing: Theme.Space.row) {
                    Text("Read to Speak AI")
                        .font(.title.weight(.bold))
                        .foregroundStyle(Theme.ink)
                        .environment(\.layoutDirection, .leftToRight)
                    Text("من القراءة إلى التحدث")
                        .font(.headline)
                        .foregroundStyle(Theme.primary)
                    Text("إنجليزية 84 وحدة A2–C2 وإسبانية 48 وحدة A1–C2، مشهد حوار لكل وحدة، معنى عربي تحت كل جملة، و«كلماتي» منفصلة لكل لغة.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(Theme.Space.page)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Read to Speak AI — من القراءة إلى التحدث")
    }
}

// MARK: - البطاقات والعناوين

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

/// عنوان قسم موحّد: أيقونة في بلاطة بترولية فاتحة + عنوان + شرح اختياري
struct SectionHeader: View {
    let title: String
    var symbol: String? = nil
    var subtitle: String? = nil
    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.inner) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.primary)
                    .frame(width: 36, height: 36)
                    .background(Theme.primarySurface)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Theme.primary)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

/// صف رقم مفسّر المعنى (تقدم/تحليل/كلمات) بدل بطاقات أرقام كبيرة
struct MetricRow: View {
    let label: String
    let value: String
    let meaning: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.inner) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.subheadline).foregroundStyle(Theme.ink)
                Text(meaning).font(.caption).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Space.row)
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Theme.primary)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 4)
    }
}

/// شريط تقدم موحّد (يمتلئ من اليسار دائمًا كالمؤشرات)
struct ProgressTrack: View {
    let fraction: Double
    var height: CGFloat = 8
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceMuted).frame(height: height)
                Capsule().fill(Theme.primary)
                    .frame(width: geo.size.width * CGFloat(min(max(fraction, 0), 1)),
                           height: height)
            }
        }
        .frame(height: height)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityValue("\(Int((min(max(fraction, 0), 1) * 100).rounded()))٪")
    }
}

// MARK: - الأزرار والشرائح

struct PrimaryButton: View {
    let title: String
    var symbol: String? = nil
    var enabled: Bool = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            PrimaryLinkLabel(title: title, symbol: symbol, enabled: enabled)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// شكل الزر الأساسي لاستخدامه داخل NavigationLink أيضًا
struct PrimaryLinkLabel: View {
    let title: String
    var symbol: String? = nil
    var enabled: Bool = true
    var body: some View {
        HStack(spacing: Theme.Space.row) {
            if let symbol { Image(systemName: symbol) }
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: Theme.controlHeight)
        .padding(.horizontal, Theme.Space.inner)
        .foregroundStyle(Theme.onPrimary)
        .background(enabled ? Theme.primary : Theme.muted.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
    }
}

struct SecondaryButton: View {
    let title: String
    var symbol: String? = nil
    var destructive: Bool = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            SecondaryLinkLabel(title: title, symbol: symbol, destructive: destructive)
        }
        .buttonStyle(.plain)
    }
}

/// شكل الزر الثانوي: أبيض بحد دافئ ونص بترولي (أحمر للحذف فقط)
struct SecondaryLinkLabel: View {
    let title: String
    var symbol: String? = nil
    var destructive: Bool = false
    var body: some View {
        HStack(spacing: Theme.Space.row) {
            if let symbol { Image(systemName: symbol) }
            Text(title)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: Theme.controlHeight)
        .padding(.horizontal, Theme.Space.inner)
        .foregroundStyle(destructive ? Theme.danger : Theme.primary)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous)
            .stroke(destructive ? Theme.danger.opacity(0.45) : Theme.line, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
    }
}

/// شريحة اختيار موحدة (مستويات/فلاتر/أنواع تمارين/لغات)
struct ChoiceChip: View {
    let title: String
    var symbol: String? = nil
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol).font(.caption.weight(.bold)) }
                Text(title).font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, Theme.Space.inner)
            .frame(minHeight: Theme.chipHeight)
            .foregroundStyle(selected ? Theme.onPrimary : Theme.primary)
            .background(selected ? Theme.primary : Theme.surfaceMuted)
            .clipShape(Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

/// زر أيقونة دائري بمساحة لمس 44 (نطق/تشغيل/حذف صغير)
struct IconButton: View {
    let symbol: String
    let label: String
    var filled: Bool = false
    var danger: Bool = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(filled ? Theme.onPrimary : (danger ? Theme.danger : Theme.primary))
                .frame(width: 44, height: 44)
                .background(filled ? Theme.primary : Theme.primarySurface)
                .clipShape(Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - الحالات الفارغة والأخطاء

/// حالة فارغة موحدة: أيقونة وعنوان وشرح لما يجب فعله بعد ذلك
struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var body: some View {
        VStack(spacing: Theme.Space.row) {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.primary)
                .frame(width: 52, height: 52)
                .background(Theme.primarySurface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Theme.primary)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Space.row)
    }
}

/// شريط خطأ موحّد مع إجراء إصلاح اختياري (إعدادات/إعادة محاولة)
struct ErrorBanner: View {
    let message: String
    var actionTitle: String? = nil
    var actionSymbol: String = "gearshape.fill"
    var action: (() -> Void)? = nil
    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.inner) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.danger)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.row) {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let actionTitle, let action {
                    Button(action: action) {
                        Label(actionTitle, systemImage: actionSymbol)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Theme.primary)
                            .frame(minHeight: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.inner)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.dangerSurface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous)
            .stroke(Theme.danger.opacity(0.3), lineWidth: 1))
    }
}

// MARK: - نصوص وصور وشارات

/// نص إنجليزي دائمًا LTR حتى داخل الواجهة العربية RTL
struct EnglishText: View {
    let text: String
    var font: Font = .body
    var color: Color = Theme.ink
    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .lineSpacing(3)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, .leftToRight)
    }
}

/// صورة حقيقية أصلية داخل التطبيق بدل أيقونة بديلة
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

/// شارة مستوى وظيفية (A2…C2) بترولية على سطح بترولي فاتح
struct LevelBadge: View {
    let level: CEFRLevel
    var body: some View {
        Text(level.rawValue)
            .font(.caption.weight(.bold))
            .padding(.horizontal, Theme.Space.inner)
            .frame(minHeight: 28)
            .foregroundStyle(Theme.primary)
            .background(Theme.primarySurface)
            .clipShape(Capsule())
            .environment(\.layoutDirection, .leftToRight)
    }
}
