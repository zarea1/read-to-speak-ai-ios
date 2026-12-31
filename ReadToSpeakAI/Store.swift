import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class ProgressStore: ObservableObject {
    @Published var currentLevel: CEFRLevel {
        didSet { defaults.set(currentLevel.rawValue, forKey: Keys.level); }
    }
    @Published var units: [String: UnitProgress] = [:] { didSet { save() } }
    @Published var knownWords: Set<String> = [] { didSet { save() } }
    @Published var wordErrors: [String: Int] = [:] { didSet { save() } }
    @Published var drillAttempts: [String: Int] = [:] { didSet { save() } }
    @Published var streakDays: Set<String> = [] { didSet { save() } }
    @Published var importMessage: String? = nil

    private let defaults = UserDefaults.standard
    private enum Keys {
        static let level = "rts.currentLevel"
        static let progress = "rts.progressExport.v1"
    }
    private var loading = true

    init() {
        let savedLevel = UserDefaults.standard.string(forKey: Keys.level)
        currentLevel = CEFRLevel(rawValue: savedLevel ?? "") ?? .a2
        if let data = defaults.data(forKey: Keys.progress),
           let decoded = try? Self.decoder.decode(ProgressExport.self, from: data) {
            units = decoded.units
            knownWords = Set(decoded.knownWords)
            wordErrors = decoded.wordErrors
            drillAttempts = decoded.drillAttempts
            streakDays = Set(decoded.streakDays)
        }
        loading = false
    }

    private static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }
    private static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    private func save() {
        guard !loading else { return }
        if let data = try? Self.encoder.encode(exportValue()) {
            defaults.set(data, forKey: Keys.progress)
        }
    }

    func exportValue() -> ProgressExport {
        ProgressExport(currentLevel: currentLevel.rawValue, units: units,
                       knownWords: Array(knownWords).sorted(), wordErrors: wordErrors,
                       drillAttempts: drillAttempts, streakDays: Array(streakDays).sorted())
    }

    func exportData() -> Data {
        (try? Self.encoder.encode(exportValue())) ?? Data()
    }

    /// استيراد مزامنة يدوية من الموقع أو من نسخة سابقة: دمج لا يمسح الأفضل
    func importData(_ data: Data) {
        do {
            let incoming = try Self.decoder.decode(ProgressExport.self, from: data)
            guard incoming.app == "ReadToSpeakAI" else {
                importMessage = "هذا الملف ليس ملف تقدم Read to Speak AI."
                return
            }
            for (id, progress) in incoming.units {
                var merged = units[id] ?? UnitProgress()
                merged.completedSteps = Array(Set(merged.completedSteps + progress.completedSteps)).sorted()
                merged.bestAccuracy = max(merged.bestAccuracy, progress.bestAccuracy)
                merged.lastAccuracy = progress.lastAccuracy
                merged.attempts = max(merged.attempts, progress.attempts)
                merged.lastStudied = [merged.lastStudied, progress.lastStudied].compactMap { $0 }.max()
                units[id] = merged
            }
            knownWords.formUnion(incoming.knownWords)
            for (word, count) in incoming.wordErrors {
                wordErrors[word] = max(wordErrors[word] ?? 0, count)
            }
            for (id, count) in incoming.drillAttempts {
                drillAttempts[id] = max(drillAttempts[id] ?? 0, count)
            }
            streakDays.formUnion(incoming.streakDays)
            if let level = CEFRLevel(rawValue: incoming.currentLevel) {
                currentLevel = level
            }
            importMessage = "تم استيراد التقدم ودمجه بنجاح دون حذف تقدمك الحالي الأفضل."
        } catch {
            importMessage = "تعذّرت قراءة ملف التقدم. تأكد أنه ملف JSON صدّرته من التطبيق أو الموقع بنفس الصيغة."
        }
    }

    // MARK: عمليات التعلم

    func progress(for unit: LearningUnit) -> UnitProgress {
        units[unit.id] ?? UnitProgress()
    }

    func completeStep(_ step: Int, unit: LearningUnit) {
        var p = progress(for: unit)
        if !p.completedSteps.contains(step) {
            p.completedSteps.append(step)
            p.completedSteps.sort()
        }
        p.lastStudied = Date()
        units[unit.id] = p
        markToday()
    }

    func recordAnalysis(_ analysis: SpeechAnalysis, unit: LearningUnit) {
        var p = progress(for: unit)
        p.attempts += 1
        p.lastAccuracy = analysis.accuracy
        p.bestAccuracy = max(p.bestAccuracy, analysis.accuracy)
        p.lastStudied = Date()
        units[unit.id] = p
        for word in analysis.missingWords {
            wordErrors[word, default: 0] += 1
        }
        markToday()
    }

    func toggleKnown(word: String) {
        if knownWords.contains(word) { knownWords.remove(word) } else { knownWords.insert(word) }
    }

    func recordDrill(_ drill: PronunciationDrill) {
        drillAttempts[drill.id, default: 0] += 1
        markToday()
    }

    private func markToday() {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        streakDays.insert(formatter.string(from: Date()))
    }

    // MARK: مؤشرات

    var completedUnitsCount: Int { units.values.filter { $0.isComplete }.count }
    var totalAttempts: Int { units.values.reduce(0) { $0 + $1.attempts } }
    var averageBestAccuracy: Double {
        let values = units.values.filter { $0.attempts > 0 }.map { $0.bestAccuracy }
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }
    var repeatedErrors: [(word: String, count: Int)] {
        wordErrors.sorted { $0.value > $1.value }.prefix(12).map { (word: $0.key, count: $0.value) }
    }
    var nextUnit: LearningUnit {
        let levelUnits = Content.units(for: currentLevel)
        if let unfinished = levelUnits.first(where: { !progress(for: $0).isComplete }) {
            return unfinished
        }
        return Content.units.first(where: { !progress(for: $0).isComplete }) ?? Content.units[0]
    }
    func levelFraction(_ level: CEFRLevel) -> Double {
        let list = Content.units(for: level)
        guard !list.isEmpty else { return 0 }
        let done = list.reduce(0.0) { sum, unit in
            sum + Double(progress(for: unit).completedSteps.count) / 6.0
        }
        return done / Double(list.count)
    }
}

/// مستند JSON لتصدير التقدم عبر مشاركة الملفات
struct ProgressDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
