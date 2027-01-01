import Foundation

// MARK: - قاعدة الكلمات الشخصية «كلماتي»
//
// كل كلمة لا يعرفها المتعلم تُحفظ مرة واحدة فقط (مفتاحها صورتها
// المطبّعة)، وتتراكم عليها السياقات من كل درس ظهرت فيه. المعنى يأتي
// بالترتيب: خادم AI الخاص بالموقع إن ضُبط عنوانه (معنى حسب السياق)،
// ثم قاموس حر + ترجمة آلية معلنة كمصدر، ثم مفردات المنهج على الجهاز
// دون إنترنت. إن فشل كل شيء تُحفظ الكلمة «بانتظار المعنى» مع زر إعادة
// محاولة، ولا تضيع. لا مفتاح API داخل التطبيق أبدًا.

enum WordLearningStatus: String, Codable, CaseIterable {
    case new = "new"           // جديدة
    case learning = "learning" // أتعلمها
    case known = "known"       // حفظتها
    var titleAR: String {
        switch self {
        case .new: return "جديدة"
        case .learning: return "أتعلّمها"
        case .known: return "حفظتها"
        }
    }
    var rank: Int {
        switch self {
        case .new: return 0
        case .learning: return 1
        case .known: return 2
        }
    }
}

struct WordContext: Codable, Equatable, Hashable {
    var sentenceEN: String = ""   // جملة بلغة التعلم (الاسم تاريخي)
    var sentenceAR: String = ""
    var unitID: String = ""
    var unitTitle: String = ""
    var level: String = ""
    var date: Date = Date()
    var language: String = "en"   // v4: لغة السياق، القديم إنجليزي
}

struct PersonalWord: Codable, Identifiable, Equatable {
    /// مفتاح الهوية يشمل اللغة: red الإنجليزية وred الإسبانية كلمتان
    /// منفصلتان لا تندمجان أبدًا.
    var id: String { language + ":" + Self.key(for: word) }
    var word: String
    var language: String = "en"   // v4: en/es، والقديم دون وسم إنجليزي
    var meaningAR: String = ""
    var ipa: String = ""
    var partOfSpeechAR: String = ""
    var exampleEN: String = ""
    var exampleAR: String = ""
    var synonyms: [String] = []
    var antonyms: [String] = []
    var forms: [String] = []            // تصريفات / عائلة الكلمة
    var formsAreSuggested: Bool = false // مولّدة بقواعد، تحتاج تحققًا
    var audioURL: String = ""
    var note: String = ""
    var status: WordLearningStatus = .new
    var source: String = ""             // مصدر المعنى بصراحة
    var pendingMeaning: Bool = false    // حُفظت دون معنى بانتظار الاتصال
    var level: String = ""              // مستوى أول سياق
    var contexts: [WordContext] = []
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var reviewStage: Int = 0            // 0...5
    var reviewDue: String = ""          // yyyy-MM-dd
    var reviewCount: Int = 0
    var correctCount: Int = 0

    /// مفتاح منع التكرار: حروف صغيرة، بلا ترقيم طرفي (بما فيه ¿¡)،
    /// مسافات موحدة. اللكنات وñ وü تبقى كما هي لأنها جزء من الكلمة
    /// الإسبانية: año لا تساوي ano، وsí لا تساوي si في الحفظ.
    static func key(for raw: String) -> String {
        var text = raw.lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.trimmingCharacters(
            in: CharacterSet(charactersIn: ".,!?;:\"'()[]{}¿¡«»"))
        if text.hasSuffix("'s") { text = String(text.dropLast(2)) }
        return text.split(separator: " ").joined(separator: " ")
    }

    var learningLanguage: LearningLanguage { LearningLanguage.from(language) }

    var isDueToday: Bool {
        !reviewDue.isEmpty && reviewDue <= ProgressStore.dayString(Date())
    }

