import Foundation

enum CEFRLevel: String, CaseIterable, Codable, Identifiable {
    case a2 = "A2"
    case b1 = "B1"
    case b1Plus = "B1+"
    case b2 = "B2"
    case b2Plus = "B2+"
    case c1 = "C1"
    case c2 = "C2"

    var id: String { rawValue }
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
}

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

    var sentences: [String] {
        textEN.components(separatedBy: ". ")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { $0.hasSuffix(".") ? $0 : $0 + "." }
    }
    var wordCount: Int { textEN.split(separator: " ").count }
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

struct UnitProgress: Codable, Equatable {
    var completedSteps: [Int] = []
    var bestAccuracy: Double = 0
    var lastAccuracy: Double = 0
    var attempts: Int = 0
    var lastStudied: Date? = nil
    var isComplete: Bool { completedSteps.count >= 6 }
}

struct ProgressExport: Codable {
    var app: String = "ReadToSpeakAI"
    var version: Int = 1
    var exportedAt: Date = Date()
    var currentLevel: String
    var units: [String: UnitProgress]
    var knownWords: [String]
    var wordErrors: [String: Int]
    var drillAttempts: [String: Int]
    var streakDays: [String]
}

struct WordResult: Identifiable {
    let id = UUID()
    let word: String
    let matched: Bool
}

struct SpeechAnalysis {
    let wordResults: [WordResult]
    let accuracy: Double          // 0...1 مطابقة كلمات النص
    let fluency: Double           // 0...1 تقدير تقريبي من السرعة والاكتمال
    let wordsPerMinute: Double
    let missingWords: [String]
    let extraWords: [String]
    let transcript: String
}

struct ChatMessage: Identifiable {
    enum Role { case user, assistant }
    let id = UUID()
    let role: Role
    var text: String
    var correction: String? = nil
    var isLocalFallback: Bool = false
}
