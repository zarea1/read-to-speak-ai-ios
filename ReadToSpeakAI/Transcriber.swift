import Foundation
import AVFoundation
import Speech

// MARK: - تحويل الكلام إلى نص
//
// إصلاحات جذرية عن v1.0:
// ١) كان يفرض requiresOnDeviceRecognition متى ادّعى الجهاز دعمه؛ فإن لم
//    يكن نموذج اللغة منزّلًا فشلت المهمة كلها دون أي بديل. الآن: محاولة
//    على الجهاز أولًا، وعند أي فشل محاولة بخدمة Apple، ثم اللغة الأخرى.
// ٢) كان shouldReportPartialResults=false ولا يرد إلا عند isFinal؛ فإن
//    جاء خطأ أو لم يصل النهائي علّقت الواجهة وضاعت النتيجة. الآن تُجمع
//    النتائج الجزئية وتُعاد أفضلها عند الخطأ أو انتهاء المهلة.
// ٣) كان en-US فقط. الآن اختيار en-US/en-GB للإنجليزية وes-ES/es-MX
//    للإسبانية، وسلسلة البدائل تبقى داخل لغة التعلم نفسها.
// ٤) تُمرَّر كلمات النص الهدف كـ contextualStrings لتحسين سماع مفردات الدرس.
// ٥) الأخطاء تُترجم لعربية مع خطوات إصلاح، لا رسالة نظام إنجليزية غامضة.

enum TranscriptionError: LocalizedError {
    case notAuthorized
    case restricted
    case recognizerUnavailable(String)
    case noSpeech
    case recordingMissing
    case recordingTooShort
    case timedOut
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return Permissions.speechDeniedAR
        case .restricted:
            return "التعرف على الكلام مقيّد على هذا الجهاز (ربما بقيود أبوية أو إدارة جهاز). يمكنك التسجيل والاستماع والمقارنة بنفسك، أو مراجعة: الإعدادات ← وقت الشاشة ← قيود المحتوى والخصوصية."
        case .recognizerUnavailable(let locale):
            return "خدمة التعرف على الكلام غير متاحة حاليًا للغة \(locale) على هذا الجهاز. جرّب تبديل لهجة التعرف داخل لغة التعلم نفسها (en-US/en-GB أو es-ES/es-MX)، وتأكد من الاتصال بالإنترنت إن لم يكن نموذج اللغة منزّلًا على الجهاز، ثم أعد التحليل — تسجيلك محفوظ ولن تحتاج إعادة التسجيل."
        case .noSpeech:
            return "لم يُسمع كلام واضح في التسجيل. خطوات الإصلاح: ١) قرّب الهاتف من فمك (٢٠–٣٠ سم) دون تغطية الميكروفون. ٢) ابتعد عن الضوضاء والتلفاز. ٣) تحدّث بصوت طبيعي واضح لا همسًا. ٤) تأكد أن مؤشر مستوى الصوت يتحرك أثناء التسجيل. ثم أعد التسجيل."
        case .recordingMissing:
            return "لم يُعثر على ملف التسجيل. أعد التسجيل ثم حلّل مباشرة."
        case .recordingTooShort:
            return "التسجيل قصير جدًا للتحليل. سجّل جملة كاملة واحدة على الأقل بصوت واضح."
        case .timedOut:
            return "استغرق التعرف على الكلام وقتًا طويلًا. تسجيلك محفوظ: اضغط «إعادة التحليل» دون إعادة التسجيل، أو بدّل لغة التعرف، أو تأكد من الإنترنت إن كنت تعتمد على خدمة Apple."
        case .failed(let detail):
            return "تعذّر التعرف على الكلام (\(detail)). تسجيلك محفوظ ويمكنك إعادة التحليل دون إعادة التسجيل، أو تبديل لهجة التعرف داخل لغة التعلم نفسها، أو التأكد من الإنترنت ثم المحاولة مجددًا."
        }
    }
}

