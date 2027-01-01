import Foundation

// MARK: - فك ترميز متسامح لملفات التقدم (التطبيق v1/v2 والموقع)
//
// ملف الموقع قد يختلف في أسماء المفاتيح (snake_case)، أو يخزّن الدقة
// كنسبة 0...100، أو التاريخ كرقم epoch، أو يغلّف الكل داخل "progress".
// أي اختلاف من هذا النوع كان يكسر الاستيراد كاملًا في v1.0 لأن
// Codable الصارم يرمي عند أول مفتاح ناقص. هنا نقرأ JSON كقيمة مرنة
// ونستخرج ما نعرفه ونتجاهل الباقي دون فقدان التقدم.

enum JSONValue: Decodable {
    case null, bool(Bool), number(Double), string(String)
    case array([JSONValue]), object([String: JSONValue])

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([JSONValue].self) { self = .array(v) }
        else if let v = try? c.decode([String: JSONValue].self) { self = .object(v) }
        else { self = .null }
    }

    var object: [String: JSONValue]? { if case .object(let o) = self { return o }; return nil }
    var array: [JSONValue]? { if case .array(let a) = self { return a }; return nil }
    var string: String? {
        switch self {
        case .string(let s): return s
        case .number(let n): return n == n.rounded() ? String(Int(n)) : String(n)
        default: return nil
        }
    }
    var double: Double? {
        switch self {
        case .number(let n): return n
        case .string(let s): return Double(s.replacingOccurrences(of: "%", with: ""))
        default: return nil
        }
    }
    var int: Int? { double.map { Int($0.rounded()) } }
    var strings: [String] { array?.compactMap { $0.string } ?? [] }
    var intMap: [String: Int] {
        guard let o = object else { return [:] }
        var out: [String: Int] = [:]
        for (k, v) in o { if let n = v.int { out[k] = n } }
        return out
    }
    var stringMap: [String: String] {
        guard let o = object else { return [:] }
        var out: [String: String] = [:]
        for (k, v) in o { if let s = v.string { out[k] = s } }
        return out
    }
    /// تاريخ بصيغ: ISO8601، أو yyyy-MM-dd، أو epoch بالثواني/المللي ثانية.
    var date: Date? {
        switch self {
        case .number(let n):
            let seconds = n > 10_000_000_000 ? n / 1000 : n
            return Date(timeIntervalSince1970: seconds)
        case .string(let s):
            let iso = ISO8601DateFormatter()
            iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = iso.date(from: s) { return d }
            iso.formatOptions = [.withInternetDateTime]
            if let d = iso.date(from: s) { return d }
            let day = DateFormatter()
            day.calendar = Calendar(identifier: .gregorian)
            day.locale = Locale(identifier: "en_US_POSIX")
            day.dateFormat = "yyyy-MM-dd"
            return day.date(from: s)
        default: return nil
        }
    }
}

extension Dictionary where Key == String, Value == JSONValue {
    /// أول مفتاح موجود من بدائل (camelCase / snake_case / أسماء الموقع).
    func pick(_ keys: [String]) -> JSONValue? {
        for key in keys { if let v = self[key] { return v } }
        return nil
    }
}

/// دقة قد تأتي 0...1 أو 0...100 — نوحّدها ونقيّدها.
func normalizedScore(_ value: Double?) -> Double {
    guard let value, value.isFinite else { return 0 }
    let scaled = value > 1 ? value / 100 : value
    return min(1, max(0, scaled))
}

extension UnitProgress {
    init(json: JSONValue) {
        self.init()
        guard let o = json.object else { return }
        if let steps = o.pick(["completedSteps", "completed_steps", "steps"])?.array {
            completedSteps = Array(Set(steps.compactMap { $0.int }
                .filter { (0...5).contains($0) })).sorted()
        }
        bestAccuracy = normalizedScore(o.pick(["bestAccuracy", "best_accuracy", "best"])?.double)
        lastAccuracy = normalizedScore(o.pick(["lastAccuracy", "last_accuracy", "last"])?.double)
        bestFluency = normalizedScore(o.pick(["bestFluency", "best_fluency"])?.double)
        attempts = max(0, o.pick(["attempts", "tries"])?.int ?? 0)
        lastStudied = o.pick(["lastStudied", "last_studied", "updatedAt", "updated_at"])?.date
    }
}

extension AssessmentResult {
    init(json: JSONValue) {
        self.init()
        guard let o = json.object else { return }
        score = normalizedScore(o.pick(["score", "overall"])?.double)
        readingAccuracy = normalizedScore(o.pick(["readingAccuracy", "reading_accuracy"])?.double)
        comprehensionScore = normalizedScore(o.pick(["comprehensionScore", "comprehension_score"])?.double)
        date = o.pick(["date", "takenAt", "taken_at"])?.date ?? Date()
        recommendationAR = o.pick(["recommendationAR", "recommendation"])?.string ?? ""
    }
}

extension ProgressExport {
    /// فك متسامح: يقبل التغليف داخل progress/data، ومفاتيح بديلة،
    /// وحقولًا ناقصة أو زائدة. يرمي فقط إن لم يكن JSON أصلًا.
    init(flexibleData data: Data) throws {
        let root = try JSONDecoder().decode(JSONValue.self, from: data)
        var obj = root.object ?? [:]
        if let wrapped = obj.pick(["progress", "data", "export"])?.object,
           obj["units"] == nil, obj["unitProgress"] == nil {
            obj = wrapped
        }
        self.init(currentLevel: "A2", units: [:], knownWords: [], wordErrors: [:],
                  drillAttempts: [:], streakDays: [])
        app = obj.pick(["app", "application"])?.string ?? "ReadToSpeakAI"
        version = obj.pick(["version", "schemaVersion", "schema_version"])?.int ?? 1
        appVersion = obj.pick(["appVersion", "app_version"])?.string ?? ""
        exportedAt = obj.pick(["exportedAt", "exported_at", "date"])?.date ?? Date()
        currentLevel = obj.pick(["currentLevel", "current_level", "level"])?.string ?? "A2"
        if let unitsObj = obj.pick(["units", "unitProgress", "unit_progress"])?.object {
            units = unitsObj.mapValues { UnitProgress(json: $0) }
        }
        knownWords = obj.pick(["knownWords", "known_words", "masteredWords"])?.strings ?? []
        wordErrors = obj.pick(["wordErrors", "word_errors", "errors"])?.intMap ?? [:]
        drillAttempts = obj.pick(["drillAttempts", "drill_attempts"])?.intMap ?? [:]
        streakDays = obj.pick(["streakDays", "streak_days", "studyDays"])?.strings ?? []
        vocabMastery = obj.pick(["vocabMastery", "vocab_mastery"])?.intMap ?? [:]
        reviewDue = obj.pick(["reviewDue", "review_due"])?.stringMap ?? [:]
        writingAnswers = obj.pick(["writingAnswers", "writing_answers"])?.stringMap ?? [:]
        if let speak = obj.pick(["speakAnswers", "speak_answers"])?.object {
            speakAnswers = speak.mapValues { $0.stringMap }
        }
        if let tests = obj.pick(["assessments", "levelTests", "level_tests"])?.object {
            assessments = tests.mapValues { AssessmentResult(json: $0) }
        }
        recognitionLocale = obj.pick(["recognitionLocale", "recognition_locale"])?.string ?? "en-US"
        voiceLocale = obj.pick(["voiceLocale", "voice_locale"])?.string ?? "en-US"
        totalUnits = obj.pick(["totalUnits", "total_units"])?.int ?? 0
    }
}
