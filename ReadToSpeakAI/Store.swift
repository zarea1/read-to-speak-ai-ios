import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// مخزن التقدم بفصل كامل بين لغتي التعلم (v1.4.0):
/// الحقول المنشورة تمثل اللغة النشطة فقط، وحالة اللغة الأخرى محفوظة
/// منفصلة في `inactiveStates`. التبديل يحفظ النشطة ويحمّل الأخرى دون
/// أي خلط في التقدم أو الكلمات أو المستوى أو اللهجة. مفتاح الحفظ
/// نفسه منذ v1.0 حتى لا يضيع تقدم الإنجليزية، والصيغة الآن v4 مع
/// قراءة v1–v3 كإنجليزية.
@MainActor
final class ProgressStore: ObservableObject {
    @Published var selectedLanguage: LearningLanguage {
        didSet {
            defaults.set(selectedLanguage.rawValue, forKey: Keys.selectedLanguage)
            save()
        }
    }
    @Published var currentLevel: CEFRLevel {
        didSet {
            if selectedLanguage == .english {
                defaults.set(currentLevel.rawValue, forKey: Keys.level)
            }
            save()
        }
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
        didSet {
            if selectedLanguage == .english {
                defaults.set(recognitionLocale, forKey: Keys.recognitionLocale)
            }
            save()
        }
    }
    /// كلمات اللغة النشطة فقط — كلمات اللغة الأخرى في حالتها المنفصلة.
    @Published var personalWords: [PersonalWord] = [] { didSet { save() } }
    @Published var importMessage: String? = nil
    /// v1.5.0 pilot progress: additive only, separate key, never
    /// touches the existing progress export or its key.
    @Published var pilotLessons: [String: PilotLessonProgress] = [:] {
        didSet { savePilotLessons() }
    }

    private let defaults = UserDefaults.standard
    private enum Keys {
        static let level = "rts.currentLevel"
        static let progress = "rts.progressExport.v1"   // نفس مفتاح v1.0 حتى لا يضيع التقدم
        static let recognitionLocale = "rts.recognitionLocale"
        static let selectedLanguage = "rts.selectedLanguage"
        static let pilotLessons = "rts.pilotLessons.v1"
    }
    private var inactiveStates: [LearningLanguage: LanguageProgress] = [:]
    private var loading = true
    private var merging = false
    private var switching = false

    init() {
        let decoded: ProgressExport? = UserDefaults.standard
            .data(forKey: Keys.progress)
            .flatMap { try? ProgressExport(flexibleData: $0) }
        let initialLanguage = decoded.map {
            LearningLanguage.from($0.selectedLanguage)
        } ?? LearningLanguage.from(
            UserDefaults.standard.string(forKey: Keys.selectedLanguage))
        selectedLanguage = initialLanguage
        currentLevel = initialLanguage.defaultLevel
        recognitionLocale = initialLanguage.defaultVoiceLocale

        var states: [LearningLanguage: LanguageProgress] = [:]
        for language in LearningLanguage.allCases {
            states[language] = decoded?.languages[language.rawValue]
                ?? .empty(for: language)
        }
        if decoded == nil {
            // أول تشغيل/بيانات أقدم من ملف التقدم: مفاتيح v1.0 المفردة
            var english = states[.english] ?? .empty(for: .english)
            if let savedLevel = UserDefaults.standard.string(forKey: Keys.level),
               let level = CEFRLevel(rawValue: savedLevel),
               CEFRLevel.englishLevels.contains(level) {
                english.currentLevel = level.rawValue
            }
            english.recognitionLocale = UserDefaults.standard
                .string(forKey: Keys.recognitionLocale) ?? "en-US"
            states[.english] = english
        }
        inactiveStates = states.filter { $0.key != initialLanguage }
        loadState(states[initialLanguage] ?? .empty(for: initialLanguage),
                  language: initialLanguage)
        if let data = UserDefaults.standard.data(forKey: Keys.pilotLessons),
           let decoded = try? JSONDecoder().decode(
               [String: PilotLessonProgress].self, from: data) {
            pilotLessons = decoded
        }
        loading = false
    }

