import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

// MARK: - شاشة «كلماتي»: قاعدة الكلمات الشخصية

enum WordSort: String, CaseIterable {
    case newest = "الأحدث"
    case oldest = "الأقدم"
    case alphabetical = "أبجدي"
    case dueSoonest = "المراجعة الأقرب"
    case weakest = "الأضعف حفظًا"
}

enum WordFilter: String, CaseIterable {
    case all = "الكل"
    case due = "مستحقة اليوم"
    case pending = "بانتظار المعنى"
    case new = "جديدة"
    case learning = "أتعلّمها"
    case known = "حفظتها"
}

struct WordsView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    @AppStorage("rts.aiServerURL") private var aiServerURL = ""
    @State private var searchText = ""
    @State private var filter: WordFilter = .all
    @State private var sort: WordSort = .newest
    @State private var levelFilter = "كل المستويات"
    @State private var showingExporter = false
    @State private var showingImporter = false
    @State private var askTerm = ""
    @State private var askRequest: WordTapRequest? = nil

    private var filtered: [PersonalWord] {
        var list = store.personalWords
        switch filter {
        case .all: break
        case .due: list = list.filter { $0.isDueToday }
        case .pending: list = list.filter { $0.pendingMeaning }
        case .new: list = list.filter { $0.status == .new }
        case .learning: list = list.filter { $0.status == .learning }
        case .known: list = list.filter { $0.status == .known }
        }
        if levelFilter != "كل المستويات" {
            list = list.filter { $0.level == levelFilter }
        }
        let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        if !query.isEmpty {
            list = list.filter {
                $0.word.lowercased().contains(query)
                    || $0.meaningAR.contains(searchText)
                    || $0.contexts.contains { $0.sentenceEN.lowercased().contains(query) }
            }
        }
        switch sort {
        case .newest: list.sort { $0.createdAt > $1.createdAt }
        case .oldest: list.sort { $0.createdAt < $1.createdAt }
        case .alphabetical: list.sort { $0.word.lowercased() < $1.word.lowercased() }
        case .dueSoonest: list.sort { $0.reviewDue < $1.reviewDue }
        case .weakest:
            list.sort {
                ($0.reviewStage, $0.correctCount) < ($1.reviewStage, $1.correctCount)
            }
        }
        return list
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                askCard
                statsCard
                reviewCard
                listCard
                syncCard
            }
            .padding(16)
        }
        .appBackground()
        .navigationTitle("كلماتي")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $askRequest) { item in
            WordLookupSheet(term: item.term, context: item.context)
        }
        .fileExporter(isPresented: $showingExporter,
                      document: ProgressDocument(data: store.exportWordsData()),
                      contentType: .json,
                      defaultFilename: "ReadToSpeakAI-my-words-v4") { result in
            if case .failure(let error) = result {
                store.importMessage = "تعذّر تصدير الكلمات: \(error.localizedDescription)"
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
        .alert("كلماتي", isPresented: Binding(
            get: { store.importMessage != nil },
            set: { if !$0 { store.importMessage = nil } }
        )) {
            Button("حسنًا", role: .cancel) { store.importMessage = nil }
        } message: {
            Text(store.importMessage ?? "")
        }
    }

    private var askCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "الكلمة دي معناها إيه؟",
                              symbol: "text.book.closed.fill")
                Text(store.selectedLanguage == .english
                     ? "اكتب كلمة أو عبارة إنجليزية. إن ضبطت خادم AI في «تقدمي» يأتي المعنى العربي حسب السياق مع النطق والمثال والمرادفات والتصريفات، وإلا نستخدم قاموسًا حرًا وترجمة آلية معلنة، أو مفردات المنهج دون إنترنت. تُحفظ الكلمة تلقائيًا في كلماتك الإنجليزية."
                     : "اكتب كلمة أو عبارة إسبانية (باللكنات وñ كما هي). إن ضبطت خادم AI في «تقدمي» يأتي المعنى العربي حسب السياق، وإلا نستخدم مفردات منهج الإسبانية دون إنترنت أو ترجمة آلية معلنة. تُحفظ الكلمة تلقائيًا في كلماتك الإسبانية منفصلة عن الإنجليزية.")
                    .font(.caption).foregroundStyle(Theme.muted)
                HStack(spacing: 8) {
                    TextField(store.selectedLanguage == .english
                              ? "example: resilient / take into account"
                              : "ejemplo: mañana / tener en cuenta", text: $askTerm)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .appField(english: true)
                    Button {
                        let term = askTerm.trimmingCharacters(in: .whitespaces)
                        if !term.isEmpty {
                            askRequest = WordTapRequest(
                                term: term,
                                context: WordContext.make(
                                    sentenceEN: "", level: store.currentLevel,
                                    sourceTitle: "سؤال مباشر من كلماتي",
                                    language: store.selectedLanguage))
                            askTerm = ""
                        }
                    } label: {
                        Text("اسأل واحفظ")
                            .font(.subheadline.weight(.bold))
                            .padding(.horizontal, Theme.Space.inner)
                            .frame(minHeight: Theme.controlHeight)
                            .foregroundStyle(Theme.onPrimary).background(Theme.primary)
                            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                                        style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var statsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeader(title: "قاعدة كلماتك \(store.selectedLanguage.titleAR)", symbol: "chart.bar.fill")
                MetricRow(label: "كلمات محفوظة", value: "\(store.personalWords.count)", meaning:
                        "كل كلمة سألت عنها أو ضغطت عليها في درس")
                MetricRow(label: "مستحقة للمراجعة اليوم", value: "\(store.duePersonalWords.count)", meaning:
                        "حان موعد مراجعتها المتباعدة")
                MetricRow(label: "حفظتها", value: "\(store.personalWords.filter { $0.status == .known }.count)", meaning:
                        "وصلت لمرحلة إتقان عالية في المراجعة")
                MetricRow(label: "بانتظار المعنى", value: "\(store.pendingPersonalWords.count)", meaning:
                        "حُفظت دون معنى لعدم الاتصال — أعد المحاولة من صفحة الكلمة")
            }
        }
    }

    private var reviewCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "راجع واختبر حفظك", symbol: "rectangle.stack.fill")
                Text("بطاقات بمراجعة متباعدة (يوم، ٣، ٧، ١٤، ٣٠) واختبار اختيار وكتابة. كلها تعمل دون إنترنت على كلماتك المحفوظة.")
                    .font(.caption).foregroundStyle(Theme.muted)
                NavigationLink {
                    FlashcardsView()
                } label: {
                    PrimaryLinkLabel(
                        title: "بطاقات المراجعة (\(store.duePersonalWords.count) مستحقة اليوم)",
                        symbol: "rectangle.stack.fill")
                }
                .buttonStyle(.plain)
                NavigationLink {
                    WordQuizView()
                } label: {
                    SecondaryLinkLabel(title: "اختبار حفظ الكلمات",
                                       symbol: "checkmark.circle.fill")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var listCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "كل كلماتك", symbol: "list.bullet")
                HStack(spacing: Theme.Space.row) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Theme.muted)
                        .accessibilityHidden(true)
                    TextField("ابحث بكلمة \(store.selectedLanguage.titleAR) أو معنى عربي أو جملة…", text: $searchText)
                }
                .appField()
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(WordFilter.allCases, id: \.rawValue) { item in
                            ChoiceChip(title: item.rawValue,
                                       selected: filter == item) { filter = item }
                        }
                    }
                }
                HStack(spacing: 8) {
                    Menu {
                        ForEach(WordSort.allCases, id: \.rawValue) { item in
                            Button(item.rawValue) { sort = item }
                        }
                    } label: {
                        Label("ترتيب: \(sort.rawValue)", systemImage: "arrow.up.arrow.down")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.primary)
                            .padding(.horizontal, Theme.Space.inner)
                            .frame(minHeight: 40)
                            .background(Theme.surfaceMuted)
                            .clipShape(Capsule())
                    }
                    Spacer()
                    Menu {
                        Button("كل المستويات") { levelFilter = "كل المستويات" }
                        ForEach(store.selectedLanguage.levels) { level in
                            Button(level.rawValue) { levelFilter = level.rawValue }
                        }
                    } label: {
                        Label("المستوى: \(levelFilter)", systemImage: "line.3.horizontal.decrease.circle")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.primary)
                            .padding(.horizontal, Theme.Space.inner)
                            .frame(minHeight: 40)
                            .background(Theme.surfaceMuted)
                            .clipShape(Capsule())
                    }
                }
                if filtered.isEmpty {
                    EmptyStateView(
                        symbol: store.personalWords.isEmpty
                            ? "text.book.closed.fill" : "magnifyingglass",
                        title: store.personalWords.isEmpty
                            ? "لا كلمات بعد" : "لا نتائج مطابقة",
                        message: store.personalWords.isEmpty
                            ? "اضغط أي كلمة في جملة درس، أو اسأل عن كلمة في الخانة بالأعلى، وستُحفظ هنا بسياقها وتاريخها ومستواها."
                            : "لا كلمات تطابق البحث أو الفلترة الحالية. جرّب كلمة أخرى أو غيّر الفلتر.")
                } else {
                    Text("يعرض \(filtered.count) من \(store.personalWords.count) كلمة.")
                        .font(.caption).foregroundStyle(Theme.muted)
                    ForEach(filtered) { word in
                        wordRow(word)
                    }
                }
            }
        }
    }

    private func wordRow(_ word: PersonalWord) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.inner) {
            NavigationLink {
                WordDetailView(wordID: word.id)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: Theme.Space.row) {
                        Text(word.word)
                            .font(.headline)
                            .foregroundStyle(Theme.primary)
                            .environment(\.layoutDirection, .leftToRight)
                        Text(word.learningLanguage.titleNative)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.primary)
                            .padding(.horizontal, 8)
                            .frame(minHeight: 24)
                            .background(Theme.primarySurface)
                            .clipShape(Capsule())
                            .environment(\.layoutDirection, .leftToRight)
                        if !word.level.isEmpty {
                            Text(word.level).font(.caption.weight(.bold))
                                .foregroundStyle(Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.left")
                            .font(.caption).foregroundStyle(Theme.muted)
                    }
                    Text(word.pendingMeaning ? "بانتظار المعنى — اضغط لإعادة المحاولة"
                                             : word.meaningAR)
                        .font(.subheadline)
                        .foregroundStyle(word.pendingMeaning ? Theme.danger : Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("\(word.status.titleAR) • مراجعة: \(word.reviewDue.isEmpty ? "غير مجدولة" : word.reviewDue) • \(word.contexts.count) سياق")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            IconButton(symbol: "speaker.wave.2.fill",
                       label: "انطق \(word.word)") {
                speech.speakSlowly(word.word, language: word.learningLanguage)
            }
        }
        .padding(Theme.Space.inner)
        .background(Theme.background)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
    }

    private var syncCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "تصدير واستيراد الكلمات", symbol: "arrow.triangle.2.circlepath")
                Text("صدّر قاعدة كلماتك JSON v4 (كلمات اللغتين موسومة بلغتها) واستوردها في الموقع أو العكس. الاستيراد يدمج كل كلمة في قسم لغتها دون تكرار أو خلط ودون حذف سياقاتك، ويقبل ملف تقدم كامل أو ملف كلمات فقط وملفات v3 القديمة كإنجليزية.")
                    .font(.caption).foregroundStyle(Theme.muted)
                HStack(spacing: 12) {
                    SecondaryButton(title: "تصدير كلماتي", symbol: "square.and.arrow.up") {
                        showingExporter = true
                    }
                    SecondaryButton(title: "استيراد", symbol: "square.and.arrow.down") {
                        showingImporter = true
                    }
                }
            }
        }
    }
}

