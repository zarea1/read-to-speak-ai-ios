import Foundation

// MARK: - تحليل القراءة: محاذاة ذكية لا تعاقب بسلسلة
//
// عيوب v1.0 التي يعالجها هذا الملف:
// ١) مطابقة جشعة بمؤشر واحد: حذف أو إضافة كلمة مبكرة كان يزيح البحث
//    فيُحسب باقي النص خطأ. الآن محاذاة Needleman–Wunsch كاملة تختار
//    أرخص تفسير (مطابقة/قرب/استبدال/حذف/إضافة) لكل كلمة على حدة.
// ٢) "don't" كانت تنقسم don+t فلا تطابق "do not"، و"six" لا تطابق "6"،
//    و"neighbour" لا تطابق "neighbor". الآن تطبيع للاختصارات والأرقام
//    والترقيم والإملاء البريطاني/الأمريكي قبل المقارنة.
// ٣) المتشابهات صوتيًا (there/their) وأخطاء حرف واحد كانت صفرًا كاملًا؛
//    الآن درجة قرب جزئية مع إظهار ما سُمع فعلًا وتصحيح عملي.

enum ReadingAnalyzer {

    // MARK: واجهة عامة

    static func analyze(target: String, outcome: TranscriptionOutcome,
                        duration: TimeInterval,
                        language: LearningLanguage = .english) -> SpeechAnalysis {
        var analysis = analyze(target: target, transcript: outcome.text,
                               duration: duration, segments: outcome.segments,
                               confidence: outcome.confidence, language: language)
        analysis.localeUsed = outcome.localeIdentifier
        analysis.usedOnDevice = outcome.onDevice
        analysis.partialFallback = outcome.partialFallback
        return analysis
    }