    /// دمج نسختين من الكلمة نفسها (استيراد/مزامنة): لا حذف، السياقات
    /// تتحد، والحالة والإتقان يتقدمان ولا يتراجعان، والفراغات تُملأ.
    func merged(with other: PersonalWord) -> PersonalWord {
        var result = self
        if result.meaningAR.isEmpty { result.meaningAR = other.meaningAR }
        if result.ipa.isEmpty { result.ipa = other.ipa }
        if result.partOfSpeechAR.isEmpty { result.partOfSpeechAR = other.partOfSpeechAR }
        if result.exampleEN.isEmpty {
            result.exampleEN = other.exampleEN
            result.exampleAR = other.exampleAR
        }
        result.synonyms = Array(Set(result.synonyms + other.synonyms)).sorted()
        result.antonyms = Array(Set(result.antonyms + other.antonyms)).sorted()
        if result.forms.isEmpty {
            result.forms = other.forms
            result.formsAreSuggested = other.formsAreSuggested
        }
        if result.audioURL.isEmpty { result.audioURL = other.audioURL }
        if result.note.isEmpty { result.note = other.note }
        if other.status.rank > result.status.rank { result.status = other.status }
        if result.source.isEmpty { result.source = other.source }
        result.pendingMeaning = result.meaningAR.isEmpty
        if result.level.isEmpty { result.level = other.level }
        var seen = Set(result.contexts.map { $0.sentenceEN + "|" + $0.unitID })
        for context in other.contexts
        where !seen.contains(context.sentenceEN + "|" + context.unitID) {
            result.contexts.append(context)
            seen.insert(context.sentenceEN + "|" + context.unitID)
        }
        result.createdAt = min(result.createdAt, other.createdAt)
        result.updatedAt = max(result.updatedAt, other.updatedAt)
        result.reviewStage = max(result.reviewStage, other.reviewStage)
        if result.reviewDue.isEmpty
            || (!other.reviewDue.isEmpty && other.reviewDue < result.reviewDue) {
            result.reviewDue = other.reviewDue
        }
        result.reviewCount = max(result.reviewCount, other.reviewCount)
        result.correctCount = max(result.correctCount, other.correctCount)
        return result
    }

    enum CodingKeys: String, CodingKey {
        case word, language, meaningAR, ipa, partOfSpeechAR, exampleEN, exampleAR
        case synonyms, antonyms, forms, formsAreSuggested, audioURL, note
        case status, source, pendingMeaning, level, contexts
        case createdAt, updatedAt, reviewStage, reviewDue
        case reviewCount, correctCount
    }

    init(word: String) { self.word = word }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        word = try c.decodeIfPresent(String.self, forKey: .word) ?? ""
        language = LearningLanguage.from(
            try c.decodeIfPresent(String.self, forKey: .language)).rawValue
        meaningAR = try c.decodeIfPresent(String.self, forKey: .meaningAR) ?? ""
        ipa = try c.decodeIfPresent(String.self, forKey: .ipa) ?? ""
        partOfSpeechAR = try c.decodeIfPresent(String.self, forKey: .partOfSpeechAR) ?? ""
        exampleEN = try c.decodeIfPresent(String.self, forKey: .exampleEN) ?? ""
        exampleAR = try c.decodeIfPresent(String.self, forKey: .exampleAR) ?? ""
        synonyms = try c.decodeIfPresent([String].self, forKey: .synonyms) ?? []
        antonyms = try c.decodeIfPresent([String].self, forKey: .antonyms) ?? []
        forms = try c.decodeIfPresent([String].self, forKey: .forms) ?? []
        formsAreSuggested = try c.decodeIfPresent(Bool.self, forKey: .formsAreSuggested) ?? false
        audioURL = try c.decodeIfPresent(String.self, forKey: .audioURL) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        status = try c.decodeIfPresent(WordLearningStatus.self, forKey: .status) ?? .new
        source = try c.decodeIfPresent(String.self, forKey: .source) ?? ""
        pendingMeaning = try c.decodeIfPresent(Bool.self, forKey: .pendingMeaning) ?? false
        level = try c.decodeIfPresent(String.self, forKey: .level) ?? ""
        contexts = try c.decodeIfPresent([WordContext].self, forKey: .contexts) ?? []
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        reviewStage = try c.decodeIfPresent(Int.self, forKey: .reviewStage) ?? 0
        reviewDue = try c.decodeIfPresent(String.self, forKey: .reviewDue) ?? ""
        reviewCount = try c.decodeIfPresent(Int.self, forKey: .reviewCount) ?? 0
        correctCount = try c.decodeIfPresent(Int.self, forKey: .correctCount) ?? 0
    }
}

