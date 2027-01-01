import SwiftUI

// MARK: - جملة تدريب: كلمات قابلة للضغط + معنى عربي تحتها
//
// كل جملة نطق/قراءة/محادثة تظهر كلماتها قابلة للضغط: الضغط على كلمة
// يسأل عن معناها ويحفظها تلقائيًا في «كلماتي» مع سياق الجملة والدرس
// والمستوى. تحت الجملة معناها بالعربي مباشرة، مع زر إخفاء/إظهار
// للاختبار الذاتي، وزر «أضف كلمة لا أعرفها» لأي كلمة أو عبارة.

struct WordTapRequest: Identifiable {
    let id = UUID()
    let term: String
    let context: WordContext
}

extension WordContext {
    static func make(sentenceEN: String, sentenceAR: String = "",
                     unit: LearningUnit? = nil, level: CEFRLevel? = nil,
                     sourceTitle: String = "",
                     language: LearningLanguage? = nil) -> WordContext {
        WordContext(sentenceEN: sentenceEN, sentenceAR: sentenceAR,
                    unitID: unit?.id ?? "",
                    unitTitle: unit.map { "\($0.titleAR) — \($0.titleEN)" } ?? sourceTitle,
                    level: unit?.level.rawValue ?? level?.rawValue ?? "",
                    date: Date(),
                    language: (language ?? unit?.language ?? .english).rawValue)
    }
}

/// ترتيب كلمات متدفق يلتف على الأسطر (LTR دائمًا للنص الإنجليزي)
struct WordFlowLayout: Layout {
    var spacing: CGFloat = 4
    var lineSpacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews,
                      cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 320
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: maxWidth, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize,
                       subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

/// جملة إنجليزية كلماتها أزرار: اضغط كلمة لتعرف معناها وتُحفظ في كلماتك
struct TappableSentence: View {
    let sentence: String
    let context: WordContext
    var font: Font = .body
    var color: Color = Theme.ink
    @State private var request: WordTapRequest? = nil

    private var tokens: [String] {
        sentence.split(separator: " ").map(String.init)
    }

    var body: some View {
        // الكلمات نص مقروء لا حبوب: خط سفلي خفيف يدل أنها قابلة للضغط
        WordFlowLayout(spacing: 0, lineSpacing: 8) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { _, token in
                Button {
                    let term = token.trimmingCharacters(
                        in: CharacterSet(charactersIn: ".,!?;:¿¡\"'()[]{}—–-"))
                    if !term.isEmpty {
                        request = WordTapRequest(term: term, context: context)
                    }
                } label: {
                    Text(token)
                        .font(font)
                        .foregroundStyle(color)
                        .underline(true, color: Theme.primary.opacity(0.35))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("معنى كلمة \(token)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.layoutDirection, .leftToRight)
        .sheet(item: $request) { item in
            WordLookupSheet(term: item.term, context: item.context)
        }
    }
}

/// جملة تدريب كاملة: إنجليزي قابل للضغط + معنى عربي تحتها + أزرار
struct SentenceBlock: View {
    let sentence: String
    let meaningAR: String?
    let context: WordContext
    var font: Font = .body
    var color: Color = Theme.ink
    /// إظهار/إخفاء جماعي من الشاشة، ويستطيع زر العين تجاوزه لكل جملة
    var meaningsVisible: Bool = true
    var showAddButton: Bool = true

    @EnvironmentObject private var speech: SpeechService
    @State private var localVisible: Bool? = nil
    @State private var addingWord = false

    private var visible: Bool { localVisible ?? meaningsVisible }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.row) {
            TappableSentence(sentence: sentence, context: context,
                             font: font, color: color)
            if let meaningAR, !meaningAR.isEmpty {
                if visible {
                    // المعنى العربي تحت الجملة مباشرة، بخط جانبي يربطه بها
                    HStack(alignment: .top, spacing: Theme.Space.row) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(Theme.primary)
                            .frame(width: 3)
                        Text(meaningAR)
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    Text("المعنى مخفي — حاول فهم الجملة بنفسك، ثم اضغط «إظهار المعنى».")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Theme.Space.row) {
                    actionChip("استمع", symbol: "speaker.wave.2.fill") {
                        speech.speakSlowly(
                            sentence,
                            language: LearningLanguage.from(context.language))
                    }
                    if meaningAR != nil {
                        actionChip(visible ? "إخفاء المعنى" : "إظهار المعنى",
                                   symbol: visible ? "eye.slash" : "eye") {
                            localVisible = !visible
                        }
                    }
                    if showAddButton {
                        actionChip("أضف كلمة لا أعرفها", symbol: "plus.circle") {
                            addingWord = true
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .sheet(isPresented: $addingWord) {
            WordAskSheet(context: context)
        }
    }

    private func actionChip(_ title: String, symbol: String,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.primary)
                .padding(.horizontal, Theme.Space.inner)
                .frame(minHeight: 36)
                .background(Theme.surfaceMuted)
                .clipShape(Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// زر إخفاء/إظهار كل المعاني في الشاشة للاختبار الذاتي
struct MeaningsToggle: View {
    @Binding var visible: Bool
    var body: some View {
        Button {
            visible.toggle()
        } label: {
            Label(visible ? "إخفاء معاني الجمل (اختبار ذاتي)"
                          : "إظهار معاني الجمل",
                  systemImage: visible ? "eye.slash" : "eye")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.primary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.surfaceMuted)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                            style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                               style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// زر مستقل «أضف كلمة لا أعرفها» لأي درس أو شاشة
struct AddUnknownWordButton: View {
    var context: WordContext
    var title: String = "أضف كلمة لا أعرفها"
    @State private var showing = false

    var body: some View {
        SecondaryButton(title: title, symbol: "plus.circle") {
            showing = true
        }
        .sheet(isPresented: $showing) {
            WordAskSheet(context: context)
        }
    }
}

/// كلمة مفردة قابلة للضغط (قوائم مراجعة وأخطاء): معناها وحفظها
struct WordChipButton: View {
    let word: String
    var context: WordContext
    @State private var request: WordTapRequest? = nil

    var body: some View {
        Button {
            request = WordTapRequest(term: word, context: context)
        } label: {
            Label(word, systemImage: "plus.circle")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.primary)
                .padding(.horizontal, Theme.Space.inner)
                .frame(minHeight: 40)
                .background(Theme.surfaceMuted)
                .clipShape(Capsule())
                .contentShape(Capsule())
                .environment(\.layoutDirection, .leftToRight)
        }
        .buttonStyle(.plain)
        .sheet(item: $request) { item in
            WordLookupSheet(term: item.term, context: item.context)
        }
    }
}
