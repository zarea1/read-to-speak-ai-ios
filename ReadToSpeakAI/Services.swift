import Foundation
import AVFoundation
import Speech

// MARK: - النطق الصوتي AVSpeechSynthesizer

@MainActor
final class SpeechService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var isSpeaking = false
    @Published var currentText: String? = nil
    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// rate: 0.35 بطيء للظل، 0.5 طبيعي، 0.62 سريع (نطاق AVSpeechUtterance)
    func speak(_ text: String, rate: Float = 0.5) {
        stop()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
            ?? AVSpeechSynthesisVoice(language: "en-GB")
        utterance.rate = rate
        utterance.pitchMultiplier = 1.0
        currentText = text
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func speakSlowly(_ text: String) { speak(text, rate: 0.34) }
    func speakNaturally(_ text: String) { speak(text, rate: 0.5) }
    func speakFast(_ text: String) { speak(text, rate: 0.62) }

    func stop() {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        isSpeaking = false
        currentText = nil
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
            self.currentText = nil
        }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
            self.currentText = nil
        }
    }
}

// MARK: - التسجيل والتشغيل AVAudioRecorder / AVAudioPlayer

@MainActor
final class RecorderService: NSObject, ObservableObject, AVAudioRecorderDelegate, AVAudioPlayerDelegate {
    @Published var isRecording = false
    @Published var isPlaying = false
    @Published var duration: TimeInterval = 0
    @Published var errorMessage: String? = nil
    @Published var recordingURL: URL? = nil

    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private var timer: Timer?
    private var startedAt: Date?

    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    func startRecording() async {
        errorMessage = nil
        let granted = await requestPermission()
        guard granted else {
            errorMessage = "إذن الميكروفون مرفوض. فعّله من: الإعدادات ← الخصوصية والأمان ← الميكروفون ← Read to Speak AI."
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default,
                                    options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("rts-\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder?.delegate = self
            recorder?.isMeteringEnabled = true
            guard recorder?.record() == true else {
                errorMessage = "تعذّر بدء التسجيل. حاول مرة أخرى."
                return
            }
            recordingURL = url
            duration = 0
            startedAt = Date()
            isRecording = true
            timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self, let startedAt = self.startedAt else { return }
                    self.duration = Date().timeIntervalSince(startedAt)
                }
            }
        } catch {
            errorMessage = "حدث خطأ في التسجيل: \(error.localizedDescription)"
        }
    }

    @discardableResult
    func stopRecording() -> URL? {
        timer?.invalidate(); timer = nil
        if let startedAt { duration = Date().timeIntervalSince(startedAt) }
        recorder?.stop()
        recorder = nil
        isRecording = false
        return recordingURL
    }

    func playRecording() {
        guard let recordingURL else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            player = try AVAudioPlayer(contentsOf: recordingURL)
            player?.delegate = self
            player?.play()
            isPlaying = true
        } catch {
            errorMessage = "تعذّر تشغيل التسجيل: \(error.localizedDescription)"
        }
    }

    func stopPlayback() {
        player?.stop()
        isPlaying = false
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.isPlaying = false }
    }
}

// MARK: - تحويل الكلام إلى نص Speech framework

enum TranscriptionError: LocalizedError {
    case notAuthorized
    case recognizerUnavailable
    case noSpeech
    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "إذن التعرف على الكلام مرفوض. فعّله من: الإعدادات ← الخصوصية والأمان ← التعرف على الكلام ← Read to Speak AI. يمكنك دائمًا الاستماع إلى تسجيلك ومقارنته بنفسك دون هذا الإذن."
        case .recognizerUnavailable:
            return "خدمة التعرف على الكلام غير متاحة حاليًا على هذا الجهاز أو لهذه اللغة."
        case .noSpeech:
            return "لم يتم التعرف على كلام واضح في التسجيل. قرّب الهاتف وتحدث بصوت واضح ثم حاول مجددًا."
        }
    }
}

