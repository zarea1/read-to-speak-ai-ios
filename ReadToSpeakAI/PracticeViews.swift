import SwiftUI
import UIKit

// MARK: - النطق

struct PronunciationView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    @StateObject private var recorder = RecorderService()
    @State private var selectedKind: DrillKind = .minimalPairs
    @State private var analysis: SpeechAnalysis? = nil
    @State private var recordingDrillID: String? = nil
    @State private var analyzedDrillID: String? = nil
    @State private var isAnalyzing = false
    @State private var partialText = ""
    @State private var analysisError: String? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("درّب أذنك ولسانك: أزواج صغرى، نبر، كلام متصل، وتنغيم (\(PronunciationContent.drills.count) تمرينًا). استمع، كرّر، سجّل، وقارن.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    kindPicker
                    ForEach(PronunciationContent.drills.filter { $0.kind == selectedKind }) { drill in
                        drillCard(drill)
                    }
                    if let analysisError {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(analysisError).font(.subheadline).foregroundStyle(Theme.danger)
                            Button {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            } label: {
                                Label("فتح إعدادات التطبيق", systemImage: "gearshape.fill")
                                    .font(.caption.bold()).foregroundStyle(Theme.navy)
                            }
                        }
                    }
                    repeatedErrorsCard
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("النطق")
            .onDisappear {
                speech.stop()
                if recorder.isRecording { recorder.stopRecording() }
                recorder.stopPlayback()
            }
        }
    }

    private var kindPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(DrillKind.allCases) { kind in
                    Button { selectedKind = kind } label: {
                        Label(kind.rawValue, systemImage: kind.symbol)
                            .font(.subheadline.bold())
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .foregroundStyle(selectedKind == kind ? .white : Theme.navy)
                            .background(selectedKind == kind ? Theme.navy : Theme.card)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Theme.line.opacity(0.45), lineWidth: 1))
                    }
                }
            }
        }
    }

    private func drillCard(_ drill: PronunciationDrill) -> some View {
        let isThisRecording = recorder.isRecording && recordingDrillID == drill.id
        let busyElsewhere = (recorder.isRecording && recordingDrillID != drill.id) || isAnalyzing
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(drill.titleAR).font(.headline).foregroundStyle(Theme.navy)
                    Spacer()
                    if let count = store.drillAttempts[drill.id], count > 0 {
                        Text("تدرّبت \(count) مرة").font(.caption).foregroundStyle(Theme.navy)
                    }
                }
                SentenceBlock(
                    sentence: drill.promptEN,
                    meaningAR: SentenceMeanings.drills[drill.id],
                    context: WordContext.make(
                        sentenceEN: drill.promptEN,
                        sentenceAR: SentenceMeanings.drills[drill.id] ?? "",
                        level: store.currentLevel,
                        sourceTitle: "تمرين نطق: \(drill.titleAR)"),
                    font: .body.weight(.semibold))
                Text(drill.tipAR).font(.subheadline).foregroundStyle(Theme.muted)
                HStack(spacing: 8) {
                    SecondaryButton(title: "بطيء", symbol: "tortoise.fill") { speech.speakSlowly(drill.promptEN) }
                    SecondaryButton(title: "طبيعي", symbol: "speaker.wave.2.fill") { speech.speakNaturally(drill.promptEN) }
                }
                if isThisRecording {
                    HStack(spacing: 8) {
                        Circle().fill(Theme.danger).frame(width: 10, height: 10)
                        Text(recorder.state.titleAR).font(.caption.bold()).foregroundStyle(Theme.navy)
                        Spacer()
                        Text(RecorderService.formatTime(recorder.duration))
                            .font(.subheadline.monospacedDigit())
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    LevelMeterView(level: recorder.level, waveform: recorder.waveform)
                }
                HStack(spacing: 8) {
                    if isThisRecording {
                        if recorder.state == .recording {
                            PrimaryButton(title: "إيقاف مؤقت", symbol: "pause.circle.fill") {
                                recorder.pauseRecording()
                            }
                        } else {
                            PrimaryButton(title: "استئناف", symbol: "play.circle.fill") {
                                recorder.resumeRecording()
                            }
                        }
                        PrimaryButton(title: "إيقاف وتحليل", symbol: "stop.circle.fill") {
                            if let url = recorder.stopRecording() {
                                Task { await analyze(url: url, drill: drill) }
                            }
                        }
                    } else {
                        PrimaryButton(title: "سجّل نطقك", symbol: "mic.fill",
                                      enabled: !busyElsewhere) {
                            Task { await beginRecording(drill: drill) }
                        }
                    }
                }
                if isThisRecording {
                    SecondaryButton(title: "إلغاء التسجيل", symbol: "trash") {
                        recorder.cancelRecording()
                        recordingDrillID = nil
                    }
                }
                if recorder.recordingURL != nil && !recorder.isRecording
                    && analyzedDrillID == drill.id {
                    HStack(spacing: 8) {
                        SecondaryButton(title: recorder.state == .playing ? "إيقاف مؤقت" : "اسمع صوتك",
                                        symbol: recorder.state == .playing ? "pause.fill" : "play.fill") {
                            if recorder.state == .playing { recorder.pausePlayback() }
                            else { recorder.playRecording() }
                        }
                        SecondaryButton(title: "إعادة التحليل", symbol: "arrow.clockwise") {
                            if let url = recorder.recordingURL {
                                Task { await analyze(url: url, drill: drill) }
                            }
                        }
                    }
                }
                if isAnalyzing && analyzedDrillID == drill.id {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("جارٍ تحويل صوتك إلى نص…").font(.subheadline)
                    }
                    if !partialText.isEmpty {
                        EnglishText(text: partialText, font: .caption, color: Theme.muted)
                    }
                }
                if analyzedDrillID == drill.id, let analysis {
                    AnalysisView(analysis: analysis)
                }
            }
        }
    }

    private func beginRecording(drill: PronunciationDrill) async {
        speech.stop()
        analysis = nil
        analysisError = nil
        partialText = ""
        // الأذونات بالترتيب قبل التسجيل: ميكروفون ثم تعرف على الكلام
        let mic = await Permissions.requestMicrophone()
        guard mic == .granted else {
            analysisError = Permissions.microphoneDeniedAR
            return
        }
        if await Transcriber.requestAuthorization() != .granted {
            analysisError = Permissions.speechDeniedAR
        }
        recordingDrillID = drill.id
        analyzedDrillID = drill.id
        await recorder.startRecording()
        if recorder.state == .failed("") || recorder.errorMessage != nil {
            recordingDrillID = nil
        }
    }

    private func analyze(url: URL, drill: PronunciationDrill) async {
        isAnalyzing = true
        analysisError = nil
        partialText = ""
        do {
            let outcome = try await Transcriber.transcribe(
                url: url, targetText: drill.promptEN,
                localeIdentifier: store.recognitionLocale,
                onPartial: { text in partialText = text })
            analysis = ReadingAnalyzer.analyze(target: drill.promptEN, outcome: outcome,
                                               duration: recorder.duration)
            store.recordDrill(drill)
        } catch {
            analysisError = (error as? LocalizedError)?.errorDescription
                ?? error.localizedDescription
        }
        isAnalyzing = false
        recordingDrillID = nil
    }

    private var repeatedErrorsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("أخطاؤك المتكررة من القراءة").font(.headline).foregroundStyle(Theme.navy)
                if store.repeatedErrors.isEmpty {
                    Text("ستظهر هنا الكلمات التي تفوتك مرارًا أثناء قراءة الوحدات، لتركّز عليها.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                } else {
                    ForEach(store.repeatedErrors.prefix(8), id: \.word) { item in
                        HStack {
                            Button { speech.speakSlowly(item.word) } label: {
                                Image(systemName: "speaker.wave.2.fill")
                                    .foregroundStyle(Theme.navy)
                            }
                            WordChipButton(word: item.word,
                                           context: WordContext.make(
                                            sentenceEN: "",
                                            level: store.currentLevel,
                                            sourceTitle: "خطأ متكرر في القراءة"))
                            Spacer()
                            Text("\(item.count) مرة").font(.caption).foregroundStyle(Theme.danger)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - المحادثة

struct ConversationView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    @StateObject private var recorder = RecorderService()
    @AppStorage("rts.aiServerURL") private var aiServerURL = ""
    @State private var messages: [ChatMessage] = []
    @State private var draft = ""
    @State private var isSending = false
    @State private var isTranscribing = false
    @State private var partialText = ""
    @State private var voiceError: String? = nil
    @State private var askRequest: WordTapRequest? = nil

    private var usesServer: Bool {
        aiServerURL.trimmingCharacters(in: .whitespaces).hasPrefix("https://")
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                statusBanner
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            if messages.isEmpty { starterCard }
                            ForEach(messages) { message in
                                messageBubble(message).id(message.id)
                            }
                            if isSending {
                                HStack(spacing: 8) {
                                    ProgressView()
                                    Text("جارٍ تجهيز الرد والتصحيح…").font(.subheadline)
                                }
                            }
                            if recorder.isRecording {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(spacing: 8) {
                                        Circle().fill(Theme.danger).frame(width: 10, height: 10)
                                        Text(recorder.state.titleAR)
                                            .font(.caption.bold()).foregroundStyle(Theme.navy)
                                        Spacer()
                                        Text(RecorderService.formatTime(recorder.duration))
                                            .font(.subheadline.monospacedDigit())
                                            .environment(\.layoutDirection, .leftToRight)
                                    }
                                    LevelMeterView(level: recorder.level, waveform: recorder.waveform)
                                    HStack(spacing: 8) {
                                        if recorder.state == .recording {
                                            SecondaryButton(title: "إيقاف مؤقت", symbol: "pause.fill") {
                                                recorder.pauseRecording()
                                            }
                                        } else {
                                            SecondaryButton(title: "استئناف", symbol: "play.fill") {
                                                recorder.resumeRecording()
                                            }
                                        }
                                        SecondaryButton(title: "إلغاء", symbol: "trash") {
                                            recorder.cancelRecording()
                                        }
                                    }
                                }
                                .padding(12)
                                .background(Theme.card)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            if isTranscribing {
                                HStack(spacing: 8) {
                                    ProgressView()
                                    Text("جارٍ تحويل صوتك إلى نص…").font(.subheadline)
                                }
                                if !partialText.isEmpty {
                                    EnglishText(text: partialText, font: .caption, color: Theme.muted)
                                }
                            }
                            if let voiceError {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(voiceError).font(.caption).foregroundStyle(Theme.danger)
                                    HStack(spacing: 12) {
                                        if recorder.recordingURL != nil && !recorder.isRecording {
                                            Button("إعادة تحويل التسجيل") {
                                                if let url = recorder.recordingURL {
                                                    Task { await transcribeVoice(url: url) }
                                                }
                                            }
                                            .font(.caption.bold()).foregroundStyle(Theme.navy)
                                        }
                                        Button("فتح إعدادات التطبيق") {
                                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                                UIApplication.shared.open(url)
                                            }
                                        }
                                        .font(.caption.bold()).foregroundStyle(Theme.navy)
                                    }
                                }
                            }
                        }
                        .padding(16)
                    }
                    .onChange(of: messages.count) { _, _ in
                        if let last = messages.last {
                            withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                }
                inputBar
            }
            .appBackground()
            .navigationTitle("المحادثة")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("محادثة جديدة") { messages = [] }
                        .font(.subheadline)
                }
            }
            .onDisappear {
                speech.stop()
                if recorder.isRecording { recorder.stopRecording() }
            }
            .sheet(item: $askRequest) { item in
                WordAskSheet(context: item.context)
            }
        }
    }

    private var statusBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: usesServer ? "cloud.fill" : "iphone")
            Text(usesServer
                 ? "محادثة AI عبر خادم موقعك (المفتاح على الخادم، لا داخل التطبيق). عند فشل الاتصال يعمل مدرّب محلي مع تنبيه."
                 : "وضع محلي شفاف: تصحيحات قاعدية وأسئلة متابعة على الجهاز، وليس ذكاءً اصطناعيًا سحابيًا. لربط AI الحقيقي ضع عنوان خادم موقعك في «تقدمي».")
                .font(.caption)
            Spacer()
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .foregroundStyle(Theme.navy)
        .background(Theme.surfaceMuted.opacity(0.55))
    }

    private var starterCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("ابدأ المحادثة بالإنجليزية").font(.headline).foregroundStyle(Theme.navy)
                PhotoView(name: "ConversationPhoto",
                          accessibilityLabel: "زميلان يتحاوران بالإنجليزية حول طاولة في المكتب")
                Text("اكتب أو سجّل صوتك. ستحصل على رد وسؤال متابعة، وتصحيح عند وجود خطأ شائع. جرّب أحد هذه البدايات:")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                ForEach(starters, id: \.self) { starter in
                    VStack(alignment: .leading, spacing: 4) {
                        SentenceBlock(
                            sentence: starter,
                            meaningAR: SentenceMeanings.starters[starter],
                            context: WordContext.make(
                                sentenceEN: starter,
                                sentenceAR: SentenceMeanings.starters[starter] ?? "",
                                level: store.currentLevel,
                                sourceTitle: "بداية محادثة"),
                            font: .subheadline.weight(.semibold), color: Theme.navy)
                        Button("استخدم هذه البداية") { draft = starter }
                            .font(.caption.bold()).foregroundStyle(Theme.navy)
                    }
                }
                Text("مستواك الحالي: \(store.currentLevel.rawValue) — \(store.currentLevel.titleAR)")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    private var starters: [String] {
        switch store.currentLevel {
        case .a2: return ["Hello, my name is Ahmed. I live in Egypt.",
                          "I want to speak English every day."]
        case .b1, .b1Plus: return ["Last week I travelled with my family and we had a great time.",
                                   "I am learning English because I want a better job."]
        case .b2, .b2Plus: return ["In my opinion, remote work has more advantages than disadvantages.",
                                   "I would like to discuss how technology changes education."]
        case .c1, .c2: return ["I would argue that data alone cannot settle questions of value.",
                               "Let us examine how language shapes the way we perceive reality."]
        }
    }

    private func messageBubble(_ message: ChatMessage) -> some View {
        VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                if message.role == .assistant {
                    Image(systemName: message.isLocalFallback ? "iphone" : "text.bubble")
                        .foregroundStyle(Theme.muted)
                }
                EnglishText(text: message.text, font: .body,
                            color: message.role == .user ? .white : Theme.ink)
                if message.role == .assistant {
                    Button { speech.speakNaturally(message.text) } label: {
                        Image(systemName: "speaker.wave.2.fill").foregroundStyle(Theme.navy)
                    }
                }
            }
            if let correction = message.correction {
                Text("تصحيح: \(correction)")
                    .font(.caption)
                    .foregroundStyle(Theme.danger)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if message.role == .assistant {
                HStack(spacing: 12) {
                    Text(message.isLocalFallback ? "رد محلي على الجهاز" : "رد خادم AI")
                        .font(.caption2).foregroundStyle(Theme.muted)
                    Button {
                        askRequest = WordTapRequest(term: "", context: WordContext.make(
                            sentenceEN: message.text, level: store.currentLevel,
                            sourceTitle: "محادثة"))
                    } label: {
                        Label("أضف كلمة لا أعرفها", systemImage: "plus.circle")
                            .font(.caption.bold()).foregroundStyle(Theme.navy)
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity,
               alignment: message.role == .user ? .trailing : .leading)
        .background(message.role == .user ? Theme.navy : Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .stroke(Theme.line.opacity(0.3), lineWidth: 1))
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Button {
                if recorder.isRecording {
                    if let url = recorder.stopRecording() {
                        Task { await transcribeVoice(url: url) }
                    }
                } else {
                    Task { await beginVoiceRecording() }
                }
            } label: {
                Image(systemName: recorder.isRecording ? "stop.circle.fill" : "mic.circle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(recorder.isRecording ? Theme.danger : Theme.navy)
            }
            .accessibilityLabel(recorder.isRecording ? "إيقاف وتحويل إلى نص" : "تسجيل صوتي")

            TextField(isTranscribing ? "جارٍ تحويل صوتك إلى نص…" : "اكتب بالإنجليزية…",
                      text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .padding(12)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Theme.line.opacity(0.4), lineWidth: 1))
                .environment(\.layoutDirection, .leftToRight)

            Button {
                Task { await send() }
            } label: {
                Image(systemName: "paperplane.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(canSend ? Theme.navy : Theme.muted.opacity(0.5))
                    .clipShape(Circle())
            }
            .disabled(!canSend)
            .accessibilityLabel("إرسال")
        }
        .padding(12)
        .background(Theme.ivory)
    }

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSending
    }

    /// الأذونات بالترتيب قبل التسجيل حتى لا يضيع كلام مسجل بلا تحويل.
    private func beginVoiceRecording() async {
        speech.stop()
        voiceError = nil
        let mic = await Permissions.requestMicrophone()
        guard mic == .granted else {
            voiceError = Permissions.microphoneDeniedAR
            return
        }
        if await Transcriber.requestAuthorization() != .granted {
            voiceError = Permissions.speechDeniedAR
        }
        await recorder.startRecording()
        if let error = recorder.errorMessage { voiceError = error }
    }

    private func transcribeVoice(url: URL) async {
        isTranscribing = true
        voiceError = nil
        partialText = ""
        do {
            let outcome = try await Transcriber.transcribe(
                url: url, targetText: "",
                localeIdentifier: store.recognitionLocale,
                onPartial: { text in partialText = text })
            // نضيف للنص المكتوب بدل مسحه
            if draft.trimmingCharacters(in: .whitespaces).isEmpty {
                draft = outcome.text
            } else {
                draft += " " + outcome.text
            }
        } catch {
            voiceError = (error as? LocalizedError)?.errorDescription
                ?? error.localizedDescription
        }
        isTranscribing = false
    }

    private func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        messages.append(ChatMessage(role: .user, text: text))
        isSending = true
        let service = ConversationFactory.service(serverURLString: aiServerURL)
        let reply = await service.reply(history: messages, level: store.currentLevel)
        messages.append(ChatMessage(role: .assistant, text: reply.reply,
                                    correction: reply.correction,
                                    isLocalFallback: reply.isLocalFallback))
        isSending = false
    }
}