// MARK: - المراجعة المتباعدة واختبار الحفظ (منطق نقي قابل للاختبار)

enum ReviewGrade: String, CaseIterable {
    case again, hard, good, easy
    var titleAR: String {
        switch self {
        case .again: return "نسيتها"
        case .hard: return "صعبة"
        case .good: return "تذكّرتها"
        case .easy: return "سهلة"
        }
    }
}

enum WordSRS {
    static let intervals = [1, 3, 7, 14, 30]

    /// المرحلة التالية وموعد المراجعة بعد كم يوم.
    static func next(stage: Int, grade: ReviewGrade) -> (stage: Int, days: Int) {
        let current = min(max(stage, 0), 5)
        switch grade {
        case .again:
            return (0, 1)
        case .hard:
            let nextStage = max(1, current)
            return (nextStage, intervals[min(nextStage, 5) - 1])
        case .good:
            let nextStage = min(5, current + 1)
            return (nextStage, intervals[nextStage - 1])
        case .easy:
            let nextStage = min(5, current + 2)
            return (nextStage, intervals[nextStage - 1])
        }
    }

    static func status(stage: Int, grade: ReviewGrade) -> WordLearningStatus {
        if grade == .again { return .learning }
        return stage >= 4 ? .known : .learning
    }
}

// MARK: - البحث عن معنى كلمة

struct WordLookupOutcome {
    var word: PersonalWord
    var messageAR: String   // شرح صريح للمصدر أو سبب غياب المعنى
}

