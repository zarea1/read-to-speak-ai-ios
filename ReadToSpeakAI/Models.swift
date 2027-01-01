import Foundation

// MARK: - لغة التعلم

/// لغتا التعلم في v1.4.0. لكل لغة تقدمها وكلماتها ومستواها ولهجتها
/// منفصلة تمامًا؛ البيانات القديمة (v1–v3) تُعدّ إنجليزية دائمًا.
enum LearningLanguage: String, CaseIterable, Codable, Identifiable {
    case english = "en"
    case spanish = "es"
    var id: String { rawValue }
    var titleNative: String { self == .english ? "English" : "Español" }
    var titleAR: String { self == .english ? "الإنجليزية" : "الإسبانية" }
    var levels: [CEFRLevel] { CEFRLevel.levels(for: self) }
    var defaultLevel: CEFRLevel { self == .english ? .a2 : .a1 }
    var voiceLocales: [String] { self == .english ? ["en-US", "en-GB"] : ["es-ES", "es-MX"] }
    var defaultVoiceLocale: String { voiceLocales[0] }
    func voiceLocaleTitleAR(_ locale: String) -> String {
        switch locale {
        case "en-US": return "أمريكي en-US"
        case "en-GB": return "بريطاني en-GB"
        case "es-ES": return "إسبانيا es-ES"
        case "es-MX": return "المكسيك es-MX"
        default: return locale
        }
    }
    func recognitionLocaleTitleAR(_ locale: String) -> String {
        switch locale {
        case "en-US": return "أمريكية en-US"
        case "en-GB": return "بريطانية en-GB"
        case "es-ES": return "إسبانيا es-ES"
        case "es-MX": return "المكسيك es-MX"
        default: return locale
        }
    }
    static func from(_ raw: String?) -> LearningLanguage {
        let value = (raw ?? "").lowercased()
        if value == "spanish" || value == "español" || value == "espanol"
            || value.hasPrefix("es") {
            return .spanish
        }
        return .english
    }
}

// MARK: - المستويات CEFR

enum CEFRLevel: String, CaseIterable, Codable, Identifiable {
    case a1 = "A1"
    case a2 = "A2"
    case b1 = "B1"
    case b1Plus = "B1+"
    case b2 = "B2"
    case b2Plus = "B2+"
    case c1 = "C1"
    case c2 = "C2"

    var id: String { rawValue }
    /// ترتيب عام A1<A2<...<C2 (للمقارنات داخل اللغة الواحدة فقط).
    var index: Int { CEFRLevel.allCases.firstIndex(of: self) ?? 0 }
    /// مستويات الإنجليزية كما كانت: A2–C2 بسبعة مستويات (منها B1+/B2+).
    static let englishLevels: [CEFRLevel] = [.a2, .b1, .b1Plus, .b2, .b2Plus, .c1, .c2]
    /// مستويات الإسبانية: A1–C2 بستة مستويات قياسية، 8 وحدات لكل مستوى.
    static let spanishLevels: [CEFRLevel] = [.a1, .a2, .b1, .b2, .c1, .c2]
    static func levels(for language: LearningLanguage) -> [CEFRLevel] {
        language == .english ? englishLevels : spanishLevels
    }
    var titleAR: String {
        switch self {
        case .a1: return "البداية والتعارف"
        case .a2: return "الأساسيات اليومية"
        case .b1: return "التواصل بثقة"
        case .b1Plus: return "نحو الاستقلال"
        case .b2: return "نقاش وآراء"
        case .b2Plus: return "احتراف وتأثير"
        case .c1: return "دقة وعمق"
        case .c2: return "إتقان وبلاغة"
        }
    }
    var goalAR: String {
        switch self {
        case .a1: return "عرّف بنفسك وتعامل في مواقف يومية بسيطة جدًا."
        case .a2: return "تحدث عن يومك وحاجاتك بجمل واضحة."
        case .b1: return "احكِ قصصًا واشرح خططك وآراءك البسيطة."
        case .b1Plus: return "ناقش مزايا وعيوب موضوعات الحياة والعمل."
        case .b2: return "دافع عن رأيك في قضايا المجتمع والتقنية."
        case .b2Plus: return "تفاوض وقدّم عروضًا وقُد نقاشات مهنية."
        case .c1: return "حلّل قضايا معقدة بدقة ومفردات غنية."
        case .c2: return "عبّر عن الفروق الدقيقة والبلاغة بطلاقة."
        }
    }
    /// مقابلات تقريبية للاسترشاد فقط، ليست شهادة رسمية.
    var equivalentsAR: String {
        switch self {
        case .a1: return "CEFR A1 • DELE A1 (استرشادي) • ACTFL Novice Mid–High"
        case .a2: return "Cambridge A2 Key • IELTS تقريبًا 3.0–3.5 • ACTFL Novice High–Intermediate Low"
        case .b1: return "Cambridge B1 Preliminary • IELTS تقريبًا 4.0–5.0 • ACTFL Intermediate Mid"
        case .b1Plus: return "بين B1 وB2 • IELTS تقريبًا 5.0–5.5 • ACTFL Intermediate High"
        case .b2: return "Cambridge B2 First • IELTS تقريبًا 5.5–6.5 • ACTFL Advanced Low"
        case .b2Plus: return "بين B2 وC1 • IELTS تقريبًا 6.5–7.0 • ACTFL Advanced Mid"
        case .c1: return "Cambridge C1 Advanced • IELTS تقريبًا 7.0–8.0 • ACTFL Advanced High"
        case .c2: return "Cambridge C2 Proficiency • IELTS تقريبًا 8.5–9.0 • ACTFL Superior"
        }
    }
    var next: CEFRLevel? { next(for: .english) }
    func next(for language: LearningLanguage) -> CEFRLevel? {
        let all = CEFRLevel.levels(for: language)
        guard let position = all.firstIndex(of: self) else { return nil }
        return position + 1 < all.count ? all[position + 1] : nil
    }
}

