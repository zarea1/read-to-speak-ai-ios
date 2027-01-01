import SwiftUI
import UIKit

// MARK: - مؤشر مستوى الصوت والموجة

struct LevelMeterView: View {
    let level: Double
    let waveform: [Float]
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.row) {
            GeometryReader { geo in
                let samples = Array(waveform.suffix(56))
                let slot = geo.size.width / 56
                HStack(alignment: .center, spacing: 0) {
                    ForEach(Array(samples.enumerated()), id: \.offset) { _, sample in
                        Capsule()
                            .fill(sample > 0.75 ? Theme.danger
                                  : sample > 0.08 ? Theme.primary : Theme.surfaceMuted)
                            .frame(width: max(2, slot - 2),
                                   height: max(4, CGFloat(sample) * 44))
                            .frame(width: slot)
                    }
                    Spacer(minLength: 0)
                }
                .frame(height: 46)
            }
            .frame(height: 46)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
            ProgressTrack(fraction: min(1, level))
            Text(levelHint)
                .font(.caption).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    private var levelHint: String {
        if level <= 0.02 { return "مستوى الصوت: لا يُسمع شيء تقريبًا — قرّب الهاتف وتحدث بصوت واضح." }
        if level < 0.18 { return "مستوى الصوت: منخفض — ارفع صوتك قليلًا أو قرّب الهاتف (20–30 سم)." }
        if level > 0.85 { return "مستوى الصوت: عالٍ جدًا — ابتعد قليلًا حتى لا يتشوه الصوت." }
        return "مستوى الصوت: ممتاز، الميكروفون يسمعك بوضوح."
    }
}

// MARK: - لوحة التسجيل والتحليل المشتركة