enum Transcriber {
    static var authorization: PermissionStatus {
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: return .granted
        case .denied: return .denied
        case .restricted: return .denied
        default: return .undetermined
        }
    }
    static var isRestricted: Bool { SFSpeechRecognizer.authorizationStatus() == .restricted }

    @discardableResult
    static func requestAuthorization() async -> PermissionStatus {
        if authorization != .undetermined { return authorization }
        return await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized ? .granted : .denied)
            }
        }
    }

    /// هل يدعم الجهاز التعرف دون إنترنت لهذه اللغة؟ (للعرض في الواجهة)
    static func supportsOnDevice(localeIdentifier: String) -> Bool {
        SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier))?
            .supportsOnDeviceRecognition ?? false
    }

    /// تحويل تسجيل إلى نص مع سلسلة بدائل كاملة.
    /// - targetText: نص الدرس؛ تُستخدم كلماته لتحسين التعرف.
    /// - onPartial: يُستدعى بأفضل نص جزئي أثناء التحليل لعرضه حيًا.
    static func transcribe(url: URL,
                           targetText: String,
                           localeIdentifier: String,
                           onPartial: (@MainActor (String) -> Void)? = nil) async throws -> TranscriptionOutcome {
        if isRestricted { throw TranscriptionError.restricted }
        guard await requestAuthorization() == .granted else {
            throw TranscriptionError.notAuthorized
        }
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw TranscriptionError.recordingMissing
        }
        let duration = audioDuration(url: url)
        if duration > 0 && duration < 0.4 { throw TranscriptionError.recordingTooShort }

        let locales = uniqueLocales(preferred: localeIdentifier)
        let contextual = contextualStrings(from: targetText)
        let targetWordCount = max(1, targetText.split(separator: " ").count)

        // خطة المحاولات: على الجهاز أولًا إن توفر، ثم خدمة Apple، ثم اللغة الأخرى.
        var attempts: [(locale: String, onDevice: Bool)] = []
        if let first = locales.first {
            if supportsOnDevice(localeIdentifier: first) { attempts.append((first, true)) }
            attempts.append((first, false))
        }
        for locale in locales.dropFirst() { attempts.append((locale, false)) }

        var bestPartial: TranscriptionOutcome? = nil
        var lastError: Error = TranscriptionError.recognizerUnavailable(localeIdentifier)
        for attempt in attempts {
            do {
                let outcome = try await runAttempt(url: url, locale: attempt.locale,
                                                   onDevice: attempt.onDevice,
                                                   contextual: contextual,
                                                   timeout: max(30, duration * 2 + 20),
                                                   onPartial: onPartial)
                // نتيجة جزئية هزيلة من محاولة مبكرة لا تحجب محاولة أفضل لاحقة
                let words = outcome.text.split(separator: " ").count
                if outcome.partialFallback && words < 3 && words * 3 < targetWordCount {
                    if bestPartial == nil { bestPartial = outcome }
                    continue
                }
                return outcome
            } catch {
                lastError = error
                if let partial = (error as? PartialResultError)?.outcome, bestPartial == nil {
                    bestPartial = partial
                }
            }
        }
        if let bestPartial, !bestPartial.text.isEmpty { return bestPartial }
        throw lastError
    }

    /// بدائل داخل لغة التعلم فقط: إسباني لا يسقط لإنجليزي أبدًا.
    private static func uniqueLocales(preferred: String) -> [String] {
        let language: LearningLanguage = preferred.hasPrefix("es")
            ? .spanish : .english
        var seen: [String] = []
        for locale in [preferred] + language.voiceLocales
        where !seen.contains(locale) {
            seen.append(locale)
        }
        return seen
    }

    private static func contextualStrings(from targetText: String) -> [String] {
        var seen = Set<String>()
        var words: [String] = []
        for raw in targetText.components(separatedBy: CharacterSet.alphanumerics.inverted) {
            let word = raw.lowercased()
            if word.count > 2 && !seen.contains(word) {
                seen.insert(word)
                words.append(word)
            }
            if words.count >= 80 { break }
        }
        return words
    }

    private static func audioDuration(url: URL) -> TimeInterval {
        if let file = try? AVAudioFile(forReading: url) {
            return Double(file.length) / file.fileFormat.sampleRate
        }
        return 0
    }

    // MARK: محاولة واحدة بمهلة ونتائج جزئية محفوظة

    private struct PartialResultError: Error { let outcome: TranscriptionOutcome }

    private final class AttemptBox {
        let lock = NSLock()
        var resumed = false
        var bestText = ""
        var bestSegments: [SegmentInfo] = []
        var task: SFSpeechRecognitionTask?
    }

    private static func runAttempt(url: URL, locale: String, onDevice: Bool,
                                   contextual: [String], timeout: TimeInterval,
                                   onPartial: (@MainActor (String) -> Void)?) async throws -> TranscriptionOutcome {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: locale)),
              recognizer.isAvailable else {
            throw TranscriptionError.recognizerUnavailable(locale)
        }
        let request = SFSpeechURLRecognitionRequest(url: url)
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.addsPunctuation = true
        request.contextualStrings = contextual
        if onDevice { request.requiresOnDeviceRecognition = true }

        let box = AttemptBox()
        return try await withCheckedThrowingContinuation { continuation in
            func finish(_ result: Result<TranscriptionOutcome, Error>) {
                box.lock.lock()
                if box.resumed { box.lock.unlock(); return }
                box.resumed = true
                box.lock.unlock()
                continuation.resume(with: result)
            }
            func outcome(partial: Bool) -> TranscriptionOutcome {
                box.lock.lock(); defer { box.lock.unlock() }
                let confidences = box.bestSegments.map { $0.confidence }.filter { $0 > 0 }
                return TranscriptionOutcome(
                    text: box.bestText, localeIdentifier: locale, onDevice: onDevice,
                    confidence: confidences.isEmpty ? nil
                        : confidences.reduce(0, +) / Double(confidences.count),
                    partialFallback: partial, segments: box.bestSegments)
            }

            box.task = recognizer.recognitionTask(with: request) { result, error in
                if let result {
                    let text = result.bestTranscription.formattedString
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if !text.isEmpty {
                        box.lock.lock()
                        // لا نستبدل نصًا أطول بنص أقصر عابر
                        if text.count >= box.bestText.count || result.isFinal {
                            box.bestText = text
                            box.bestSegments = result.bestTranscription.segments.map {
                                SegmentInfo(word: $0.substring, timestamp: $0.timestamp,
                                            duration: $0.duration,
                                            confidence: Double($0.confidence))
                            }
                        }
                        box.lock.unlock()
                        if let onPartial {
                            Task { @MainActor in onPartial(text) }
                        }
                    }
                    if result.isFinal {
                        let final = outcome(partial: false)
                        if final.text.isEmpty {
                            finish(.failure(TranscriptionError.noSpeech))
                        } else {
                            finish(.success(final))
                        }
                        return
                    }
                }
                if let error {
                    let partial = outcome(partial: true)
                    if !partial.text.isEmpty {
                        // لا نرمي ما سُمع: نمرّره ليقرر الخارج قبوله أو تجربة بديل
                        finish(.failure(PartialResultError(outcome: partial)))
                    } else {
                        finish(.failure(mapError(error, locale: locale)))
                    }
                }
            }

            // مهلة صارمة: إلغاء المهمة وإعادة أفضل جزئي بدل تعليق الواجهة
            Task {
                try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                box.lock.lock()
                let alreadyResumed = box.resumed
                box.lock.unlock()
                guard !alreadyResumed else { return }
                box.task?.cancel()
                let partial = outcome(partial: true)
                if !partial.text.isEmpty {
                    finish(.success(partial))
                } else {
                    finish(.failure(TranscriptionError.timedOut))
                }
            }
        }
    }

    private static func mapError(_ error: Error, locale: String) -> TranscriptionError {
        let nsError = error as NSError
        let description = error.localizedDescription.lowercased()
        // أكواد معروفة من خدمة التعرف على الكلام في iOS
        switch nsError.code {
        case 1110, 203: return .noSpeech                    // لا كلام مكتشف
        case 1107, 1101, 1100: return .recognizerUnavailable(locale)
        case 1700, 1701: return .notAuthorized
        default: break
        }
        if description.contains("no speech") || description.contains("no audio") {
            return .noSpeech
        }
        if description.contains("not authorized") || description.contains("denied") {
            return .notAuthorized
        }
        if description.contains("unavailable") || description.contains("network")
            || description.contains("connection") {
            return .recognizerUnavailable(locale)
        }
        if description.contains("timed out") || description.contains("timeout") {
            return .timedOut
        }
        return .failed(error.localizedDescription)
    }
}
