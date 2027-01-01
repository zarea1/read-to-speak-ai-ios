import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("اليوم", systemImage: "sun.max.fill") }
            PathView()
                .tabItem { Label("المسار", systemImage: "map.fill") }
            PronunciationView()
                .tabItem { Label("النطق", systemImage: "waveform") }
            ConversationView()
                .tabItem { Label("المحادثة", systemImage: "bubble.left.and.bubble.right.fill") }
            ProgressViewTab()
                .tabItem { Label("تقدمي", systemImage: "chart.bar.fill") }
        }
    }
}

// MARK: - اليوم

struct TodayView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    levelPicker
                    todayUnitCard
                    wordsCard
                    dueReviewCard
                    dailyDrillCard
                    levelTestCard
                    methodCard
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("Read to Speak AI")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var header: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("تعلم الإنجليزية بالقراءة بصوت عالٍ")
                    .font(.title2.bold()).foregroundStyle(Theme.navy)
                Text("هذا التطبيق للبالغين الذين يتعلمون الإنجليزية من مستوى A2 إلى C2: في كل وحدة تستمع إلى نص قصير، تقرأه بصوت عالٍ وتسجّل قراءتك، ثم يقارن التطبيق كلماتك بالنص ويوضح لك ما يحتاج إلى تدريب.")
                    .font(.subheadline).foregroundStyle(Theme.ink)
                PhotoView(name: "HeroReading",
                          accessibilityLabel: "متعلم يقرأ كتابًا بصوت عالٍ ويسجّل صوته بالهاتف")
                Text("\(Content.units.count) وحدة في 7 مستويات، 12 وحدة في كل مستوى. كل وحدة ست خطوات: استماع، تقليد كالظل، قراءة بصوت عالٍ، كلمات نشطة، تحدّث، مراجعة.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    private var levelPicker: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("مستواك الحالي").font(.headline).foregroundStyle(Theme.navy)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(CEFRLevel.allCases) { level in
                            Button {
                                store.currentLevel = level
                            } label: {
                                Text(level.rawValue)
                                    .font(.subheadline.bold())
                                    .padding(.horizontal, 12).padding(.vertical, 8)
                                    .foregroundStyle(store.currentLevel == level ? .white : Theme.navy)
                                    .background(store.currentLevel == level ? Theme.navy : Theme.surfaceMuted.opacity(0.6))
                                    .clipShape(Capsule())
                            }
                            .environment(\.layoutDirection, .leftToRight)
                        }
                    }
                }
                Text("\(store.currentLevel.titleAR) — \(store.currentLevel.goalAR)")
                    .font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
    }

    private var todayUnitCard: some View {
        let unit = store.nextUnit
        let progress = store.progress(for: unit)
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("وحدة اليوم").font(.headline).foregroundStyle(Theme.navy)
                    Spacer()
                    LevelBadge(level: unit.level)
                }
                EnglishText(text: unit.titleEN, font: .title3.bold(), color: Theme.navy)
                Text(unit.titleAR).font(.subheadline).foregroundStyle(Theme.muted)
                HStack(spacing: 8) {
                    ForEach(0..<6, id: \.self) { step in
                        Capsule()
                            .fill(progress.completedSteps.contains(step) ? Theme.navy : Theme.surfaceMuted)
                            .frame(height: 7)
                    }
                }
                Text("أنجزت \(progress.completedSteps.count) من 6 خطوات في هذه الوحدة.")
                    .font(.caption).foregroundStyle(Theme.muted)
                NavigationLink {
                    UnitView(unit: unit)
                } label: {
                    HStack {
                        Image(systemName: "play.fill")
                        Text(progress.completedSteps.isEmpty ? "ابدأ الوحدة" : "تابع الوحدة").font(.headline)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .foregroundStyle(.white).background(Theme.navy)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }


    private var wordsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("كلماتي — قاعدة كلماتك الشخصية", systemImage: "text.book.closed.fill")
                    .font(.headline).foregroundStyle(Theme.navy)
                Text(store.personalWords.isEmpty
                     ? "اضغط أي كلمة في جملة درس، أو اسأل «الكلمة دي معناها إيه؟» وستُحفظ الكلمة هنا بمعناها ونطقها وسياقها وتاريخها ومستواها، مع بطاقات مراجعة متباعدة واختبار حفظ."
                     : "عندك \(store.personalWords.count) كلمة محفوظة، منها \(store.duePersonalWords.count) مستحقة للمراجعة اليوم و\(store.pendingPersonalWords.count) بانتظار المعنى. تحت كل جملة تدريب معناها بالعربي، واضغط أي كلمة لحفظها.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                NavigationLink {
                    WordsView()
                } label: {
                    HStack {
                        Image(systemName: "text.book.closed.fill")
                        Text("افتح كلماتي واسأل عن كلمة").font(.headline)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .foregroundStyle(.white).background(Theme.navy)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    private var dueReviewCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Label("مراجعة متباعدة مستحقة اليوم", systemImage: "calendar.badge.clock")
                    .font(.headline).foregroundStyle(Theme.navy)
                if store.dueReviewWords.isEmpty {
                    Text("لا كلمات مستحقة اليوم. كل كلمة تتعلمها تُجدول تلقائيًا بعد يوم، ثم ٣، ثم ٧، ثم ١٤، ثم ٣٠ يومًا.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                } else {
                    Text("راجع هذه الكلمات بصوت عالٍ وضع كلًا منها في جملة من عندك:")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    ForEach(store.dueReviewWords.prefix(10), id: \.self) { word in
                        HStack {
                            Button { speech.speakSlowly(word) } label: {
                                Image(systemName: "speaker.wave.2.fill")
                                    .foregroundStyle(Theme.navy)
                            }
                            WordChipButton(word: word, context: WordContext.make(
                                sentenceEN: "", level: store.currentLevel,
                                sourceTitle: "مراجعة متباعدة مستحقة"))
                            Spacer()
                            Button("راجعتها ✓") { store.advanceMastery(word: word) }
                                .font(.caption.bold()).foregroundStyle(Theme.success)
                        }
                    }
                }
            }
        }
    }

    private var levelTestCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("اختبار انتقال المستوى", systemImage: "checkmark.circle.fill")
                    .font(.headline).foregroundStyle(Theme.navy)
                Text(store.readyForNextLevel(store.currentLevel)
                     ? "أكملت معظم وحدات \(store.currentLevel.rawValue) بدقة جيدة — جرّب اختبار الانتقال الآن."
                     : "عند إكمال ٨٠٪ من وحدات مستواك بمتوسط دقة ٨٠٪ فأكثر، خذ اختبار الانتقال: قراءة مسجلة + فهم + كتابة.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                NavigationLink {
                    LevelTestView(level: store.currentLevel)
                } label: {
                    HStack {
                        Image(systemName: "doc.text.magnifyingglass")
                        Text("اختبار \(store.currentLevel.rawValue)").font(.headline)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .foregroundStyle(.white).background(Theme.navy)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    private var dailyDrillCard: some View {
        let drills = PronunciationContent.drills
        let day = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
        let drill = drills[day % drills.count]
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("تمرين نطق اليوم: \(drill.kind.rawValue)", systemImage: drill.kind.symbol)
                    .font(.headline).foregroundStyle(Theme.navy)
                SentenceBlock(
                    sentence: drill.promptEN,
                    meaningAR: SentenceMeanings.drills[drill.id],
                    context: WordContext.make(
                        sentenceEN: drill.promptEN,
                        sentenceAR: SentenceMeanings.drills[drill.id] ?? "",
                        level: store.currentLevel,
                        sourceTitle: "تمرين نطق اليوم: \(drill.titleAR)"),
                    font: .body.weight(.semibold))
                Text(drill.tipAR).font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
    }

    private var methodCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("طريقة كل وحدة").font(.headline).foregroundStyle(Theme.navy)
                ForEach(UnitStep.allCases, id: \.rawValue) { step in
                    HStack(spacing: 12) {
                        Text("\(step.rawValue + 1)")
                            .font(.caption.bold()).foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(Theme.navy).clipShape(Circle())
                        Text(step.titleAR).font(.subheadline)
                        Spacer()
                        Text(step.titleEN).font(.caption).foregroundStyle(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }
            }
        }
    }
}

enum UnitStep: Int, CaseIterable {
    case listen, shadow, readAloud, vocabulary, speak, review
    var titleEN: String {
        switch self {
        case .listen: return "Listen"
        case .shadow: return "Shadow"
        case .readAloud: return "Read aloud"
        case .vocabulary: return "Active Vocabulary"
        case .speak: return "Speak"
        case .review: return "Review"
        }
    }
    var titleAR: String {
        switch self {
        case .listen: return "استمع"
        case .shadow: return "قلّد كالظل"
        case .readAloud: return "اقرأ بصوت عالٍ"
        case .vocabulary: return "الكلمات النشطة"
        case .speak: return "تحدّث"
        case .review: return "راجع"
        }
    }
    var symbol: String {
        switch self {
        case .listen: return "ear.fill"
        case .shadow: return "person.wave.2.fill"
        case .readAloud: return "mic.fill"
        case .vocabulary: return "text.book.closed.fill"
        case .speak: return "bubble.left.fill"
        case .review: return "arrow.triangle.2.circlepath"
        }
    }
}

// MARK: - المسار

struct PathView: View {
    @EnvironmentObject private var store: ProgressStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("المسار الكامل: A2 → B1 → B1+ → B2 → B2+ → C1 → C2")
                        .font(.headline).foregroundStyle(Theme.navy)
                        .environment(\.layoutDirection, .leftToRight)
                    Text("\(Content.units.count) وحدة أصلية، 12 وحدة في كل مستوى، لكل وحدة هدف can-do وقواعد ونطق ومهام استماع وقراءة ومحادثة وكتابة ومراجعة متباعدة. تستطيع فتح أي وحدة، لكن التدرج بالترتيب يعطي أفضل نتيجة.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    ForEach(CEFRLevel.allCases) { level in
                        levelSection(level)
                    }
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("المسار")
        }
    }

    private func levelSection(_ level: CEFRLevel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                LevelBadge(level: level)
                VStack(alignment: .leading, spacing: 2) {
                    Text(level.titleAR).font(.headline).foregroundStyle(Theme.navy)
                    Text(level.goalAR).font(.caption).foregroundStyle(Theme.muted)
                }
                Spacer()
                Text("\(Int(store.levelFraction(level) * 100))٪")
                    .font(.subheadline.bold()).foregroundStyle(Theme.navy)
            }
            Text(level.equivalentsAR).font(.caption2).foregroundStyle(Theme.muted)
            NavigationLink {
                LevelTestView(level: level)
            } label: {
                Label(store.assessments[level.rawValue].map {
                        "اختبار الانتقال — آخر نتيجة \(Int($0.score * 100))٪"
                      } ?? "اختبار انتقال \(level.rawValue)",
                      systemImage: "checkmark.circle.fill")
                    .font(.subheadline.bold()).foregroundStyle(Theme.navy)
            }
            ForEach(Content.units(for: level)) { unit in
                NavigationLink {
                    UnitView(unit: unit)
                } label: {
                    unitRow(unit)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func unitRow(_ unit: LearningUnit) -> some View {
        let progress = store.progress(for: unit)
        return HStack(spacing: 12) {
            ZStack {
                Circle().fill(progress.isComplete ? Theme.navy : Theme.surfaceMuted)
                    .frame(width: 42, height: 42)
                if progress.isComplete {
                    Image(systemName: "checkmark").foregroundStyle(.white).font(.headline)
                } else {
                    Text("\(unit.order)").font(.headline).foregroundStyle(Theme.navy)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                EnglishText(text: unit.titleEN, font: .subheadline.weight(.semibold))
                Text("\(unit.titleAR) • \(unit.wordCount) كلمة • 6 خطوات" + (progress.isMastered ? " • متقنة" : ""))
                    .font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer()
            if progress.bestAccuracy > 0 {
                Text("\(Int(progress.bestAccuracy * 100))٪")
                    .font(.caption.bold()).foregroundStyle(Theme.success)
            }
            Image(systemName: "chevron.left").font(.caption).foregroundStyle(Theme.muted)
        }
        .padding(12)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .stroke(Theme.line.opacity(0.3), lineWidth: 1))
    }
}

// MARK: - تقدمي + تصدير/استيراد

struct ProgressViewTab: View {
    @EnvironmentObject private var store: ProgressStore
    @State private var showingExporter = false
    @State private var showingImporter = false
    @AppStorage("rts.aiServerURL") private var aiServerURL = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    summaryCard
                    myWordsCard
                    levelsCard
                    errorsCard
                    assessmentsCard
                    audioSettingsCard
                    syncCard
                    serverCard
                    aboutCard
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("تقدمي")
            .fileExporter(isPresented: $showingExporter,
                          document: ProgressDocument(data: store.exportData()),
                          contentType: .json,
                          defaultFilename: "ReadToSpeakAI-progress-v3") { result in
                if case .failure(let error) = result {
                    store.importMessage = "تعذّر تصدير الملف: \(error.localizedDescription)"
                }
            }
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    if let data = try? Data(contentsOf: url) {
                        store.importData(data)
                    } else {
                        store.importMessage = "تعذّرت قراءة الملف المختار."
                    }
                case .failure(let error):
                    store.importMessage = "تعذّر اختيار الملف: \(error.localizedDescription)"
                }
            }
            .alert("المزامنة", isPresented: Binding(
                get: { store.importMessage != nil },
                set: { if !$0 { store.importMessage = nil } }
            )) {
                Button("حسنًا", role: .cancel) { store.importMessage = nil }
            } message: {
                Text(store.importMessage ?? "")
            }
        }
    }

    private var summaryCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("ما أنجزته حتى الآن").font(.headline).foregroundStyle(Theme.navy)
                Text("أرقامك من عملك الفعلي داخل التطبيق، لا تقديرات تسويقية.")
                    .font(.caption).foregroundStyle(Theme.muted)
                summaryRow("وحدات مكتملة", "\(store.completedUnitsCount) من \(store.totalUnits)",
                           "أنهيت خطواتها الست كلها")
                summaryRow("أيام دراسة مسجلة", "\(store.streakDays.count)",
                           "أيام فتحت فيها التطبيق وتدرّبت")
                summaryRow("محاولات قراءة محللة", "\(store.totalAttempts)",
                           "تسجيلات قارنها التطبيق بالنص")
                summaryRow("متوسط أفضل دقة", "\(Int(store.averageBestAccuracy * 100))٪",
                           "متوسط أعلى نتيجة قراءة في وحداتك")
                summaryRow("كلمات نشطة أتقنتها", "\(store.knownWords.count)",
                           "كلمات علّمتها أنك تستطيع استخدامها")
                summaryRow("وحدات متقنة", "\(store.masteredUnitsCount)",
                           "وحدات بلغت دقة قراءتها ٨٥٪ فأكثر")
                summaryRow("مراجعة مستحقة اليوم", "\(store.dueReviewWords.count) كلمة",
                           "كلمات حان موعد مراجعتها المتباعدة")
                summaryRow("كلماتي الشخصية", "\(store.personalWords.count) كلمة",
                           "كلمات سألت عنها محفوظة بسياقاتها، منها \(store.duePersonalWords.count) مستحقة اليوم")
            }
        }
    }

    private func summaryRow(_ label: String, _ value: String, _ meaning: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.subheadline).foregroundStyle(Theme.ink)
                Text(meaning).font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer()
            Text(value).font(.subheadline.bold()).foregroundStyle(Theme.navy)
        }
    }


    private var myWordsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("كلماتي").font(.headline).foregroundStyle(Theme.navy)
                Text("قاعدة كلماتك الشخصية: \(store.personalWords.count) كلمة محفوظة بسياقاتها، \(store.duePersonalWords.count) مستحقة اليوم، \(store.personalWords.filter { $0.status == .known }.count) حفظتها. بحث وفلترة وبطاقات مراجعة واختبار حفظ وتصدير واستيراد.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                NavigationLink {
                    WordsView()
                } label: {
                    HStack {
                        Image(systemName: "text.book.closed.fill")
                        Text("فتح قاعدة كلماتي").font(.headline)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .foregroundStyle(.white).background(Theme.navy)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    private var levelsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("تقدم المستويات").font(.headline).foregroundStyle(Theme.navy)
                ForEach(CEFRLevel.allCases) { level in
                    HStack(spacing: 12) {
                        LevelBadge(level: level)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.surfaceMuted).frame(height: 9)
                                Capsule().fill(Theme.navy)
                                    .frame(width: geo.size.width * store.levelFraction(level), height: 9)
                            }
                        }
                        .frame(height: 9)
                        .environment(\.layoutDirection, .leftToRight)
                        Text("\(Int(store.levelFraction(level) * 100))٪")
                            .font(.caption.bold()).foregroundStyle(Theme.muted)
                            .frame(width: 42, alignment: .leading)
                    }
                }
            }
        }
    }

    private var errorsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("كلمات تتكرر أخطاؤك فيها").font(.headline).foregroundStyle(Theme.navy)
                if store.repeatedErrors.isEmpty {
                    Text("لا توجد أخطاء مسجلة بعد. سجّل قراءتك في أي وحدة وسيظهر هنا ما يحتاج تدريبًا.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                } else {
                    ForEach(store.repeatedErrors, id: \.word) { item in
                        HStack {
                            WordChipButton(word: item.word,
                                           context: WordContext.make(
                                            sentenceEN: "",
                                            level: store.currentLevel,
                                            sourceTitle: "كلمة تتكرر أخطاؤك فيها"))
                            Spacer()
                            Text("فاتتك \(item.count) مرة")
                                .font(.caption).foregroundStyle(Theme.danger)
                        }
                    }
                    Text("درّب هذه الكلمات في جمل قصيرة بصوت عالٍ، ثم أعد قراءة الوحدة.")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
            }
        }
    }

    private var assessmentsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("اختبارات الانتقال").font(.headline).foregroundStyle(Theme.navy)
                ForEach(CEFRLevel.allCases) { level in
                    HStack(spacing: 12) {
                        LevelBadge(level: level)
                        if let result = store.assessments[level.rawValue] {
                            Text("\(Int(result.score * 100))٪ — قراءة \(Int(result.readingAccuracy * 100))٪، فهم \(Int(result.comprehensionScore * 100))٪")
                                .font(.subheadline)
                        } else {
                            Text("لم يُجرَ بعد").font(.subheadline).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        NavigationLink("ابدأ") { LevelTestView(level: level) }
                            .font(.subheadline.bold()).foregroundStyle(Theme.navy)
                    }
                }
            }
        }
    }

    private var audioSettingsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("إعدادات الصوت والتعرف").font(.headline).foregroundStyle(Theme.navy)
                VStack(alignment: .leading, spacing: 8) {
                    Text("لغة التعرف على كلامك").font(.subheadline.bold())
                    HStack(spacing: 8) {
                        ForEach(["en-US", "en-GB"], id: \.self) { locale in
                            Button {
                                store.recognitionLocale = locale
                            } label: {
                                Text(locale == "en-US" ? "أمريكية en-US" : "بريطانية en-GB")
                                    .font(.subheadline.bold())
                                    .padding(.horizontal, 12).padding(.vertical, 8)
                                    .foregroundStyle(store.recognitionLocale == locale ? .white : Theme.navy)
                                    .background(store.recognitionLocale == locale
                                                ? Theme.navy : Theme.surfaceMuted.opacity(0.6))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    Text("جرّب البريطانية إن كنت تنطق بلكنة بريطانية أو ساء التعرف بالأمريكية، والعكس. عند فشل التعرف على الجهاز يجرب التطبيق خدمة Apple ثم اللغة الأخرى تلقائيًا.")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
                AudioVoicePicker()
            }
        }
    }

    private var syncCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("المزامنة اليدوية مع الموقع").font(.headline).foregroundStyle(Theme.navy)
                Text("صدّر تقدمك ملف JSON (صيغة v3: وحدات وقاعدة كلماتك الشخصية بسياقاتها ومراجعة متباعدة وكتابة واختبارات وإعدادات) واستورده في الموقع، أو العكس. الاستيراد يقبل صيغتي v1 وv2 القديمتين وصيغ الموقع المختلفة وملف كلمات فقط، ويدمج دون تكرار ودون مسح نتيجتك الأفضل أو تخفيض مستواك. لا توجد مزامنة سحابية تلقائية في هذا الإصدار.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                HStack(spacing: 12) {
                    SecondaryButton(title: "تصدير JSON", symbol: "square.and.arrow.up") {
                        showingExporter = true
                    }
                    SecondaryButton(title: "استيراد JSON", symbol: "square.and.arrow.down") {
                        showingImporter = true
                    }
                }
            }
        }
    }

    private var serverCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("خادم محادثة AI (اختياري)").font(.headline).foregroundStyle(Theme.navy)
                Text("لا يوجد أي مفتاح API داخل التطبيق، لأن أي مفتاح مضمّن يمكن استخراجه. إذا ربطت خادم موقعك الذي يحتفظ بالمفتاح، ضع عنوانه HTTPS هنا وستعمل المحادثة الذكية ومعاني الكلمات حسب السياق عبره. بدونه يعمل مدرّب محلي وقاموس حر وترجمة آلية معلنة ومفردات المنهج دون إنترنت.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                TextField("https://your-site.example/api/chat", text: $aiServerURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .padding(12)
                    .background(Theme.ivory)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .environment(\.layoutDirection, .leftToRight)
                Text(aiServerURL.trimmingCharacters(in: .whitespaces).hasPrefix("https://")
                     ? "الحالة: سيُستخدم الخادم، وعند فشل الاتصال يعود التطبيق للمدرّب المحلي مع تنبيه."
                     : "الحالة الحالية: مدرّب محلي فقط (تصحيحات قاعدية وأسئلة متابعة).")
                    .font(.caption).foregroundStyle(Theme.navy)
            }
        }
    }

    private var aboutCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("Read to Speak AI — الإصدار 1.2.0 (بناء 3)")
                    .font(.headline).foregroundStyle(Theme.navy)
                Text("تقدمك وتسجيلاتك تبقى على هاتفك. التعرف على الكلام يفضّل المعالجة على الجهاز متى توفرت، وعند فشلها يستخدم خدمة Apple. ثبّت التحديثات فوق النسخة الحالية دون حذفها حتى لا يضيع تقدمك.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }
}

/// اختيار لغة صوت النطق النموذجي (en-US / en-GB)
struct AudioVoicePicker: View {
    @EnvironmentObject private var speech: SpeechService
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("لغة صوت النطق النموذجي").font(.subheadline.bold())
            HStack(spacing: 8) {
                ForEach(["en-US", "en-GB"], id: \.self) { locale in
                    Button {
                        speech.voiceLocale = locale
                        speech.speakNaturally("Hello, let us practise English together.")
                    } label: {
                        Text(locale == "en-US" ? "أمريكي en-US" : "بريطاني en-GB")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .foregroundStyle(speech.voiceLocale == locale ? .white : Theme.navy)
                            .background(speech.voiceLocale == locale
                                        ? Theme.navy : Theme.surfaceMuted.opacity(0.6))
                            .clipShape(Capsule())
                    }
                }
            }
            Text("اضغط لسماع عيّنة وحفظ الاختيار.")
                .font(.caption).foregroundStyle(Theme.muted)
        }
    }
}
