import SwiftUI

struct UnitView: View {
    let unit: LearningUnit
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    @StateObject private var recorder = RecorderService()
    @State private var step: UnitStep = .listen
    @State private var showTranslation = false
    @State private var shadowIndex = 0
    @State private var analysis: SpeechAnalysis? = nil
    @State private var isAnalyzing = false
    @State private var analysisError: String? = nil
    @State private var speakAnswers: [String: String] = [:]
    @State private var reviewDone = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                stepBar
                stepContent
                navigationButtons
            }
            .padding(16)
        }
        .appBackground()
        .navigationTitle(unit.titleAR)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            speech.stop()
            if recorder.isRecording { recorder.stopRecording() }
            recorder.stopPlayback()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                LevelBadge(level: unit.level)
                Text("الوحدة \(unit.order) من 6").font(.caption).foregroundStyle(Theme.muted)
                Spacer()
                if store.progress(for: unit).isComplete {
                    Label("مكتملة", systemImage: "checkmark.seal.fill")
                        .font(.caption.bold()).foregroundStyle(Theme.success)
                }
            }
            EnglishText(text: unit.titleEN, font: .title2.bold(), color: Theme.navy)
            Text("\(unit.titleAR) • \(unit.wordCount) كلمة")
                .font(.subheadline).foregroundStyle(Theme.muted)
        }
    }

    private var stepBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(UnitStep.allCases, id: \.rawValue) { item in
                    Button { step = item } label: {
                        VStack(spacing: 4) {
                            Image(systemName: store.progress(for: unit).completedSteps.contains(item.rawValue)
                                  ? "checkmark.circle.fill" : item.symbol)
                            Text(item.titleAR).font(.caption2.bold())
                            Text(item.titleEN).font(.system(size: 9))
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        .frame(width: 74)
                        .padding(.vertical, 9)
                        .foregroundStyle(step == item ? .white : Theme.navy)
                        .background(step == item ? Theme.navy : Theme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Theme.gold.opacity(0.4), lineWidth: 1))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .listen: listenStep
        case .shadow: shadowStep
        case .readAloud: readAloudStep
        case .vocabulary: vocabularyStep
        case .speak: speakStep
        case .review: reviewStep
        }
    }

    private var navigationButtons: some View {
        HStack(spacing: 10) {
            if step.rawValue > 0 {
                SecondaryButton(title: "السابق", symbol: "chevron.right") {
                    if let previous = UnitStep(rawValue: step.rawValue - 1) { step = previous }
                }
            }
            PrimaryButton(title: step == .review ? "إنهاء الوحدة" : "أتممت الخطوة — التالي",
                          symbol: "checkmark") {
                store.completeStep(step.rawValue, unit: unit)
                if let next = UnitStep(rawValue: step.rawValue + 1) {
                    step = next
                }
            }
        }
    }

    // MARK: Listen

    private var listenStep: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("1) استمع أولًا دون قراءة، ثم استمع وأنت تتابع النص", systemImage: "ear.fill")
                    .font(.headline).foregroundStyle(Theme.navy)
                EnglishText(text: unit.textEN, font: .body)
                HStack(spacing: 8) {
                    SecondaryButton(title: "بطيء", symbol: "tortoise.fill") { speech.speakSlowly(unit.textEN) }
                    SecondaryButton(title: "طبيعي", symbol: "speaker.wave.2.fill") { speech.speakNaturally(unit.textEN) }
                    SecondaryButton(title: "سريع", symbol: "hare.fill") { speech.speakFast(unit.textEN) }
                }
                if speech.isSpeaking {
                    SecondaryButton(title: "إيقاف الصوت", symbol: "stop.fill") { speech.stop() }
                }
                Button(showTranslation ? "إخفاء الترجمة" : "إظهار الترجمة العربية") {
                    showTranslation.toggle()
                }
                .font(.subheadline.bold()).foregroundStyle(Theme.turquoise)
                if showTranslation {
                    Text(unit.translationAR)
                        .font(.body).foregroundStyle(Theme.ink)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.ivory)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    // MARK: Shadow

    private var shadowStep: some View {
        let sentences = unit.sentences
        let index = min(shadowIndex, max(sentences.count - 1, 0))
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("2) قلّد كالظل: استمع للجملة وكرّرها فورًا بنفس الإيقاع", systemImage: "person.wave.2.fill")
                    .font(.headline).foregroundStyle(Theme.navy)
                Text("الجملة \(index + 1) من \(sentences.count)")
                    .font(.caption).foregroundStyle(Theme.muted)
                if sentences.indices.contains(index) {
                    EnglishText(text: sentences[index], font: .title3.weight(.semibold), color: Theme.navy)
                    HStack(spacing: 8) {
                        SecondaryButton(title: "بطيء", symbol: "tortoise.fill") { speech.speakSlowly(sentences[index]) }
                        SecondaryButton(title: "طبيعي", symbol: "speaker.wave.2.fill") { speech.speakNaturally(sentences[index]) }
                    }
                }
                HStack(spacing: 8) {
                    SecondaryButton(title: "الجملة السابقة", symbol: "chevron.right") {
                        shadowIndex = max(0, index - 1)
                    }
                    SecondaryButton(title: "الجملة التالية", symbol: "chevron.left") {
                        shadowIndex = min(sentences.count - 1, index + 1)
                    }
                }
                Text("نصيحة: لا تنتظر انتهاء الجملة كاملة؛ ابدأ التكرار بعد كلمتين أو ثلاث وطابِق النبر والتنغيم.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    // MARK: Read aloud + analysis

    private var readAloudStep: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("3) اقرأ النص كاملًا بصوت عالٍ وسجّل صوتك", systemImage: "mic.fill")
                    .font(.headline).foregroundStyle(Theme.navy)
                EnglishText(text: unit.textEN, font: .body)
                recordingControls(targetText: unit.textEN, analyze: true)
                if let analysisError {
                    Text(analysisError).font(.subheadline).foregroundStyle(Theme.danger)
                }
                if isAnalyzing {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("جارٍ تحويل صوتك إلى نص وتحليله…").font(.subheadline)
                    }
                }
                if let analysis {
                    analysisView(analysis)
                }
            }
        }
    }

    @ViewBuilder
    private func recordingControls(targetText: String, analyze: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                if recorder.isRecording {
                    PrimaryButton(title: "إيقاف التسجيل (\(Int(recorder.duration)) ث)", symbol: "stop.circle.fill") {
                        let url = recorder.stopRecording()
                        if analyze, let url {
                            Task { await runAnalysis(url: url, target: targetText) }
                        }
                    }
                } else {
                    PrimaryButton(title: "ابدأ التسجيل", symbol: "mic.circle.fill") {
                        Task { await recorder.startRecording() }
                    }
                }
                if recorder.recordingURL != nil && !recorder.isRecording {
                    SecondaryButton(title: recorder.isPlaying ? "إيقاف" : "اسمع صوتك",
                                    symbol: recorder.isPlaying ? "stop.fill" : "play.fill") {
                        if recorder.isPlaying { recorder.stopPlayback() } else { recorder.playRecording() }
                    }
                }
            }
            if let error = recorder.errorMessage {
                Text(error).font(.caption).foregroundStyle(Theme.danger)
            }
            Text("يُطلب إذن الميكروفون للتسجيل، وإذن التعرف على الكلام للتحليل. رفض أي إذن لا يمنعك من بقية الخطوات.")
                .font(.caption2).foregroundStyle(Theme.muted)
        }
    }

    private func runAnalysis(url: URL, target: String) async {
        isAnalyzing = true
        analysisError = nil
        do {
            let transcript = try await Transcriber.transcribe(url: url)
            let result = ReadingAnalyzer.analyze(target: target, transcript: transcript,
                                                 duration: recorder.duration)
            analysis = result
            store.recordAnalysis(result, unit: unit)
        } catch {
            analysisError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        isAnalyzing = false
    }

    private func analysisView(_ analysis: SpeechAnalysis) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            HStack(spacing: 14) {
                metric(title: "الدقة", value: "\(Int(analysis.accuracy * 100))٪", color: Theme.success)
                metric(title: "طلاقة تقريبية", value: "\(Int(analysis.fluency * 100))٪", color: Theme.turquoise)
                metric(title: "كلمة/دقيقة", value: "\(Int(analysis.wordsPerMinute))", color: Theme.gold)
            }
            Text("الكلمات الخضراء طابقت قراءتك، والحمراء فاتتك أو نُطقت بشكل لم يتعرّف عليه النظام:")
                .font(.caption).foregroundStyle(Theme.muted)
            FlowWords(results: analysis.wordResults)
            VStack(alignment: .leading, spacing: 4) {
                Text("ما سمعه النظام:").font(.caption.bold()).foregroundStyle(Theme.navy)
                EnglishText(text: analysis.transcript, font: .subheadline, color: Theme.muted)
            }
            if !analysis.missingWords.isEmpty {
                Text("درّب خصوصًا: \(analysis.missingWords.prefix(10).joined(separator: "، "))")
                    .font(.subheadline).foregroundStyle(Theme.danger)
            }
            Text("تنبيه صادق: هذه دقة مطابقة كلمات من التعرف على الكلام، وليست حكمًا كاملًا على مخارج الحروف أو اللهجة. قارن تسجيلك بالنموذج بأذنك أيضًا.")
                .font(.caption2).foregroundStyle(Theme.muted)
        }
    }

    private func metric(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title3.bold()).foregroundStyle(color)
            Text(title).font(.caption).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.ivory)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: Vocabulary

    private var vocabularyStep: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("4) فعّل الكلمات: انطقها، واصنع جملة من عندك لكل كلمة", systemImage: "text.book.closed.fill")
                    .font(.headline).foregroundStyle(Theme.navy)
                ForEach(unit.vocabulary) { item in
                    HStack(alignment: .top, spacing: 10) {
                        Button {
                            speech.speakNaturally("\(item.word). \(item.phrase).")
                        } label: {
                            Image(systemName: "speaker.wave.2.fill")
                                .foregroundStyle(Theme.turquoise)
                                .frame(width: 36, height: 36)
                                .background(Theme.turquoise.opacity(0.14))
                                .clipShape(Circle())
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            EnglishText(text: item.word, font: .headline, color: Theme.navy)
                            Text(item.meaningAR).font(.subheadline)
                            EnglishText(text: item.phrase, font: .caption, color: Theme.muted)
                        }
                        Spacer()
                        Button {
                            store.toggleKnown(word: item.word)
                        } label: {
                            Image(systemName: store.knownWords.contains(item.word)
                                  ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(store.knownWords.contains(item.word) ? Theme.success : Theme.muted)
                        }
                        .accessibilityLabel("أتقنت هذه الكلمة")
                    }
                    .padding(10)
                    .background(Theme.ivory)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                Text("علّم ✓ فقط عندما تستطيع استخدام الكلمة في جملة من عندك دون النظر إلى معناها.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    // MARK: Speak

    private var speakStep: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("5) تحدّث: أجب بصوت عالٍ، ثم اكتب خلاصة إجابتك", systemImage: "bubble.left.fill")
                    .font(.headline).foregroundStyle(Theme.navy)
                ForEach(unit.conversationQuestions, id: \.self) { question in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 8) {
                            Button { speech.speakNaturally(question) } label: {
                                Image(systemName: "speaker.wave.2.fill").foregroundStyle(Theme.turquoise)
                            }
                            EnglishText(text: question, font: .body.weight(.semibold))
                        }
                        TextField("اكتب إجابتك هنا بعد قولها بصوت عالٍ…",
                                  text: Binding(
                                    get: { speakAnswers[question] ?? "" },
                                    set: { speakAnswers[question] = $0 }
                                  ), axis: .vertical)
                            .lineLimit(2...4)
                            .padding(10)
                            .background(Theme.ivory)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    .padding(11)
                    .background(Color.white)
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Theme.gold.opacity(0.35), lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                recordingControls(targetText: unit.textEN, analyze: false)
                Text("سجّل إجابتك واسمعها: هل الجمل كاملة؟ هل استخدمت كلمة نشطة واحدة على الأقل؟")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    // MARK: Review

    private var reviewStep: some View {
        let progress = store.progress(for: unit)
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("6) راجع واختم بصوت عالٍ", systemImage: "arrow.triangle.2.circlepath")
                    .font(.headline).foregroundStyle(Theme.navy)
                Text(unit.reviewPromptAR).font(.body)
                Divider()
                Text("تذكّر الكلمات النشطة دون النظر إلى معانيها:")
                    .font(.subheadline.bold()).foregroundStyle(Theme.navy)
                ForEach(unit.vocabulary) { item in
                    HStack {
                        EnglishText(text: item.word, font: .subheadline.weight(.semibold))
                        Spacer()
                        Text(store.knownWords.contains(item.word) ? "متقنة ✓" : "تحتاج تدريبًا")
                            .font(.caption)
                            .foregroundStyle(store.knownWords.contains(item.word) ? Theme.success : Theme.danger)
                    }
                }
                if progress.attempts > 0 {
                    Text("أفضل دقة قراءة في هذه الوحدة: \(Int(progress.bestAccuracy * 100))٪ من \(progress.attempts) محاولة.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                }
                Toggle("أعدت قراءة النص كاملًا بصوت عالٍ اليوم", isOn: $reviewDone)
                    .font(.subheadline)
                SecondaryButton(title: "استمع للنص مرة أخيرة", symbol: "speaker.wave.2.fill") {
                    speech.speakNaturally(unit.textEN)
                }
            }
        }
    }
}

/// كلمات ملونة تلتف على أسطر (LTR)
struct FlowWords: View {
    let results: [WordResult]
    var body: some View {
        let rows = chunked(results, size: 6)
        VStack(alignment: .leading, spacing: 6) {
            ForEach(rows.indices, id: \.self) { rowIndex in
                HStack(spacing: 6) {
                    ForEach(rows[rowIndex]) { item in
                        Text(item.word)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .foregroundStyle(item.matched ? Theme.success : .white)
                            .background(item.matched ? Theme.success.opacity(0.14) : Theme.danger.opacity(0.85))
                            .clipShape(Capsule())
                    }
                    Spacer()
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func chunked(_ items: [WordResult], size: Int) -> [[WordResult]] {
        stride(from: 0, to: items.count, by: size).map {
            Array(items[$0..<min($0 + size, items.count)])
        }
    }
}