// MARK: - المحتوى

struct VocabItem: Identifiable, Hashable {
    var id: String { word }
    let word: String
    let meaningAR: String
    /// مثال/عبارة بلغة التعلم (phrase تاريخيًا في وحدات الإنجليزية).
    let phrase: String
    var exampleAR: String = ""
}

/// سياق بصري لمشهد الحوار: يغيّر خلفية المشهد وعناصره المرسومة.
enum SceneContext: String, CaseIterable, Hashable {
    case home, market, school, work, travel, city, nature, health, culture, technology
    var titleAR: String {
        switch self {
        case .home: return "في البيت"
        case .market: return "في السوق"
        case .school: return "في الفصل"
        case .work: return "في العمل"
        case .travel: return "في السفر"
        case .city: return "في المدينة"
        case .nature: return "في الطبيعة"
        case .health: return "الصحة"
        case .culture: return "ثقافة وفن"
        case .technology: return "تقنية"
        }
    }
}

/// سطر حوار مؤلّف داخل بيانات الوحدة (الإسبانية). speaker: 0 أو 1.
struct SceneLineData: Identifiable, Hashable {
    let speaker: Int
    let text: String
    let meaningAR: String
    var id: String { "\(speaker)|\(text)" }
}

struct LearningUnit: Identifiable, Hashable {
    let id: String
    let level: CEFRLevel
    let order: Int
    let titleEN: String
    let titleAR: String
    let textEN: String
    let translationAR: String
    let vocabulary: [VocabItem]
    let conversationQuestions: [String]
    let reviewPromptAR: String
    // v1.4.0: لغة الوحدة وبيانات المنهج الإسباني. القيم الافتراضية
    // تُبقي وحدات الإنجليزية الـ84 كما هي حرفيًا دون تعديل بياناتها.
    var language: LearningLanguage = .english
    var sentenceMeaningsAR: [String] = []
    var questionMeaningsAR: [String] = []
    var goalAR: String = ""
    var grammarAR: String = ""
    var pronunciationAR: String = ""
    var sceneContext: SceneContext = .school
    var sceneLines: [SceneLineData] = []

    /// عنوان الوحدة بلغة التعلم (titleEN تاريخيًا).
    var titleTarget: String { titleEN }
    /// نص الوحدة بلغة التعلم (textEN تاريخيًا).
    var textTarget: String { textEN }
    func sentenceMeaning(at index: Int) -> String? {
        if sentenceMeaningsAR.indices.contains(index) {
            return sentenceMeaningsAR[index]
        }
        return SentenceMeanings.meaning(unitID: id, sentenceIndex: index)
    }
    func questionMeaning(at index: Int) -> String? {
        if questionMeaningsAR.indices.contains(index) {
            return questionMeaningsAR[index]
        }
        return SentenceMeanings.conversationQuestions[id]
            .flatMap { $0.indices.contains(index) ? $0[index] : nil }
    }