// MARK: - عرض كلمة واحدة (يُستخدم في الورقة والصفحة)

struct WordDetailContent: View {
    let word: PersonalWord
    @EnvironmentObject private var speech: SpeechService
    @State private var audioPlayer: AVPlayer? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    EnglishText(text: word.word, font: .title2.bold(), color: Theme.primary)
                    HStack(spacing: 8) {
                        Text(word.learningLanguage.titleNative)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.primary)
                            .padding(.horizontal, 8)
                            .frame(minHeight: 24)
                            .background(Theme.primarySurface)
                            .clipShape(Capsule())
                            .environment(\.layoutDirection, .leftToRight)
                        if !word.ipa.isEmpty {
                            Text(word.ipa).font(.subheadline).foregroundStyle(Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        if !word.partOfSpeechAR.isEmpty {
                            Text(word.partOfSpeechAR).font(.caption.bold())
                                .foregroundStyle(Theme.primary)
                        }
                        if !word.level.isEmpty {
                            Text("مستوى \(word.level)").font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
                Spacer()
                IconButton(symbol: "speaker.wave.2.fill", label: "انطق الكلمة") {
                    speech.speakSlowly(word.word, language: word.learningLanguage)
                }
                if !word.audioURL.isEmpty, let url = URL(string: word.audioURL) {
                    IconButton(symbol: "play.fill",
                               label: "تشغيل نطق القاموس المسجل") {
                        let player = AVPlayer(url: url)
                        audioPlayer = player
                        player.play()
                    }
                }
            }
            if word.pendingMeaning {
                Text("لا معنى محفوظ بعد لهذه الكلمة. أعد المحاولة عند الاتصال بالإنترنت، أو اكتب المعنى بنفسك بالتعديل.")
                    .font(.subheadline).foregroundStyle(Theme.danger)
            } else {
                Text(word.meaningAR).font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.ink)
            }
            if !word.exampleEN.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("مثال").font(.caption.bold()).foregroundStyle(Theme.primary)
                    HStack(alignment: .top, spacing: Theme.Space.row) {
                        IconButton(symbol: "speaker.wave.2.fill",
                                   label: "استمع إلى المثال") {
                            speech.speakNaturally(word.exampleEN,
                                                  language: word.learningLanguage)
                        }
                        EnglishText(text: word.exampleEN, font: .body)
                    }
                    if !word.exampleAR.isEmpty {
                        Text(word.exampleAR).font(.subheadline)
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
            if !word.synonyms.isEmpty {
                chipList(title: "مرادفات", items: word.synonyms)
            }
            if !word.antonyms.isEmpty {
                chipList(title: "مضادات", items: word.antonyms)
            }
            if !word.forms.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    chipList(title: "تصريفات وعائلة الكلمة", items: word.forms)
                    if word.formsAreSuggested {
                        Text("تصريفات مقترحة بقواعد منتظمة — تحقق منها، فقد تكون الكلمة شاذة.")
                            .font(.caption).foregroundStyle(Theme.muted)
                    }
                }
            }
            if !word.note.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("ملاحظتك").font(.caption.bold()).foregroundStyle(Theme.primary)
                    Text(word.note).font(.subheadline)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("حالة الحفظ: \(word.status.titleAR) • مرحلة المراجعة \(word.reviewStage)/5 • الموعد \(word.reviewDue.isEmpty ? "غير مجدول" : word.reviewDue)")
                    .font(.caption).foregroundStyle(Theme.muted)
                Text("أُضيفت \(Self.dateText(word.createdAt)) • راجعتها \(word.reviewCount) مرة، تذكّرتها في \(word.correctCount)")
                    .font(.caption).foregroundStyle(Theme.muted)
                if !word.source.isEmpty {
                    Text("مصدر المعنى: \(word.source)")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
            }
            if !word.contexts.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("ظهرت لك في").font(.caption.bold()).foregroundStyle(Theme.primary)
                    ForEach(Array(word.contexts.enumerated()), id: \.offset) { _, context in
                        VStack(alignment: .leading, spacing: 4) {
                            if !context.unitTitle.isEmpty || !context.level.isEmpty {
                                Text("\(context.unitTitle) \(context.level.isEmpty ? "" : "• \(context.level)") • \(Self.dateText(context.date))")
                                    .font(.caption).foregroundStyle(Theme.muted)
                            }
                            EnglishText(text: context.sentenceEN, font: .subheadline)
                            if !context.sentenceAR.isEmpty {
                                Text(context.sentenceAR).font(.caption)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        .padding(Theme.Space.inner)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.background)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
                    }
                }
            }
        }
    }

    private func chipList(title: String, items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption.bold()).foregroundStyle(Theme.primary)
            EnglishText(text: items.joined(separator: "  •  "), font: .subheadline)
        }
    }

    static func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "ar_EG")
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