enum WordLookupService {
    /// بحث كامل: خادم AI المضبوط أولًا، ثم قاموس حر + ترجمة آلية،
    /// ثم مفردات المنهج على الجهاز. لا يرمي أبدًا؛ عند الفشل الكامل
    /// يعيد كلمة محفوظة بانتظار المعنى مع سبب واضح.
    static func lookup(term: String, context: WordContext?,
                       level: CEFRLevel, serverURLString: String,
                       language: LearningLanguage = .english) async -> WordLookupOutcome {
        let clean = term.trimmingCharacters(in: .whitespacesAndNewlines)
        var result = PersonalWord(word: clean)
        result.language = language.rawValue
        result.level = context?.level ?? level.rawValue
        if let context, !context.sentenceEN.isEmpty {
            result.contexts = [context]
        }
        result.reviewDue = ProgressStore.dayString(
            Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date())

        // ١) خادم AI الخاص بالموقع: معنى عربي حسب السياق
        if let url = httpsURL(serverURLString),
           let fromServer = await lookupOnServer(url: url, term: clean,
                                                 context: context, level: level,
                                                 language: language) {
            result = apply(fromServer, to: result)
            result.source = "ذكاء اصطناعي عبر خادم موقعك، حسب سياق الجملة"
            result.pendingMeaning = result.meaningAR.isEmpty
            return WordLookupOutcome(
                word: result,
                messageAR: "المعنى من خادم AI الخاص بموقعك وحسب سياق الجملة. حُفظت الكلمة في «كلماتي».")
        }

        // ٢) للإسبانية: مفردات المنهج على الجهاز أولًا (معنى ومثال
        // مترجم دون إنترنت)، لأن القاموس الحر المتاح إنجليزي.
        if language == .spanish,
           let offline = offlineVocabularyMatch(term: clean, language: language) {
            result.meaningAR = offline.meaningAR
            result.exampleEN = offline.phrase
            result.exampleAR = offline.exampleAR
            result.source = "مفردات منهج الإسبانية على الجهاز (دون إنترنت)"
            result.pendingMeaning = false
            return WordLookupOutcome(
                word: result,
                messageAR: "وجدنا الكلمة في مفردات منهج الإسبانية على جهازك دون إنترنت. حُفظت في «كلماتي» الإسبانية.")
        }

        // ٣) قاموس حر إنجليزي (نطق IPA وصوت ونوع ومرادفات) + ترجمة آلية
        if language == .english,
           let fromDictionary = await lookupInFreeDictionary(term: clean) {
            result = apply(fromDictionary, to: result)
            if result.meaningAR.isEmpty {
                result.meaningAR = await translateToArabic(clean, language: language) ?? ""
            }
            if !result.exampleEN.isEmpty, result.exampleAR.isEmpty {
                result.exampleAR = await translateToArabic(result.exampleEN, language: language) ?? ""
            }
            result.source = "قاموس حر على الإنترنت + ترجمة آلية للمعنى العربي"
            result.pendingMeaning = result.meaningAR.isEmpty
            return WordLookupOutcome(
                word: result,
                messageAR: result.pendingMeaning
                    ? "وجدنا النطق ونوع الكلمة من قاموس حر، لكن الترجمة العربية لم تصل. حُفظت الكلمة ويمكنك إعادة المحاولة أو كتابة المعنى بنفسك."
                    : "النطق والنوع والمرادفات من قاموس حر، والمعنى العربي ترجمة آلية قد تحتاج مراجعة في سياقك. حُفظت الكلمة في «كلماتي».")
        }

        // ٤) ترجمة آلية وحدها بلغة التعلم (تنفع للعبارات)
        if let translated = await translateToArabic(clean, language: language),
           !translated.isEmpty {
            result.meaningAR = translated
            result.partOfSpeechAR = clean.contains(" ") ? "عبارة" : ""
            result.source = "ترجمة آلية على الإنترنت"
            result.pendingMeaning = false
            return WordLookupOutcome(
                word: result,
                messageAR: "المعنى ترجمة آلية قد تحتاج مراجعة في سياقك. حُفظت الكلمة في «كلماتي»، ويمكنك تعديل المعنى من صفحتها.")
        }

        // ٥) مفردات المنهج على الجهاز — تعمل دون إنترنت
        if let offline = offlineVocabularyMatch(term: clean, language: language) {
            result.meaningAR = offline.meaningAR
            result.exampleEN = offline.phrase
            result.exampleAR = offline.exampleAR
            result.source = "مفردات منهج التطبيق على الجهاز (دون إنترنت)"
            result.pendingMeaning = false
            return WordLookupOutcome(
                word: result,
                messageAR: "وجدنا الكلمة في مفردات المنهج على جهازك دون إنترنت. حُفظت في «كلماتي».")
        }

        // ٦) لا اتصال ولا نتيجة: تُحفظ بانتظار المعنى ولا تضيع
        result.pendingMeaning = true
        result.source = ""
        return WordLookupOutcome(
            word: result,
            messageAR: "تعذّر جلب المعنى الآن (لا اتصال أو لا نتيجة). حُفظت الكلمة في «كلماتي» بانتظار المعنى: أعد المحاولة عند الاتصال، أو اكتب المعنى بنفسك من صفحة الكلمة.")
    }