    /// تقسيم الجمل مع مراعاة . و ؟ و !
    var sentences: [String] {
        var result: [String] = []
        var current = ""
        for ch in textEN {
            current.append(ch)
            if ch == "." || ch == "?" || ch == "!" {
                let trimmed = current.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty { result.append(trimmed) }
                current = ""
            }
        }
        let rest = current.trimmingCharacters(in: .whitespaces)
        if !rest.isEmpty { result.append(rest) }
        return result
    }
    var wordCount: Int { textEN.split(separator: " ").count }
    /// طبقة المنهج العميقة: can-do وقواعد ونطق ومهام مهارات ومعايير إتقان.
    /// الإنجليزية من CurriculumCatalog كما كانت، والإسبانية من هدف
    /// الوحدة وقواعدها المؤلّفة مع مهام مهارات مناسبة لمستواها.
    var syllabus: UnitSyllabus {
        if language == .spanish {
            return UnitSyllabus(
                canDoAR: goalAR,
                grammarAR: grammarAR,
                pronunciationAR: pronunciationAR.isEmpty
                    ? "انطق الحروف المتحركة الخمسة نقية وقصيرة، وانتبه لنبر الكلمة ولكل علامة لكنة (á é í ó ú) ولحرف ñ."
                    : pronunciationAR,
                listeningTaskAR: "استمع للمشهد والنص دون قراءة أولًا والتقط الفكرة، ثم استمع ثانية وتابع الجمل ومعانيها.",
                readingTaskAR: "اقرأ النص بصوت عالٍ جملةً جملة، واضغط أي كلمة لا تعرفها لحفظها في «كلماتي» الإسبانية.",
                speakingTaskAR: "أجب عن أسئلة المحادثة بالإسبانية بصوت عالٍ، واستخدم كلمتين من مفردات الوحدة على الأقل.",
                writingTaskAR: "اكتب خلاصة إجابتك بالإسبانية في خطوة التحدث، مستخدمًا تركيب قواعد الوحدة.",
                reviewPlanAR: CurriculumCatalog.reviewPlanAR,
                masteryAR: "إتقان الوحدة: إكمال خطواتها الست، ودقة قراءة 85٪ فأكثر، واستخدام مفرداتها في كلامك دون النظر لمعانيها.")
        }
        return CurriculumCatalog.syllabus(for: self)
    }
}

enum DrillKind: String, CaseIterable, Identifiable {
    case minimalPairs = "أزواج صغرى"
    case stress = "النبر"
    case connectedSpeech = "الكلام المتصل"
    case intonation = "التنغيم"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .minimalPairs: return "arrow.left.arrow.right"
        case .stress: return "waveform.path"
        case .connectedSpeech: return "link"
        case .intonation: return "chart.line.uptrend.xyaxis"
        }
    }
}

struct PronunciationDrill: Identifiable, Hashable {
    let id: String
    let kind: DrillKind
    let titleAR: String
    let promptEN: String
    let tipAR: String
    var language: LearningLanguage = .english
    var meaningAR: String = ""
    /// جملة التمرين بلغة التعلم (promptEN تاريخيًا).
    var promptTarget: String { promptEN }
}

// MARK: - التقدم والمزامنة (JSON v4 مع قبول v1–v3 وصيغ الموقع المتسامحة)

struct UnitProgress: Codable, Equatable {
    var completedSteps: [Int] = []
    var bestAccuracy: Double = 0
    var lastAccuracy: Double = 0
    var bestFluency: Double = 0
    var attempts: Int = 0
    var lastStudied: Date? = nil
    var isComplete: Bool { Set(completedSteps).count >= 6 }
    var isMastered: Bool { isComplete && bestAccuracy >= 0.85 }
}

struct AssessmentResult: Codable, Equatable {
    var score: Double = 0          // 0...1
    var readingAccuracy: Double = 0
    var comprehensionScore: Double = 0
    var date: Date = Date()
    var recommendationAR: String = ""
}