// MARK: - ورقة نتيجة السؤال عن كلمة (حفظ تلقائي)

struct WordLookupSheet: View {
    let term: String
    let context: WordContext
    @EnvironmentObject private var store: ProgressStore
    @AppStorage("rts.aiServerURL") private var aiServerURL = ""
    @Environment(\.dismiss) private var dismiss
    @State private var saved: PersonalWord? = nil
    @State private var message = ""
    @State private var isLoading = true
    @State private var alreadyExisted = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if isLoading {
                        Card {
                            VStack(spacing: Theme.Space.inner) {
                                ProgressView()
                                Text("جارٍ جلب معنى «\(term)» وحفظها في كلماتك…")
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.muted)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Theme.Space.section)
                        }
                    } else if let saved {
                        if alreadyExisted {
                            Text("هذه الكلمة محفوظة عندك من قبل — أضفنا سياق هذه الجملة إليها دون تكرارها.")
                                .font(.subheadline).foregroundStyle(Theme.primary)
                        }
                        WordDetailContent(word: saved)
                        if !message.isEmpty {
                            Text(message).font(.caption).foregroundStyle(Theme.muted)
                        }
                        HStack(spacing: 12) {
                            SecondaryButton(title: "حفظتها", symbol: "checkmark.circle") {
                                var edited = saved
                                edited.status = .known
                                store.updatePersonalWord(edited)
                                self.saved = store.personalWord(
                                    forTerm: term,
                                    language: LearningLanguage.from(context.language))
                            }
                            SecondaryButton(title: "أتعلّمها", symbol: "book") {
                                var edited = saved
                                edited.status = .learning
                                store.updatePersonalWord(edited)
                                self.saved = store.personalWord(
                                    forTerm: term,
                                    language: LearningLanguage.from(context.language))
                            }
                        }
                        if saved.pendingMeaning {
                            PrimaryButton(title: "إعادة محاولة جلب المعنى",
                                          symbol: "arrow.clockwise") {
                                Task { await retry() }
                            }
                        }
                        NavigationLink {
                            WordDetailView(wordID: saved.id)
                        } label: {
                            Text("تعديل أو حذف من صفحة الكلمة")
                                .font(.subheadline.bold()).foregroundStyle(Theme.primary)
                        }
                    }
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("معنى الكلمة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("إغلاق") { dismiss() }
                }
            }
            .task { await load() }
        }
    }

    private func load() async {
        let language = LearningLanguage.from(context.language)
        if let existing = store.personalWord(forTerm: term, language: language) {
            alreadyExisted = true
            if !context.sentenceEN.isEmpty {
                var addition = PersonalWord(word: existing.word)
                addition.language = language.rawValue
                addition.contexts = [context]
                addition.level = context.level
                saved = store.mergePersonalWord(addition)
            } else {
                saved = existing
            }
            isLoading = false
            return
        }
        await fetch()
    }

    private func retry() async {
        isLoading = true
        await fetch()
    }

    private func fetch() async {
        let outcome = await WordLookupService.lookup(
            term: term, context: context.sentenceEN.isEmpty ? nil : context,
            level: store.currentLevel, serverURLString: aiServerURL,
            language: LearningLanguage.from(context.language))
        saved = store.mergePersonalWord(outcome.word)
        message = outcome.messageAR
        isLoading = false
    }
}

