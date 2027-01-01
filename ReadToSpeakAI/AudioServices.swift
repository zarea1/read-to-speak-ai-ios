import Foundation
import AVFoundation

// MARK: - منسّق جلسة الصوت
//
// أسباب أعطال v1.0 التي يعالجها هذا الملف:
// ١) كان النطق يفرض فئة .playback والتسجيل يفرض .playAndRecord دون تنسيق،
//    فيُقطع أحدهما الآخر وتخرج التشغيلات من سماعة الأذن خافتة.
// ٢) وضع التسجيل .default مع .allowBluetooth كان يوجّه الميكروفون لسماعة
//    بلوتوث بجودة مكالمة منخفضة (8kHz) فيسوء التعرف على الكلام.
// ٣) لم تكن هناك معالجة لمقاطعة مكالمة/سيري أو نزع السماعات، فيضيع التسجيل.
// ٤) لم يُقرأ مستوى الصوت أبدًا رغم تفعيل القياس، فلا يعرف المستخدم هل
//    الميكروفون يعمل أصلًا.

@MainActor
final class AudioSessionCoordinator: ObservableObject {
    static let shared = AudioSessionCoordinator()
    @Published var isRecordingActive = false
    @Published var noticeAR: String? = nil

    private override init() {
        super.init()
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification,
                           object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.noticeAR = "أعاد النظام تشغيل خدمة الصوت. أعد المحاولة؛ تسجيلك السابق محفوظ إن وُجد."
            }
        }
    }

    /// تشغيل ونطق: صوت واضح من السماعة الخارجية، يخفّض صوت التطبيقات الأخرى.
    func configureForPlayback() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
    }

    /// تسجيل كلام: وضع spokenAudio مضبوط للصوت البشري، سماعة خارجية افتراضيًا،
    /// وبلوتوث A2DP للتشغيل فقط — لا HFP حتى لا ينخفض معدل عيّنة الميكروفون.
    func configureForRecording() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .spokenAudio,
                                options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try session.setActive(true)
        isRecordingActive = true
    }

    func endRecordingSession() {
        isRecordingActive = false
        try? AVAudioSession.sharedInstance()
            .setActive(false, options: [.notifyOthersOnDeactivation])
    }
}

// MARK: - الأذونات بالترتيب الصحيح

enum PermissionStatus { case granted, denied, undetermined }

enum Permissions {
    static var microphone: PermissionStatus {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: return .granted
        case .denied: return .denied
        default: return .undetermined
        }
    }

    @discardableResult
    static func requestMicrophone() async -> PermissionStatus {
        if microphone != .undetermined { return microphone }
        let granted = await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { continuation.resume(returning: $0) }
        }
        return granted ? .granted : .denied
    }

    static var microphoneDeniedAR: String {
        "إذن الميكروفون مرفوض، فلا يمكن التسجيل. فعّله من: الإعدادات ← الخصوصية والأمان ← الميكروفون ← Read to Speak AI، ثم ارجع وحاول مجددًا."
    }
    static var speechDeniedAR: String {
        "إذن التعرف على الكلام مرفوض، فلا يمكن تحويل صوتك إلى نص للتحليل. فعّله من: الإعدادات ← الخصوصية والأمان ← التعرف على الكلام ← Read to Speak AI. يمكنك مع ذلك التسجيل والاستماع إلى صوتك ومقارنته بنفسك."
    }
}

// MARK: - النطق الصوتي AVSpeechSynthesizer