/// تقدم لغة واحدة كاملًا: مستوى ووحدات وكلمات ومراجعة وكتابة
/// واختبارات ولهجتا نطق وتعرف. لا يشارك أي حقل مع اللغة الأخرى.
struct LanguageProgress: Codable, Equatable {
    var currentLevel: String = "A2"
    var units: [String: UnitProgress] = [:]
    var knownWords: [String] = []
    var wordErrors: [String: Int] = [:]
    var drillAttempts: [String: Int] = [:]
    var streakDays: [String] = []
    var vocabMastery: [String: Int] = [:]
    var reviewDue: [String: String] = [:]
    var writingAnswers: [String: String] = [:]
    var speakAnswers: [String: [String: String]] = [:]
    var assessments: [String: AssessmentResult] = [:]
    var recognitionLocale: String = "en-US"
    var voiceLocale: String = "en-US"
    var totalUnits: Int = 0
    var personalWords: [PersonalWord] = []
}

/// ملف المزامنة اليدوية. الإصدار 4 يفصل الإنجليزية والإسبانية في
/// `languages` مع وسم كل كلمة شخصية بلغتها، ويُبقي الحقول العلوية
/// مرآةً للإنجليزية حتى تقرأه النسخ والموقع الأقدم دون كسر. قراءة
/// v1–v3 كما هي: كل بياناتها إنجليزية.
struct ProgressExport: Codable {
    var app: String = "ReadToSpeakAI"
    var version: Int = 4
    var appVersion: String = "1.5.0"
    var exportedAt: Date = Date()
    var currentLevel: String
    var units: [String: UnitProgress]
    var knownWords: [String]
    var wordErrors: [String: Int]
    var drillAttempts: [String: Int]
    var streakDays: [String]
    var vocabMastery: [String: Int] = [:]
    var reviewDue: [String: String] = [:]          // كلمة ← yyyy-MM-dd
    var writingAnswers: [String: String] = [:]     // unitID ← نص الكتابة
    var speakAnswers: [String: [String: String]] = [:]
    var assessments: [String: AssessmentResult] = [:]  // level ← نتيجة
    var recognitionLocale: String = "en-US"
    var voiceLocale: String = "en-US"
    var totalUnits: Int = 0
    var personalWords: [PersonalWord] = []  // كل الكلمات موسومة بلغتها (v4)
    var selectedLanguage: String = "en"     // لغة التعلم المختارة (v4)
    var languages: [String: LanguageProgress] = [:]  // en/es منفصلتين (v4)
    var totalUnitsByLanguage: [String: Int] = [:]
}

// MARK: - تحليل القراءة

enum WordStatus: String {
    case correct        // مطابقة تامة
    case near           // قريبة صوتيًا/إملائيًا (متشابهات، خطأ حرف)
    case substituted    // سُمعت كلمة مختلفة مكانها
    case missing        // لم تُسمع
}

struct WordResult: Identifiable {
    let id = UUID()
    let word: String            // الكلمة كما في النص الأصلي
    let status: WordStatus
    var heard: String? = nil    // ما سُمع مكانها عند القرب/الاستبدال
    var matched: Bool { status == .correct || status == .near }
}

struct WordPair: Identifiable {
    let id = UUID()
    let target: String
    let heard: String
}

struct SegmentInfo {
    let word: String
    let timestamp: TimeInterval
    let duration: TimeInterval
    let confidence: Double
}

struct TranscriptionOutcome {
    let text: String
    let localeIdentifier: String
    let onDevice: Bool
    let confidence: Double?        // متوسط ثقة المقاطع 0...1 إن توفر
    let partialFallback: Bool      // النتيجة من نتيجة جزئية بعد خطأ/مهلة
    let segments: [SegmentInfo]
}

struct SpeechAnalysis {
    let wordResults: [WordResult]
    let accuracy: Double           // 0...1 درجة مرجحة للمطابقة
    let completeness: Double       // نسبة كلمات النص التي سُمعت صحيحة/قريبة
    let precision: Double          // نسبة كلماتك التي كانت في النص
    let overallScore: Double       // درجة شاملة
    let fluency: Double            // تقدير تقريبي من السرعة والوقفات والاكتمال
    let wordsPerMinute: Double
    let missingWords: [String]
    let extraWords: [String]
    let substitutions: [WordPair]
    let nearWords: [WordPair]
    let transcript: String
    var confidence: Double? = nil
    var pauseCount: Int = 0
    var longestPause: Double = 0
    var feedbackAR: [String] = []
    var practiceSentences: [String] = []
    var localeUsed: String? = nil
    var usedOnDevice: Bool? = nil
    var partialFallback: Bool = false
}

struct ChatMessage: Identifiable {
    enum Role { case user, assistant }
    let id = UUID()
    let role: Role
    var text: String
    var correction: String? = nil
    var isLocalFallback: Bool = false
}
