import SwiftUI
import UIKit

// MARK: - مؤشر مستوى الصوت والموجة

struct LevelMeterView: View {
    let level: Double
    let waveform: [Float]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 2) {
                ForEach(Array(waveform.enumerated()), id: \.offset) { _, sample in
                    Capsule()
                        .fill(sample > 0.75 ? Theme.danger
                              : sample > 0.08 ? Theme.navy : Theme.surfaceMuted)
                        .frame(width: 3, height: max(3, CGFloat(sample) * 44))
                }
                Spacer()
            }
            .frame(height: 46)
            .environment(\.layoutDirection, .leftToRight)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.surfaceMuted.opacity(0.6)).frame(height: 8)
                    Capsule().fill(level > 0.85 ? Theme.danger : Theme.navy)
                        .frame(width: geo.size.width * CGFloat(min(1, level)), height: 8)
                }
            }
            .frame(height: 8)
            .environment(\.layoutDirection, .leftToRight)
            Text(levelHint)
                .font(.caption2).foregroundStyle(Theme.muted)
        }
    }
    private var levelHint: String {
        if level <= 0.02 { return "مستوى الصوت: لا يُسمع شيء تقريبًا — قرّب الهاتف وتحدث بصوت واضح." }
        if level < 0.18 { return "مستوى الصوت: منخفض — ارفع صوتك قليلًا أو قرّب الهاتف (٢٠–٣٠ سم)." }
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
                Text(permissionNote).font(.caption).foregroundStyle(Theme.danger)
                settingsButton
            }
            if let info = recorder.infoMessage {
                Text(info).font(.caption).foregroundStyle(Theme.navy)
            }
            if let error = recorder.errorMessage {
                Text(error).font(.caption).foregroundStyle(Theme.danger)
                settingsButton
            }
            if analyze { localePicker }
            if isAnalyzing {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("جارٍ تحويل صوتك إلى نص وتحليله…").font(.subheadline)
                }
                if !partialText.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ما يُسمع حتى الآن:").font(.caption.bold()).foregroundStyle(Theme.navy)
                        EnglishText(text: partialText, font: .subheadline, color: Theme.muted)
                    }
                }
            }
            if let analysisError {
                VStack(alignment: .leading, spacing: 8) {
                    Text(analysisError).font(.subheadline).foregroundStyle(Theme.danger)
                    HStack(spacing: 8) {
                        if recorder.recordingURL != nil {
                            SecondaryButton(title: "إعادة التحليل دون إعادة تسجيل",
                                            symbol: "arrow.clockwise") {
                                if let url = recorder.recordingURL {
                                    Task { await runAnalysis(url: url) }
                                }
                            }
                        }
                        settingsButton
                    }
                }
            }
            if let analysis {
                AnalysisView(analysis: analysis)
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
                      : recorder.isPlaying ? Theme.navy : Theme.muted)
                .frame(width: 11, height: 11)
            Text(recorder.state.titleAR).font(.subheadline.bold()).foregroundStyle(Theme.navy)
            Spacer()
            if recorder.isRecording || recorder.duration > 0 {
                Text(RecorderService.formatTime(recorder.duration))
                    .font(.headline.monospacedDigit()).foregroundStyle(Theme.navy)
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
            HStack(spacing: 8) {
                Text("لغة التعرف:").font(.caption.bold()).foregroundStyle(Theme.navy)
                ForEach(["en-US", "en-GB"], id: \.self) { locale in
                    Button {
                        store.recognitionLocale = locale
                    } label: {
                        Text(locale == "en-US" ? "أمريكية en-US" : "بريطانية en-GB")
                            .font(.caption.bold())
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .foregroundStyle(store.recognitionLocale == locale ? .white : Theme.navy)
                            .background(store.recognitionLocale == locale
                                        ? Theme.navy : Theme.surfaceMuted.opacity(0.6))
                            .clipShape(Capsule())
                    }
                }
                Spacer()
            }
            Text(Transcriber.supportsOnDevice(localeIdentifier: store.recognitionLocale)
                 ? "التعرف على الجهاز متاح لهذه اللغة، ومع فشله يجرب التطبيق خدمة Apple تلقائيًا."
                 : "التعرف على الجهاز غير متاح لهذه اللغة على هاتفك؛ سيستخدم التطبيق خدمة Apple (تحتاج إنترنت).")
                .font(.caption2).foregroundStyle(Theme.muted)
        }
    }

    private var settingsButton: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        } label: {
            Label("فتح إعدادات التطبيق", systemImage: "gearshape.fill")
                .font(.caption.bold()).foregroundStyle(Theme.navy)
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
                                                 duration: recorder.duration)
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
    @EnvironmentObject private var speech: SpeechService

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                metricRow("الدرجة الشاملة", percent(analysis.overallScore),
                          "ملخص الدقة والاكتمال والطلاقة في هذه المحاولة")
                metricRow("الدقة", percent(analysis.accuracy),
                          "نسبة كلمات النص التي نطقتها صحيحة أو قريبة صوتيًا")
                metricRow("اكتمال النص", percent(analysis.completeness),
                          "نسبة كلمات النص التي وصلت إليها في قراءتك")
                metricRow("طلاقة تقريبية", percent(analysis.fluency),
                          "تقدير من سرعتك ووقفاتك، وليس حكمًا نهائيًا")
                metricRow("سرعة القراءة", "\(Int(analysis.wordsPerMinute)) كلمة/دقيقة",
                          "عدد الكلمات التي قرأتها في الدقيقة الواحدة")
                metricRow("كلمات زائدة", "\(analysis.extraWords.count)",
                          "كلمات قلتها وهي ليست في النص الأصلي")
                if let confidence = analysis.confidence {
                    metricRow("ثقة التعرف", percent(confidence),
                              "مدى ثقة نظام التعرف على الكلام بما سمعه")
                }
                if analysis.pauseCount > 0 {
                    metricRow("وقفات طويلة", "\(analysis.pauseCount)",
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
                            Button { speech.speakSlowly(pair.target) } label: {
                                Image(systemName: "speaker.wave.2.fill")
                                    .foregroundStyle(Theme.navy)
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
                    Text("تصحيح عملي:").font(.caption.bold()).foregroundStyle(Theme.navy)
                    ForEach(analysis.feedbackAR, id: \.self) { tip in
                        Label(tip, systemImage: "lightbulb.fill")
                            .font(.subheadline).foregroundStyle(Theme.ink)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.ivory)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            if !analysis.practiceSentences.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("درّب هذه الجمل وحدها قبل إعادة النص كاملًا:")
                        .font(.caption.bold()).foregroundStyle(Theme.navy)
                    ForEach(analysis.practiceSentences, id: \.self) { sentence in
                        SentenceBlock(
                            sentence: sentence,
                            meaningAR: SentenceMeanings.meaning(forSentence: sentence),
                            context: WordContext.make(
                                sentenceEN: sentence,
                                sentenceAR: SentenceMeanings.meaning(
                                    forSentence: sentence) ?? "",
                                sourceTitle: "جملة تدريب بعد تحليل القراءة"),
                            font: .subheadline)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("ما سمعه النظام:").font(.caption.bold()).foregroundStyle(Theme.navy)
                EnglishText(text: analysis.transcript, font: .subheadline, color: Theme.muted)
                if let locale = analysis.localeUsed {
                    Text("لغة التعرف: \(locale)"
                         + (analysis.usedOnDevice == true ? " • على الجهاز" : " • خدمة Apple")
                         + (analysis.partialFallback ? " • نتيجة جزئية بعد خطأ/مهلة" : ""))
                        .font(.caption2).foregroundStyle(Theme.muted)
                }
            }
            Text("تنبيه صادق: هذه مطابقة كلمات من التعرف على الكلام مع درجات قرب، وليست حكمًا كاملًا على مخارج الحروف أو اللهجة. قارن تسجيلك بالنموذج بأذنك أيضًا.")
                .font(.caption2).foregroundStyle(Theme.muted)
        }
    }

    private var legend: some View {
        HStack(spacing: 12) {
            legendItem(color: Theme.success, text: "صحيحة")
            legendItem(color: Theme.muted, text: "قريبة صوتيًا")
            legendItem(color: Theme.navy, text: "مستبدلة")
            legendItem(color: Theme.danger, text: "فاتتك")
            Spacer()
        }
        .font(.caption2)
    }
    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(text)
        }
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))٪" }

    private func metricRow(_ label: String, _ value: String, _ meaning: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.subheadline).foregroundStyle(Theme.ink)
                Text(meaning).font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer()
            Text(value).font(.subheadline.bold()).foregroundStyle(Theme.navy)
        }
        .padding(.vertical, 4)
    }
}

/// كلمات ملونة تلتف على أسطر بحسب طولها (LTR)
struct FlowWords: View {
    let results: [WordResult]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(rows.indices, id: \.self) { rowIndex in
                HStack(spacing: 8) {
                    ForEach(rows[rowIndex]) { item in
                        Text(item.word)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .foregroundStyle(foreground(item.status))
                            .background(background(item.status))
                            .clipShape(Capsule())
                    }
                    Spacer()
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private var rows: [[WordResult]] {
        var rows: [[WordResult]] = []
        var current: [WordResult] = []
        var length = 0
        for item in results {
            let needed = item.word.count + 3
            if length + needed > 40 && !current.isEmpty {
                rows.append(current)
                current = []
                length = 0
            }
            current.append(item)
            length += needed
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }

    private func foreground(_ status: WordStatus) -> Color {
        switch status {
        case .correct: return Theme.success
        case .near: return Theme.navy
        case .substituted, .missing: return .white
        }
    }
    private func background(_ status: WordStatus) -> Color {
        switch status {
        case .correct: return Theme.success.opacity(0.14)
        case .near: return Theme.surfaceMuted
        case .substituted: return Theme.navy.opacity(0.9)
        case .missing: return Theme.danger.opacity(0.85)
        }
    }
}
