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
                    Text("درّب أذنك ولسانك \(store.selectedLanguage.titleAR): أزواج صغرى، نبر، كلام متصل، وتنغيم (\(PronunciationContent.drills(for: store.selectedLanguage).count) تمرينًا). استمع، كرّر، سجّل، وقارن.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    kindPicker
                    ForEach(PronunciationContent.drills(for: store.selectedLanguage)
                        .filter { $0.kind == selectedKind }) { drill in
                        drillCard(drill)
                    }
                    if let analysisError {
                        ErrorBanner(message: analysisError,
                                    actionTitle: "فتح إعدادات التطبيق") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    }
                    repeatedErrorsCard
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("النطق")
            .brandToolbar("النطق")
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
                    ChoiceChip(title: kind.rawValue, symbol: kind.symbol,
                               selected: selectedKind == kind) {
                        selectedKind = kind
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
                    Text(drill.titleAR).font(.headline).foregroundStyle(Theme.primary)
                    Spacer()
                    if let count = store.drillAttempts[drill.id], count > 0 {
                        Text("تدرّبت \(count) مرة").font(.caption).foregroundStyle(Theme.primary)
                    }
                }
                SentenceBlock(
                    sentence: drill.promptEN,
                    meaningAR: drill.meaningAR.isEmpty
                        ? SentenceMeanings.drills[drill.id] : drill.meaningAR,
                    context: WordContext.make(
                        sentenceEN: drill.promptEN,
                        sentenceAR: drill.meaningAR.isEmpty
                            ? (SentenceMeanings.drills[drill.id] ?? "")
                            : drill.meaningAR,
                        level: store.currentLevel,
                        sourceTitle: "تمرين نطق: \(drill.titleAR)",
                        language: drill.language),
                    font: .body.weight(.semibold))
                Text(drill.tipAR).font(.subheadline).foregroundStyle(Theme.muted)
                HStack(spacing: 8) {
                    SecondaryButton(title: "بطيء", symbol: "tortoise.fill") {
                        speech.speakSlowly(drill.promptEN, language: drill.language)
                    }
                    SecondaryButton(title: "طبيعي", symbol: "speaker.wave.2.fill") {
                        speech.speakNaturally(drill.promptEN, language: drill.language)
                    }
                }
                if isThisRecording {
                    HStack(spacing: 8) {
                        Circle().fill(Theme.danger).frame(width: 10, height: 10)
                        Text(recorder.state.titleAR).font(.caption.bold()).foregroundStyle(Theme.primary)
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
                    AnalysisView(analysis: analysis, language: drill.language)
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
                                               duration: recorder.duration,
                                               language: drill.language)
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
                SectionHeader(title: "أخطاؤك المتكررة من القراءة",
                              symbol: "exclamationmark.circle.fill")
                if store.repeatedErrors.isEmpty {
                    EmptyStateView(
                        symbol: "book.fill",
                        title: "لا أخطاء متكررة بعد",
                        message: "ستظهر هنا الكلمات التي تفوتك مرارًا أثناء قراءة الوحدات، لتركّز عليها.")
                } else {
                    ForEach(store.repeatedErrors.prefix(8), id: \.word) { item in
                        HStack(spacing: Theme.Space.row) {
                            IconButton(symbol: "speaker.wave.2.fill",
                                       label: "انطق \(item.word)") {
                                speech.speakSlowly(
                                    item.word, language: store.selectedLanguage)
                            }
                            WordChipButton(word: item.word,
                                           context: WordContext.make(
                                            sentenceEN: "",
                                            level: store.currentLevel,
                                            sourceTitle: "خطأ متكرر في القراءة",
                                            language: store.selectedLanguage))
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
                                            .font(.caption.bold()).foregroundStyle(Theme.primary)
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
                                ErrorBanner(
                                    message: voiceError,
                                    actionTitle: recorder.recordingURL != nil && !recorder.isRecording
                                        ? "إعادة تحويل التسجيل" : "فتح إعدادات التطبيق",
                                    actionSymbol: recorder.recordingURL != nil && !recorder.isRecording
                                        ? "arrow.clockwise" : "gearshape.fill") {
                                    if let url = recorder.recordingURL, !recorder.isRecording {
                                        Task { await transcribeVoice(url: url) }
                                    } else if let url = URL(string: UIApplication.openSettingsURLString) {
                                        UIApplication.shared.open(url)
                                    }
                                }
                            }
                        }
                        .padding(16)
                    }
                    .onChange(of: messages.count) { _, _ in
                        if let last = messages.last {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
                inputBar
            }
            .appBackground()
            .navigationTitle("المحادثة")
            .brandToolbar("المحادثة")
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
            .onChange(of: store.selectedLanguage) { _, _ in
                messages = []
                draft = ""
            }
            .sheet(item: $askRequest) { item in
                WordAskSheet(context: item.context)
            }
        }
    }

    private var statusBanner: some View {
        HStack(alignment: .top, spacing: Theme.Space.inner) {
            Image(systemName: usesServer ? "cloud.fill" : "iphone")
                .foregroundStyle(Theme.primary)
                .frame(width: 32, height: 32)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .accessibilityHidden(true)
            Text(usesServer
                 ? "محادثة AI عبر خادم موقعك (المفتاح على الخادم، لا داخل التطبيق). عند فشل الاتصال يعمل مدرّب محلي مع تنبيه."
                 : "وضع محلي شفاف: تصحيحات قاعدية وأسئلة متابعة على الجهاز، وليس ذكاءً اصطناعيًا سحابيًا. لربط AI الحقيقي ضع عنوان خادم موقعك في «تقدمي».")
                .font(.caption)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Space.page)
        .padding(.vertical, Theme.Space.inner)
        .background(Theme.surfaceMuted)
    }

    private var starterCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "ابدأ المحادثة \(store.selectedLanguage.titleAR)", symbol: "bubble.left.and.bubble.right.fill")
                PhotoView(name: "ConversationPhoto",
                          accessibilityLabel: "زميلان يتحاوران حول طاولة في المكتب")
                Text("اكتب أو سجّل صوتك. ستحصل على رد وسؤال متابعة، وتصحيح عند وجود خطأ شائع. جرّب أحد هذه البدايات:")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                ForEach(starters, id: \.self) { starter in
                    VStack(alignment: .leading, spacing: 4) {
                        SentenceBlock(
                            sentence: starter,
                            meaningAR: starterMeaning(starter),
                            context: WordContext.make(
                                sentenceEN: starter,
                                sentenceAR: starterMeaning(starter) ?? "",
                                level: store.currentLevel,
                                sourceTitle: "بداية محادثة",
                                language: store.selectedLanguage),
                            font: .subheadline.weight(.semibold), color: Theme.primary)
                        Button { draft = starter } label: {
                            Label("استخدم هذه البداية", systemImage: "text.cursor")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Theme.primary)
                                .padding(.horizontal, Theme.Space.inner)
                                .frame(minHeight: 36)
                                .background(Theme.surfaceMuted)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text("مستواك الحالي: \(store.currentLevel.rawValue) — \(store.currentLevel.titleAR)")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    private func starterMeaning(_ starter: String) -> String? {
        SentenceMeanings.starters[starter] ?? spanishStarterMeanings[starter]
    }

    private var spanishStarterMeanings: [String: String] {
        [
            "Hola, me llamo Ahmed. Vivo en Egipto.": "مرحبًا، اسمي أحمد. أسكن في مصر.",
            "Quiero hablar español cada día.": "أريد التحدث بالإسبانية كل يوم.",
            "La semana pasada viajé con mi familia y lo pasamos muy bien.": "في الأسبوع الماضي سافرت مع أسرتي وقضينا وقتًا طيبًا جدًا.",
            "Estoy aprendiendo español porque quiero un trabajo mejor.": "أتعلّم الإسبانية لأنني أريد وظيفة أفضل.",
            "En mi opinión, el trabajo remoto tiene más ventajas que desventajas.": "في رأيي، مزايا العمل عن بُعد أكثر من عيوبه.",
            "Me gustaría hablar de cómo la tecnología cambia la educación.": "أود أن أتحدث عن كيف تغيّر التقنية التعليم.",
            "Diría que los datos solos no resuelven cuestiones de valor.": "أرى أن البيانات وحدها لا تحسم أسئلة القيم.",
            "Examinemos cómo la lengua moldea nuestra percepción de la realidad.": "دعنا نفحص كيف تشكّل اللغة إدراكنا للواقع.",
        ]
    }

    private var starters: [String] {
        if store.selectedLanguage == .spanish {
            switch store.currentLevel {
            case .a1, .a2: return ["Hola, me llamo Ahmed. Vivo en Egipto.",
                                   "Quiero hablar español cada día."]
            case .b1: return ["La semana pasada viajé con mi familia y lo pasamos muy bien.",
                              "Estoy aprendiendo español porque quiero un trabajo mejor."]
            case .b2: return ["En mi opinión, el trabajo remoto tiene más ventajas que desventajas.",
                              "Me gustaría hablar de cómo la tecnología cambia la educación."]
            case .c1, .c2: return ["Diría que los datos solos no resuelven cuestiones de valor.",
                                   "Examinemos cómo la lengua moldea nuestra percepción de la realidad."]
            default: return ["Hola, me llamo Ahmed. Vivo en Egipto."]
            }
        }
        switch store.currentLevel {
        case .a1, .a2: return ["Hello, my name is Ahmed. I live in Egypt.",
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
        let isUser = message.role == .user
        return HStack(alignment: .top, spacing: 0) {
            if isUser { Spacer(minLength: 48) }
            VStack(alignment: .leading, spacing: Theme.Space.row) {
                EnglishText(text: message.text, font: .body,
                            color: isUser ? Theme.onPrimary : Theme.ink)
                if let correction = message.correction {
                    Divider()
                    Text("تصحيح: \(correction)")
                        .font(.caption)
                        .foregroundStyle(isUser ? Theme.onPrimary : Theme.danger)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if !isUser {
                    HStack(spacing: Theme.Space.row) {
                        Text(message.isLocalFallback ? "رد محلي على الجهاز" : "رد خادم AI")
                            .font(.caption).foregroundStyle(Theme.muted)
                        Spacer(minLength: 0)
                        IconButton(symbol: "speaker.wave.2.fill",
                                   label: "استمع إلى الرد") {
                            speech.speakNaturally(message.text, language: store.selectedLanguage)
                        }
                    }
                    Button {
                        askRequest = WordTapRequest(
                            term: "",
                            context: WordContext.make(
                                sentenceEN: message.text, level: store.currentLevel,
                                sourceTitle: "محادثة",
                                language: store.selectedLanguage))
                    } label: {
                        Label("أضف كلمة لا أعرفها", systemImage: "plus.circle")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.primary)
                            .padding(.horizontal, Theme.Space.inner)
                            .frame(minHeight: 36)
                            .background(Theme.surfaceMuted)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(Theme.Space.inner)
            .frame(maxWidth: 320, alignment: .leading)
            .background(isUser ? Theme.primary : Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(isUser ? Theme.primary : Theme.line, lineWidth: 1))
            if !isUser { Spacer(minLength: 48) }
        }
        .frame(maxWidth: .infinity)
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: Theme.Space.row) {
            Button {
                if recorder.isRecording {
                    if let url = recorder.stopRecording() {
                        Task { await transcribeVoice(url: url) }
                    }
                } else {
                    Task { await beginVoiceRecording() }
                }
            } label: {
                Image(systemName: recorder.isRecording ? "stop.fill" : "mic.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.onPrimary)
                    .frame(width: 52, height: 52)
                    .background(recorder.isRecording ? Theme.danger : Theme.primary)
                    .clipShape(Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(recorder.isRecording ? "إيقاف وتحويل إلى نص" : "تسجيل صوتي")

            TextField(isTranscribing ? "جارٍ تحويل صوتك إلى نص…"
                      : (store.selectedLanguage == .english
                         ? "اكتب بالإنجليزية…" : "اكتب بالإسبانية…"),
                      text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .appField(english: true)

            Button {
                Task { await send() }
            } label: {
                Image(systemName: "paperplane.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.onPrimary)
                    .frame(width: 52, height: 52)
                    .background(canSend ? Theme.primary : Theme.muted.opacity(0.45))
                    .clipShape(Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .accessibilityLabel("إرسال")
        }
        .padding(.horizontal, Theme.Space.inner)
        .padding(.vertical, Theme.Space.row)
        .background(Theme.card)
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.line).frame(height: 1)
        }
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
        let reply = await service.reply(history: messages,
                                        level: store.currentLevel,
                                        language: store.selectedLanguage)
        messages.append(ChatMessage(role: .assistant, text: reply.reply,
                                    correction: reply.correction,
                                    isLocalFallback: reply.isLocalFallback))
        isSending = false
    }
}