    // MARK: تبديل اللغة وفصل الحالة

    /// تبديل لغة التعلم: حفظ حالة الحالية كاملة وتحميل حالة الأخرى.
    /// لا يتغير أي تقدم أو كلمة أو مستوى أو لهجة في أيٍّ منهما.
    func switchLanguage(to language: LearningLanguage) {
        guard language != selectedLanguage else { return }
        switching = true
        inactiveStates[selectedLanguage] = snapshotActive()
        let next = inactiveStates.removeValue(forKey: language)
            ?? .empty(for: language)
        selectedLanguage = language
        loadState(next, language: language)
        switching = false
        save()
    }

    private func loadState(_ state: LanguageProgress,
                           language: LearningLanguage) {
        let wasLoading = loading
        loading = true
        let level = CEFRLevel(rawValue: state.currentLevel)
            ?? language.defaultLevel
        currentLevel = language.levels.contains(level)
            ? level : language.defaultLevel
        units = state.units
        knownWords = Set(state.knownWords)
        wordErrors = state.wordErrors
        drillAttempts = state.drillAttempts
        streakDays = Set(state.streakDays)
        vocabMastery = state.vocabMastery
        reviewDue = state.reviewDue
        writingAnswers = state.writingAnswers
        speakAnswers = state.speakAnswers
        assessments = state.assessments
        recognitionLocale = language.voiceLocales.contains(state.recognitionLocale)
            ? state.recognitionLocale : language.defaultVoiceLocale
        personalWords = state.personalWords.map { word in
            var tagged = word
            tagged.language = language.rawValue
            return tagged
        }
        loading = wasLoading
    }

    private func snapshotActive() -> LanguageProgress {
        var state = LanguageProgress()
        state.currentLevel = currentLevel.rawValue
        state.units = units
        state.knownWords = Array(knownWords).sorted()
        state.wordErrors = wordErrors
        state.drillAttempts = drillAttempts
        state.streakDays = Array(streakDays).sorted()
        state.vocabMastery = vocabMastery
        state.reviewDue = reviewDue
        state.writingAnswers = writingAnswers
        state.speakAnswers = speakAnswers
        state.assessments = assessments
        state.recognitionLocale = recognitionLocale
        state.voiceLocale = SpeechService.storedVoiceLocale(for: selectedLanguage)
        state.totalUnits = Content.units(for: selectedLanguage).count
        state.personalWords = personalWords
        return state
    }

    private func state(for language: LearningLanguage) -> LanguageProgress {
        if language == selectedLanguage { return snapshotActive() }
        return inactiveStates[language] ?? .empty(for: language)
    }