final class Transcriber {
    static func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    static func transcribe(url: URL) async throws -> String {
        guard await requestAuthorization() else { throw TranscriptionError.notAuthorized }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US")),
              recognizer.isAvailable else {
            throw TranscriptionError.recognizerUnavailable
        }
        let request = SFSpeechURLRecognitionRequest(url: url)
        request.shouldReportPartialResults = false
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        return try await withCheckedThrowingContinuation { continuation in
            var resumed = false
            recognizer.recognitionTask(with: request) { result, error in
                if resumed { return }
                if let error {
                    resumed = true
                    continuation.resume(throwing: error)
                    return
                }
                if let result, result.isFinal {
                    resumed = true
                    let text = result.bestTranscription.formattedString
                    if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        continuation.resume(throwing: TranscriptionError.noSpeech)
                    } else {
                        continuation.resume(returning: text)
                    }
                }
            }
        }
    }
}

// MARK: - تحليل القراءة: كلمات ملونة، دقة، طلاقة تقريبية

enum ReadingAnalyzer {
    static func normalize(_ text: String) -> [String] {
        text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }

    static func analyze(target: String, transcript: String, duration: TimeInterval) -> SpeechAnalysis {
        let targetWords = normalize(target)
        let spokenWords = normalize(transcript)

        // مطابقة بالترتيب (أطول تتابع مشترك تقريبي عبر مؤشرين) لإظهار الكلمات الصحيحة/الناقصة
        var matchedFlags = [Bool](repeating: false, count: targetWords.count)
        var spokenUsed = [Bool](repeating: false, count: spokenWords.count)
        var searchFrom = 0
        for (i, word) in targetWords.enumerated() {
            if searchFrom < spokenWords.count,
               let found = spokenWords[searchFrom...].firstIndex(of: word) {
                matchedFlags[i] = true
                spokenUsed[found] = true
                searchFrom = found + 1
            }
        }
        let matchedCount = matchedFlags.filter { $0 }.count
        let accuracy = targetWords.isEmpty ? 0 : Double(matchedCount) / Double(targetWords.count)
        let missing = zip(targetWords, matchedFlags).filter { !$0.1 }.map { $0.0 }
        let extra = zip(spokenWords, spokenUsed).filter { !$0.1 }.map { $0.0 }

        let minutes = max(duration, 1) / 60.0
        let wpm = Double(spokenWords.count) / minutes
        // طلاقة تقريبية: سرعة مريحة للقراءة التعليمية نحو 90–150 كلمة/دقيقة + اكتمال النص
        let speedScore: Double
        switch wpm {
        case 90...150: speedScore = 1.0
        case 60..<90: speedScore = 0.75
        case 150..<190: speedScore = 0.8
        case 40..<60: speedScore = 0.5
        default: speedScore = wpm > 0 ? 0.35 : 0
        }
        let fluency = min(1, 0.6 * accuracy + 0.4 * speedScore)

        let results = zip(targetWords, matchedFlags).map { WordResult(word: $0.0, matched: $0.1) }
        return SpeechAnalysis(wordResults: results, accuracy: accuracy, fluency: fluency,
                              wordsPerMinute: wpm, missingWords: missing,
                              extraWords: extra, transcript: transcript)
    }
}

// MARK: - طبقة المحادثة والتصحيح AI
//
// حدّ صريح وصادق: لا يوجد أي مفتاح API داخل التطبيق، ولا يمكن وضعه بأمان في
// تطبيق يُوزَّع على الهواتف (أي مفتاح مضمّن يمكن استخراجه). المحادثة الذكية
// الحقيقية تحتاج خادمًا وسيطًا (خادم موقع Read to Speak AI) يحتفظ بالمفتاح
// ويتحقق من المستخدم ويحدّ من الاستخدام. التطبيق يرسل نص المحادثة فقط إلى
// عنوان الخادم الذي يضبطه أحمد في الإعدادات. عند غياب الخادم أو فشل الاتصال
// يعمل مدرّب محلي شفاف بقواعد تصحيح محدودة وأسئلة متابعة جاهزة، ويُعلن ذلك
// في الواجهة ولا يدّعي أنه ذكاء اصطناعي سحابي.

struct AIReply {
    let reply: String
    let correction: String?
    let isLocalFallback: Bool
}

protocol ConversationService {
    func reply(history: [ChatMessage], level: CEFRLevel) async -> AIReply
}

/// خادم الموقع: POST {messages:[{role,content}], level} ← {reply, correction?, better?}
struct RemoteConversationService: ConversationService {
    let endpoint: URL

