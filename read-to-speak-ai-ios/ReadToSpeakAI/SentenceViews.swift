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
                     sourceTitle: String = "") -> WordContext {
        WordContext(sentenceEN: sentenceEN, sentenceAR: sentenceAR,
                    unitID: unit?.id ?? "",
                    unitTitle: unit.map { "\($0.titleAR) — \($0.titleEN)" } ?? sourceTitle,
                    level: unit?.level.rawValue ?? level?.rawValue ?? "",
                    date: Date())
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
        WordFlowLayout(spacing: 4, lineSpacing: 4) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { _, token in
                Button {
                    let term = token.trimmingCharacters(
                        in: CharacterSet(charactersIn: ".,!?;:\"'()[]{}—–-"))
                    if !term.isEmpty {
                        request = WordTapRequest(term: term, context: context)
                    }
                } label: {
                    Text(token)
                        .font(font)
                        .foregroundStyle(color)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 4)
                        .background(Theme.navy.opacity(0.07))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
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
        VStack(alignment: .leading, spacing: 4) {
            TappableSentence(sentence: sentence, context: context,
                             font: font, color: color)
            if let meaningAR, !meaningAR.isEmpty {
                if visible {
                    Text(meaningAR)
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text("المعنى مخفي — حاول فهم الجملة بنفسك، ثم اضغط العين لإظهاره.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }
            HStack(spacing: 12) {
                Button {
                    speech.speakSlowly(sentence)
                } label: {
                    Label("استمع", systemImage: "speaker.wave.2.fill")
                        .font(.caption.bold()).foregroundStyle(Theme.navy)
                }
                if meaningAR != nil {
                    Button {
                        localVisible = !visible
                    } label: {
                        Label(visible ? "إخفاء المعنى" : "إظهار المعنى",
                              systemImage: visible ? "eye.slash" : "eye")
                            .font(.caption.bold()).foregroundStyle(Theme.navy)
                    }
                }
                if showAddButton {
                    Button {
                        addingWord = true
                    } label: {
                        Label("أضف كلمة لا أعرفها", systemImage: "plus.circle")
                            .font(.caption.bold()).foregroundStyle(Theme.navy)
                    }
                }
                Spacer()
            }
        }
        .sheet(isPresented: $addingWord) {
            WordAskSheet(context: context)
        }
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
                .font(.subheadline.bold()).foregroundStyle(Theme.navy)
        }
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
                .foregroundStyle(Theme.navy)
                .environment(\.layoutDirection, .leftToRight)
        }
        .sheet(item: $request) { item in
            WordLookupSheet(term: item.term, context: item.context)
        }
    }
}