    static func analyze(target: String, transcript: String, duration: TimeInterval,
                        segments: [SegmentInfo] = [],
                        confidence: Double? = nil,
                        language: LearningLanguage = .english) -> SpeechAnalysis {
        let targetDisplay = displayWords(target, language: language)
        let spokenDisplay = displayWords(transcript, language: language)
        let targetTokens = tokenize(targetDisplay, language: language)
        let spokenTokens = tokenize(spokenDisplay, language: language)

        let ops = align(target: targetTokens.map { $0.canonical },
                        spoken: spokenTokens.map { $0.canonical },
                        language: language)

        // تجميع نتائج الرموز على مستوى كلمة العرض الأصلية
        var statusByDisplay: [Int: WordStatus] = [:]
        var heardByDisplay: [Int: [String]] = [:]
        var extraWords: [String] = []
        var credit = 0.0
        var correctOrNear = 0
        var substitutedCount = 0

        func rank(_ s: WordStatus) -> Int {
            switch s { case .correct: return 0; case .near: return 1
                       case .substituted: return 2; case .missing: return 3 }
        }
        func merge(display: Int, status: WordStatus, heard: String?) {
            if let existing = statusByDisplay[display], rank(existing) >= rank(status) {
                // نبقي الأسوأ، لكن نسجّل ما سُمع إن وُجد
            } else {
                statusByDisplay[display] = status
            }
            if let heard { heardByDisplay[display, default: []].append(heard) }
        }

        for op in ops {
            switch op {
            case .match(let t, let s, let cost):
                let status: WordStatus = cost == 0 ? .correct
                    : (cost < 1 ? .near : .substituted)
                if cost < 1 { correctOrNear += 1 } else { substitutedCount += 1 }
                credit += cost >= 1 ? 0 : (1 - cost)
                merge(display: targetTokens[t].display, status: status,
                      heard: status == .correct ? nil : spokenDisplay[spokenTokens[s].display])
            case .missing(let t):
                merge(display: targetTokens[t].display, status: .missing, heard: nil)
            case .extra(let s):
                extraWords.append(spokenDisplay[spokenTokens[s].display])
            }
        }

        let wordResults = targetDisplay.enumerated().map { index, word in
            WordResult(word: word,
                       status: statusByDisplay[index] ?? .missing,
                       heard: heardByDisplay[index]?.joined(separator: " "))
        }
        let missing = uniqueInOrder(wordResults.filter { $0.status == .missing }.map { $0.word })
        let substitutions = wordResults.filter { $0.status == .substituted }
            .map { WordPair(target: $0.word, heard: $0.heard ?? "") }
        let near = wordResults.filter { $0.status == .near }
            .map { WordPair(target: $0.word, heard: $0.heard ?? "") }

        let targetCount = max(1, targetTokens.count)
        let spokenCount = max(1, spokenTokens.count)
        let accuracy = min(1, credit / Double(targetCount))
        let completeness = Double(correctOrNear) / Double(targetCount)
        let precision = min(1, credit / Double(spokenCount))

        // الوقفات من توقيتات المقاطع إن توفرت
        var pauseCount = 0
        var longestPause = 0.0
        if segments.count > 1 {
            let sorted = segments.sorted { $0.timestamp < $1.timestamp }
            for i in 1..<sorted.count {
                let gap = sorted[i].timestamp - (sorted[i - 1].timestamp + sorted[i - 1].duration)
                if gap > 0.6 { pauseCount += 1; longestPause = max(longestPause, gap) }
            }
        }

        let effectiveDuration = duration > 0 ? duration
            : (segments.map { $0.timestamp + $0.duration }.max() ?? 0)
        let minutes = max(effectiveDuration, 1) / 60.0
        let wpm = Double(spokenTokens.count) / minutes
        let speedScore: Double
        switch wpm {
        case 90...160: speedScore = 1.0
        case 65..<90: speedScore = 0.8
        case 160..<200: speedScore = 0.8
        case 45..<65: speedScore = 0.55
        default: speedScore = wpm > 0 ? 0.35 : 0
        }
        let pausePenalty = min(0.25, Double(pauseCount) * 0.03)
        let fluency = max(0, min(1, 0.55 * completeness + 0.45 * speedScore - pausePenalty))
        let overall = min(1, 0.5 * accuracy + 0.2 * completeness + 0.15 * precision + 0.15 * fluency)

        var analysis = SpeechAnalysis(
            wordResults: wordResults, accuracy: accuracy, completeness: completeness,
            precision: precision, overallScore: overall, fluency: fluency,
            wordsPerMinute: wpm, missingWords: missing, extraWords: extraWords,
            substitutions: substitutions, nearWords: near, transcript: transcript)
        analysis.confidence = confidence
        analysis.pauseCount = pauseCount
        analysis.longestPause = longestPause
        analysis.feedbackAR = feedback(accuracy: accuracy, completeness: completeness,
                                       wpm: wpm, missing: missing, substitutions: substitutions,
                                       near: near, extra: extraWords, pauseCount: pauseCount,
                                       confidence: confidence)
        analysis.practiceSentences = practiceSentences(target: target, problems: missing
            + substitutions.map { $0.target })
        return analysis
    }

    // MARK: التطبيع

    /// كلمات العرض: النص كما هو مع إزالة ترقيم الأطراف وتحويل الرموز لكلمات.
    static func displayWords(_ text: String,
                             language: LearningLanguage = .english) -> [String] {
        var prepared = text
        let symbolRules: [(String, String)] = [
            ("%", " percent "), ("&", " and "), ("+", " plus "), ("=", " equals "),
            ("$", " dollars "), ("£", " pounds "), ("€", " euros "),
            ("—", " "), ("–", " "), ("…", " "), ("/", " ")
        ]
        for (symbol, word) in symbolRules {
            prepared = prepared.replacingOccurrences(of: symbol, with: word)
        }
        // ¿¡ علامتا سؤال/تعجب إسبانيتان تحيطان بالجملة، تُزالان من
        // أطراف الكلمات كغيرهما من الترقيم دون مساس باللكنات أو ñ.
        let trimSet = CharacterSet(charactersIn: ".,!?;:¿¡\"()[]{}«»“”‘’")
        return prepared.split(separator: " ").map {
            String($0).trimmingCharacters(in: trimSet)
        }.filter { !$0.isEmpty }
    }

    struct Token { let display: Int; let canonical: String }

    static func tokenize(_ display: [String],
                         language: LearningLanguage = .english) -> [Token] {
        var tokens: [Token] = []
        for (index, word) in display.enumerated() {
            for canonical in canonicalTokens(word, language: language) {
                tokens.append(Token(display: index, canonical: canonical))
            }
        }
        return tokens
    }