    func reply(history: [ChatMessage], level: CEFRLevel) async -> AIReply {
        do {
            var request = URLRequest(url: endpoint, timeoutInterval: 25)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let messages = history.suffix(12).map {
                ["role": $0.role == .user ? "user" : "assistant", "content": $0.text]
            }
            let body: [String: Any] = ["messages": Array(messages), "level": level.rawValue,
                                       "app": "ReadToSpeakAI-iOS", "version": "1.0"]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let reply = json["reply"] as? String, !reply.isEmpty else {
                throw URLError(.badServerResponse)
            }
            let correction = (json["correction"] as? String) ?? (json["better"] as? String)
            return AIReply(reply: reply, correction: correction, isLocalFallback: false)
        } catch {
            return await LocalTutorService().reply(history: history, level: level)
        }
    }
}

/// مدرّب محلي شفاف: تصحيحات قاعدية شائعة + أسئلة متابعة. ليس نموذج لغة.
struct LocalTutorService: ConversationService {
    private static let fixes: [(String, String, String)] = [
        ("i am agree", "I agree", "لا نستخدم am قبل agree؛ نقول I agree."),
        ("i am not agree", "I do not agree", "النفي هنا do not agree."),
        ("more better", "better", "better وحدها تكفي دون more."),
        ("discuss about", "discuss", "discuss يأتي بعدها المفعول مباشرة دون about."),
        ("depend of", "depend on", "التركيب الصحيح depend on."),
        ("married with", "married to", "التركيب الصحيح married to."),
        ("i have went", "I have gone", "بعد have نستخدم gone لا went."),
        ("yesterday i go", "yesterday I went", "مع yesterday نستخدم الماضي went."),
        ("he don't", "he doesn't", "مع he/she/it نستخدم doesn't."),
        ("she don't", "she doesn't", "مع he/she/it نستخدم doesn't."),
        ("i didn't went", "I didn't go", "بعد didn't نستخدم الفعل الأساسي go."),
        ("informations", "information", "information لا تُجمع بـ s."),
        ("advices", "advice", "advice لا تُجمع بـ s."),
        ("i am boring", "I am bored", "bored لشعورك، وboring لوصف الشيء الممل."),
        ("since two years", "for two years", "مع مدة زمنية نستخدم for، ومع نقطة بداية since.")
    ]

    func reply(history: [ChatMessage], level: CEFRLevel) async -> AIReply {
        let last = history.last(where: { $0.role == .user })?.text ?? ""
        let lower = last.lowercased()
        var correction: String? = nil
        for (wrong, right, why) in Self.fixes where lower.contains(wrong) {
            correction = "قل: “\(right)” — \(why)"
            break
        }
        if correction == nil, last.contains(" i ") || last.hasPrefix("i ") {
            correction = "تذكير: ضمير المتكلم يُكتب دائمًا بحرف كبير: I."
        }
        let followUp: String
        if lower.contains("work") || lower.contains("job") {
            followUp = "Interesting. What part of your work do you enjoy the most, and why?"
        } else if lower.contains("travel") || lower.contains("trip") {
            followUp = "That sounds memorable. What surprised you most during that trip?"
        } else if lower.contains("learn") || lower.contains("english") || lower.contains("study") {
            followUp = "Good. Which skill feels hardest for you right now: listening, speaking, reading, or writing?"
        } else if lower.contains("family") || lower.contains("friend") {
            followUp = "Tell me more about them. What do you usually do together?"
        } else if last.split(separator: " ").count < 6 {
            followUp = "Can you say that in a longer sentence? Try adding because, but, or so."
        } else {
            let bank = [
                "I see. Can you give me a real example of that?",
                "Why do you think so? Explain your reason.",
                "What happened next? Continue the story.",
                "How would your life change if that were different?",
                "That is a clear point. What is the opposite opinion?"
            ]
            let seed = last.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            followUp = bank[seed % bank.count]
        }
        let prefix = correction == nil ? "Good sentence. " : "Almost there. "
        return AIReply(reply: prefix + followUp, correction: correction, isLocalFallback: true)
    }
}

enum ConversationFactory {
    static func service(serverURLString: String) -> ConversationService {
        let trimmed = serverURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), url.scheme == "https" {
            return RemoteConversationService(endpoint: url)
        }
        return LocalTutorService()
    }
}