// MARK: - ورقة «أضف كلمة لا أعرفها»

struct WordAskSheet: View {
    var context: WordContext
    @Environment(\.dismiss) private var dismiss
    @State private var term = ""
    @State private var request: WordTapRequest? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("الكلمة دي معناها إيه؟")
                        .font(.title3.bold()).foregroundStyle(Theme.primary)
                    Text(LearningLanguage.from(context.language) == .english
                         ? "اكتب الكلمة أو العبارة الإنجليزية كما رأيتها. سنجلب معناها العربي ونطقها ومثالًا ومرادفاتها وتصريفاتها عند توفرها، ونحفظها تلقائيًا في «كلماتي» الإنجليزية مع سياق هذا الدرس."
                         : "اكتب الكلمة أو العبارة الإسبانية كما رأيتها، باللكنات وñ. سنجلب معناها العربي ومثالًا عند توفرهما، ونحفظها تلقائيًا في «كلماتي» الإسبانية مع سياق هذا الدرس.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    if !context.sentenceEN.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("من هذه الجملة").font(.caption.bold())
                                .foregroundStyle(Theme.primary)
                            EnglishText(text: context.sentenceEN, font: .subheadline)
                            if !context.sentenceAR.isEmpty {
                                Text(context.sentenceAR).font(.caption)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        .padding(Theme.Space.inner)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.background)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
                    }
                    TextField(LearningLanguage.from(context.language) == .english
                              ? "word or phrase" : "palabra o frase", text: $term)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .appField(english: true)
                    PrimaryButton(title: "اسأل واحفظ في كلماتي",
                                  symbol: "plus.circle",
                                  enabled: !term.trimmingCharacters(in: .whitespaces).isEmpty) {
                        request = WordTapRequest(
                            term: term.trimmingCharacters(in: .whitespaces),
                            context: context)
                    }
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("أضف كلمة لا أعرفها")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("إغلاق") { dismiss() }
                }
            }
            .sheet(item: $request) { item in
                WordLookupSheet(term: item.term, context: item.context)
            }
        }
    }
}

