import SwiftUI

// MARK: - النطق

struct PronunciationView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    @StateObject private var recorder = RecorderService()
    @State private var selectedKind: DrillKind = .minimalPairs
    @State private var analysis: SpeechAnalysis? = nil
    @State private var analyzingDrillID: String? = nil
    @State private var analysisError: String? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("درّب أذنك ولسانك: أزواج صغرى، نبر، كلام متصل، وتنغيم. استمع، كرّر، سجّل، وقارن.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    kindPicker
                    ForEach(PronunciationContent.drills.filter { $0.kind == selectedKind }) { drill in
                        drillCard(drill)
                    }
                    if let analysisError {
                        Text(analysisError).font(.subheadline).foregroundStyle(Theme.danger)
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
                            .padding(.horizontal, 13).padding(.vertical, 9)
                            .foregroundStyle(selectedKind == kind ? .white : Theme.navy)
                            .background(selectedKind == kind ? Theme.navy : Theme.card)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Theme.gold.opacity(0.45), lineWidth: 1))
                    }
                }
            }
        }
    }

    private func drillCard(_ drill: PronunciationDrill) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(drill.titleAR).font(.headline).foregroundStyle(Theme.navy)
                    Spacer()
                    if let count = store.drillAttempts[drill.id], count > 0 {
                        Text("تدرّبت \(count) مرة").font(.caption).foregroundStyle(Theme.turquoise)
                    }
                }
                EnglishText(text: drill.promptEN, font: .body.weight(.semibold))
                Text(drill.tipAR).font(.subheadline).foregroundStyle(Theme.muted)
                HStack(spacing: 8) {
                    SecondaryButton(title: "بطيء", symbol: "tortoise.fill") { speech.speakSlowly(drill.promptEN) }
                    SecondaryButton(title: "طبيعي", symbol: "speaker.wave.2.fill") { speech.speakNaturally(drill.promptEN) }
                }
                HStack(spacing: 8) {
                    if recorder.isRecording && analyzingDrillID == drill.id {
                        PrimaryButton(title: "إيقاف وتحليل", symbol: "stop.circle.fill") {
                            let url = recorder.stopRecording()
                            if let url { Task { await analyze(url: url, drill: drill) } }
                        }
                    } else {
                        PrimaryButton(title: "سجّل نطقك", symbol: "mic.fill") {
                            analysis = nil
                            analysisError = nil
                            analyzingDrillID = drill.id
                            Task { await recorder.startRecording() }
                        }
                    }
                    if recorder.recordingURL != nil && !recorder.isRecording {
                        SecondaryButton(title: recorder.isPlaying ? "إيقاف" : "اسمع صوتك",
                                        symbol: recorder.isPlaying ? "stop.fill" : "play.fill") {
                            if recorder.isPlaying { recorder.stopPlayback() } else { recorder.playRecording() }
                        }
                    }
                }
                if analyzingDrillID == drill.id, let analysis {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("دقة مطابقة الكلمات: \(Int(analysis.accuracy * 100))٪")
                            .font(.subheadline.bold()).foregroundStyle(Theme.success)
                        FlowWords(results: analysis.wordResults)
                        EnglishText(text: "Heard: \(analysis.transcript)",
                                    font: .caption, color: Theme.muted)
                    }
                }
            }
        }
    }

    private func analyze(url: URL, drill: PronunciationDrill) async {
        do {
            let transcript = try await Transcriber.transcribe(url: url)
            analysis = ReadingAnalyzer.analyze(target: drill.promptEN, transcript: transcript,
                                               duration: recorder.duration)
            store.recordDrill(drill)
        } catch {
            analysisError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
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
                                Label(item.word, systemImage: "speaker.wave.2.fill")
                                    .font(.body.weight(.semibold))
                                    .environment(\.layoutDirection, .leftToRight)
                            }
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
    @State private var voiceError: String? = nil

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
                            if let voiceError {
                                Text(voiceError).font(.caption).foregroundStyle(Theme.danger)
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
        .padding(.horizontal, 16).padding(.vertical, 10)
        .foregroundStyle(Theme.navy)
        .background(Theme.goldSoft.opacity(0.55))
    }

    private var starterCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("ابدأ المحادثة بالإنجليزية").font(.headline).foregroundStyle(Theme.navy)
                Text("اكتب أو سجّل صوتك. ستحصل على رد وسؤال متابعة، وتصحيح عند وجود خطأ شائع. جرّب أحد هذه البدايات:")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                ForEach(starters, id: \.self) { starter in
                    Button { draft = starter } label: {
                        EnglishText(text: starter, font: .subheadline.weight(.semibold), color: Theme.turquoise)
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
        VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                if message.role == .assistant {
                    Image(systemName: message.isLocalFallback ? "iphone" : "sparkles")
                        .foregroundStyle(Theme.gold)
                }
                EnglishText(text: message.text, font: .body,
                            color: message.role == .user ? .white : Theme.ink)
                if message.role == .assistant {
                    Button { speech.speakNaturally(message.text) } label: {
                        Image(systemName: "speaker.wave.2.fill").foregroundStyle(Theme.turquoise)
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
                Text(message.isLocalFallback ? "رد محلي على الجهاز" : "رد خادم AI")
                    .font(.caption2).foregroundStyle(Theme.muted)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity,
               alignment: message.role == .user ? .trailing : .leading)
        .background(message.role == .user ? Theme.navy : Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .stroke(Theme.gold.opacity(0.3), lineWidth: 1))
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Button {
                if recorder.isRecording {
                    let url = recorder.stopRecording()
                    if let url { Task { await transcribeVoice(url: url) } }
                } else {
                    voiceError = nil
                    Task { await recorder.startRecording() }
                }
            } label: {
                Image(systemName: recorder.isRecording ? "stop.circle.fill" : "mic.circle.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(recorder.isRecording ? Theme.danger : Theme.turquoise)
            }
            .accessibilityLabel("تسجيل صوتي")

            TextField(isTranscribing ? "جارٍ تحويل صوتك إلى نص…" : "اكتب بالإنجليزية…",
                      text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .padding(11)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Theme.gold.opacity(0.4), lineWidth: 1))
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

    private func transcribeVoice(url: URL) async {
        isTranscribing = true
        do {
            draft = try await Transcriber.transcribe(url: url)
        } catch {
            voiceError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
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