@MainActor
final class SpeechService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var isSpeaking = false
    @Published var isPaused = false
    @Published var currentText: String? = nil
    /// لغة التعلم النشطة: تحدد لهجة النطق الافتراضية لكل الشاشات.
    @Published var activeLanguage: LearningLanguage = .english
    /// لهجة الصوت المفضلة للغة النشطة (en-US/en-GB أو es-ES/es-MX)،
    /// محفوظة لكل لغة على حدة؛ المفتاح القديم rts.voiceLocale يبقى
    /// مرآة للإنجليزية حتى لا تضيع لهجة النسخ السابقة.
    @Published var voiceLocale: String {
        didSet {
            UserDefaults.standard.set(
                voiceLocale, forKey: "rts.voiceLocale.\(activeLanguage.rawValue)")
            if activeLanguage == .english {
                UserDefaults.standard.set(voiceLocale, forKey: "rts.voiceLocale")
            }
        }
    }
    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        let savedLanguage = LearningLanguage.from(
            UserDefaults.standard.string(forKey: "rts.selectedLanguage"))
        activeLanguage = savedLanguage
        voiceLocale = Self.storedVoiceLocale(for: savedLanguage)
        super.init()
        synthesizer.delegate = self
    }

    static func storedVoiceLocale(for language: LearningLanguage) -> String {
        if let saved = UserDefaults.standard.string(
            forKey: "rts.voiceLocale.\(language.rawValue)"),
           language.voiceLocales.contains(saved) {
            return saved
        }
        if language == .english,
           let legacy = UserDefaults.standard.string(forKey: "rts.voiceLocale"),
           language.voiceLocales.contains(legacy) {
            return legacy
        }
        return language.defaultVoiceLocale
    }

    /// تبديل لغة التعلم يبدّل لهجة النطق المحفوظة لها دون مساس بالأخرى.
    func setLanguage(_ language: LearningLanguage) {
        stop()
        activeLanguage = language
        voiceLocale = Self.storedVoiceLocale(for: language)
    }

    func setVoiceLocale(_ locale: String, for language: LearningLanguage) {
        UserDefaults.standard.set(locale,
                                  forKey: "rts.voiceLocale.\(language.rawValue)")
        if language == .english {
            UserDefaults.standard.set(locale, forKey: "rts.voiceLocale")
        }
        if language == activeLanguage { voiceLocale = locale }
    }

    private func bestVoice(for language: LearningLanguage) -> AVSpeechSynthesisVoice? {
        let preferred = language == activeLanguage
            ? voiceLocale : Self.storedVoiceLocale(for: language)
        for locale in [preferred] + language.voiceLocales {
            if let voice = AVSpeechSynthesisVoice(language: locale) {
                return voice
            }
        }
        return AVSpeechSynthesisVoice.speechVoices()
            .first { $0.language.hasPrefix(language.rawValue) }
    }

    /// rate: 0.34 بطيء للظل، 0.5 طبيعي، 0.62 سريع (نطاق AVSpeechUtterance)
    /// يعمل بصوت الجهاز دون إنترنت قدر الإمكان.
    func speak(_ text: String, rate: Float = 0.5,
               language: LearningLanguage? = nil) {
        // لا نسرق جلسة الصوت أثناء التسجيل حتى لا يفسد التسجيل الجاري.
        guard !AudioSessionCoordinator.shared.isRecordingActive else { return }
        stop()
        AudioSessionCoordinator.shared.configureForPlayback()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = bestVoice(for: language ?? activeLanguage)
        utterance.rate = rate
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        currentText = text
        isSpeaking = true
        isPaused = false
        synthesizer.speak(utterance)
    }

    func speakSlowly(_ text: String, language: LearningLanguage? = nil) {
        speak(text, rate: 0.34, language: language)
    }
    func speakNaturally(_ text: String, language: LearningLanguage? = nil) {
        speak(text, rate: 0.5, language: language)
    }
    func speakFast(_ text: String, language: LearningLanguage? = nil) {
        speak(text, rate: 0.62, language: language)
    }
    /// سرعات مشغل المشاهد النسبية: 0.75 / 1 / 1.25 من الطبيعي.
    func speakAtSpeed(_ text: String, speed: Double,
                      language: LearningLanguage? = nil) {
        speak(text, rate: Float(min(0.65, max(0.3, 0.5 * speed))),
              language: language)
    }

    func pause() {
        if synthesizer.isSpeaking { synthesizer.pauseSpeaking(at: .word); isPaused = true }
    }
    func resume() {
        if synthesizer.isPaused { synthesizer.continueSpeaking(); isPaused = false }
    }
    func stop() {
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        isPaused = false
        currentText = nil
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false; self.isPaused = false; self.currentText = nil }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false; self.isPaused = false; self.currentText = nil }
    }
}

// MARK: - التسجيل والتشغيل

enum RecorderState: Equatable {
    case idle
    case requestingPermission
    case recording
    case paused
    case interrupted
    case stopped
    case playing
    case playbackPaused
    case failed(String)

    var titleAR: String {
        switch self {
        case .idle: return "جاهز للتسجيل"
        case .requestingPermission: return "جارٍ طلب إذن الميكروفون…"
        case .recording: return "يُسجَّل الآن — تحدّث بوضوح"
        case .paused: return "التسجيل متوقف مؤقتًا"
        case .interrupted: return "توقف التسجيل بسبب مقاطعة (مكالمة أو تنبيه)"
        case .stopped: return "انتهى التسجيل — يمكنك الاستماع أو التحليل"
        case .playing: return "يُشغَّل تسجيلك…"
        case .playbackPaused: return "التشغيل متوقف مؤقتًا"
        case .failed: return "حدثت مشكلة في التسجيل"
        }
    }
}

@MainActor
final class RecorderService: NSObject, ObservableObject, AVAudioRecorderDelegate, AVAudioPlayerDelegate {
    @Published var state: RecorderState = .idle
    @Published var duration: TimeInterval = 0
    @Published var level: Double = 0            // مستوى الصوت الحالي 0...1
    @Published var peakLevel: Double = 0
    @Published var waveform: [Float] = []       // آخر عيّنات المستوى للرسم
    @Published var errorMessage: String? = nil
    @Published var infoMessage: String? = nil
    @Published var recordingURL: URL? = nil
    @Published var playbackProgress: TimeInterval = 0
    @Published var playbackDuration: TimeInterval = 0