    private static func apply(_ fields: PersonalWord, to base: PersonalWord) -> PersonalWord {
        var result = base
        if !fields.meaningAR.isEmpty { result.meaningAR = fields.meaningAR }
        if !fields.ipa.isEmpty { result.ipa = fields.ipa }
        if !fields.partOfSpeechAR.isEmpty { result.partOfSpeechAR = fields.partOfSpeechAR }
        if !fields.exampleEN.isEmpty {
            result.exampleEN = fields.exampleEN
            result.exampleAR = fields.exampleAR
        }
        result.synonyms = fields.synonyms
        result.antonyms = fields.antonyms
        result.forms = fields.forms
        result.formsAreSuggested = fields.formsAreSuggested
        result.audioURL = fields.audioURL
        return result
    }

    private static func httpsURL(_ string: String) -> URL? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), url.scheme == "https" else { return nil }
        return url
    }

    /// عقد الخادم في docs/AI-SERVER.md: POST بنفس عنوان المحادثة مع
    /// task=word-lookup، والرد حقول معنى/IPA/نوع/مثال/مرادفات/تصريفات
    /// (يقبل camelCase وsnake_case، أو JSON داخل reply).
    private static func lookupOnServer(url: URL, term: String,
                                       context: WordContext?,
                                       level: CEFRLevel,
                                       language: LearningLanguage) async -> PersonalWord? {
        var request = URLRequest(url: url, timeoutInterval: 25)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "task": "word-lookup",
            "word": term,
            "context": context?.sentenceEN ?? "",
            "level": level.rawValue,
            "language": language.rawValue,
            "app": "ReadToSpeakAI-iOS",
            "version": "1.4.0",
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return nil }
        request.httpBody = data
        guard let (responseData, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              var json = (try? JSONSerialization.jsonObject(with: responseData)) as? [String: Any]
        else { return nil }
        // خادم محادثة قد يعيد JSON داخل reply
        if json["meaningAR"] == nil, json["meaning_ar"] == nil,
           let reply = json["reply"] as? String,
           let inner = reply.data(using: .utf8),
           let parsed = (try? JSONSerialization.jsonObject(with: inner)) as? [String: Any] {
            json = parsed
        }
        func text(_ keys: [String]) -> String {
            for key in keys {
                if let value = json[key] as? String, !value.isEmpty { return value }
            }
            return ""
        }
        func list(_ keys: [String]) -> [String] {
            for key in keys {
                if let values = json[key] as? [String] { return values }
                if let value = json[key] as? String, !value.isEmpty {
                    return value.split(separator: ",").map {
                        $0.trimmingCharacters(in: .whitespaces)
                    }
                }
            }
            return []
        }
        var fields = PersonalWord(word: term)
        fields.meaningAR = text(["meaningAR", "meaning_ar", "arabic", "meaning"])
        fields.ipa = text(["ipa", "phonetic", "pronunciation"])
        fields.partOfSpeechAR = text(["partOfSpeechAR", "part_of_speech_ar",
                                      "partOfSpeech", "part_of_speech", "pos"])
        fields.exampleEN = text(["exampleEN", "example_en", "example"])
        fields.exampleAR = text(["exampleAR", "example_ar", "exampleTranslation"])
        fields.synonyms = list(["synonyms"])
        fields.antonyms = list(["antonyms"])
        fields.forms = list(["forms", "family", "wordFamily", "word_family"])
        fields.audioURL = text(["audioURL", "audio_url", "audio"])
        return fields.meaningAR.isEmpty ? nil : fields
    }

    /// قاموس حر بلا مفتاح: api.dictionaryapi.dev
    private static func lookupInFreeDictionary(term: String) async -> PersonalWord? {
        let key = PersonalWord.key(for: term)
        guard !key.contains(" "),
              let encoded = key.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://api.dictionaryapi.dev/api/v2/entries/en/\(encoded)")
        else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let entries = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]],
              let entry = entries.first
        else { return nil }

        var fields = PersonalWord(word: term)
        if let phonetic = entry["phonetic"] as? String { fields.ipa = phonetic }
        if let phonetics = entry["phonetics"] as? [[String: Any]] {
            for item in phonetics {
                if fields.ipa.isEmpty, let text = item["text"] as? String {
                    fields.ipa = text
                }
                if fields.audioURL.isEmpty, let audio = item["audio"] as? String,
                   !audio.isEmpty {
                    fields.audioURL = audio.hasPrefix("//") ? "https:" + audio : audio
                }
            }
        }
        var synonyms: [String] = []
        var antonyms: [String] = []
        if let meanings = entry["meanings"] as? [[String: Any]] {
            for meaning in meanings {
                if fields.partOfSpeechAR.isEmpty,
                   let pos = meaning["partOfSpeech"] as? String {
                    fields.partOfSpeechAR = arabicPartOfSpeech(pos)
                }
                synonyms += (meaning["synonyms"] as? [String]) ?? []
                antonyms += (meaning["antonyms"] as? [String]) ?? []
                if let definitions = meaning["definitions"] as? [[String: Any]] {
                    for definition in definitions {
                        synonyms += (definition["synonyms"] as? [String]) ?? []
                        antonyms += (definition["antonyms"] as? [String]) ?? []
                        if fields.exampleEN.isEmpty,
                           let example = definition["example"] as? String {
                            fields.exampleEN = example
                        }
                    }
                }
            }
        }
        fields.synonyms = Array(Set(synonyms)).sorted().prefix(8).map { $0 }
        fields.antonyms = Array(Set(antonyms)).sorted().prefix(8).map { $0 }
        fields.forms = suggestedForms(word: key, partOfSpeechAR: fields.partOfSpeechAR)
        fields.formsAreSuggested = !fields.forms.isEmpty
        let hasSomething = !fields.ipa.isEmpty || !fields.partOfSpeechAR.isEmpty
            || !fields.exampleEN.isEmpty
        return hasSomething ? fields : nil
    }

    /// ترجمة آلية حرة بلا مفتاح (MyMemory) — تُعلن كمصدر دائمًا.
    private static func translateToArabic(_ text: String,
                                          language: LearningLanguage = .english) async -> String? {
        let trimmed = String(text.prefix(450))
        var components = URLComponents(string: "https://api.mymemory.translated.net/get")
        components?.queryItems = [
            URLQueryItem(name: "q", value: trimmed),
            URLQueryItem(name: "langpair", value: "\(language.rawValue)|ar"),
        ]
        guard let url = components?.url else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let responseData = json["responseData"] as? [String: Any],
              let translated = responseData["translatedText"] as? String
        else { return nil }
        let clean = translated.trimmingCharacters(in: .whitespacesAndNewlines)
        // خدمة الترجمة تعيد النص نفسه عند الفشل أحيانًا
        guard !clean.isEmpty, clean.lowercased() != trimmed.lowercased(),
              !clean.uppercased().contains("INVALID") else { return nil }
        return clean
    }

    static func arabicPartOfSpeech(_ pos: String) -> String {
        switch pos.lowercased() {
        case "noun": return "اسم"
        case "verb": return "فعل"
        case "adjective": return "صفة"
        case "adverb": return "ظرف"
        case "pronoun": return "ضمير"
        case "preposition": return "حرف جر"
        case "conjunction": return "حرف عطف"
        case "interjection": return "تعجّب"
        case "determiner": return "محدّد"
        default: return pos
        }
    }

    /// تصريفات مقترحة بقواعد منتظمة فقط، وتُعرض مع تنبيه للتحقق.
    static func suggestedForms(word: String, partOfSpeechAR: String) -> [String] {
        let base = PersonalWord.key(for: word)
        guard !base.contains(" "), base.count >= 3 else { return [] }
        func doubled(_ stem: String) -> String {
            guard let last = stem.last, !"aeiouwxy".contains(last),
                  stem.count >= 3 else { return stem }
            let chars = Array(stem)
            let vowels = "aeiou"
            if !vowels.contains(chars[chars.count - 3]),
               vowels.contains(chars[chars.count - 2]) {
                return stem + String(last)
            }
            return stem
        }
        switch partOfSpeechAR {
        case "فعل":
            let third: String
            if base.hasSuffix("y"), let before = base.dropLast().last,
               !"aeiou".contains(before) {
                third = String(base.dropLast()) + "ies"
            } else if base.hasSuffix("s") || base.hasSuffix("x")
                        || base.hasSuffix("ch") || base.hasSuffix("sh") {
                third = base + "es"
            } else { third = base + "s" }
            let past: String
            if base.hasSuffix("e") { past = base + "d" }
            else if base.hasSuffix("y"), let before = base.dropLast().last,
                    !"aeiou".contains(before) {
                past = String(base.dropLast()) + "ied"
            } else { past = doubled(base) + "ed" }
            let ing = base.hasSuffix("ie")
                ? String(base.dropLast(2)) + "ying"
                : (base.hasSuffix("e") && !base.hasSuffix("ee")
                   ? String(base.dropLast()) + "ing"
                   : doubled(base) + "ing")
            return Array(Set([third, past, ing])).sorted()
        case "اسم":
            if base.hasSuffix("y"), let before = base.dropLast().last,
               !"aeiou".contains(before) {
                return [String(base.dropLast()) + "ies"]
            }
            if base.hasSuffix("s") || base.hasSuffix("x")
                || base.hasSuffix("ch") || base.hasSuffix("sh") {
                return [base + "es"]
            }
            return [base + "s"]
        case "صفة":
            if base.hasSuffix("e") { return [base + "r", base + "st"] }
            if base.hasSuffix("y"), let before = base.dropLast().last,
               !"aeiou".contains(before) {
                let stem = String(base.dropLast())
                return [stem + "ier", stem + "iest"]
            }
            if base.count <= 6 {
                let stem = doubled(base)
                return [stem + "er", stem + "est"]
            }
            return ["more " + base, "most " + base]
        default:
            return []
        }
    }

    /// بحث دون إنترنت في مفردات منهج لغة التعلم وحدها: 462 مفردة
    /// إنجليزية أو 288 إسبانية، فلا تختلط معاني اللغتين. مطابقة
    /// الإسبانية تتسامح مع غياب اللكنة في البحث فقط (medico ← médico)
    /// لكنها لا تدمج ñ مع n أبدًا.
    static func offlineVocabularyMatch(term: String,
                                       language: LearningLanguage = .english) -> VocabItem? {
        let key = PersonalWord.key(for: term)
        var variants = [key]
        let suffixes = language == .english
            ? ["ies", "es", "s", "ing", "ed", "er", "est", "ly"]
            : ["ando", "iendo", "ados", "adas", "ado", "ada", "es", "s"]
        for suffix in suffixes {
            if key.hasSuffix(suffix), key.count > suffix.count + 2 {
                variants.append(String(key.dropLast(suffix.count)))
            }
        }
        if key.hasSuffix("ies") { variants.append(String(key.dropLast(3)) + "y") }
        if key.hasSuffix("ied") { variants.append(String(key.dropLast(3)) + "y") }
        let foldedVariants = Set(variants.map { accentFolded($0) })
        for unit in Content.units(for: language) {
            for item in unit.vocabulary {
                let itemKey = PersonalWord.key(for: item.word)
                if variants.contains(itemKey)
                    || foldedVariants.contains(accentFolded(itemKey)) {
                    return item
                }
            }
        }
        return nil
    }

    /// طيّ اللكنات للمطابقة فقط مع إبقاء ñ حرفًا مستقلًا.
    static func accentFolded(_ text: String) -> String {
        let map: [Character: Character] = [
            "á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u",
        ]
        return String(text.map { map[$0] ?? $0 })
    }
}