// MARK: - صفحة كلمة: تعديل وحذف وتحديث معنى

struct WordDetailView: View {
    let wordID: String
    @EnvironmentObject private var store: ProgressStore
    @AppStorage("rts.aiServerURL") private var aiServerURL = ""
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var draft: PersonalWord? = nil
    @State private var confirmingDelete = false
    @State private var isRefreshing = false
    @State private var refreshMessage = ""

    private var word: PersonalWord? {
        store.personalWords.first { $0.id == wordID }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let word {
                    if isEditing, draft != nil {
                        editForm
                    } else {
                        Card { WordDetailContent(word: word) }
                        if !refreshMessage.isEmpty {
                            Text(refreshMessage).font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                        PrimaryButton(title: isRefreshing
                                      ? "جارٍ تحديث المعنى…"
                                      : "تحديث المعنى من الإنترنت",
                                      symbol: "arrow.clockwise",
                                      enabled: !isRefreshing) {
                            Task { await refresh(word) }
                        }
                        SecondaryButton(title: "تعديل الكلمة ومعناها",
                                        symbol: "pencil") {
                            draft = word
                            isEditing = true
                        }
                        SecondaryButton(title: "حذف من كلماتي", symbol: "trash",
                                        destructive: true) {
                            confirmingDelete = true
                        }
                    }
                } else {
                    Card {
                        EmptyStateView(
                            symbol: "text.book.closed.fill",
                            title: "الكلمة غير موجودة",
                            message: "هذه الكلمة لم تعد موجودة في قاعدتك. ارجع إلى «كلماتي» لاختيار كلمة أخرى.")
                    }
                }
            }
            .padding(16)
        }
        .appBackground()
        .navigationTitle("كلمة محفوظة")
        .navigationBarTitleDisplayMode(.inline)
        .alert("حذف الكلمة؟", isPresented: $confirmingDelete) {
            Button("حذف", role: .destructive) {
                store.deletePersonalWord(id: wordID)
                dismiss()
            }
            Button("إلغاء", role: .cancel) {}
        } message: {
            Text("ستُحذف الكلمة وسياقاتها وموعد مراجعتها من قاعدتك على هذا الجهاز.")
        }
    }

    private var editForm: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "تعديل الكلمة", symbol: "pencil")
                editField("الكلمة \(draft?.learningLanguage.titleAR ?? "")", text: draftBinding(\.word), english: true)
                editField("المعنى بالعربي", text: draftBinding(\.meaningAR))
                editField("النطق IPA", text: draftBinding(\.ipa), english: true)
                editField("نوع الكلمة", text: draftBinding(\.partOfSpeechAR))
                editField("مثال \(draft?.learningLanguage.titleAR ?? "")", text: draftBinding(\.exampleEN), english: true)
                editField("ترجمة المثال", text: draftBinding(\.exampleAR))
                editField("ملاحظتك", text: draftBinding(\.note))
                Text("حالة الحفظ").font(.caption.bold()).foregroundStyle(Theme.primary)
                HStack(spacing: 8) {
                    ForEach(WordLearningStatus.allCases, id: \.rawValue) { status in
                        ChoiceChip(title: status.titleAR,
                                   selected: draft?.status == status) {
                            draft?.status = status
                        }
                    }
                }
                HStack(spacing: 12) {
                    PrimaryButton(title: "حفظ التعديل", symbol: "checkmark") {
                        if let draft {
                            // تغيير اسم الكلمة ينقلها لمفتاح جديد دون تكرار
                            if draft.id != wordID {
                                store.deletePersonalWord(id: wordID)
                            }
                            store.mergePersonalWord(draft)
                        }
                        isEditing = false
                    }
                    SecondaryButton(title: "إلغاء", symbol: "xmark") {
                        isEditing = false
                    }
                }
            }
        }
    }

    private func draftBinding(_ keyPath: WritableKeyPath<PersonalWord, String>)
        -> Binding<String> {
        Binding(get: { draft.map { $0[keyPath: keyPath] } ?? "" },
                set: { newValue in
                    guard var copy = draft else { return }
                    copy[keyPath: keyPath] = newValue
                    draft = copy
                })
    }

    private func editField(_ title: String, text: Binding<String>,
                           english: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption.bold()).foregroundStyle(Theme.primary)
            TextField(title, text: text, axis: .vertical)
                .lineLimit(1...3)
                .appField(english: english)
        }
    }

    private func refresh(_ word: PersonalWord) async {
        isRefreshing = true
        let outcome = await WordLookupService.lookup(
            term: word.word, context: word.contexts.first,
            level: CEFRLevel(rawValue: word.level) ?? store.currentLevel,
            serverURLString: aiServerURL, language: word.learningLanguage)
        var refreshed = outcome.word
        // لا نمسح تعديلات المتعلم وسياقاته وحالته عند التحديث
        refreshed.contexts = word.contexts
        refreshed.status = word.status
        refreshed.note = word.note
        refreshed.createdAt = word.createdAt
        refreshed.reviewStage = word.reviewStage
        refreshed.reviewDue = word.reviewDue
        refreshed.reviewCount = word.reviewCount
        refreshed.correctCount = word.correctCount
        if refreshed.meaningAR.isEmpty {
            refreshMessage = outcome.messageAR
        } else {
            store.updatePersonalWord(refreshed)
            refreshMessage = outcome.messageAR
        }
        isRefreshing = false
    }
}