    var isRecording: Bool { state == .recording || state == .paused || state == .interrupted }
    var isActivelyRecording: Bool { state == .recording }
    var isPlaying: Bool { state == .playing }
    /// يُستدعى عند الإيقاف التلقائي لبلوغ الحد الأقصى حتى لا يضيع التحليل.
    var onAutoStop: ((URL) -> Void)? = nil

    static let maxDuration: TimeInterval = 300   // ٥ دقائق حدًا أقصى آمنًا

    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private var timer: Timer?
    private var tickCount = 0
    private var wasInterrupted = false

    override init() {
        super.init()
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification,
                           object: nil, queue: .main) { [weak self] note in
            Task { @MainActor in self?.handleInterruption(note) }
        }
        center.addObserver(forName: AVAudioSession.routeChangeNotification,
                           object: nil, queue: .main) { [weak self] note in
            Task { @MainActor in self?.handleRouteChange(note) }
        }
    }

    // MARK: المقاطعات وتغيّر المسار

    private func handleInterruption(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        switch type {
        case .began:
            if state == .recording {
                recorder?.pause()
                wasInterrupted = true
                state = .interrupted
                infoMessage = "قاطعك اتصال أو تنبيه فتوقف التسجيل مؤقتًا ولم يضع ما سجلته. اضغط «استئناف» للمتابعة من حيث توقفت."
            }
            if state == .playing { pausePlayback() }
        case .ended:
            let optionsRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let shouldResume = AVAudioSession.InterruptionOptions(rawValue: optionsRaw)
                .contains(.shouldResume)
            if wasInterrupted && state == .interrupted {
                if shouldResume {
                    resumeRecording()
                    infoMessage = "انتهت المقاطعة واستؤنف التسجيل تلقائيًا."
                } else {
                    state = .paused
                    infoMessage = "انتهت المقاطعة. اضغط «استئناف» لمتابعة التسجيل أو «إيقاف» لتحليل ما سجلته."
                }
            }
            wasInterrupted = false
        @unknown default:
            break
        }
    }

    private func handleRouteChange(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: raw) else { return }
        if reason == .oldDeviceUnavailable && state == .recording {
            recorder?.pause()
            state = .paused
            infoMessage = "انقطعت السماعات فتوقف التسجيل مؤقتًا حتى لا يضيع صوتك. اضغط «استئناف» للمتابعة بميكروفون الهاتف."
        }
    }

    // MARK: التسجيل

    func startRecording() async {
        guard state != .recording else { return }
        errorMessage = nil
        infoMessage = nil
        stopPlayback()
        state = .requestingPermission
        let permission = await Permissions.requestMicrophone()
        guard permission == .granted else {
            state = .failed(Permissions.microphoneDeniedAR)
            errorMessage = Permissions.microphoneDeniedAR
            return
        }
        do {
            try AudioSessionCoordinator.shared.configureForRecording()
            // حذف التسجيل السابق المؤقت حتى لا نخلط بين محاولتين
            if let old = recordingURL { try? FileManager.default.removeItem(at: old) }
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("rts-\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44100,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 64000,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            let newRecorder = try AVAudioRecorder(url: url, settings: settings)
            newRecorder.delegate = self
            newRecorder.isMeteringEnabled = true
            guard newRecorder.prepareToRecord() else {
                throw NSError(domain: "ReadToSpeakAI", code: 1, userInfo: [
                    NSLocalizedDescriptionKey: "تعذّر تجهيز الميكروفون. أغلق أي تطبيق يستخدم الميكروفون ثم حاول مجددًا."])
            }
            guard newRecorder.record() else {
                throw NSError(domain: "ReadToSpeakAI", code: 2, userInfo: [
                    NSLocalizedDescriptionKey: "تعذّر بدء التسجيل. تأكد أن الميكروفون غير مستخدم في مكالمة أو تطبيق آخر، ثم حاول مجددًا."])
            }
            recorder = newRecorder
            recordingURL = url
            duration = 0
            level = 0
            peakLevel = 0
            waveform = []
            playbackProgress = 0
            playbackDuration = 0
            state = .recording
            startTimer()
        } catch {
            AudioSessionCoordinator.shared.endRecordingSession()
            state = .failed(error.localizedDescription)
            errorMessage = "حدث خطأ في التسجيل: \(error.localizedDescription)"
        }
    }

    func pauseRecording() {
        guard state == .recording else { return }
        recorder?.pause()
        state = .paused
        level = 0
    }

    func resumeRecording() {
        guard state == .paused || state == .interrupted else { return }
        do {
            try AudioSessionCoordinator.shared.configureForRecording()
        } catch {
            errorMessage = "تعذّر استئناف التسجيل: \(error.localizedDescription)"
            return
        }
        if recorder?.record() == true {
            state = .recording
            infoMessage = nil
            startTimer()
        } else {
            errorMessage = "تعذّر استئناف التسجيل. يمكنك إيقافه وتحليل ما سجلته، أو الإلغاء والبدء من جديد."
        }
    }

    /// إيقاف آمن: يحفظ الملف ويعيد رابطه للتحليل، ويحرّر جلسة الصوت.
    @discardableResult
    func stopRecording() -> URL? {
        guard let recorder else { return recordingURL }
        duration = recorder.currentTime
        recorder.stop()
        self.recorder = nil
        stopTimer()
        level = 0
        state = recordingURL == nil ? .idle : .stopped
        AudioSessionCoordinator.shared.endRecordingSession()
        if duration < 0.4 {
            infoMessage = "التسجيل قصير جدًا (\(String(format: "%.1f", duration)) ثانية). سجّل جملة كاملة على الأقل ثم حلّل."
        }
        return recordingURL
    }

    /// إلغاء صريح: يحذف الملف ولا يحلّل شيئًا.
    func cancelRecording() {
        recorder?.stop()
        recorder = nil
        stopTimer()
        if let url = recordingURL { try? FileManager.default.removeItem(at: url) }
        recordingURL = nil
        duration = 0
        level = 0
        waveform = []
        state = .idle
        infoMessage = "أُلغي التسجيل وحُذف."
        AudioSessionCoordinator.shared.endRecordingSession()
    }

    private func startTimer() {
        stopTimer()
        tickCount = 0
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }
    private func stopTimer() { timer?.invalidate(); timer = nil }

    private func tick() {
        if state == .recording, let recorder {
            duration = recorder.currentTime
            recorder.updateMeters()
            let db = Double(recorder.averagePower(forChannel: 0))   // ‎-160...0
            let normalized = pow(max(0, min(1, (db + 50) / 50)), 1.4)
            level = normalized
            peakLevel = max(peakLevel, normalized)
            tickCount += 1
            if tickCount % 2 == 0 {           // عيّنة موجة كل 0.1 ثانية
                waveform.append(Float(normalized))
                if waveform.count > 90 { waveform.removeFirst(waveform.count - 90) }
            }
            if duration >= Self.maxDuration {
                infoMessage = "بلغ التسجيل الحد الأقصى (٥ دقائق) فتوقف تلقائيًا وسيُحلَّل ما سجلته."
                if let url = stopRecording() { onAutoStop?(url) }
            }
        } else if state == .playing, let player {
            playbackProgress = player.currentTime
        }
    }

    // MARK: التشغيل

    func playRecording() {
        guard let recordingURL else {
            errorMessage = "لا يوجد تسجيل لتشغيله بعد. سجّل أولًا."
            return
        }
        if state == .playbackPaused, let player {
            AudioSessionCoordinator.shared.configureForPlayback()
            player.play()
            state = .playing
            startTimer()
            return
        }
        do {
            AudioSessionCoordinator.shared.configureForPlayback()
            let newPlayer = try AVAudioPlayer(contentsOf: recordingURL)
            newPlayer.delegate = self
            newPlayer.prepareToPlay()
            player = newPlayer
            playbackDuration = newPlayer.duration
            playbackProgress = 0
            newPlayer.play()
            state = .playing
            startTimer()
        } catch {
            errorMessage = "تعذّر تشغيل التسجيل: \(error.localizedDescription) جرّب رفع صوت الهاتف وإعادة التسجيل."
        }
    }

    func pausePlayback() {
        guard state == .playing else { return }
        player?.pause()
        state = .playbackPaused
    }

    func stopPlayback() {
        player?.stop()
        player = nil
        playbackProgress = 0
        if state == .playing || state == .playbackPaused {
            state = recordingURL == nil ? .idle : .stopped
            stopTimer()
        }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.playbackProgress = self.playbackDuration
            self.state = self.recordingURL == nil ? .idle : .stopped
            self.stopTimer()
        }
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        Task { @MainActor in
            self.errorMessage = "حدث خطأ أثناء حفظ التسجيل: \(error?.localizedDescription ?? "خطأ غير معروف"). أعد التسجيل."
            self.state = .failed(self.errorMessage ?? "")
            self.stopTimer()
            AudioSessionCoordinator.shared.endRecordingSession()
        }
    }

    static func formatTime(_ seconds: TimeInterval) -> String {
        let total = max(0, seconds)
        let minutes = Int(total) / 60
        let secs = total - Double(minutes * 60)
        return String(format: "%d:%04.1f", minutes, secs)
    }
}