/// تسجيل + تشغيل + تحليل بحالات واضحة. الأذونات تُطلب بالترتيب قبل
/// التسجيل (ميكروفون ثم تعرف على الكلام) حتى لا يسجّل المستخدم نصًا
/// كاملًا ثم يكتشف أن التحليل مرفوض.
struct RecordingPanel: View {
    @ObservedObject var recorder: RecorderService
    let targetText: String
    var analyze: Bool = true
    /// لغة النص الهدف: تحدد لهجات التعرف وتحليل الكلمات.
    var language: LearningLanguage = .english
    var onAnalysis: ((SpeechAnalysis) -> Void)? = nil

    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    @State private var analysis: SpeechAnalysis? = nil
    @State private var isAnalyzing = false
    @State private var partialText = ""
    @State private var analysisError: String? = nil
    @State private var permissionNote: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            statusLine
            if recorder.isRecording || recorder.state == .paused
                || recorder.state == .interrupted {
                LevelMeterView(level: recorder.level, waveform: recorder.waveform)
            }
            controls
            if let permissionNote {
                ErrorBanner(message: permissionNote,
                            actionTitle: "فتح إعدادات التطبيق") { openSettings() }
            }
            if let info = recorder.infoMessage {
                Text(info).font(.caption).foregroundStyle(Theme.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let error = recorder.errorMessage {
                ErrorBanner(message: error,
                            actionTitle: "فتح إعدادات التطبيق") { openSettings() }
            }
            if analyze { localePicker }
            if isAnalyzing {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("جارٍ تحويل صوتك إلى نص وتحليله…").font(.subheadline)
                }
                if !partialText.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ما يُسمع حتى الآن:").font(.caption.bold()).foregroundStyle(Theme.primary)
                        EnglishText(text: partialText, font: .subheadline, color: Theme.muted)
                    }
                }
            }
            if let analysisError {
                ErrorBanner(
                    message: analysisError,
                    actionTitle: recorder.recordingURL != nil
                        ? "إعادة التحليل دون إعادة تسجيل" : "فتح إعدادات التطبيق",
                    actionSymbol: recorder.recordingURL != nil
                        ? "arrow.clockwise" : "gearshape.fill") {
                    if let url = recorder.recordingURL {
                        Task { await runAnalysis(url: url) }
                    } else {
                        openSettings()
                    }
                }
            }
            if let analysis {
                AnalysisView(analysis: analysis, language: language)
            }
        }
        .onAppear {
            recorder.onAutoStop = { url in
                if analyze { Task { await runAnalysis(url: url) } }
            }
        }
    }

    private var statusLine: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(recorder.state == .recording ? Theme.danger
                      : recorder.isPlaying ? Theme.primary : Theme.muted)
                .frame(width: 11, height: 11)
            Text(recorder.state.titleAR).font(.subheadline.bold()).foregroundStyle(Theme.primary)
            Spacer()
            if recorder.isRecording || recorder.duration > 0 {
                Text(RecorderService.formatTime(recorder.duration))
                    .font(.headline.monospacedDigit()).foregroundStyle(Theme.primary)
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
    }

    @ViewBuilder
    private var controls: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                switch recorder.state {
                case .recording:
                    PrimaryButton(title: "إيقاف مؤقت", symbol: "pause.circle.fill") {
                        recorder.pauseRecording()
                    }
                    PrimaryButton(title: analyze ? "إيقاف وتحليل" : "إيقاف التسجيل",
                                  symbol: "stop.circle.fill") { finishRecording() }
                case .paused, .interrupted:
                    PrimaryButton(title: "استئناف", symbol: "play.circle.fill") {
                        recorder.resumeRecording()
                    }
                    PrimaryButton(title: analyze ? "إيقاف وتحليل" : "إيقاف التسجيل",
                                  symbol: "stop.circle.fill") { finishRecording() }
                case .requestingPermission:
                    PrimaryButton(title: "جارٍ طلب الإذن…", symbol: "mic.fill", enabled: false) {}
                default:
                    PrimaryButton(title: recorder.recordingURL == nil
                                  ? "ابدأ التسجيل" : "سجّل من جديد",
                                  symbol: "mic.circle.fill") {
                        Task { await beginRecording() }
                    }
                }
            }
            HStack(spacing: 8) {
                if recorder.isRecording {
                    SecondaryButton(title: "إلغاء التسجيل", symbol: "trash") {
                        recorder.cancelRecording()
                        analysis = nil
                        analysisError = nil
                    }
                }
                if recorder.recordingURL != nil && !recorder.isRecording {
                    SecondaryButton(title: recorder.state == .playing ? "إيقاف مؤقت"
                                    : recorder.state == .playbackPaused ? "متابعة الاستماع"
                                    : "اسمع صوتك",
                                    symbol: recorder.state == .playing ? "pause.fill" : "play.fill") {
                        if recorder.state == .playing { recorder.pausePlayback() }
                        else { recorder.playRecording() }
                    }
                    if recorder.state == .playing || recorder.state == .playbackPaused {
                        SecondaryButton(title: "إيقاف التشغيل", symbol: "stop.fill") {
                            recorder.stopPlayback()
                        }
                    }
                    if analyze && !isAnalyzing {
                        SecondaryButton(title: "تحليل التسجيل", symbol: "text.magnifyingglass") {
                            if let url = recorder.recordingURL {
                                Task { await runAnalysis(url: url) }
                            }
                        }
                    }
                }
            }
            if recorder.state == .playing || recorder.state == .playbackPaused {
                Text("التشغيل: \(RecorderService.formatTime(recorder.playbackProgress)) / \(RecorderService.formatTime(recorder.playbackDuration))")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    private var localePicker: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: Theme.Space.row) {
                Text("لغة التعرف:").font(.caption.weight(.bold)).foregroundStyle(Theme.primary)
                ForEach(language.voiceLocales, id: \.self) { locale in
                    ChoiceChip(title: language.recognitionLocaleTitleAR(locale),
                               selected: store.recognitionLocale == locale) {
                        store.recognitionLocale = locale
                    }
                }
                Spacer(minLength: 0)
            }
            Text(Transcriber.supportsOnDevice(localeIdentifier: store.recognitionLocale)
                 ? "التعرف على الجهاز متاح لهذه اللغة، ومع فشله يجرب التطبيق خدمة Apple تلقائيًا."
                 : "التعرف على الجهاز غير متاح لهذه اللغة على هاتفك؛ سيستخدم التطبيق خدمة Apple (تحتاج إنترنت).")
                .font(.caption).foregroundStyle(Theme.muted)
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    /// ترتيب الأذونات: ميكروفون أولًا، ثم تعرف على الكلام قبل التسجيل.
    private func beginRecording() async {
        speech.stop()
        permissionNote = nil
        analysisError = nil
        let mic = await Permissions.requestMicrophone()
        guard mic == .granted else {
            permissionNote = Permissions.microphoneDeniedAR
            return
        }
        if analyze {
            let speechPermission = await Transcriber.requestAuthorization()
            if speechPermission != .granted {
                permissionNote = Permissions.speechDeniedAR
                    + " سيبدأ التسجيل على أي حال لتسمع صوتك وتقارن بنفسك."
            }
        }
        analysis = nil
        partialText = ""
        await recorder.startRecording()
    }

    private func finishRecording() {
        guard let url = recorder.stopRecording() else { return }
        if analyze {
            Task { await runAnalysis(url: url) }
        }
    }

    private func runAnalysis(url: URL) async {
        isAnalyzing = true
        analysisError = nil
        partialText = ""
        do {
            let outcome = try await Transcriber.transcribe(
                url: url, targetText: targetText,
                localeIdentifier: store.recognitionLocale,
                onPartial: { text in partialText = text })
            let result = ReadingAnalyzer.analyze(target: targetText, outcome: outcome,
                                                 duration: recorder.duration,
                                                 language: language)
            analysis = result
            onAnalysis?(result)
        } catch {
            analysisError = (error as? LocalizedError)?.errorDescription
                ?? error.localizedDescription
        }
        isAnalyzing = false
    }
}