    /// صيغة موحّدة للمقارنة فقط؛ العرض يبقى بالنص الأصلي.
    static func canonicalTokens(_ rawWord: String,
                                language: LearningLanguage = .english) -> [String] {
        if language == .spanish { return spanishCanonicalTokens(rawWord) }
        var word = rawWord.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "‘", with: "'")
            .replacingOccurrences(of: "`", with: "'")
        // الواصلة تفصل كلمتين: well-known ← well known
        if word.contains("-") {
            return word.split(separator: "-").flatMap { canonicalTokens(String($0)) }
        }
        if let expanded = contractionMap[word] { return expanded }
        if let informal = informalMap[word] { return informal }
        // أرقام: 6 / 1,000 / 3.5 / 1st / 21st
        if let numberWords = numberToWords(word) { return numberWords }
        // لواحق الاختصار العامة
        if word.hasSuffix("n't"), word.count > 3 {
            let stem = String(word.dropLast(3))
            return [canonicalSpelling(stem), "not"]
        }
        for (suffix, expansion) in [("'re", "are"), ("'ve", "have"),
                                    ("'ll", "will"), ("'m", "am")] {
            if word.hasSuffix(suffix) {
                return [canonicalSpelling(String(word.dropLast(suffix.count))), expansion]
            }
        }
        if word.hasSuffix("'d"), word.count > 2 {
            return [canonicalSpelling(String(word.dropLast(2))), "would"]
        }
        if word.hasSuffix("'s"), word.count > 2 {
            let stem = String(word.dropLast(2))
            let pronouns: Set<String> = ["it", "that", "what", "there", "here", "who",
                                         "how", "he", "she", "this", "let"]
            if pronouns.contains(stem) { return [stem, "is"] }
            return [canonicalSpelling(stem)]   // ملكية: teacher's ← teacher
        }
        word = word.replacingOccurrences(of: "'", with: "")
        return [canonicalSpelling(word)]
    }

    // MARK: التطبيع الإسباني

    /// صيغة مقارنة إسبانية: حروف صغيرة مع بقاء اللكنات (á é í ó ú)
    /// وñ وü كما هي لأنها جزء من الكلمة، وفكّ al/del، وأرقام إسبانية.
    /// اختلاف اللكنة وحدها يُحسب قربًا في similarityCost لا تطابقًا
    /// تامًا، وñ لا تُطوى إلى n أبدًا (año ≠ ano).
    static func spanishCanonicalTokens(_ rawWord: String) -> [String] {
        var word = rawWord.lowercased()
            .trimmingCharacters(in: CharacterSet(
                charactersIn: ".,!?;:¿¡\"()[]{}«»"))
        if word.contains("-") {
            return word.split(separator: "-")
                .flatMap { spanishCanonicalTokens(String($0)) }
        }
        switch word {
        case "al": return ["a", "el"]
        case "del": return ["de", "el"]
        default: break
        }
        if let numberWords = spanishNumberToWords(word) { return numberWords }
        word = word.replacingOccurrences(of: "'", with: "")
        return [word]
    }

    /// طيّ لكنات للمقارنة فقط، مع إبقاء ñ حرفًا مستقلًا تمامًا.
    static func accentFoldedSpanish(_ word: String) -> String {
        let map: [Character: Character] = [
            "á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u",
        ]
        return String(word.map { map[$0] ?? $0 })
    }

    static func spanishNumberToWords(_ word: String) -> [String]? {
        let cleaned = word.replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: "")
        guard let n = Int(cleaned), cleaned.allSatisfy({ $0.isNumber }),
              n >= 0, n < 1000 else { return nil }
        let ones = ["cero", "uno", "dos", "tres", "cuatro", "cinco",
                    "seis", "siete", "ocho", "nueve", "diez", "once",
                    "doce", "trece", "catorce", "quince", "dieciséis",
                    "diecisiete", "dieciocho", "diecinueve", "veinte"]
        if n <= 20 { return [ones[n]] }
        let tens = ["", "", "veinte", "treinta", "cuarenta", "cincuenta",
                    "sesenta", "setenta", "ochenta", "noventa"]
        if n < 30 { return ["veinti" + ones[n - 20]] }
        if n < 100 {
            return [tens[n / 10]] + (n % 10 == 0 ? [] : ["y", ones[n % 10]])
        }
        let hundreds = ["", "ciento", "doscientos", "trescientos",
                        "cuatrocientos", "quinientos", "seiscientos",
                        "setecientos", "ochocientos", "novecientos"]
        if n == 100 { return ["cien"] }
        return [hundreds[n / 100]]
            + (n % 100 == 0 ? [] : spanishNumberToWords(String(n % 100)) ?? [])
    }

    private static let contractionMap: [String: [String]] = [
        "can't": ["can", "not"], "cannot": ["can", "not"], "won't": ["will", "not"],
        "shan't": ["shall", "not"], "ain't": ["is", "not"],
        "let's": ["let", "us"], "it's": ["it", "is"], "that's": ["that", "is"],
        "what's": ["what", "is"], "there's": ["there", "is"], "here's": ["here", "is"],
        "who's": ["who", "is"], "how's": ["how", "is"], "i'm": ["i", "am"]
    ]

    private static let informalMap: [String: [String]] = [
        "gonna": ["going", "to"], "wanna": ["want", "to"], "gotta": ["got", "to"],
        "kinda": ["kind", "of"], "yeah": ["yes"], "okay": ["ok"],
        "mr": ["mister"], "mrs": ["misses"], "dr": ["doctor"]
    ]

    /// إملاء بريطاني/أمريكي موحّد. القواعد متماثلة على الطرفين فلا تظلم أحدًا.
    static func canonicalSpelling(_ word: String) -> String {
        if let mapped = spellingMap[word] { return mapped }
        var w = word
        if w.hasSuffix("isation") { w = String(w.dropLast(7)) + "ization" }
        else if w.hasSuffix("ising") { w = String(w.dropLast(5)) + "izing" }
        else if w.hasSuffix("ised") { w = String(w.dropLast(4)) + "ized" }
        else if w.hasSuffix("ise") && w.count > 4 { w = String(w.dropLast(3)) + "ize" }
        else if w.hasSuffix("yse") { w = String(w.dropLast(3)) + "yze" }
        let ourExceptions: Set<String> = ["your", "our", "four", "pour", "tour",
                                          "flour", "hour", "sour", "devour"]
        if w.hasSuffix("our") && !ourExceptions.contains(w) && w.count > 4 {
            w = String(w.dropLast(3)) + "or"
        }
        if w.hasSuffix("ogue") { w = String(w.dropLast(4)) + "og" }
        // travelled/traveled, labelled/labeled
        for suffix in ["lled", "lling", "ller", "llest"] where w.hasSuffix(suffix) {
            w = String(w.dropLast(suffix.count)) + "l" + String(suffix.dropFirst(2))
            break
        }
        return w
    }

    private static let spellingMap: [String: String] = [
        "neighbour": "neighbor", "neighbours": "neighbors",
        "neighbourhood": "neighborhood", "favourite": "favorite",
        "behaviour": "behavior", "colour": "color", "colours": "colors",
        "centre": "center", "theatre": "theater", "metre": "meter",
        "litre": "liter", "fibre": "fiber", "programme": "program",
        "cheque": "check", "grey": "gray", "pyjamas": "pajamas",
        "practise": "practice", "practised": "practiced", "practising": "practicing",
        "licence": "license", "defence": "defense", "offence": "offense",
        "organise": "organize", "memorise": "memorize", "recognise": "recognize",
        "realise": "realize", "apologise": "apologize", "minimise": "minimize",
        "maximise": "maximize", "utilise": "utilize", "emphasise": "emphasize",
        "summarise": "summarize", "characterise": "characterize",
        "aeroplane": "airplane", "aluminium": "aluminum", "moustache": "mustache",
        "storey": "story", "kerb": "curb", "plough": "plow", "sceptical": "skeptical",
        "enrol": "enroll", "fulfil": "fulfill", "whilst": "while", "amongst": "among"
    ]

    // MARK: الأرقام كلمات

    static func numberToWords(_ word: String) -> [String]? {
        let cleaned = word.replacingOccurrences(of: ",", with: "")
        // ترتيبي: 1st 2nd 3rd 21st
        for suffix in ["st", "nd", "rd", "th"] where cleaned.hasSuffix(suffix) {
            if let n = Int(cleaned.dropLast(2)), n > 0, n < 1000 {
                return ordinalWords(n)
            }
        }
        // عشري: 3.5
        if cleaned.contains(".") {
            let parts = cleaned.split(separator: ".")
            if parts.count == 2, let whole = Int(parts[0]),
               parts[1].allSatisfy({ $0.isNumber }) {
                var words = cardinalWords(whole) + ["point"]
                for digit in parts[1] { words += cardinalWords(Int(String(digit)) ?? 0) }
                return words
            }
            return nil
        }
        if let n = Int(cleaned), cleaned.allSatisfy({ $0.isNumber || $0 == "-" }) {
            if n < 0 { return ["minus"] + cardinalWords(-n) }
            return cardinalWords(n)
        }
        return nil
    }

    private static let ones = ["zero", "one", "two", "three", "four", "five", "six",
                               "seven", "eight", "nine", "ten", "eleven", "twelve",
                               "thirteen", "fourteen", "fifteen", "sixteen",
                               "seventeen", "eighteen", "nineteen"]
    private static let tens = ["", "", "twenty", "thirty", "forty", "fifty",
                               "sixty", "seventy", "eighty", "ninety"]

    static func cardinalWords(_ n: Int) -> [String] {
        if n < 20 { return [ones[n]] }
        if n < 100 {
            return [tens[n / 10]] + (n % 10 == 0 ? [] : [ones[n % 10]])
        }
        if n < 1000 {
            return [ones[n / 100], "hundred"]
                + (n % 100 == 0 ? [] : cardinalWords(n % 100))
        }
        if n < 1_000_000 {
            return cardinalWords(n / 1000) + ["thousand"]
                + (n % 1000 == 0 ? [] : cardinalWords(n % 1000))
        }
        return cardinalWords(n / 1_000_000) + ["million"]
            + (n % 1_000_000 == 0 ? [] : cardinalWords(n % 1_000_000))
    }

    private static func ordinalWords(_ n: Int) -> [String] {
        let ordinals: [Int: String] = [1: "first", 2: "second", 3: "third", 4: "fourth",
                                       5: "fifth", 6: "sixth", 7: "seventh", 8: "eighth",
                                       9: "ninth", 10: "tenth", 11: "eleventh",
                                       12: "twelfth", 13: "thirteenth", 15: "fifteenth",
                                       18: "eighteenth", 20: "twentieth", 30: "thirtieth"]
        if let word = ordinals[n] { return [word] }
        if n < 20 { return [ones[n] + "th"] }
        if n < 100 {
            let rest = n % 10
            if rest == 0 { return [String(tens[n / 10].dropLast()) + "ieth"] }
            return [tens[n / 10]] + ordinalWords(rest)
        }
        return cardinalWords(n) + ["th"]
    }

    // MARK: المحاذاة

    enum AlignOp {
        case match(target: Int, spoken: Int, cost: Double)
        case missing(target: Int)
        case extra(spoken: Int)
    }

    /// Needleman–Wunsch: حذف كلمة أو إضافتها يكلّف موضعه فقط،
    /// ولا يزيح مطابقة بقية النص كما كانت تفعل المطابقة الجشعة.
    static func align(target: [String], spoken: [String],
                      language: LearningLanguage = .english) -> [AlignOp] {
        let n = target.count, m = spoken.count
        if n == 0 { return spoken.indices.map { .extra(spoken: $0) } }
        if m == 0 { return target.indices.map { .missing(target: $0) } }
        let deletionCost = 1.0, insertionCost = 0.8
        var dp = [[Double]](repeating: [Double](repeating: 0, count: m + 1), count: n + 1)
        var choice = [[Int8]](repeating: [Int8](repeating: 0, count: m + 1), count: n + 1)
        for i in 1...n { dp[i][0] = Double(i) * deletionCost; choice[i][0] = 1 }
        for j in 1...m { dp[0][j] = Double(j) * insertionCost; choice[0][j] = 2 }
        for i in 1...n {
            for j in 1...m {
                let sub = dp[i - 1][j - 1] + similarityCost(target[i - 1], spoken[j - 1], language: language)
                let del = dp[i - 1][j] + deletionCost
                let ins = dp[i][j - 1] + insertionCost
                if sub <= del && sub <= ins { dp[i][j] = sub; choice[i][j] = 0 }
                else if del <= ins { dp[i][j] = del; choice[i][j] = 1 }
                else { dp[i][j] = ins; choice[i][j] = 2 }
            }
        }
        var ops: [AlignOp] = []
        var i = n, j = m
        while i > 0 || j > 0 {
            if i > 0 && j > 0 && choice[i][j] == 0 {
                ops.append(.match(target: i - 1, spoken: j - 1,
                                  cost: similarityCost(target[i - 1], spoken[j - 1],
                                                       language: language)))
                i -= 1; j -= 1
            } else if i > 0 && (j == 0 || choice[i][j] == 1) {
                ops.append(.missing(target: i - 1)); i -= 1
            } else {
                ops.append(.extra(spoken: j - 1)); j -= 1
            }
        }
        return Array(ops.reversed())
    }

    /// كلفة عدم التطابق بين كلمتين: 0 تامة، أقل من 1 قريبة، 1 مختلفة.
    static func similarityCost(_ a: String, _ b: String,
                               language: LearningLanguage = .english) -> Double {
        if a == b { return 0 }
        if language == .spanish { return spanishSimilarityCost(a, b) }
        if homophoneGroup(a) != nil && homophoneGroup(a) == homophoneGroup(b) { return 0.15 }
        let articles: Set<String> = ["a", "an", "the"]
        if articles.contains(a) && articles.contains(b) { return 0.4 }
        if stem(a) == stem(b) && stem(a).count >= 3 { return 0.3 }   // walk/walked
        if phoneticSkeleton(a) == phoneticSkeleton(b) && a.count >= 3 { return 0.3 }
        let distance = editDistance(a, b)
        if distance == 1 && max(a.count, b.count) >= 4 { return 0.35 }
        if distance == 2 && max(a.count, b.count) >= 8 { return 0.5 }
        if (a.hasPrefix(b) || b.hasPrefix(a)) && min(a.count, b.count) >= 4 { return 0.45 }
        return 1.0
    }

    /// كلفة إسبانية: لكنة مفقودة قرب شبه تام، وñ مقابل n خطأ حقيقي
    /// لكنه قريب صوتيًا، وأدوات تعريف متبادلة، ومتشابهات إسبانية
    /// (hola/ola بحرف h الصامت، hay/ay، tubo/tuvo بتبادل b/v).
    static func spanishSimilarityCost(_ a: String, _ b: String) -> Double {
        if accentFoldedSpanish(a) == accentFoldedSpanish(b) { return 0.1 }
        let enyeFoldedA = a.replacingOccurrences(of: "ñ", with: "n")
        let enyeFoldedB = b.replacingOccurrences(of: "ñ", with: "n")
        if accentFoldedSpanish(enyeFoldedA) == accentFoldedSpanish(enyeFoldedB) {
            return 0.35   // año/ano: قريبة لكنها ليست الكلمة نفسها
        }
        let groups: [[String]] = [
            ["hola", "ola"], ["hay", "ay"], ["tubo", "tuvo"],
            ["echo", "hecho"], ["hasta", "asta"], ["caza", "casa"],
            ["coser", "cocer"], ["vaya", "valla", "baya"],
            ["haya", "halla"], ["grabar", "gravar"],
        ]
        if let group = groups.first(where: { $0.contains(a) }),
           group.contains(b) { return 0.15 }
        let articles: Set<String> = ["el", "la", "los", "las", "un", "una",
                                     "unos", "unas"]
        if articles.contains(a) && articles.contains(b) { return 0.4 }
        if spanishStem(a) == spanishStem(b) && spanishStem(a).count >= 3 {
            return 0.3
        }
        if spanishPhoneticSkeleton(a) == spanishPhoneticSkeleton(b)
            && a.count >= 3 { return 0.3 }
        let distance = editDistance(accentFoldedSpanish(a),
                                    accentFoldedSpanish(b))
        if distance == 1 && max(a.count, b.count) >= 4 { return 0.35 }
        if distance == 2 && max(a.count, b.count) >= 8 { return 0.5 }
        if (a.hasPrefix(b) || b.hasPrefix(a)) && min(a.count, b.count) >= 4 {
            return 0.45
        }
        return 1.0
    }

    private static func spanishStem(_ word: String) -> String {
        var w = accentFoldedSpanish(word)
        for suffix in ["ando", "iendo", "ados", "adas", "ado", "ada",
                       "aron", "aban", "amos", "ais", "an", "en", "as",
                       "es", "o", "a", "e", "s"]
        where w.hasSuffix(suffix) {
            if w.count - suffix.count >= 3 {
                w = String(w.dropLast(suffix.count))
                break
            }
        }
        return w
    }

    /// هيكل صوتي إسباني تقريبي: h صامتة، b/v واحد، ll/y واحد،
    /// c/z/s متقاربة بحسب اللهجة، وñ تبقى مستقلة.
    static func spanishPhoneticSkeleton(_ word: String) -> String {
        var w = accentFoldedSpanish(word)
        w = w.replacingOccurrences(of: "h", with: "")
            .replacingOccurrences(of: "ll", with: "y")
            .replacingOccurrences(of: "v", with: "b")
            .replacingOccurrences(of: "z", with: "s")
            .replacingOccurrences(of: "ce", with: "se")
            .replacingOccurrences(of: "ci", with: "si")
            .replacingOccurrences(of: "qu", with: "k")
            .replacingOccurrences(of: "gü", with: "gu")
        guard let first = w.first else { return w }
        let vowels: Set<Character> = ["a", "e", "i", "o", "u"]
        var result = String(first)
        for ch in w.dropFirst() where !vowels.contains(ch) {
            if result.last != ch { result.append(ch) }
        }
        return result
    }

    private static let homophones: [[String]] = [
        ["there", "their"], ["to", "too", "two"], ["for", "four"], ["by", "buy", "bye"],
        ["here", "hear"], ["where", "wear"], ["right", "write"], ["see", "sea"],
        ["know", "no"], ["new", "knew"], ["our", "hour"], ["week", "weak"],
        ["wait", "weight"], ["plane", "plain"], ["break", "brake"], ["peace", "piece"],
        ["whole", "hole"], ["son", "sun"], ["meet", "meat"], ["read", "red"],
        ["allowed", "aloud"], ["weather", "whether"], ["whose", "who"], ["one", "won"],
        ["eight", "ate"], ["eye", "i"], ["be", "bee"], ["cell", "sell"],
        ["dear", "deer"], ["fair", "fare"], ["flour", "flower"], ["great", "grate"],
        ["heard", "herd"], ["mail", "male"], ["night", "knight"], ["pair", "pear"],
        ["principal", "principle"], ["sail", "sale"], ["scene", "seen"],
        ["stationary", "stationery"], ["tail", "tale"], ["threw", "through"],
        ["waist", "waste"], ["which", "witch"], ["your", "youre"], ["its", "it"],
        ["than", "then"], ["quite", "quiet"], ["advice", "advise"], ["lose", "loose"],
        ["desert", "dessert"], ["affect", "effect"], ["accept", "except"],
        ["complement", "compliment"], ["council", "counsel"], ["device", "devise"]
    ]
    private static func homophoneGroup(_ word: String) -> Int? {
        homophones.firstIndex { $0.contains(word) }
    }

    private static func stem(_ word: String) -> String {
        var w = word
        for suffix in ["ing", "edly", "ed", "es", "ly", "s"] where w.hasSuffix(suffix) {
            if w.count - suffix.count >= 3 {
                w = String(w.dropLast(suffix.count))
                if w.hasSuffix("i") { w = String(w.dropLast()) + "y" }
                break
            }
        }
        return w
    }

    /// هيكل صوتي تقريبي: ph←f، c←k، حذف الحروف المتحركة بعد الأول، ضغط المكرر.
    static func phoneticSkeleton(_ word: String) -> String {
        var w = word.replacingOccurrences(of: "ph", with: "f")
            .replacingOccurrences(of: "ck", with: "k")
            .replacingOccurrences(of: "c", with: "k")
            .replacingOccurrences(of: "q", with: "k")
            .replacingOccurrences(of: "x", with: "ks")
        w = w.replacingOccurrences(of: "h", with: "")
        guard let first = w.first else { return w }
        let vowels: Set<Character> = ["a", "e", "i", "o", "u", "y"]
        var result = String(first)
        for ch in w.dropFirst() where !vowels.contains(ch) {
            if result.last != ch { result.append(ch) }
        }
        return result
    }

    static func editDistance(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty { return y.count }
        if y.isEmpty { return x.count }
        var previous = Array(0...y.count)
        var current = [Int](repeating: 0, count: y.count + 1)
        for i in 1...x.count {
            current[0] = i
            for j in 1...y.count {
                let cost = x[i - 1] == y[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            swap(&previous, &current)
        }
        return previous[y.count]
    }

    // MARK: تغذية راجعة عملية بالعربية

    private static func feedback(accuracy: Double, completeness: Double, wpm: Double,
                                 missing: [String], substitutions: [WordPair],
                                 near: [WordPair], extra: [String], pauseCount: Int,
                                 confidence: Double?) -> [String] {
        var tips: [String] = []
        if accuracy >= 0.92 {
            tips.append("قراءة ممتازة. الخطوة التالية: أعد القراءة بالسرعة السريعة أو انتقل لأسئلة المحادثة دون النظر للنص.")
        } else if accuracy >= 0.8 {
            tips.append("قراءة جيدة جدًا. ركّز على الكلمات الملوّنة بالأصفر والأحمر فقط، ثم أعد قراءة جملها.")
        } else if accuracy >= 0.6 {
            tips.append("أنت في منتصف الطريق. استمع للنص ببطء جملةً جملة وقلّد كالظل، ثم أعد التسجيل.")
        } else {
            tips.append("لا بأس — هذا النص يحتاج جولة أبطأ: استمع، قلّد كل جملة وحدها، وسجّل جملة واحدة في كل مرة قبل النص كاملًا.")
        }
        if !substitutions.isEmpty {
            let pairs = substitutions.prefix(4)
                .map { "«\($0.heard)» بدل «\($0.target)»" }.joined(separator: "، ")
            tips.append("سُمعت كلمات مختلفة مكان كلمات النص: \(pairs). انطق كل كلمة هدف ببطء مقطّعة ثم داخل جملتها.")
        }
        if !missing.isEmpty {
            tips.append("كلمات فاتتك: \(missing.prefix(8).joined(separator: "، ")). ضع إصبعك تحت كل كلمة أثناء القراءة حتى لا تقفز عينك عنها.")
        }
        if !near.isEmpty {
            tips.append("كلمات قريبة صوتيًا احتُسبت جزئيًا: \(near.prefix(4).map { "\($0.target) (سُمعت \($0.heard))" }.joined(separator: "، ")). قارن نطقها بالنموذج البطيء.")
        }
        if extra.count >= 3 {
            tips.append("أضفت كلمات ليست في النص (\(extra.prefix(6).joined(separator: "، "))). في القراءة المطابقة التزم بالنص حرفيًا؛ الإضافة الحرة مكانها خطوة المحادثة.")
        }
        if wpm > 0 && wpm < 60 {
            tips.append("سرعتك \(Int(wpm)) كلمة/دقيقة — أبطأ من المريح. اقرأ عبارات كاملة بنَفَس واحد بدل كلمة كلمة.")
        } else if wpm > 175 {
            tips.append("سرعتك \(Int(wpm)) كلمة/دقيقة — سريعة جدًا على الدقة. أبطئ قليلًا ووضّح أواخر الكلمات.")
        }
        if pauseCount >= 5 {
            tips.append("توقفت \(pauseCount) مرات وقفات طويلة. قسّم الجملة لوحدات معنى قصيرة وتمرّن على كل وحدة وحدها.")
        }
        if let confidence, confidence < 0.55 {
            tips.append("ثقة التعرف على الصوت منخفضة (\(Int(confidence * 100))٪) — قد تكون المشكلة في التسجيل لا في نطقك: قرّب الهاتف، وابتعد عن الضوضاء، وراقب مؤشر مستوى الصوت.")
        }
        if completeness < 0.5 && accuracy >= 0.5 {
            tips.append("جزء كبير من النص لم يُسمع. تأكد أنك أكملت القراءة حتى النهاية قبل إيقاف التسجيل.")
        }
        return tips
    }

    private static func practiceSentences(target: String, problems: [String]) -> [String] {
        guard !problems.isEmpty else { return [] }
        let problemSet = Set(problems.map { $0.lowercased() })
        let sentences = LearningUnit(id: "", level: .a2, order: 0, titleEN: "", titleAR: "",
                                     textEN: target, translationAR: "", vocabulary: [],
                                     conversationQuestions: [], reviewPromptAR: "").sentences
        return Array(sentences.filter { sentence in
            displayWords(sentence).contains { problemSet.contains($0.lowercased()) }
        }.prefix(3))
    }

    private static func uniqueInOrder(_ words: [String]) -> [String] {
        var seen = Set<String>()
        return words.filter { seen.insert($0.lowercased()).inserted }
    }
}
