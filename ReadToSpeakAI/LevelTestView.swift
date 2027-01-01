import SwiftUI

/// اختبار انتقال المستوى: قراءة مسجلة محللة (٥٠٪) + فهم (٤٠٪) + كتابة (١٠٪).
struct LevelTestView: View {
    let level: CEFRLevel
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    @StateObject private var recorder = RecorderService()
    @State private var readingAccuracy: Double? = nil
    @State private var answers: [Int: Int] = [:]
    @State private var writing = ""
    @State private var result: AssessmentResult? = nil
    @State private var meaningsVisible = true

    private var test: LevelTest { CurriculumCatalog.levelSyllabus(level).test }
    private var passageSentences: [String] {
        LearningUnit(id: "", level: level, order: 0, titleEN: "", titleAR: "",
                     textEN: test.passageEN, translationAR: "", vocabulary: [],
                     conversationQuestions: [], reviewPromptAR: "").sentences
    }
    private var comprehension: Double {
        guard !test.questions.isEmpty else { return 0 }
        let correct = test.questions.enumerated().filter { answers[$0.offset] == $0.element.answerIndex }.count
        return Double(correct) / Double(test.questions.count)
    }
    private var writingScore: Double {
        min(1, Double(writing.split(separator: " ").count) / 60.0)
    }
    private var canSubmit: Bool {
        readingAccuracy != nil && answers.count == test.questions.count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            LevelBadge(level: level)
                            Text("اختبار انتقال \(level.rawValue) — \(level.titleAR)")
                                .font(.headline).foregroundStyle(Theme.primary)
                        }
                        Text(level.equivalentsAR).font(.caption).foregroundStyle(Theme.muted)
                        Text(CurriculumCatalog.levelSyllabus(level).masteryAR)
                            .font(.subheadline)
                        Text("الدرجة: قراءة مسجلة ٥٠٪ + فهم ٤٠٪ + كتابة ١٠٪. حد الاجتياز \(Int(test.passScore * 100))٪.")
                            .font(.caption).foregroundStyle(Theme.muted)
                        if let previous = store.assessments[level.rawValue] {
                            Text("آخر نتيجة محفوظة: \(Int(previous.score * 100))٪ — \(previous.recommendationAR)")
                                .font(.caption.bold()).foregroundStyle(Theme.primary)
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "1) اقرأ الفقرة بصوت عالٍ وسجّلها", symbol: "mic.fill")
                        MeaningsToggle(visible: $meaningsVisible)
                        ForEach(Array(passageSentences.enumerated()),
                                id: \.offset) { index, sentence in
                            SentenceBlock(
                                sentence: sentence,
                                meaningAR: SentenceMeanings.testPassages[level.rawValue]
                                    .flatMap { $0.indices.contains(index) ? $0[index] : nil },
                                context: WordContext.make(
                                    sentenceEN: sentence,
                                    sentenceAR: SentenceMeanings.testPassages[level.rawValue]
                                        .flatMap { $0.indices.contains(index) ? $0[index] : nil } ?? "",
                                    level: level,
                                    sourceTitle: "اختبار انتقال \(level.rawValue)"),
                                meaningsVisible: meaningsVisible)
                        }
                        SecondaryButton(title: "استمع للنموذج أولًا", symbol: "speaker.wave.2.fill") {
                            speech.speakNaturally(test.passageEN, language: .english)
                        }
                        RecordingPanel(recorder: recorder, targetText: test.passageEN,
                                       analyze: true) { analysis in
                            readingAccuracy = analysis.accuracy
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "2) أسئلة الفهم", symbol: "questionmark.circle.fill")
                        ForEach(Array(test.questions.enumerated()), id: \.offset) { index, question in
                            VStack(alignment: .leading, spacing: 8) {
                                Text("السؤال \(index + 1) — اضغط أي كلمة لتعرف معناها وتُحفظ في كلماتك")
                                    .font(.caption).foregroundStyle(Theme.muted)
                                TappableSentence(
                                    sentence: question.questionEN,
                                    context: WordContext.make(
                                        sentenceEN: question.questionEN,
                                        level: level,
                                        sourceTitle: "سؤال فهم في اختبار \(level.rawValue)"),
                                    font: .body.weight(.semibold))
                                ForEach(Array(question.optionsEN.enumerated()), id: \.offset) { optIndex, option in
                                    Button {
                                        answers[index] = optIndex
                                    } label: {
                                        HStack(spacing: 8) {
                                            Image(systemName: answers[index] == optIndex
                                                  ? "largecircle.fill.circle" : "circle")
                                                .foregroundStyle(Theme.primary)
                                            EnglishText(text: option, font: .subheadline)
                                        }
                                        .padding(Theme.Space.inner)
                                        .frame(maxWidth: .infinity, minHeight: Theme.controlHeight,
                                               alignment: .leading)
                                        .background(answers[index] == optIndex
                                                    ? Theme.surfaceMuted : Theme.background)
                                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                                                    style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                                                  style: .continuous)
                                            .stroke(answers[index] == optIndex
                                                    ? Theme.primary : Theme.line, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "3) كتابة قصيرة", symbol: "pencil.line")
                        Text(test.writingPromptAR).font(.subheadline)
                        TextField("اكتب بالإنجليزية (هدفك 60 كلمة على الأقل)…",
                                  text: $writing, axis: .vertical)
                            .lineLimit(4...9)
                            .appField(english: true)
                        Text("كلماتك: \(writing.split(separator: " ").count)")
                            .font(.caption).foregroundStyle(Theme.muted)
                    }
                }
                PrimaryButton(title: "احسب النتيجة واحفظها", symbol: "checkmark.circle.fill",
                              enabled: canSubmit) { submit() }
                if !canSubmit {
                    Text("للحساب: سجّل القراءة وحلّلها، وأجب عن كل أسئلة الفهم.")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
                if let result {
                    Card {
                        VStack(alignment: .leading, spacing: Theme.Space.row) {
                            HStack(spacing: Theme.Space.row) {
                                Image(systemName: result.score >= test.passScore
                                      ? "checkmark.circle.fill" : "arrow.clockwise.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(result.score >= test.passScore
                                                     ? Theme.success : Theme.danger)
                                Text("نتيجتك: \(Int(result.score * 100))٪")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(result.score >= test.passScore
                                                     ? Theme.success : Theme.danger)
                            }
                            Text("قراءة: \(Int(result.readingAccuracy * 100))٪ • فهم: \(Int(result.comprehensionScore * 100))٪")
                                .font(.subheadline).foregroundStyle(Theme.muted)
                            Text(result.recommendationAR).font(.body)
                        }
                    }
                }
            }
            .padding(16)
        }
        .appBackground()
        .navigationTitle("اختبار \(level.rawValue)")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            speech.stop()
            if recorder.isRecording { recorder.stopRecording() }
            recorder.stopPlayback()
        }
    }

    private func submit() {
        let reading = readingAccuracy ?? 0
        let score = 0.5 * reading + 0.4 * comprehension + 0.1 * writingScore
        let recommendation: String
        if score >= test.passScore {
            if let next = level.next {
                recommendation = "أحسنت — أنت جاهز للانتقال إلى \(next.rawValue) (\(next.titleAR)). أكمل وحدات \(level.rawValue) المتبقية للمراجعة ثم ابدأ المستوى التالي."
            } else {
                recommendation = "أحسنت — بلغت أعلى مستوى في البرنامج. حافظ على القراءة اليومية والمحادثة الحرة ومراجعة الكلمات المستحقة."
            }
        } else if score >= test.passScore - 0.15 {
            recommendation = "قريب جدًا من حد الاجتياز. راجع وحدات \(level.rawValue) التي دقتها أقل، ودرّب كلماتك المتكررة، ثم أعد الاختبار بعد أسبوع."
        } else {
            recommendation = "ابقَ في \(level.rawValue) حاليًا: أكمل وحداته بالترتيب مع التسجيل والتحليل في كل وحدة، ثم أعد الاختبار."
        }
        let assessment = AssessmentResult(score: score, readingAccuracy: reading,
                                          comprehensionScore: comprehension,
                                          date: Date(), recommendationAR: recommendation)
        result = assessment
        store.recordAssessment(level: level, result: assessment)
        if score >= test.passScore, let next = level.next,
           store.currentLevel.index < next.index {
            store.currentLevel = next
        }
    }
}
