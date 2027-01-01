import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class ProgressStore: ObservableObject {
    @Published var currentLevel: CEFRLevel {
        didSet { defaults.set(currentLevel.rawValue, forKey: Keys.level); save() }
    }
    @Published var units: [String: UnitProgress] = [:] { didSet { save() } }
    @Published var knownWords: Set<String> = [] { didSet { save() } }
    @Published var wordErrors: [String: Int] = [:] { didSet { save() } }
    @Published var drillAttempts: [String: Int] = [:] { didSet { save() } }
    @Published var streakDays: Set<String> = [] { didSet { save() } }
    @Published var vocabMastery: [String: Int] = [:] { didSet { save() } }
    @Published var reviewDue: [String: String] = [:] { didSet { save() } }
    @Published var writingAnswers: [String: String] = [:] { didSet { save() } }
    @Published var speakAnswers: [String: [String: String]] = [:] { didSet { save() } }
    @Published var assessments: [String: AssessmentResult] = [:] { didSet { save() } }
    @Published var recognitionLocale: String {
        didSet { defaults.set(recognitionLocale, forKey: Keys.recognitionLocale); save() }
    }
    @Published var personalWords: [PersonalWord] = [] { didSet { save() } }
    @Published var importMessage: String? = nil

    private let defaults = UserDefaults.standard
    private enum Keys {
        static let level = "rts.currentLevel"
        static let progress = "rts.progressExport.v1"   // نفس مفتاح v1.0 حتى لا يضيع التقدم
        static let recognitionLocale = "rts.recognitionLocale"
    }
    private var loading = true
    private var merging = false

    init() {
        let savedLevel = UserDefaults.standard.string(forKey: Keys.level)
        currentLevel = CEFRLevel(rawValue: savedLevel ?? "") ?? .a2
        recognitionLocale = UserDefaults.standard.string(forKey: Keys.recognitionLocale) ?? "en-US"
        // قراءة متسامحة: تقدم v1.0 القديم يُقرأ كما هو دون فقدان
        if let data = defaults.data(forKey: Keys.progress),
           let decoded = try? ProgressExport(flexibleData: data) {
            units = decoded.units
            knownWords = Set(decoded.knownWords)
            wordErrors = decoded.wordErrors
            drillAttempts = decoded.drillAttempts
            streakDays = Set(decoded.streakDays)
            vocabMastery = decoded.vocabMastery
            reviewDue = decoded.reviewDue
            writingAnswers = decoded.writingAnswers
            speakAnswers = decoded.speakAnswers
            assessments = decoded.assessments
            personalWords = decoded.personalWords
        }
        loading = false
    }

    private static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }

    private func save() {
        guard !loading, !merging else { return }
        if let data = try? Self.encoder.encode(exportValue()) {
            defaults.set(data, forKey: Keys.progress)
        }
    }

    func exportValue() -> ProgressExport {
        var value = ProgressExport(
            currentLevel: currentLevel.rawValue, units: units,
            knownWords: Array(knownWords).sorted(), wordErrors: wordErrors,
            drillAttempts: drillAttempts, streakDays: Array(streakDays).sorted())
        value.vocabMastery = vocabMastery
        value.reviewDue = reviewDue
        value.writingAnswers = writingAnswers
        value.speakAnswers = speakAnswers
        value.assessments = assessments
        value.recognitionLocale = recognitionLocale
        value.voiceLocale = UserDefaults.standard.string(forKey: "rts.voiceLocale") ?? "en-US"
        value.totalUnits = Content.units.count
        value.personalWords = personalWords
        return value
    }

    func exportData() -> Data {
        (try? Self.encoder.encode(exportValue())) ?? Data()
    }

    /// استيراد مزامنة يدوية من الموقع أو نسخة سابقة (v1 أو v2):
    /// دمج لا يمسح الأفضل، ولا يخفّض المستوى، ويقبل صيغ الموقع المختلفة.
    func importData(_ data: Data) {
        let incoming: ProgressExport
        do {
            incoming = try ProgressExport(flexibleData: data)
        } catch {
            importMessage = "تعذّرت قراءة ملف التقدم. تأكد أنه ملف JSON صدّرته من التطبيق أو الموقع. لم يتغيّر تقدمك الحالي."
            return
        }
        let looksLikeOurs = incoming.app == "ReadToSpeakAI"
            || !incoming.units.isEmpty || !incoming.knownWords.isEmpty
            || !incoming.personalWords.isEmpty
        guard looksLikeOurs else {
            importMessage = "هذا الملف لا يبدو ملف تقدم Read to Speak AI (لا وحدات ولا كلمات فيه). لم يتغيّر تقدمك."
            return
        }
        merging = true
        for (id, progress) in incoming.units {
            var merged = units[id] ?? UnitProgress()
            merged.completedSteps = Array(Set(merged.completedSteps + progress.completedSteps)).sorted()
            merged.bestAccuracy = max(merged.bestAccuracy, progress.bestAccuracy)
            merged.bestFluency = max(merged.bestFluency, progress.bestFluency)
            // آخر نتيجة من الأحدث زمنيًا لا من الملف الوارد دائمًا
            if let incomingDate = progress.lastStudied,
               merged.lastStudied == nil || incomingDate > (merged.lastStudied ?? .distantPast) {
                merged.lastAccuracy = progress.lastAccuracy
            }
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
        for (word, count) in incoming.vocabMastery {
            vocabMastery[word] = max(vocabMastery[word] ?? 0, count)
        }
        for (word, due) in incoming.reviewDue where reviewDue[word] == nil {
            reviewDue[word] = due
        }
        for (id, text) in incoming.writingAnswers where (writingAnswers[id] ?? "").isEmpty {
            writingAnswers[id] = text
        }
        for (id, answers) in incoming.speakAnswers {
            var merged = speakAnswers[id] ?? [:]
            for (question, answer) in answers where (merged[question] ?? "").isEmpty {
                merged[question] = answer
            }
            speakAnswers[id] = merged
        }
        for (level, result) in incoming.assessments {
            if let existing = assessments[level] {
                if result.date > existing.date { assessments[level] = result }
            } else {
                assessments[level] = result
            }
        }
        // قاعدة الكلمات: دمج بلا تكرار، السياقات تتحد ولا تُحذف كلمة
        for word in incoming.personalWords {
            mergePersonalWord(word)
        }
        // لا نخفّض مستوى المتعلم بسبب ملف أقدم من الموقع
        if let level = CEFRLevel(rawValue: incoming.currentLevel),
           level.index > currentLevel.index {
            currentLevel = level
        }
        merging = false
        save()
        importMessage = "تم استيراد التقدم ودمجه بنجاح (صيغة v\(incoming.version)) دون حذف نتيجتك الأفضل أو تخفيض مستواك. قاعدة كلماتك الآن \(personalWords.count) كلمة."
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
        p.bestFluency = max(p.bestFluency, analysis.fluency)
        p.lastStudied = Date()
        units[unit.id] = p
        // كل كلمة مشكلة تُحسب مرة واحدة في المحاولة حتى لا تتضخم بالتكرار
        let problems = Set(analysis.missingWords.map { $0.lowercased() }
            + analysis.substitutions.map { $0.target.lowercased() })
        for word in problems { wordErrors[word, default: 0] += 1 }
        // مراجعة متباعدة لمفردات الوحدة: الصحيحة تتقدم، والخاطئة تعود غدًا
        let correctWords = Set(analysis.wordResults.filter { $0.matched }
            .map { $0.word.lowercased() })
        for item in unit.vocabulary {
            let key = item.word.lowercased()
            if problems.contains(key) {
                scheduleReview(word: item.word, afterDays: 1)
            } else if correctWords.contains(key) || analysis.accuracy >= 0.85 {
                advanceMastery(word: item.word)
            }
        }
        markToday()
    }

    func toggleKnown(word: String) {
        if knownWords.contains(word) {
            knownWords.remove(word)
        } else {
            knownWords.insert(word)
            advanceMastery(word: word)
        }
    }

    /// إتقان الكلمة يُبنى بالاستخدام المتكرر: فترات ١، ٣، ٧، ١٤، ٣٠ يومًا.
    func advanceMastery(word: String) {
        let count = min(5, (vocabMastery[word] ?? 0) + 1)
        vocabMastery[word] = count
        let intervals = [1, 3, 7, 14, 30]
        scheduleReview(word: word, afterDays: intervals[count - 1])
        if count >= 3 { knownWords.insert(word) }
    }

    private func scheduleReview(word: String, afterDays days: Int) {
        let date = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
        reviewDue[word] = Self.dayString(date)
    }

    /// كلمات حان موعد مراجعتها اليوم أو فات.
    var dueReviewWords: [String] {
        let today = Self.dayString(Date())
        return reviewDue.filter { $0.value <= today }
            .sorted { $0.value < $1.value }.map { $0.key }
    }

    func recordDrill(_ drill: PronunciationDrill) {
        drillAttempts[drill.id, default: 0] += 1
        markToday()
    }

    func recordAssessment(level: CEFRLevel, result: AssessmentResult) {
        assessments[level.rawValue] = result
        markToday()
    }

    func writingAnswer(for unit: LearningUnit) -> String { writingAnswers[unit.id] ?? "" }
    func setWritingAnswer(_ text: String, for unit: LearningUnit) {
        writingAnswers[unit.id] = text
    }
    func speakAnswer(for unit: LearningUnit, question: String) -> String {
        speakAnswers[unit.id]?[question] ?? ""
    }
    func setSpeakAnswer(_ text: String, for unit: LearningUnit, question: String) {
        var answers = speakAnswers[unit.id] ?? [:]
        answers[question] = text
        speakAnswers[unit.id] = answers
    }

    private func markToday() {
        streakDays.insert(Self.dayString(Date()))
    }

    nonisolated static func dayString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    // MARK: قاعدة الكلمات الشخصية «كلماتي»

    func personalWord(forTerm term: String) -> PersonalWord? {
        let key = PersonalWord.key(for: term)
        return personalWords.first { $0.id == key }
    }

    /// حفظ كلمة مع منع التكرار: الموجودة تُدمج وتتراكم سياقاتها،
    /// والجديدة تُضاف بتاريخها ومستواها وموعد مراجعتها الأول.
    @discardableResult
    func mergePersonalWord(_ incoming: PersonalWord) -> PersonalWord {
        var word = incoming
        word.word = word.word.trimmingCharacters(in: .whitespacesAndNewlines)
        if word.reviewDue.isEmpty {
            word.reviewDue = Self.dayString(
                Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date())
        }
        word.pendingMeaning = word.meaningAR.isEmpty
        if let index = personalWords.firstIndex(where: { $0.id == word.id }) {
            let merged = personalWords[index].merged(with: word)
            personalWords[index] = merged
            return merged
        }
        personalWords.append(word)
        return word
    }

    func updatePersonalWord(_ word: PersonalWord) {
        var edited = word
        edited.updatedAt = Date()
        edited.pendingMeaning = edited.meaningAR.isEmpty
        if let index = personalWords.firstIndex(where: { $0.id == edited.id }) {
            personalWords[index] = edited
        } else {
            personalWords.append(edited)
        }
    }

    func deletePersonalWord(id: String) {
        personalWords.removeAll { $0.id == id }
    }

    /// تقييم بطاقة مراجعة: يحدّث المرحلة والموعد والحالة والإحصاء.
    func gradePersonalWord(id: String, grade: ReviewGrade) {
        guard let index = personalWords.firstIndex(where: { $0.id == id }) else { return }
        var word = personalWords[index]
        let next = WordSRS.next(stage: word.reviewStage, grade: grade)
        word.reviewStage = next.stage
        word.reviewDue = Self.dayString(
            Calendar.current.date(byAdding: .day, value: next.days, to: Date()) ?? Date())
        word.status = WordSRS.status(stage: next.stage, grade: grade)
        word.reviewCount += 1
        if grade != .again { word.correctCount += 1 }
        word.updatedAt = Date()
        personalWords[index] = word
    }

    var duePersonalWords: [PersonalWord] {
        personalWords.filter { $0.isDueToday }
            .sorted { $0.reviewDue < $1.reviewDue }
    }

    var pendingPersonalWords: [PersonalWord] {
        personalWords.filter { $0.pendingMeaning }
    }

    /// تصدير قاعدة الكلمات وحدها JSON متوافق مع الموقع (نفس حقول v3).
    func exportWordsData() -> Data {
        let payload: [String: Any] = [
            "app": "ReadToSpeakAI",
            "version": 3,
            "appVersion": "1.3.0",
            "exportedAt": ISO8601DateFormatter().string(from: Date()),
            "personalWords": personalWords.map { word in
                (try? JSONSerialization.jsonObject(
                    with: Self.encoder.encode(word))) ?? [:]
            },
        ]
        return (try? JSONSerialization.data(
            withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])) ?? Data()
    }

    // MARK: مؤشرات

    var totalUnits: Int { Content.units.count }
    var completedUnitsCount: Int {
        Content.units.filter { progress(for: $0).isComplete }.count
    }
    var masteredUnitsCount: Int {
        Content.units.filter { progress(for: $0).isMastered }.count
    }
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
        let ordered = CEFRLevel.allCases
            .filter { $0.index >= currentLevel.index }
            .flatMap { Content.units(for: $0) }
        if let unfinished = ordered.first(where: { !progress(for: $0).isComplete }) {
            return unfinished
        }
        return Content.units.last ?? Content.units[0]
    }
    func levelFraction(_ level: CEFRLevel) -> Double {
        let list = Content.units(for: level)
        guard !list.isEmpty else { return 0 }
        let done = list.reduce(0.0) { sum, unit in
            sum + Double(Set(progress(for: unit).completedSteps).count) / 6.0
        }
        return done / Double(list.count)
    }
    /// جاهزية الانتقال: ٨٠٪ من وحدات المستوى مكتملة ومتوسط أفضل دقة ٨٠٪+.
    func readyForNextLevel(_ level: CEFRLevel) -> Bool {
        let list = Content.units(for: level)
        guard !list.isEmpty else { return false }
        let complete = list.filter { progress(for: $0).isComplete }.count
        let accuracies = list.map { progress(for: $0).bestAccuracy }.filter { $0 > 0 }
        let average = accuracies.isEmpty ? 0
            : accuracies.reduce(0, +) / Double(accuracies.count)
        return Double(complete) / Double(list.count) >= 0.8 && average >= 0.8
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
