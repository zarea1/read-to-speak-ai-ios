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
        // ملف كلمات فقط كمصفوفة عارية: [{word: ...}, ...]
        if root.array != nil {
            obj = ["app": .string("ReadToSpeakAI"),
                   "personalWords": root]
        }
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
        personalWords = PersonalWord.list(
            from: obj.pick(["personalWords", "personal_words", "myWords",
                            "my_words", "wordBank", "word_bank", "words"]))
    }
}

// MARK: - فك قاعدة الكلمات الشخصية بصيغ متسامحة (التطبيق والموقع)

extension WordContext {
    init(json: JSONValue) {
        self.init()
        guard let o = json.object else { return }
        sentenceEN = o.pick(["sentenceEN", "sentence_en", "sentence", "context"])?.string ?? ""
        sentenceAR = o.pick(["sentenceAR", "sentence_ar", "translation"])?.string ?? ""
        unitID = o.pick(["unitID", "unit_id", "unitId"])?.string ?? ""
        unitTitle = o.pick(["unitTitle", "unit_title", "lesson", "source"])?.string ?? ""
        level = o.pick(["level"])?.string ?? ""
        date = o.pick(["date", "addedAt", "added_at"])?.date ?? Date()
    }
}

extension PersonalWord {
    /// يقبل صيغة التطبيق v3 وصيغ موقع محتملة: مفاتيح snake_case،
    /// حالة نصية عربية/إنجليزية، سياقات كقائمة أو نص واحد.
    init(json: JSONValue, fallbackWord: String = "") {
        self.init(word: fallbackWord)
        if let meaning = json.string {
            // صيغة مختصرة: {"word": "المعنى"}
            meaningAR = meaning
            pendingMeaning = meaning.isEmpty
            return
        }
        guard let o = json.object else { return }
        word = o.pick(["word", "term", "text", "english"])?.string ?? fallbackWord
        meaningAR = o.pick(["meaningAR", "meaning_ar", "arabic", "meaning",
                            "translationAR", "translation"])?.string ?? ""
        ipa = o.pick(["ipa", "phonetic", "pronunciation"])?.string ?? ""
        partOfSpeechAR = o.pick(["partOfSpeechAR", "part_of_speech_ar",
                                 "partOfSpeech", "part_of_speech", "pos"])?.string ?? ""
        exampleEN = o.pick(["exampleEN", "example_en", "example"])?.string ?? ""
        exampleAR = o.pick(["exampleAR", "example_ar",
                            "exampleTranslation", "example_translation"])?.string ?? ""
        synonyms = o.pick(["synonyms"])?.strings ?? []
        antonyms = o.pick(["antonyms"])?.strings ?? []
        forms = o.pick(["forms", "family", "wordFamily", "word_family"])?.strings ?? []
        if case .bool(let suggested) = o.pick(["formsAreSuggested",
                                               "forms_are_suggested"]) ?? .null {
            formsAreSuggested = suggested
        }
        audioURL = o.pick(["audioURL", "audio_url", "audio"])?.string ?? ""
        note = o.pick(["note", "notes"])?.string ?? ""
        let rawStatus = (o.pick(["status", "state"])?.string ?? "").lowercased()
        switch rawStatus {
        case "known", "mastered", "حفظتها", "متقنة": status = .known
        case "learning", "أتعلّمها", "اتعلمها": status = .learning
        default: status = .new
        }
        source = o.pick(["source"])?.string ?? ""
        level = o.pick(["level"])?.string ?? ""
        if let contextsArray = o.pick(["contexts"])?.array {
            contexts = contextsArray.map { WordContext(json: $0) }
                .filter { !$0.sentenceEN.isEmpty }
        }
        if contexts.isEmpty,
           let sentence = o.pick(["contextSentence", "context_sentence",
                                  "sentenceEN", "sentence"])?.string,
           !sentence.isEmpty {
            contexts = [WordContext(
                sentenceEN: sentence,
                sentenceAR: o.pick(["sentenceAR", "sentence_ar"])?.string ?? "",
                unitID: o.pick(["unitID", "unit_id"])?.string ?? "",
                unitTitle: o.pick(["unitTitle", "unit_title", "lesson"])?.string ?? "",
                level: level, date: Date())]
        }
        createdAt = o.pick(["createdAt", "created_at", "addedAt", "added_at",
                            "date"])?.date ?? Date()
        updatedAt = o.pick(["updatedAt", "updated_at"])?.date ?? createdAt
        reviewStage = min(5, max(0, o.pick(["reviewStage", "review_stage",
                                            "stage", "mastery"])?.int ?? 0))
        if let due = o.pick(["reviewDue", "review_due", "dueDate", "due"]) {
            if let date = due.date {
                reviewDue = ProgressStore.dayString(date)
            } else {
                reviewDue = due.string ?? ""
            }
        }
        reviewCount = max(0, o.pick(["reviewCount", "review_count"])?.int ?? 0)
        correctCount = max(0, o.pick(["correctCount", "correct_count"])?.int ?? 0)
        if case .bool(let pending) = o.pick(["pendingMeaning",
                                             "pending_meaning"]) ?? .null {
            pendingMeaning = pending
        } else {
            pendingMeaning = meaningAR.isEmpty
        }
    }

    /// فك قائمة كلمات من مصفوفة أو قاموس كلمة ← بيانات.
    static func list(from json: JSONValue?) -> [PersonalWord] {
        guard let json else { return [] }
        if let array = json.array {
            return array.map { PersonalWord(json: $0) }
                .filter { !$0.word.trimmingCharacters(in: .whitespaces).isEmpty }
        }
        if let object = json.object {
            return object.map { PersonalWord(json: $0.value, fallbackWord: $0.key) }
                .filter { !$0.word.trimmingCharacters(in: .whitespaces).isEmpty }
        }
        return []
    }
}
