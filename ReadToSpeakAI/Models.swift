import Foundation

// MARK: - المستويات CEFR

enum CEFRLevel: String, CaseIterable, Codable, Identifiable {
    case a2 = "A2"
    case b1 = "B1"
    case b1Plus = "B1+"
    case b2 = "B2"
    case b2Plus = "B2+"
    case c1 = "C1"
    case c2 = "C2"

    var id: String { rawValue }
    var index: Int { CEFRLevel.allCases.firstIndex(of: self) ?? 0 }
    var titleAR: String {
        switch self {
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
        case .a2: return "Cambridge A2 Key • IELTS تقريبًا 3.0–3.5 • ACTFL Novice High–Intermediate Low"
        case .b1: return "Cambridge B1 Preliminary • IELTS تقريبًا 4.0–5.0 • ACTFL Intermediate Mid"
        case .b1Plus: return "بين B1 وB2 • IELTS تقريبًا 5.0–5.5 • ACTFL Intermediate High"
        case .b2: return "Cambridge B2 First • IELTS تقريبًا 5.5–6.5 • ACTFL Advanced Low"
        case .b2Plus: return "بين B2 وC1 • IELTS تقريبًا 6.5–7.0 • ACTFL Advanced Mid"
        case .c1: return "Cambridge C1 Advanced • IELTS تقريبًا 7.0–8.0 • ACTFL Advanced High"
        case .c2: return "Cambridge C2 Proficiency • IELTS تقريبًا 8.5–9.0 • ACTFL Superior"
        }
    }
    var next: CEFRLevel? {
        let all = CEFRLevel.allCases
        return index + 1 < all.count ? all[index + 1] : nil
    }
}

// MARK: - المحتوى

struct VocabItem: Identifiable, Hashable {
    var id: String { word }
    let word: String
    let meaningAR: String
    let phrase: String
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
    var syllabus: UnitSyllabus { CurriculumCatalog.syllabus(for: self) }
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
}

// MARK: - التقدم والمزامنة (JSON v2 مع قبول v1 وصيغ الموقع المتسامحة)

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

/// ملف المزامنة اليدوية. الإصدار 3 يضيف قاعدة الكلمات الشخصية
/// «كلماتي» بسياقاتها ومراجعتها، مع بقاء قراءة ملفات v1 وv2 والموقع.
struct ProgressExport: Codable {
    var app: String = "ReadToSpeakAI"
    var version: Int = 3
    var appVersion: String = "1.2.0"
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
    var personalWords: [PersonalWord] = []  // قاعدة كلماتي (v3)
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