    private static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }

    private func save() {
        guard !loading, !merging, !switching else { return }
        if let data = try? Self.encoder.encode(exportValue()) {
            defaults.set(data, forKey: Keys.progress)
        }
    }

    /// تصدير v4: قسم منفصل لكل لغة + مرآة علوية إنجليزية للتوافق
    /// الرجعي + كل الكلمات موسومة بلغتها.
    func exportValue() -> ProgressExport {
        var languages: [String: LanguageProgress] = [:]
        for language in LearningLanguage.allCases {
            languages[language.rawValue] = state(for: language)
        }
        let english = languages[LearningLanguage.english.rawValue]
            ?? .empty(for: .english)
        var value = ProgressExport(
            currentLevel: english.currentLevel, units: english.units,
            knownWords: english.knownWords, wordErrors: english.wordErrors,
            drillAttempts: english.drillAttempts,
            streakDays: english.streakDays)
        value.vocabMastery = english.vocabMastery
        value.reviewDue = english.reviewDue
        value.writingAnswers = english.writingAnswers
        value.speakAnswers = english.speakAnswers
        value.assessments = english.assessments
        value.recognitionLocale = english.recognitionLocale
        value.voiceLocale = english.voiceLocale
        value.totalUnits = Content.units.count
        value.personalWords = LearningLanguage.allCases.flatMap {
            languages[$0.rawValue]?.personalWords ?? []
        }
        value.selectedLanguage = selectedLanguage.rawValue
        value.languages = languages
        value.totalUnitsByLanguage = [
            LearningLanguage.english.rawValue: Content.units.count,
            LearningLanguage.spanish.rawValue: Content.spanishUnits.count,
        ]
        return value
    }

    func exportData() -> Data {
        (try? Self.encoder.encode(exportValue())) ?? Data()
    }

    /// استيراد مزامنة يدوية v4 أو v1–v3 أو صيغ موقع: دمج كل لغة في
    /// قسمها فقط، لا يمسح الأفضل، ولا يخفّض مستوى أي لغة. البيانات
    /// القديمة دون وسم لغة تُدمج في الإنجليزية وحدها.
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
            || incoming.languages.values.contains {
                !$0.units.isEmpty || !$0.personalWords.isEmpty
            }
        guard looksLikeOurs else {
            importMessage = "هذا الملف لا يبدو ملف تقدم Read to Speak AI (لا وحدات ولا كلمات فيه). لم يتغيّر تقدمك."
            return
        }
        merging = true
        for language in LearningLanguage.allCases {
            let current = state(for: language)
            let other = incoming.languages[language.rawValue]
                ?? .empty(for: language)
            let merged = Self.mergedLanguage(current: current, incoming: other,
                                             language: language)
            if language == selectedLanguage {
                loadState(merged, language: language)
            } else {
                inactiveStates[language] = merged
            }
            // لهجة نطق اللغة من الملف إن كانت صالحة لها
            if language.voiceLocales.contains(other.voiceLocale) {
                defaults.set(other.voiceLocale,
                             forKey: "rts.voiceLocale.\(language.rawValue)")
                if language == .english {
                    defaults.set(other.voiceLocale, forKey: "rts.voiceLocale")
                }
            }
        }
        merging = false
        save()
        let englishWords = state(for: .english).personalWords.count
        let spanishWords = state(for: .spanish).personalWords.count
        importMessage = "تم استيراد التقدم ودمجه بنجاح (صيغة v\(incoming.version)) دون حذف نتيجتك الأفضل أو تخفيض مستواك أو خلط اللغتين. كلماتك: \(englishWords) إنجليزية و\(spanishWords) إسبانية."
    }

    /// دمج تقدم لغة واحدة: اتحاد خطوات، أعلى دقة، أحدث نتيجة،
    /// كلمات بلا تكرار داخل اللغة نفسها، ومستوى يُرفع ولا يُخفّض.
    static func mergedLanguage(current: LanguageProgress,
                               incoming: LanguageProgress,
                               language: LearningLanguage) -> LanguageProgress {
        var result = current
        for (id, progress) in incoming.units {
            var merged = result.units[id] ?? UnitProgress()
            merged.completedSteps = Array(
                Set(merged.completedSteps + progress.completedSteps)).sorted()
            merged.bestAccuracy = max(merged.bestAccuracy, progress.bestAccuracy)
            merged.bestFluency = max(merged.bestFluency, progress.bestFluency)
            if let incomingDate = progress.lastStudied,
               merged.lastStudied == nil
                || incomingDate > (merged.lastStudied ?? .distantPast) {
                merged.lastAccuracy = progress.lastAccuracy
            }
            merged.attempts = max(merged.attempts, progress.attempts)
            merged.lastStudied = [merged.lastStudied, progress.lastStudied]
                .compactMap { $0 }.max()
            result.units[id] = merged
        }
        result.knownWords = Array(
            Set(result.knownWords).union(incoming.knownWords)).sorted()
        for (word, count) in incoming.wordErrors {
            result.wordErrors[word] = max(result.wordErrors[word] ?? 0, count)
        }
        for (id, count) in incoming.drillAttempts {
            result.drillAttempts[id] = max(result.drillAttempts[id] ?? 0, count)
        }
        result.streakDays = Array(
            Set(result.streakDays).union(incoming.streakDays)).sorted()
        for (word, count) in incoming.vocabMastery {
            result.vocabMastery[word] = max(result.vocabMastery[word] ?? 0, count)
        }
        for (word, due) in incoming.reviewDue where result.reviewDue[word] == nil {
            result.reviewDue[word] = due
        }
        for (id, text) in incoming.writingAnswers
        where (result.writingAnswers[id] ?? "").isEmpty {
            result.writingAnswers[id] = text
        }
        for (id, answers) in incoming.speakAnswers {
            var merged = result.speakAnswers[id] ?? [:]
            for (question, answer) in answers where (merged[question] ?? "").isEmpty {
                merged[question] = answer
            }
            result.speakAnswers[id] = merged
        }
        for (level, assessment) in incoming.assessments {
            if let existing = result.assessments[level] {
                if assessment.date > existing.date {
                    result.assessments[level] = assessment
                }
            } else {
                result.assessments[level] = assessment
            }
        }
        for word in incoming.personalWords {
            var tagged = word
            tagged.language = language.rawValue
            if tagged.reviewDue.isEmpty {
                tagged.reviewDue = dayString(
                    Calendar.current.date(byAdding: .day, value: 1,
                                          to: Date()) ?? Date())
            }
            tagged.pendingMeaning = tagged.meaningAR.isEmpty
            if let index = result.personalWords.firstIndex(
                where: { $0.id == tagged.id }) {
                result.personalWords[index] =
                    result.personalWords[index].merged(with: tagged)
            } else {
                result.personalWords.append(tagged)
            }
        }
        if let incomingLevel = CEFRLevel(rawValue: incoming.currentLevel),
           language.levels.contains(incomingLevel),
           let currentLevel = CEFRLevel(rawValue: result.currentLevel),
           incomingLevel.index > currentLevel.index {
            result.currentLevel = incomingLevel.rawValue
        }
        if language.voiceLocales.contains(incoming.recognitionLocale),
           !incoming.units.isEmpty {
            result.recognitionLocale = incoming.recognitionLocale
        }
        if language.voiceLocales.contains(incoming.voiceLocale) {
            result.voiceLocale = incoming.voiceLocale
        }
        result.totalUnits = Content.units(for: language).count
        return result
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

    // MARK: Market pilot (additive v1.5.0 state)

    private func savePilotLessons() {
        guard !loading else { return }
        if let data = try? JSONEncoder().encode(pilotLessons) {
            defaults.set(data, forKey: Keys.pilotLessons)
        }
    }

    func pilotProgress(lessonID: String) -> PilotLessonProgress {
        pilotLessons[lessonID] ?? PilotLessonProgress()
    }

    func setPilotCurrentStep(_ step: LessonStep, lessonID: String) {
        var progress = pilotProgress(lessonID: lessonID)
        progress.currentStep = step.rawValue
        progress.lastStudied = Date()
        pilotLessons[lessonID] = progress
    }

    func completePilotStep(_ step: LessonStep, lessonID: String) {
        var progress = pilotProgress(lessonID: lessonID)
        if !progress.completedSteps.contains(step.rawValue) {
            progress.completedSteps.append(step.rawValue)
            progress.completedSteps.sort()
        }
        progress.currentStep = min(step.rawValue + 1,
                                   LessonStep.allCases.count - 1)
        progress.lastStudied = Date()
        pilotLessons[lessonID] = progress
        markToday()
    }

    func answerPilotPause(questionID: String, choiceID: String,
                          lessonID: String) {
        var progress = pilotProgress(lessonID: lessonID)
        progress.answeredPauseQuestions[questionID] = choiceID
        progress.lastStudied = Date()
        pilotLessons[lessonID] = progress
    }

    func togglePilotKnownWord(wordID: String, lessonID: String) {
        var progress = pilotProgress(lessonID: lessonID)
        if progress.knownWordIDs.contains(wordID) {
            progress.knownWordIDs.removeAll { $0 == wordID }
        } else {
            progress.knownWordIDs.append(wordID)
        }
        pilotLessons[lessonID] = progress
    }

    func recordPilotAnalysis(_ analysis: SpeechAnalysis, lessonID: String) {
        var progress = pilotProgress(lessonID: lessonID)
        progress.attempts += 1
        progress.bestAccuracy = max(progress.bestAccuracy, analysis.accuracy)
        progress.lastStudied = Date()
        pilotLessons[lessonID] = progress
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

    func personalWord(forTerm term: String,
                      language: LearningLanguage? = nil) -> PersonalWord? {
        let target = language ?? selectedLanguage
        let key = target.rawValue + ":" + PersonalWord.key(for: term)
        return state(for: target).personalWords.first { $0.id == key }
    }

    /// حفظ كلمة مع منع التكرار: الموجودة تُدمج وتتراكم سياقاتها،
    /// والجديدة تُضاف بتاريخها ومستواها وموعد مراجعتها الأول.
    @discardableResult
    func mergePersonalWord(_ incoming: PersonalWord) -> PersonalWord {
        var word = incoming
        // كلمة بلغة غير النشطة تُحفظ في قسم لغتها، لا في القائمة الظاهرة
        if word.learningLanguage != selectedLanguage {
            let language = word.learningLanguage
            var state = inactiveStates[language] ?? .empty(for: language)
            if word.reviewDue.isEmpty {
                word.reviewDue = Self.dayString(
                    Calendar.current.date(byAdding: .day, value: 1,
                                          to: Date()) ?? Date())
            }
            word.pendingMeaning = word.meaningAR.isEmpty
            if let index = state.personalWords.firstIndex(
                where: { $0.id == word.id }) {
                let merged = state.personalWords[index].merged(with: word)
                state.personalWords[index] = merged
                inactiveStates[language] = state
                save()
                return merged
            }
            state.personalWords.append(word)
            inactiveStates[language] = state
            save()
            return word
        }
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
        if edited.learningLanguage != selectedLanguage {
            let language = edited.learningLanguage
            var state = inactiveStates[language] ?? .empty(for: language)
            if let index = state.personalWords.firstIndex(
                where: { $0.id == edited.id }) {
                state.personalWords[index] = edited
            } else {
                state.personalWords.append(edited)
            }
            inactiveStates[language] = state
            save()
            return
        }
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

    /// تصدير قاعدة الكلمات وحدها JSON v4: كلمات اللغتين موسومة
    /// بلغتها حتى لا يضيع أي قسم عند الاستيراد.
    func exportWordsData() -> Data {
        let allWords = LearningLanguage.allCases.flatMap {
            state(for: $0).personalWords
        }
        let payload: [String: Any] = [
            "app": "ReadToSpeakAI",
            "version": 4,
            "appVersion": "1.4.0",
            "exportedAt": ISO8601DateFormatter().string(from: Date()),
            "selectedLanguage": selectedLanguage.rawValue,
            "personalWords": allWords.map { word in
                (try? JSONSerialization.jsonObject(
                    with: Self.encoder.encode(word))) ?? [:]
            },
        ]
        return (try? JSONSerialization.data(
            withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])) ?? Data()
    }

    // MARK: مؤشرات

    var totalUnits: Int { Content.units(for: selectedLanguage).count }
    var completedUnitsCount: Int {
        Content.units(for: selectedLanguage)
            .filter { progress(for: $0).isComplete }.count
    }
    var masteredUnitsCount: Int {
        Content.units(for: selectedLanguage)
            .filter { progress(for: $0).isMastered }.count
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
        let languageUnits = Content.units(for: selectedLanguage)
        let ordered = selectedLanguage.levels
            .filter { $0.index >= currentLevel.index }
            .flatMap { Content.units(for: $0, language: selectedLanguage) }
        if let unfinished = ordered.first(where: { !progress(for: $0).isComplete }) {
            return unfinished
        }
        return languageUnits.last ?? languageUnits[0]
    }
    func levelFraction(_ level: CEFRLevel) -> Double {
        let list = Content.units(for: level, language: selectedLanguage)
        guard !list.isEmpty else { return 0 }
        let done = list.reduce(0.0) { sum, unit in
            sum + Double(Set(progress(for: unit).completedSteps).count) / 6.0
        }
        return done / Double(list.count)
    }
    /// جاهزية الانتقال: ٨٠٪ من وحدات المستوى مكتملة ومتوسط أفضل دقة ٨٠٪+.
    func readyForNextLevel(_ level: CEFRLevel) -> Bool {
        let list = Content.units(for: level, language: selectedLanguage)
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