// MARK: - بطاقات مراجعة متباعدة

struct FlashcardsView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    @State private var queue: [String] = []
    @State private var index = 0
    @State private var revealed = false
    @State private var gradedCount = 0
    @State private var started = false

    private var current: PersonalWord? {
        guard queue.indices.contains(index) else { return nil }
        return store.personalWords.first { $0.id == queue[index] }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if store.personalWords.isEmpty {
                    Card {
                        EmptyStateView(
                            symbol: "rectangle.stack.fill",
                            title: "لا كلمات للمراجعة بعد",
                            message: "أضف كلمات من الدروس أو من خانة «الكلمة دي معناها إيه؟» ثم عد للمراجعة.")
                    }
                } else if let current {
                    Text("بطاقة \(index + 1) من \(queue.count) — حاول تذكّر المعنى قبل كشفه.")
                        .font(.caption).foregroundStyle(Theme.muted)
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            EnglishText(text: current.word,
                                        font: .largeTitle.bold(), color: Theme.primary)
                            HStack(spacing: 12) {
                                if !current.ipa.isEmpty {
                                    Text(current.ipa).font(.subheadline)
                                        .foregroundStyle(Theme.muted)
                                        .environment(\.layoutDirection, .leftToRight)
                                }
                                Button {
                                    speech.speakSlowly(current.word, language: current.learningLanguage)
                                } label: {
                                    Label("انطقها", systemImage: "speaker.wave.2.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(Theme.primary)
                                        .padding(.horizontal, Theme.Space.inner)
                                        .frame(minHeight: 40)
                                        .background(Theme.surfaceMuted)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                            if let context = current.contexts.first {
                                EnglishText(text: context.sentenceEN,
                                            font: .subheadline, color: Theme.muted)
                            }
                            if revealed {
                                Divider()
                                Text(current.pendingMeaning
                                     ? "لا معنى محفوظ بعد — حدّثه من صفحة الكلمة عند الاتصال."
                                     : current.meaningAR)
                                    .font(.title3.weight(.semibold))
                                if !current.exampleEN.isEmpty {
                                    EnglishText(text: current.exampleEN, font: .body)
                                    if !current.exampleAR.isEmpty {
                                        Text(current.exampleAR).font(.subheadline)
                                            .foregroundStyle(Theme.muted)
                                    }
                                }
                            } else {
                                PrimaryButton(title: "إظهار المعنى", symbol: "eye") {
                                    revealed = true
                                }
                            }
                        }
                    }
                    if revealed {
                        Text("كيف كانت ذاكرتك؟ يحدد هذا موعد المراجعة القادمة.")
                            .font(.caption).foregroundStyle(Theme.muted)
                        HStack(spacing: 8) {
                            ForEach(ReviewGrade.allCases, id: \.rawValue) { grade in
                                Button {
                                    store.gradePersonalWord(id: current.id, grade: grade)
                                    gradedCount += 1
                                    revealed = false
                                    index += 1
                                } label: {
                                    Text(grade.titleAR)
                                        .font(.subheadline.bold())
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .foregroundStyle(grade == .again ? Theme.onPrimary : Theme.primary)
                                        .background(grade == .again
                                                    ? Theme.danger : Theme.surfaceMuted)
                                        .clipShape(RoundedRectangle(cornerRadius: 12,
                                                                    style: .continuous))
                                }
                            }
                        }
                    }
                } else {
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            EmptyStateView(
                                symbol: "checkmark.circle.fill",
                                title: "انتهت مراجعة اليوم",
                                message: "راجعت \(gradedCount) بطاقة. الكلمات التي نسيتها تعود غدًا، والتي تذكّرتها تتباعد مراجعتها حتى 30 يومًا.")
                            SecondaryButton(title: "مراجعة كل الكلمات من جديد",
                                            symbol: "arrow.clockwise") {
                                startQueue(all: true)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .appBackground()
        .navigationTitle("بطاقات المراجعة")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !started {
                started = true
                startQueue(all: false)
            }
        }
    }

    private func startQueue(all: Bool) {
        let due = store.duePersonalWords
        let source = all || due.isEmpty ? store.personalWords : due
        queue = source.sorted { $0.reviewDue < $1.reviewDue }.map { $0.id }
        index = 0
        revealed = false
        gradedCount = 0
    }
}

// MARK: - اختبار حفظ الكلمات

struct QuizQuestion: Identifiable {
    let id = UUID()
    let wordID: String
    let promptAR: String
    let promptEN: String
    let options: [String]
    let answer: String
    let isTyping: Bool
}

struct WordQuizView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    @State private var questions: [QuizQuestion] = []
    @State private var index = 0
    @State private var score = 0
    @State private var chosen: String? = nil
    @State private var typed = ""
    @State private var started = false

    private var usable: [PersonalWord] {
        store.personalWords.filter { !$0.meaningAR.isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if usable.isEmpty {
                    Card {
                        EmptyStateView(
                            symbol: "checkmark.circle.fill",
                            title: "الاختبار يحتاج كلمات بمعنى محفوظ",
                            message: "أضف كلمات من الدروس أو اسأل عن كلمة، ثم عد هنا.")
                    }
                } else if questions.indices.contains(index) {
                    let question = questions[index]
                    Text("سؤال \(index + 1) من \(questions.count) — نتيجتك حتى الآن \(score) صحيحة.")
                        .font(.caption).foregroundStyle(Theme.muted)
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(question.promptAR).font(.headline)
                                .foregroundStyle(Theme.primary)
                            if !question.promptEN.isEmpty {
                                HStack(spacing: Theme.Space.row) {
                                    IconButton(symbol: "speaker.wave.2.fill",
                                               label: "انطق الكلمة") {
                                        speech.speakSlowly(question.promptEN, language: store.selectedLanguage)
                                    }
                                    EnglishText(text: question.promptEN,
                                                font: .title3.weight(.semibold))
                                }
                            }
                            if question.isTyping {
                                TextField("اكتب الكلمة \(store.selectedLanguage.titleAR)", text: $typed)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .appField(english: true)
                                    .disabled(chosen != nil)
                                if chosen == nil {
                                    PrimaryButton(title: "تحقق", symbol: "checkmark",
                                                  enabled: !typed.isEmpty) {
                                        answer(typed)
                                    }
                                }
                            } else {
                                ForEach(question.options, id: \.self) { option in
                                    Button {
                                        if chosen == nil { answer(option) }
                                    } label: {
                                        HStack(spacing: 8) {
                                            Image(systemName: optionIcon(option, question))
                                                .foregroundStyle(optionColor(option, question))
                                            Text(option).font(.body)
                                                .multilineTextAlignment(.leading)
                                            Spacer()
                                        }
                                        .padding(Theme.Space.inner)
                                        .frame(maxWidth: .infinity, minHeight: Theme.controlHeight,
                                               alignment: .leading)
                                        .background(optionBackground(option, question))
                                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                                                    style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                                                  style: .continuous)
                                            .stroke(optionBorder(option, question), lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            if let chosen {
                                let correct = isCorrect(chosen, question)
                                Text(correct
                                     ? "صحيح — أحسنت."
                                     : "ليست الإجابة الصحيحة. الصحيحة: \(question.answer)")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(correct ? Theme.success : Theme.danger)
                                PrimaryButton(title: index + 1 < questions.count
                                              ? "السؤال التالي" : "النتيجة",
                                              symbol: "chevron.left") {
                                    self.chosen = nil
                                    typed = ""
                                    index += 1
                                }
                            }
                        }
                    }
                } else {
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            EmptyStateView(
                                symbol: "checkmark.circle.fill",
                                title: "نتيجة الاختبار: \(score) من \(questions.count) صحيحة",
                                message: score == questions.count && !questions.isEmpty
                                    ? "حفظ ممتاز لهذه المجموعة. راجعها بالبطاقات لتثبيتها على فترات متباعدة."
                                    : "الكلمات التي أخطأت فيها عادت لمراجعة قريبة. درّبها بالبطاقات ثم أعد الاختبار.")
                            SecondaryButton(title: "اختبار جديد", symbol: "arrow.clockwise") {
                                startQuiz()
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .appBackground()
        .navigationTitle("اختبار حفظ الكلمات")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !started {
                started = true
                startQuiz()
            }
        }
    }

    private func optionIcon(_ option: String, _ question: QuizQuestion) -> String {
        guard let chosen else { return "circle" }
        if option == question.answer { return "checkmark.circle.fill" }
        if option == chosen { return "xmark.circle.fill" }
        return "circle"
    }

    private func optionBackground(_ option: String, _ question: QuizQuestion) -> Color {
        guard let chosen else { return Theme.background }
        if option == question.answer { return Theme.successSurface }
        if option == chosen { return Theme.dangerSurface }
        return Theme.background
    }

    private func optionBorder(_ option: String, _ question: QuizQuestion) -> Color {
        guard let chosen else { return Theme.line }
        if option == question.answer { return Theme.success.opacity(0.5) }
        if option == chosen { return Theme.danger.opacity(0.5) }
        return Theme.line
    }

    private func optionColor(_ option: String, _ question: QuizQuestion) -> Color {
        guard let chosen else { return Theme.primary }
        if option == question.answer { return Theme.success }
        if option == chosen { return Theme.danger }
        return Theme.muted
    }

    private func isCorrect(_ value: String, _ question: QuizQuestion) -> Bool {
        PersonalWord.key(for: value) == PersonalWord.key(for: question.answer)
            || value == question.answer
    }

    private func answer(_ value: String) {
        guard questions.indices.contains(index) else { return }
        let question = questions[index]
        chosen = value
        let correct = isCorrect(value, question)
        if correct { score += 1 }
        store.gradePersonalWord(id: question.wordID,
                                grade: correct ? .good : .again)
    }

    private func startQuiz() {
        let pool = usable.shuffled()
        let selected = Array(pool.prefix(10))
        // مشتتات الاختبار من منهج اللغة النشطة وحدها
        let curriculum = Content.units(for: store.selectedLanguage)
        let allMeanings = usable.map { $0.meaningAR }
            + curriculum.flatMap { $0.vocabulary.map { $0.meaningAR } }
        let allWords = usable.map { $0.word }
            + curriculum.flatMap { $0.vocabulary.map { $0.word } }
        questions = selected.enumerated().map { offset, word in
            switch offset % 3 {
            case 0:
                var options = [word.meaningAR]
                for meaning in allMeanings.shuffled()
                where options.count < 4 && !options.contains(meaning) {
                    options.append(meaning)
                }
                return QuizQuestion(wordID: word.id,
                                    promptAR: "ما معنى هذه الكلمة؟",
                                    promptEN: word.word,
                                    options: options.shuffled(),
                                    answer: word.meaningAR, isTyping: false)
            case 1:
                var options = [word.word]
                for candidate in allWords.shuffled()
                where options.count < 4 && !options.contains(candidate) {
                    options.append(candidate)
                }
                return QuizQuestion(wordID: word.id,
                                    promptAR: "أي كلمة \(store.selectedLanguage.titleAR) تعني: \(word.meaningAR)؟",
                                    promptEN: "",
                                    options: options.shuffled(),
                                    answer: word.word, isTyping: false)
            default:
                return QuizQuestion(wordID: word.id,
                                    promptAR: "اكتب الكلمة \(store.selectedLanguage.titleAR) التي تعني: \(word.meaningAR)",
                                    promptEN: "",
                                    options: [], answer: word.word, isTyping: true)
            }
        }
        index = 0
        score = 0
        chosen = nil
        typed = ""
    }
}
