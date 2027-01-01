import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService

    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("اليوم", systemImage: "house.fill") }
                .accessibilityLabel("تبويب اليوم")
            PathView()
                .tabItem { Label("المسار", systemImage: "map.fill") }
                .accessibilityLabel("تبويب المسار")
            NavigationStack {
                WordsView()
                    .brandToolbar("كلماتي")
            }
            .tabItem { Label("كلماتي", systemImage: "text.book.closed.fill") }
            .accessibilityLabel("تبويب كلماتي")
            ProgressViewTab()
                .tabItem { Label("تقدمي", systemImage: "chart.bar.fill") }
                .accessibilityLabel("تبويب تقدمي")
        }
        .onAppear { speech.setLanguage(store.selectedLanguage) }
        .onChange(of: store.selectedLanguage) { _, language in
            speech.setLanguage(language)
        }
    }
}

/// اختيار لغة التعلم الواضح: بطاقتان English / Español بعدد وحدات
/// كل لغة ومستوياتها، والتبديل يحفظ تقدم كل لغة وكلماتها منفصلة.
struct LanguagePickerView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "لغة التعلم", symbol: "globe")
                HStack(spacing: 12) {
                    languageCard(.english,
                                 detail: "84 وحدة • A2–C2 • 12 لكل مستوى")
                    languageCard(.spanish,
                                 detail: "48 وحدة • A1–C2 • 8 لكل مستوى")
                }
                Text("تقدم وكلمات ومستوى ولهجة كل لغة منفصلة تمامًا؛ التبديل لا يخلط ولا يحذف شيئًا. الفجوة معلنة: الإسبانية 48 وحدة مقابل 84 إنجليزية.")
                    .font(.caption).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func languageCard(_ language: LearningLanguage,
                              detail: String) -> some View {
        let selected = store.selectedLanguage == language
        return Button {
            store.switchLanguage(to: language)
            speech.setLanguage(language)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(language.titleNative)
                        .font(.headline)
                        .environment(\.layoutDirection, .leftToRight)
                    Spacer(minLength: 0)
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                    }
                }
                Text(language.titleAR).font(.subheadline.weight(.bold))
                Text(detail).font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(selected ? Theme.onPrimary : Theme.primary)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
            .background(selected ? Theme.primary : Theme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                        style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                           style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("تعلم \(language.titleAR) \(language.titleNative)")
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
                    LanguagePickerView()
                    levelPicker
                    if store.selectedLanguage == .english,
                       let lesson = LessonCatalog.marketLesson() {
                        MarketPilotCard(lesson: lesson)
                    } else {
                        todayUnitCard
                    }
                    wordsCard
                    dueReviewCard
                    dailyDrillCard
                    levelTestCard
                    methodCard
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("اليوم")
            .brandToolbar("اليوم")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Space.inner) {
            VStack(alignment: .leading, spacing: Theme.Space.inner) {
                HStack(spacing: Theme.Space.inner) {
                    LogoMark(size: 46)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Read to Speak AI")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(Theme.onPrimary)
                            .environment(\.layoutDirection, .leftToRight)
                        Text(store.selectedLanguage == .english
                             ? "تعلّم الإنجليزية بالقراءة بصوت عالٍ"
                             : "تعلّم الإسبانية بالقراءة بصوت عالٍ")
                            .font(.subheadline)
                            .foregroundStyle(Theme.onPrimary.opacity(0.85))
                    }
                    Spacer(minLength: 0)
                }
                Text(store.selectedLanguage == .english
                     ? "للبالغين الذين يتعلمون الإنجليزية من مستوى A2 إلى C2: في كل وحدة تستمع إلى نص قصير، تقرأه بصوت عالٍ وتسجّل قراءتك، ثم يقارن التطبيق كلماتك بالنص ويوضح لك ما يحتاج إلى تدريب."
                     : "للبالغين الذين يتعلمون الإسبانية من مستوى A1 إلى C2: في كل وحدة تستمع إلى نص ومشهد حوار، تقرأ بصوت عالٍ وتسجّل قراءتك، ثم يقارن التطبيق كلماتك بالنص ويوضح لك ما يحتاج إلى تدريب.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.onPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Theme.Space.card)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.primary)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            PhotoView(name: "HeroReading",
                      accessibilityLabel: "متعلم يقرأ كتابًا بصوت عالٍ ويسجّل صوته بالهاتف")
            HStack(spacing: Theme.Space.row) {
                factText("\(Content.units(for: store.selectedLanguage).count)", "وحدة")
                Spacer()
                factText(store.selectedLanguage == .english ? "7" : "6",
                         store.selectedLanguage == .english
                            ? "مستويات A2–C2" : "مستويات A1–C2")
                Spacer()
                factText("\(Content.units(for: store.selectedLanguage).count)",
                         "مشهد حوار")
            }
            .padding(.horizontal, 4)
        }
    }

    private func factText(_ number: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(number).font(.subheadline.weight(.bold)).foregroundStyle(Theme.primary)
            Text(label).font(.caption).foregroundStyle(Theme.muted)
        }
    }

    private var levelPicker: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "مستواك الحالي", symbol: "target")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(store.selectedLanguage.levels) { level in
                            ChoiceChip(title: level.rawValue,
                                       selected: store.currentLevel == level) {
                                store.currentLevel = level
                            }
                            .environment(\.layoutDirection, .leftToRight)
                        }
                    }
                    .padding(.vertical, 4)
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
                HStack(alignment: .top) {
                    SectionHeader(title: "وحدة اليوم", symbol: "book.fill")
                    LevelBadge(level: unit.level)
                }
                EnglishText(text: unit.titleEN, font: .title3.bold(), color: Theme.primary)
                Text(unit.titleAR).font(.subheadline).foregroundStyle(Theme.muted)
                HStack(spacing: 8) {
                    ForEach(0..<6, id: \.self) { step in
                        Capsule()
                            .fill(progress.completedSteps.contains(step) ? Theme.primary : Theme.surfaceMuted)
                            .frame(height: 7)
                    }
                }
                Text("أنجزت \(progress.completedSteps.count) من 6 خطوات في هذه الوحدة.")
                    .font(.caption).foregroundStyle(Theme.muted)
                NavigationLink {
                    UnitView(unit: unit)
                } label: {
                    PrimaryLinkLabel(
                        title: progress.completedSteps.isEmpty ? "ابدأ الوحدة" : "تابع الوحدة",
                        symbol: "play.fill")
                }
                .buttonStyle(.plain)
            }
        }
    }


    private var wordsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "كلماتي \(store.selectedLanguage.titleAR) — قاعدة كلماتك الشخصية",
                              symbol: "text.book.closed.fill")
                Text(store.personalWords.isEmpty
                     ? "اضغط أي كلمة في جملة درس، أو اسأل «الكلمة دي معناها إيه؟» وستُحفظ الكلمة هنا بمعناها ونطقها وسياقها وتاريخها ومستواها، مع بطاقات مراجعة متباعدة واختبار حفظ."
                     : "عندك \(store.personalWords.count) كلمة محفوظة، منها \(store.duePersonalWords.count) مستحقة للمراجعة اليوم و\(store.pendingPersonalWords.count) بانتظار المعنى. تحت كل جملة تدريب معناها بالعربي، واضغط أي كلمة لحفظها.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                NavigationLink {
                    WordsView()
                } label: {
                    SecondaryLinkLabel(title: "افتح كلماتي واسأل عن كلمة",
                                       symbol: "text.book.closed.fill")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var dueReviewCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeader(title: "مراجعة متباعدة مستحقة اليوم",
                              symbol: "calendar.badge.clock")
                if store.dueReviewWords.isEmpty {
                    EmptyStateView(
                        symbol: "calendar.badge.checkmark",
                        title: "لا مراجعة مستحقة اليوم",
                        message: "كل كلمة تتعلمها تُجدول تلقائيًا بعد يوم، ثم 3، ثم 7، ثم 14، ثم 30 يومًا.")
                } else {
                    Text("راجع هذه الكلمات بصوت عالٍ وضع كلًا منها في جملة من عندك:")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    ForEach(store.dueReviewWords.prefix(10), id: \.self) { word in
                        HStack(spacing: Theme.Space.row) {
                            IconButton(symbol: "speaker.wave.2.fill",
                                       label: "انطق \(word)") {
                                speech.speakSlowly(
                                    word, language: store.selectedLanguage)
                            }
                            WordChipButton(word: word, context: WordContext.make(
                                sentenceEN: "", level: store.currentLevel,
                                sourceTitle: "مراجعة متباعدة مستحقة",
                                language: store.selectedLanguage))
                            Spacer()
                            Button {
                                store.advanceMastery(word: word)
                            } label: {
                                Label("راجعتها", systemImage: "checkmark")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Theme.success)
                                    .padding(.horizontal, Theme.Space.inner)
                                    .frame(minHeight: 40)
                                    .background(Theme.successSurface)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var levelTestCard: some View {
        if store.selectedLanguage == .spanish {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "مشهد حوار وحدة اليوم",
                                  symbol: "person.2.wave.2.fill")
                    Text("لكل وحدة إسبانية مشهد حوار أصلي من 6 أسطر على الأقل بشخصيتين مرسومتين، مع معنى كل كلمة وترجمة كل سطر ودورك في التسجيل والتحليل.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    NavigationLink {
                        ScenePlayerView(unit: store.nextUnit)
                    } label: {
                        SecondaryLinkLabel(title: "افتح مشهد الوحدة",
                                           symbol: "play.rectangle.fill")
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "اختبار انتقال المستوى",
                              symbol: "checkmark.circle.fill")
                Text(store.readyForNextLevel(store.currentLevel)
                     ? "أكملت معظم وحدات \(store.currentLevel.rawValue) بدقة جيدة — جرّب اختبار الانتقال الآن."
                     : "عند إكمال ٨٠٪ من وحدات مستواك بمتوسط دقة ٨٠٪ فأكثر، خذ اختبار الانتقال: قراءة مسجلة + فهم + كتابة.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                NavigationLink {
                    LevelTestView(level: store.currentLevel)
                } label: {
                    SecondaryLinkLabel(title: "اختبار \(store.currentLevel.rawValue)",
                                       symbol: "doc.text.magnifyingglass")
                }
                .buttonStyle(.plain)
            }
        }
        }
    }

    private var dailyDrillCard: some View {
        let drills = PronunciationContent.drills(for: store.selectedLanguage)
        let day = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
        let drill = drills[day % drills.count]
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "تمرين نطق اليوم: \(drill.kind.rawValue)",
                              symbol: drill.kind.symbol)
                SentenceBlock(
                    sentence: drill.promptEN,
                    meaningAR: drill.meaningAR.isEmpty
                        ? SentenceMeanings.drills[drill.id] : drill.meaningAR,
                    context: WordContext.make(
                        sentenceEN: drill.promptEN,
                        sentenceAR: drill.meaningAR.isEmpty
                            ? (SentenceMeanings.drills[drill.id] ?? "")
                            : drill.meaningAR,
                        level: store.currentLevel,
                        sourceTitle: "تمرين نطق اليوم: \(drill.titleAR)",
                        language: drill.language),
                    font: .body.weight(.semibold))
                Text(drill.tipAR).font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
    }

    private var methodCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeader(title: "طريقة كل وحدة", symbol: "list.number")
                ForEach(UnitStep.allCases, id: \.rawValue) { step in
                    HStack(spacing: 12) {
                        Text("\(step.rawValue + 1)")
                            .font(.caption.bold()).foregroundStyle(Theme.onPrimary)
                            .frame(width: 24, height: 24)
                            .background(Theme.primary).clipShape(Circle())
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
                    Text(store.selectedLanguage == .english
                         ? "المسار الكامل: A2 → B1 → B1+ → B2 → B2+ → C1 → C2"
                         : "المسار الكامل: A1 → A2 → B1 → B2 → C1 → C2")
                        .font(.headline).foregroundStyle(Theme.primary)
                        .environment(\.layoutDirection, .leftToRight)
                    Text(store.selectedLanguage == .english
                         ? "84 وحدة إنجليزية أصلية، 12 وحدة في كل مستوى، لكل وحدة هدف can-do وقواعد ونطق ومشهد حوار ومهام استماع وقراءة ومحادثة وكتابة ومراجعة متباعدة. تستطيع فتح أي وحدة، لكن التدرج بالترتيب يعطي أفضل نتيجة."
                         : "48 وحدة إسبانية أصلية، 8 وحدات في كل مستوى A1–C2، لكل وحدة هدف وقواعد ومفردات بمعنى عربي ومثال ونص مترجم الجمل وأسئلة محادثة ومشهد حوار من 6 أسطر على الأقل. الفجوة عن الإنجليزية (84 وحدة) معلنة، والتدرج بالترتيب يعطي أفضل نتيجة.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    if store.selectedLanguage == .english,
                       let lesson = LessonCatalog.marketLesson() {
                        Text("المستوى A2 ← وحدة السوق التجريبية ← درس 5 دقائق")
                            .font(.headline).foregroundStyle(Theme.primary)
                        MarketPilotCard(lesson: lesson)
                    }
                    ForEach(store.selectedLanguage.levels) { level in
                        levelSection(level)
                    }
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("المسار")
            .brandToolbar("المسار")
        }
    }

    private func levelSection(_ level: CEFRLevel) -> some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.Space.inner) {
                HStack(alignment: .top, spacing: Theme.Space.inner) {
                    LevelBadge(level: level)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(level.titleAR).font(.headline).foregroundStyle(Theme.primary)
                        Text(level.goalAR).font(.caption).foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Text("\(Int(store.levelFraction(level) * 100))٪")
                        .font(.subheadline.weight(.bold)).foregroundStyle(Theme.primary)
                }
                ProgressTrack(fraction: store.levelFraction(level))
                Text(level.equivalentsAR).font(.caption).foregroundStyle(Theme.muted)
                ForEach(Content.units(for: level,
                                      language: store.selectedLanguage)) { unit in
                    Divider()
                    NavigationLink {
                        UnitView(unit: unit)
                    } label: {
                        unitRow(unit)
                    }
                    .buttonStyle(.plain)
                }
                if store.selectedLanguage == .english {
                Divider()
                NavigationLink {
                    LevelTestView(level: level)
                } label: {
                    HStack(spacing: Theme.Space.row) {
                        Image(systemName: "checkmark.circle.fill")
                        Text(store.assessments[level.rawValue].map {
                                "اختبار الانتقال — آخر نتيجة \(Int($0.score * 100))٪"
                              } ?? "اختبار انتقال \(level.rawValue)")
                            .font(.subheadline.weight(.bold))
                        Spacer()
                        Image(systemName: "chevron.left").font(.caption)
                            .foregroundStyle(Theme.muted)
                    }
                    .foregroundStyle(Theme.primary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                }
            }
        }
    }

    private func unitRow(_ unit: LearningUnit) -> some View {
        let progress = store.progress(for: unit)
        return HStack(spacing: Theme.Space.inner) {
            ZStack {
                RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous)
                    .fill(progress.isComplete ? Theme.primary : Theme.surfaceMuted)
                    .frame(width: 44, height: 44)
                if progress.isComplete {
                    Image(systemName: "checkmark").foregroundStyle(Theme.onPrimary)
                        .font(.headline)
                } else {
                    Text("\(unit.order)").font(.headline).foregroundStyle(Theme.primary)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                EnglishText(text: unit.titleEN, font: .subheadline.weight(.semibold))
                Text("\(unit.titleAR) • \(unit.wordCount) كلمة • 6 خطوات" + (progress.isMastered ? " • متقنة" : ""))
                    .font(.caption).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if progress.bestAccuracy > 0 {
                Text("\(Int(progress.bestAccuracy * 100))٪")
                    .font(.caption.weight(.bold)).foregroundStyle(Theme.success)
            }
            Image(systemName: "chevron.left").font(.caption).foregroundStyle(Theme.muted)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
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
                    LanguagePickerView()
                    practiceCard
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
            .brandToolbar("تقدمي")
            .fileExporter(isPresented: $showingExporter,
                          document: ProgressDocument(data: store.exportData()),
                          contentType: .json,
                          defaultFilename: "ReadToSpeakAI-progress-v4") { result in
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

    private var practiceCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "النطق والمحادثة",
                              symbol: "waveform",
                              subtitle: "انتقلا من التبويبات إلى هنا وداخل الدروس، دون حذف أي ميزة")
                NavigationLink {
                    PronunciationView()
                } label: {
                    SecondaryLinkLabel(title: "تمارين النطق", symbol: "waveform")
                }
                .buttonStyle(.plain)
                NavigationLink {
                    ConversationView()
                } label: {
                    SecondaryLinkLabel(title: "المحادثة",
                                       symbol: "bubble.left.and.bubble.right.fill")
                }
                .buttonStyle(.plain)
                if store.selectedLanguage == .english,
                   let lesson = LessonCatalog.marketLesson() {
                    NavigationLink {
                        MarketLessonView(lesson: lesson)
                    } label: {
                        SecondaryLinkLabel(title: "درس السوق التجريبي A2",
                                           symbol: "play.rectangle.fill")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var summaryCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "ما أنجزته في \(store.selectedLanguage.titleAR) حتى الآن", symbol: "chart.bar.fill")
                Text("أرقام \(store.selectedLanguage.titleAR) وحدها من عملك الفعلي داخل التطبيق، لا تقديرات تسويقية ولا خلط مع اللغة الأخرى.")
                    .font(.caption).foregroundStyle(Theme.muted)
                MetricRow(label: "وحدات مكتملة", value: "\(store.completedUnitsCount) من \(store.totalUnits)", meaning:
                           "أنهيت خطواتها الست كلها")
                MetricRow(label: "أيام دراسة مسجلة", value: "\(store.streakDays.count)", meaning:
                           "أيام فتحت فيها التطبيق وتدرّبت")
                MetricRow(label: "محاولات قراءة محللة", value: "\(store.totalAttempts)", meaning:
                           "تسجيلات قارنها التطبيق بالنص")
                MetricRow(label: "متوسط أفضل دقة", value: "\(Int(store.averageBestAccuracy * 100))٪", meaning:
                           "متوسط أعلى نتيجة قراءة في وحداتك")
                MetricRow(label: "كلمات نشطة أتقنتها", value: "\(store.knownWords.count)", meaning:
                           "كلمات علّمتها أنك تستطيع استخدامها")
                MetricRow(label: "وحدات متقنة", value: "\(store.masteredUnitsCount)", meaning:
                           "وحدات بلغت دقة قراءتها ٨٥٪ فأكثر")
                MetricRow(label: "مراجعة مستحقة اليوم", value: "\(store.dueReviewWords.count) كلمة", meaning:
                           "كلمات حان موعد مراجعتها المتباعدة")
                MetricRow(label: "كلماتي \(store.selectedLanguage.titleAR)", value: "\(store.personalWords.count) كلمة", meaning:
                           "كلمات \(store.selectedLanguage.titleAR) وحدها محفوظة بسياقاتها، منها \(store.duePersonalWords.count) مستحقة اليوم")
            }
        }
    }

    private var myWordsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "كلماتي \(store.selectedLanguage.titleAR)", symbol: "text.book.closed.fill")
                Text("قاعدة كلماتك \(store.selectedLanguage.titleAR) الشخصية: \(store.personalWords.count) كلمة محفوظة بسياقاتها، \(store.duePersonalWords.count) مستحقة اليوم، \(store.personalWords.filter { $0.status == .known }.count) حفظتها. بحث وفلترة وبطاقات مراجعة واختبار حفظ وتصدير واستيراد.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                NavigationLink {
                    WordsView()
                } label: {
                    SecondaryLinkLabel(title: "فتح قاعدة كلماتي",
                                       symbol: "text.book.closed.fill")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var levelsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "تقدم المستويات", symbol: "map.fill")
                ForEach(store.selectedLanguage.levels) { level in
                    HStack(spacing: Theme.Space.inner) {
                        LevelBadge(level: level)
                        ProgressTrack(fraction: store.levelFraction(level), height: 9)
                        Text("\(Int(store.levelFraction(level) * 100))٪")
                            .font(.caption.weight(.bold)).foregroundStyle(Theme.muted)
                            .frame(width: 42, alignment: .leading)
                    }
                }
            }
        }
    }

    private var errorsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "كلمات تتكرر أخطاؤك فيها", symbol: "exclamationmark.circle.fill")
                if store.repeatedErrors.isEmpty {
                    EmptyStateView(
                        symbol: "mic.fill",
                        title: "لا أخطاء مسجلة بعد",
                        message: "سجّل قراءتك في أي وحدة وسيظهر هنا ما يحتاج تدريبًا.")
                } else {
                    ForEach(store.repeatedErrors, id: \.word) { item in
                        HStack {
                            WordChipButton(word: item.word,
                                           context: WordContext.make(
                                            sentenceEN: "",
                                            level: store.currentLevel,
                                            sourceTitle: "كلمة تتكرر أخطاؤك فيها",
                                            language: store.selectedLanguage))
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
                SectionHeader(title: "اختبارات الانتقال", symbol: "checkmark.circle.fill")
                if store.selectedLanguage == .spanish {
                    Text("اختبارات الانتقال الحالية للإنجليزية فقط؛ تقدمك الإسباني يُقاس بإكمال الوحدات ودقة القراءة والمشاهد، ونتائج الإنجليزية محفوظة منفصلة كما هي.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                }
                ForEach(store.selectedLanguage == .english
                        ? CEFRLevel.englishLevels : []) { level in
                    HStack(spacing: 12) {
                        LevelBadge(level: level)
                        if let result = store.assessments[level.rawValue] {
                            Text("\(Int(result.score * 100))٪ — قراءة \(Int(result.readingAccuracy * 100))٪، فهم \(Int(result.comprehensionScore * 100))٪")
                                .font(.subheadline)
                        } else {
                            Text("لم يُجرَ بعد").font(.subheadline).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        NavigationLink { LevelTestView(level: level) } label: {
                            Text("ابدأ")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Theme.primary)
                                .padding(.horizontal, Theme.Space.inner)
                                .frame(minHeight: 40)
                                .background(Theme.surfaceMuted)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var audioSettingsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "إعدادات الصوت والتعرف", symbol: "waveform")
                VStack(alignment: .leading, spacing: 8) {
                    Text("لهجة التعرف على كلامك \(store.selectedLanguage.titleAR)").font(.subheadline.bold())
                    HStack(spacing: 8) {
                        ForEach(store.selectedLanguage.voiceLocales, id: \.self) { locale in
                            ChoiceChip(title: store.selectedLanguage.recognitionLocaleTitleAR(locale),
                                       selected: store.recognitionLocale == locale) {
                                store.recognitionLocale = locale
                            }
                        }
                    }
                    Text(store.selectedLanguage == .english
                         ? "جرّب البريطانية إن كنت تنطق بلكنة بريطانية أو ساء التعرف بالأمريكية، والعكس. عند فشل التعرف على الجهاز يجرب التطبيق خدمة Apple ثم اللهجة الأخرى تلقائيًا."
                         : "جرّب لهجة إسبانيا es-ES أو المكسيك es-MX بحسب نطقك. عند فشل التعرف على الجهاز يجرب التطبيق خدمة Apple ثم اللهجة الإسبانية الأخرى تلقائيًا، ولا يسقط للإنجليزية.")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
                AudioVoicePicker()
            }
        }
    }

    private var syncCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "المزامنة اليدوية مع الموقع", symbol: "arrow.triangle.2.circlepath")
                Text("صدّر تقدمك ملف JSON (صيغة v4: قسم منفصل لكل لغة — إنجليزية وإسبانية — بوحداتها وكلماتها ومستواها ولهجتها، مع مرآة إنجليزية للتوافق الرجعي) واستورده في الموقع، أو العكس. الاستيراد يقبل v1 وv2 وv3 القديمة (تُعدّ إنجليزية) وصيغ الموقع وملف كلمات فقط، ويدمج كل لغة في قسمها دون تكرار أو خلط أو مسح نتيجتك الأفضل أو تخفيض مستواك. لا توجد مزامنة سحابية تلقائية.")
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
                SectionHeader(title: "خادم محادثة AI (اختياري)", symbol: "cloud.fill")
                Text("لا يوجد أي مفتاح API داخل التطبيق، لأن أي مفتاح مضمّن يمكن استخراجه. إذا ربطت خادم موقعك الذي يحتفظ بالمفتاح، ضع عنوانه HTTPS هنا وستعمل المحادثة الذكية ومعاني الكلمات حسب السياق عبره. بدونه يعمل مدرّب محلي وقاموس حر وترجمة آلية معلنة ومفردات المنهج دون إنترنت.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                TextField("https://your-site.example/api/chat", text: $aiServerURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .appField(english: true)
                Text(aiServerURL.trimmingCharacters(in: .whitespaces).hasPrefix("https://")
                     ? "الحالة: سيُستخدم الخادم، وعند فشل الاتصال يعود التطبيق للمدرّب المحلي مع تنبيه."
                     : "الحالة الحالية: مدرّب محلي فقط (تصحيحات قاعدية وأسئلة متابعة).")
                    .font(.caption).foregroundStyle(Theme.primary)
            }
        }
    }

    private var aboutCard: some View {
        Card {
            HStack(alignment: .top, spacing: Theme.Space.inner) {
                LogoTile(size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Read to Speak AI — الإصدار 1.5.0 (بناء 6)")
                        .font(.headline).foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("تقدمك وتسجيلاتك تبقى على هاتفك. التعرف على الكلام يفضّل المعالجة على الجهاز متى توفرت، وعند فشلها يستخدم خدمة Apple. ثبّت التحديثات فوق النسخة الحالية دون حذفها حتى لا يضيع تقدمك.")
                        .font(.caption).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

/// اختيار لهجة صوت النطق للغة النشطة (en-US/en-GB أو es-ES/es-MX)،
/// ولكل لغة لهجتها المحفوظة منفصلة عن الأخرى.
struct AudioVoicePicker: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("لهجة صوت النطق \(store.selectedLanguage.titleAR)")
                .font(.subheadline.bold())
            HStack(spacing: 8) {
                ForEach(store.selectedLanguage.voiceLocales, id: \.self) { locale in
                    ChoiceChip(
                        title: store.selectedLanguage.voiceLocaleTitleAR(locale),
                        selected: speech.voiceLocale == locale) {
                        speech.setVoiceLocale(locale,
                                              for: store.selectedLanguage)
                        speech.speakNaturally(
                            store.selectedLanguage == .english
                                ? "Hello, let us practise English together."
                                : "Hola, vamos a practicar español juntos.",
                            language: store.selectedLanguage)
                    }
                }
            }
            Text("اضغط لسماع عيّنة وحفظ لهجة هذه اللغة وحدها.")
                .font(.caption).foregroundStyle(Theme.muted)
        }
    }
}
