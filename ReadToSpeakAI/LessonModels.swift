import Foundation

// MARK: - JSON lesson pilot (v1.5.0)
//
// Lesson content lives in bundled JSON, separate from code, starting
// with Resources/Lessons/market.json. The existing Swift curriculum
// remains untouched as the fallback for every other unit. Pilot
// progress is additive state under its own UserDefaults key; the
// existing progress key and bundle identifier do not change.

enum LessonStep: Int, CaseIterable, Codable, Identifiable {
    case watch, words, readRecord, speak, review

    var id: Int { rawValue }
    var titleEN: String {
        switch self {
        case .watch: return "Watch"
        case .words: return "Words"
        case .readRecord: return "Read & Record"
        case .speak: return "Speak"
        case .review: return "Review"
        }
    }
    var titleAR: String {
        switch self {
        case .watch: return "شاهد"
        case .words: return "الكلمات"
        case .readRecord: return "اقرأ وسجّل"
        case .speak: return "تحدّث"
        case .review: return "راجع"
        }
    }
    var symbol: String {
        switch self {
        case .watch: return "play.rectangle.fill"
        case .words: return "text.book.closed.fill"
        case .readRecord: return "mic.fill"
        case .speak: return "bubble.left.fill"
        case .review: return "arrow.triangle.2.circlepath"
        }
    }
}

struct LessonPicture: Codable, Equatable, Hashable {
    var assetName: String
    var altAR: String
    var isPlaceholder: Bool
    var imagePrompt: String
}

struct LessonCharacter: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var nameEN: String
    var nameAR: String
    var roleEN: String
    var roleAR: String
    var appearance: String
}

struct LessonLine: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var speaker: String
    var textEN: String
    var textAR: String
    var start: Double
    var end: Double

    var words: [String] {
        textEN.split(separator: " ").map(String.init)
    }
}

struct LessonChoice: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var textEN: String
    var textAR: String
    var isCorrect: Bool
    var explanationAR: String
}

struct LessonPauseQuestion: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var atSeconds: Double
    var afterLineID: String
    var promptEN: String
    var promptAR: String
    var choices: [LessonChoice]
}

struct LessonShot: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var start: Double
    var end: Double
    var descriptionEN: String
    var videoPrompt: String
}

struct LessonVideo: Codable, Equatable, Hashable {
    var durationSeconds: Double
    var remoteURL: String?
    var localFileName: String
    var coverAssetName: String
    var isPlaceholder: Bool
    var downloadNoteAR: String
    var lines: [LessonLine]
    var pauseQuestions: [LessonPauseQuestion]
    var shots: [LessonShot]
}

struct LessonWord: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var word: String
    var meaningAR: String
    var ipa: String
    var partOfSpeechEN: String
    var exampleEN: String
    var exampleAR: String
    var isConcrete: Bool
    var picture: LessonPicture
}

struct LessonReadAloud: Codable, Equatable, Hashable {
    var titleAR: String
    var textEN: String
    var textAR: String
}

struct LessonRolePlayLine: Codable, Equatable, Hashable {
    var speaker: String
    var textEN: String
    var textAR: String
}

struct LessonSpeak: Codable, Equatable, Hashable {
    var promptEN: String
    var promptAR: String
    var rolePlayLines: [LessonRolePlayLine]
}

struct LessonReview: Codable, Equatable, Hashable {
    var promptAR: String
    var checklistAR: [String]
}

struct JSONLesson: Codable, Equatable, Identifiable {
    var schemaVersion: Int
    var id: String
    var language: String
    var level: String
    var unitOrder: Int
    var titleEN: String
    var titleAR: String
    var goalAR: String
    var estimatedMinutes: Int
    var characters: [LessonCharacter]
    var cover: LessonPicture
    var video: LessonVideo
    var words: [LessonWord]
    var glossary: [String: String]
    var readAloud: LessonReadAloud
    var speak: LessonSpeak
    var review: LessonReview

    func character(id: String) -> LessonCharacter? {
        characters.first { $0.id == id }
    }

    /// Meaning for a tapped subtitle word: lesson word first, then the
    /// JSON glossary. Returns nil rather than inventing a meaning.
    func meaning(for rawWord: String) -> String? {
        let key = Self.normalized(rawWord)
        if let word = words.first(where: { Self.normalized($0.word) == key }) {
            return word.meaningAR
        }
        if let meaning = glossary[key] { return meaning }
        if key.hasSuffix("s"), let meaning = glossary[String(key.dropLast())] {
            return meaning
        }
        return nil
    }

    func picture(for rawWord: String) -> LessonPicture {
        let key = Self.normalized(rawWord)
        return words.first { Self.normalized($0.word) == key }?.picture ?? cover
    }

    static func normalized(_ raw: String) -> String {
        raw.lowercased().trimmingCharacters(
            in: CharacterSet(charactersIn: ".,!?;:\"'()[]{}"))
    }
}

enum LessonCatalog {
    static let marketFileName = "market"

    /// Loads the bundled Market pilot. Returns nil on any failure so
    /// callers can fall back to the existing curriculum instead of
    /// crashing or showing an empty lesson.
    static func marketLesson(bundle: Bundle = .main) -> JSONLesson? {
        let urls = [
            bundle.url(forResource: marketFileName, withExtension: "json",
                       subdirectory: "Lessons"),
            bundle.url(forResource: marketFileName, withExtension: "json",
                       subdirectory: "Resources/Lessons"),
            bundle.url(forResource: marketFileName, withExtension: "json"),
        ]
        for url in urls.compactMap({ $0 }) {
            if let data = try? Data(contentsOf: url),
               let lesson = try? JSONDecoder().decode(JSONLesson.self, from: data),
               lesson.id == "en-a2-market-pilot" {
                return lesson
            }
        }
        return nil
    }
}

// MARK: - Additive pilot progress

struct PilotLessonProgress: Codable, Equatable {
    var completedSteps: [Int] = []
    var currentStep: Int = 0
    var answeredPauseQuestions: [String: String] = [:] // questionID -> choiceID
    var knownWordIDs: [String] = []
    var bestAccuracy: Double = 0
    var attempts: Int = 0
    var lastStudied: Date? = nil

    var isComplete: Bool {
        Set(completedSteps).count >= LessonStep.allCases.count
    }
    var fraction: Double {
        Double(Set(completedSteps).count) / Double(LessonStep.allCases.count)
    }
}