// MARK: - عرض نتيجة التحليل

struct AnalysisView: View {
    let analysis: SpeechAnalysis
    var language: LearningLanguage = .english
    @EnvironmentObject private var speech: SpeechService

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                MetricRow(label: "الدرجة الشاملة", value: percent(analysis.overallScore), meaning:
                          "ملخص الدقة والاكتمال والطلاقة في هذه المحاولة")
                MetricRow(label: "الدقة", value: percent(analysis.accuracy), meaning:
                          "نسبة كلمات النص التي نطقتها صحيحة أو قريبة صوتيًا")
                MetricRow(label: "اكتمال النص", value: percent(analysis.completeness), meaning:
                          "نسبة كلمات النص التي وصلت إليها في قراءتك")
                MetricRow(label: "طلاقة تقريبية", value: percent(analysis.fluency), meaning:
                          "تقدير من سرعتك ووقفاتك، وليس حكمًا نهائيًا")
                MetricRow(label: "سرعة القراءة", value: "\(Int(analysis.wordsPerMinute)) كلمة/دقيقة", meaning:
                          "عدد الكلمات التي قرأتها في الدقيقة الواحدة")
                MetricRow(label: "كلمات زائدة", value: "\(analysis.extraWords.count)", meaning:
                          "كلمات قلتها وهي ليست في النص الأصلي")
                if let confidence = analysis.confidence {
                    MetricRow(label: "ثقة التعرف", value: percent(confidence), meaning:
                              "مدى ثقة نظام التعرف على الكلام بما سمعه")
                }
                if analysis.pauseCount > 0 {
                    MetricRow(label: "وقفات طويلة", value: "\(analysis.pauseCount)", meaning:
                              "مرات توقفت فيها طويلًا أثناء القراءة")
                }
            }
            legend
            FlowWords(results: analysis.wordResults)
            if !analysis.substitutions.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("كلمات سُمعت مختلفة:").font(.caption.bold()).foregroundStyle(Theme.danger)
                    ForEach(analysis.substitutions) { pair in
                        HStack(spacing: 8) {
                            EnglishText(text: "\(pair.target)  ←  heard: \(pair.heard)",
                                        font: .subheadline)
                            IconButton(symbol: "speaker.wave.2.fill",
                                       label: "انطق \(pair.target)") {
                                speech.speakSlowly(pair.target, language: language)
                            }
                        }
                    }
                }
            }
            if !analysis.missingWords.isEmpty {
                Text("كلمات فاتتك: \(analysis.missingWords.prefix(12).joined(separator: "، "))")
                    .font(.subheadline).foregroundStyle(Theme.danger)
            }
            if !analysis.extraWords.isEmpty {
                Text("كلمات زائدة ليست في النص: \(analysis.extraWords.prefix(12).joined(separator: "، "))")
                    .font(.subheadline).foregroundStyle(Theme.muted)
            }
            if !analysis.feedbackAR.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("تصحيح عملي:").font(.caption.bold()).foregroundStyle(Theme.primary)
                    ForEach(analysis.feedbackAR, id: \.self) { tip in
                        Label(tip, systemImage: "lightbulb.fill")
                            .font(.subheadline).foregroundStyle(Theme.ink)
                    }
                }
                .padding(Theme.Space.inner)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.background)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
            }
            if !analysis.practiceSentences.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("درّب هذه الجمل وحدها قبل إعادة النص كاملًا:")
                        .font(.caption.bold()).foregroundStyle(Theme.primary)
                    ForEach(analysis.practiceSentences, id: \.self) { sentence in
                        SentenceBlock(
                            sentence: sentence,
                            meaningAR: SentenceMeanings.meaning(forSentence: sentence),
                            context: WordContext.make(
                                sentenceEN: sentence,
                                sentenceAR: SentenceMeanings.meaning(
                                    forSentence: sentence) ?? "",
                                sourceTitle: "جملة تدريب بعد تحليل القراءة",
                                language: language),
                            font: .subheadline)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("ما سمعه النظام:").font(.caption.bold()).foregroundStyle(Theme.primary)
                EnglishText(text: analysis.transcript, font: .subheadline, color: Theme.muted)
                if let locale = analysis.localeUsed {
                    Text("لغة التعرف: \(locale)"
                         + (analysis.usedOnDevice == true ? " • على الجهاز" : " • خدمة Apple")
                         + (analysis.partialFallback ? " • نتيجة جزئية بعد خطأ/مهلة" : ""))
                        .font(.caption).foregroundStyle(Theme.muted)
                }
            }
            Text("تنبيه صادق: هذه مطابقة كلمات من التعرف على الكلام مع درجات قرب، وليست حكمًا كاملًا على مخارج الحروف أو اللهجة. قارن تسجيلك بالنموذج بأذنك أيضًا.")
                .font(.caption).foregroundStyle(Theme.muted)
        }
    }

    private var legend: some View {
        WordFlowLayout(spacing: 12, lineSpacing: 6) {
            legendItem(color: Theme.success, text: "صحيحة")
            legendItem(color: Theme.muted, text: "قريبة صوتيًا")
            legendItem(color: Theme.primary, text: "مستبدلة")
            legendItem(color: Theme.danger, text: "فاتتك")
        }
        .font(.caption)
    }
    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(text)
        }
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))٪" }

}

/// كلمات ملونة تلتف على أسطر بحسب العرض الفعلي (LTR)
struct FlowWords: View {
    let results: [WordResult]
    var body: some View {
        WordFlowLayout(spacing: 8, lineSpacing: 8) {
            ForEach(results) { item in
                Text(item.word)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, Theme.Space.row)
                    .frame(minHeight: 32)
                    .foregroundStyle(foreground(item.status))
                    .background(background(item.status))
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.layoutDirection, .leftToRight)
    }

    private func foreground(_ status: WordStatus) -> Color {
        switch status {
        case .correct: return Theme.success
        case .near: return Theme.primary
        case .substituted, .missing: return Theme.onPrimary
        }
    }
    private func background(_ status: WordStatus) -> Color {
        switch status {
        case .correct: return Theme.successSurface
        case .near: return Theme.surfaceMuted
        case .substituted: return Theme.primary
        case .missing: return Theme.danger
        }
    }
}
