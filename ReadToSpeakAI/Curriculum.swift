import Foundation

// MARK: - طبقة المنهج العميقة (CEFR / Cambridge / IELTS / ACTFL)
//
// لكل مستوى ١٢ وحدة، ولكل وحدة: هدف can-do، وتركيز قواعد بمثال،
// وتركيز نطق، ومهام استماع وقراءة ومحادثة وكتابة، وخطة مراجعة
// متباعدة، ومعايير إتقان، واختبار انتقال بفقرة وأسئلة فهم.
// المحتوى أصلي مكتوب لهذا التطبيق، والمقابلات استرشادية لا شهادات.

struct UnitSyllabus {
    let canDoAR: String
    let grammarAR: String
    let pronunciationAR: String
    let listeningTaskAR: String
    let readingTaskAR: String
    let speakingTaskAR: String
    let writingTaskAR: String
    let reviewPlanAR: String
    let masteryAR: String
}

struct TestQuestion: Identifiable {
    let id = UUID()
    let questionEN: String
    let optionsEN: [String]
    let answerIndex: Int
}

struct LevelTest {
    let passageEN: String
    let questions: [TestQuestion]
    let writingPromptAR: String
    let passScore: Double
}

struct LevelSyllabus {
    let canDosAR: [String]
    let grammarAR: [String]
    let pronunciationAR: [String]
    let writingAR: [String]
    let listeningFocusAR: String
    let readingFocusAR: String
    let speakingFocusAR: String
    let masteryAR: String
    let test: LevelTest
}

enum CurriculumCatalog {
    static let reviewPlanAR = "مراجعة متباعدة: أعد قراءة النص وكلماته بعد يوم، ثم ٣ أيام، ثم أسبوع، ثم أسبوعين، ثم شهر. الكلمة التي تخطئ فيها تعود لليوم التالي تلقائيًا في قائمة المراجعة."

    static func syllabus(for unit: LearningUnit) -> UnitSyllabus {
        let level = levels[unit.level] ?? levels[.a2]!
        let slot = min(max(unit.order - 1, 0), 11)
        let listeningTasks = [
            "استمع مرة دون قراءة واكتب الفكرة الرئيسة، ثم استمع ثانية والتقط ثلاث تفاصيل.",
            "استمع وتابع النص، وضع خطًا تحت كلمات لم تسمعها بوضوح، ثم أعد سماع جملها.",
            "استمع بالسرعة السريعة وحاول تلخيص النص في جملة واحدة قبل قراءته.",
            "استمع وقلّد كالظل جملةً جملة، مركزًا على النبر والربط لا على الكلمات وحدها."]
        let readingTasks = [
            "اقرأ النص واستخرج الفكرة الرئيسة ودليلين من النص عليها.",
            "اقرأ وابحث عن ثلاث كلمات جديدة واستنتج معناها من السياق قبل رؤية الترجمة.",
            "اقرأ ثم أجب: ما موقف الكاتب؟ وما الجملة التي تكشفه؟",
            "اقرأ بسرعة أولًا للفكرة العامة، ثم ببطء للتفاصيل، وقارن فهمك في المرتين."]
        return UnitSyllabus(
            canDoAR: level.canDosAR[slot],
            grammarAR: level.grammarAR[slot],
            pronunciationAR: level.pronunciationAR[slot],
            listeningTaskAR: level.listeningFocusAR + " مهمة هذه الوحدة: " + listeningTasks[slot % 4],
            readingTaskAR: level.readingFocusAR + " مهمة هذه الوحدة: " + readingTasks[slot % 4],
            speakingTaskAR: level.speakingFocusAR + " أجب عن أسئلة المحادثة بصوت عالٍ دون قراءة إجابات مكتوبة، واستخدم كلمتين نشطتين على الأقل.",
            writingTaskAR: level.writingAR[slot],
            reviewPlanAR: reviewPlanAR,
            masteryAR: level.masteryAR)
    }

    static func levelSyllabus(_ level: CEFRLevel) -> LevelSyllabus { levels[level] ?? levels[.a2]! }

    static let levels: [CEFRLevel: LevelSyllabus] = [
        .a2: LevelSyllabus(
            canDosAR: ["أستطيع وصف روتيني اليومي بجمل بسيطة مرتبة بـ first/then.", "أستطيع الشراء من السوق والسؤال عن السعر والكمية.", "أستطيع وصف حيّي وما يوجد قرب بيتي.", "أستطيع حكاية رحلة قصيرة في الماضي.", "أستطيع التحدث عن الطعام الصحي وعاداتي الغذائية.", "أستطيع شرح خططي لعطلة نهاية الأسبوع.", "أستطيع وصف أعراض بسيطة وطلب مساعدة طبية.", "أستطيع السؤال عن الاتجاهات وفهمها.", "أستطيع تقديم أفراد أسرتي ووصفهم.", "أستطيع شراء الملابس والسؤال عن المقاس واللون.", "أستطيع وصف الطقس وما أفعله في يوم ممطر.", "أستطيع التحدث عن استخدامي للهاتف وتطبيقاتي."],
            grammarAR: ["المضارع البسيط للعادات: I wake up at six every day.", "there is/are والكميات: There is a market near my house.", "حروف مكان: next to / between / opposite the park.", "الماضي البسيط: Last week, Omar took a bus.", "should للنصيحة والمقارنة: Cooking is healthier than eating out.", "will وgoing to للخطط: She will help her mother.", "have got للأعراض: I have got a headache.", "الأمر والاتجاهات: Turn left at the pharmacy.", "الملكية وhave: My sister has two children.", "أسماء معدودة وغير معدودة: How much is this shirt?", "المضارع المستمر للآن: It is raining now.", "can/can't للقدرة: I can send photos with my phone."],
            pronunciationAR: ["صوتا /w/ و/v/: wake / very — الشفتان مستديرتان في w.", "أواخر الكلمات الجمع: tomatoes, oranges — لا تبتلع النهاية.", "نبر الكلمات الطويلة: NEIGHbourhood, PHARmacy.", "نهاية الماضي -ed: visited / arrived / watched بثلاثة أصوات.", "صوتا /θ/ و/ð/: healthy / the — طرف اللسان بين الأسنان.", "ربط will بـ I: I'll, we'll في الكلام الطبيعي.", "نبر أسماء الجسم: HEADache, STOMach, TEMperature.", "تنغيم السؤال عن الاتجاه: Where is the station? بصوت نازل.", "صوت /ʃ/ و/tʃ/: she / children.", "أصوات الملابس: shirt, shoes, jacket — ميّز sh عن ch.", "صوت /r/ في rain وriver دون اهتزاز مبالغ.", "نطق أسماء التطبيقات والأرقام بوضوح: WhatsApp, YouTube."],
            writingAR: ["اكتب ٥ جمل عن روتينك الصباحي مستخدمًا first, then, after that.", "اكتب قائمة تسوق وحوارًا قصيرًا مع بائع (٥ أسطر).", "اكتب فقرة من ٦ جمل تصف حيّك وما يوجد فيه.", "اكتب قصة رحلة قصيرة في الماضي من ٦ جمل.", "اكتب ٥ نصائح صحية مستخدمًا should وshouldn't.", "اكتب خططك لعطلة نهاية الأسبوع في ٦ جمل بـ will.", "اكتب حوارًا قصيرًا عند الطبيب تصف فيه أعراضك.", "اكتب اتجاهات من بيتك إلى أقرب صيدلية في ٥ خطوات.", "اكتب فقرة عن أسرتك: الأسماء والأعمال والهوايات.", "اكتب حوار شراء قميص: المقاس واللون والسعر.", "اكتب وصفًا ليوم ممطر في مدينتك في ٦ جمل.", "اكتب فقرة عن هاتفك: ماذا تفعل به كل يوم؟"],
            listeningFocusAR: "استماع لأفكار رئيسية وتفاصيل بسيطة (أوقات، أسعار، أماكن) في نص قصير واضح.",
            readingFocusAR: "قراءة نص قصير مألوف واستخراج معلومة محددة وترتيب أحداث.",
            speakingFocusAR: "إنتاج جمل مترابطة بسيطة عن الذات والأسرة والمحيط المباشر.",
            masteryAR: "إتقان A2: إكمال ١٠ وحدات على الأقل، ومتوسط أفضل دقة قراءة ٨٥٪، واجتياز اختبار الانتقال بدرجة ٧٠٪ فأكثر.",
            test: LevelTest(
                passageEN: "Mona lives in a small flat near her work. Every morning she walks to the office because the bus is slow and crowded. She carries a bag with her lunch and a bottle of water. At work, she answers emails and helps new visitors. In the evening, she cooks dinner and calls her mother. On Fridays, she meets her friends in a café and they talk about their week.",
                questions: [
                    TestQuestion(questionEN: "Why does Mona walk to work?", optionsEN: ["The bus is slow and crowded", "She has no bag", "Her office is closed"], answerIndex: 0),
                    TestQuestion(questionEN: "What does Mona carry?", optionsEN: ["A book and a pen", "Her lunch and water", "A computer"], answerIndex: 1),
                    TestQuestion(questionEN: "What does she do at work?", optionsEN: ["She cooks dinner", "She drives a bus", "She answers emails and helps visitors"], answerIndex: 2),
                    TestQuestion(questionEN: "When does she meet her friends?", optionsEN: ["On Mondays", "On Fridays", "Every morning"], answerIndex: 1),
                    TestQuestion(questionEN: "Where do they meet?", optionsEN: ["In a café", "At the office", "At her flat"], answerIndex: 0),
                ],
                writingPromptAR: "اكتب فقرة عن هاتفك: ماذا تفعل به كل يوم؟",
                passScore: 0.7)),
        .b1: LevelSyllabus(
            canDosAR: ["أستطيع تقديم نفسي وخبرتي في مقابلة عمل.", "أستطيع مناقشة مزايا التعلم عبر الإنترنت وعيوبه.", "أستطيع حكاية قصة سفر بتسلسل واضح.", "أستطيع شرح عاداتي المالية وخطط الادخار.", "أستطيع وصف العمل الجماعي وحل مشكلة في فريق.", "أستطيع التحدث عن الطقس وتأثيره في حياتي.", "أستطيع التعامل مع مواقف السكن والإيجار.", "أستطيع التعامل مع مواقف المطار والسفر.", "أستطيع وصف روتين صحي ورياضي متوازن.", "أستطيع وصف شخصية شخص ومظهره بالتفصيل.", "أستطيع التحدث عن خططي للعام القادم وأهدافي.", "أستطيع شرح مشكلة في العمل واقتراح حل."],
            grammarAR: ["should وmust للالتزام والنصيحة المهنية: You should arrive early.", "المقارنة والربط: However, you need discipline.", "الماضي المستمر مع البسيط: Rain began while we were climbing.", "المصدر و-ing فاعلًا: Saving money requires a plan.", "depend on / lead to: Teamwork depends on trust.", "المبني للمجهول البسيط: The forecast is checked every morning.", "used to للعادات القديمة: I used to live with my parents.", "المضارع التام للخبرة: Have you ever flown alone?", "ظروف التكرار والدرجة: I exercise regularly, quite often.", "الصفات المركبة: a hard-working, well-organised person.", "going to وwill والترتيبات: I am going to apply in June.", "الشرط الأول: If we share the problem early, we will solve it."],
            pronunciationAR: ["نبر كلمات المقابلة: INterview, exPErience, QUALified.", "صوت /dʒ/ و/j/: job / young — لا تخلط بينهما.", "تنغيم الحكاية: ارفع الصوت عند المفاجأة suddenly.", "أرقام المال بوضوح: fifteen مقابل fifty — النبر يفرّق.", "ربط الكلمات: share problems early دون وقفات.", "صوت /ɔː/ في forecast وmorning.", "اختصار used to صوتيًا: /juːstə/ في الكلام السريع.", "إعلانات المطار: نبر أرقام البوابات والرحلات.", "إيقاع الجمل الطويلة: قسّمها لوحدات معنى.", "نبر الصفات المركبة: HARD-working, WELL-organised.", "صيغة going to صوتيًا: gonna في غير الرسمي فقط.", "تنغيم الاقتراح المهذب: Why don't we…? بصوت ودود."],
            writingAR: ["اكتب فقرة تقديم نفسك مهنيًا في ٨ جمل.", "اكتب رأيك في التعلم عبر الإنترنت مع سببين ومثال.", "اكتب قصة سفر من ١٠ جمل بتسلسل زمني واضح.", "اكتب خطة ادخار شهرية واشرح هدفك.", "اكتب عن تجربة عمل جماعي ناجحة أو فاشلة.", "اكتب وصفًا لطقس مدينتك عبر الفصول وتأثيره عليك.", "اكتب رسالة قصيرة لمالك شقة تسأل عن الإيجار والخدمات.", "اكتب حوارًا في المطار عند فقدان حقيبة.", "اكتب روتينك الصحي الأسبوعي وهدفًا رياضيًا.", "اكتب وصفًا لشخص تعرفه: المظهر والشخصية والعادات.", "اكتب أهدافك للعام القادم في العمل والتعلم والصحة.", "اكتب بريدًا قصيرًا لمديرك تشرح مشكلة وتقترح حلًا."],
            listeningFocusAR: "فهم النقاط الرئيسة في كلام واضح عن موضوعات مألوفة كالعمل والسفر.",
            readingFocusAR: "فهم نصوص واقعية قصيرة واستنتاج معنى كلمات من السياق.",
            speakingFocusAR: "حكاية قصص وشرح خطط وآراء بأسباب، والتعامل مع مواقف سفر وعمل.",
            masteryAR: "إتقان B1: إكمال ١٠ وحدات على الأقل، ومتوسط أفضل دقة ٨٥٪، واختبار انتقال ٧٠٪ فأكثر، وكتابة فقرة مترابطة من ١٢٠ كلمة.",
            test: LevelTest(
                passageEN: "When Tarek moved to a new city for work, he knew nobody there. At first, his evenings felt long and quiet. Then a colleague invited him to a weekly football game, and everything slowly changed. He began to cook for his new friends, explore markets on Saturdays, and even join a language exchange. A year later, the city that once felt strange had become his second home.",
                questions: [
                    TestQuestion(questionEN: "Why did Tarek move?", optionsEN: ["For a holiday", "For work", "To study"], answerIndex: 1),
                    TestQuestion(questionEN: "How did he feel at first?", optionsEN: ["Excited", "Lonely in the evenings", "Angry"], answerIndex: 1),
                    TestQuestion(questionEN: "What changed things?", optionsEN: ["A new job", "A weekly football game", "A bigger flat"], answerIndex: 1),
                    TestQuestion(questionEN: "What did he join?", optionsEN: ["A language exchange", "A cooking school", "A gym"], answerIndex: 0),
                    TestQuestion(questionEN: "How does he feel after a year?", optionsEN: ["The city is his second home", "He wants to leave", "He still knows nobody"], answerIndex: 0),
                ],
                writingPromptAR: "اكتب بريدًا قصيرًا لمديرك تشرح مشكلة وتقترح حلًا.",
                passScore: 0.7)),
        .b1Plus: LevelSyllabus(
            canDosAR: ["أستطيع مناقشة مزايا العمل عن بُعد وعيوبه بتوازن.", "أستطيع المقارنة بين المدينة والريف والدفاع عن اختياري.", "أستطيع شرح كيفية بناء عادات جديدة خطوة بخطوة.", "أستطيع مناقشة التقنية المنزلية والخصوصية.", "أستطيع التحدث عن التطوع وفوائده للمجتمع والفرد.", "أستطيع وضع خطة ادخار لهدف محدد وحسابها.", "أستطيع شرح خطة تعلم مهارة جديدة وتقييم تقدمي.", "أستطيع مناقشة عادات التواصل الاجتماعي وتأثيرها.", "أستطيع التحدث عن الطعام والثقافة والضيافة.", "أستطيع مناقشة الخدمات العامة وجودتها في مدينتي.", "أستطيع شرح أثر ارتفاع الأسعار على الأسر ببساطة.", "أستطيع المقارنة بين دورات واختيار الأنسب لي."],
            grammarAR: ["المبني للمجهول المضارع: Employees are given flexible hours.", "although / despite للتنازل: Although services are far, life is calm.", "المقارنة المتدرجة: the easier the step, the stronger the habit.", "nevertheless وروابط رسمية: Nevertheless, every device collects data.", "المصدر للغرض: Volunteers give time to help others.", "الشرط الثاني التمهيدي: If I saved more, I would travel sooner.", "المضارع التام المستمر: I have been practising for three months.", "الكلام المنقول البسيط: She said that she felt tired.", "صفات -ed/-ing: interested in / interesting food.", "must / have to / need to بفروق دقيقة في الالتزام.", "الأسماء غير المعدودة المجردة: information, advice, progress.", "روابط السبب والنتيجة: therefore, as a result, due to."],
            pronunciationAR: ["نبر المصطلحات: reMOTE work, COMmuting, BALance.", "تنغيم المقارنة: Cities offer jobs, BUT they bring noise.", "إيقاع النصيحة: قسّم الجملة الطويلة لوحدات معنى.", "صوت /v/ و/f/: devices / privacy terms.", "نبر VOLunteer وcomMITment وINitiative.", "نطق الكسور والنسب: half, a quarter, twenty percent.", "ربط have been: I've been practising بصوت متصل.", "تنغيم الاستشهاد: She said that… دون تقليد صوتها.", "نهايات -ed بعد أصوات مختلفة: interested, cooked, loved.", "نبر أسماء الخدمات: transPORT, hosPITal, eLECtricity.", "وضوح الأرقام الكبيرة: prices rose by fifteen percent.", "تنغيم الاختيار: On the one hand… on the other hand…"],
            writingAR: ["اكتب مقال رأي قصيرًا (١٤٠ كلمة) عن العمل عن بُعد.", "اكتب مقارنة بين المدينة والريف مع رأيك النهائي.", "اكتب خطة بناء عادة في ٣٠ يومًا بخطوات أسبوعية.", "اكتب رأيك: هل تستحق الراحة التقنية ثمن الخصوصية؟", "اكتب اقتراح مشروع تطوعي في حيّك وفوائده.", "اكتب خطة ادخار محسوبة لهدف حقيقي بالأرقام.", "اكتب خطة تعلم مهارة: الهدف والموارد والجدول والتقييم.", "اكتب عن عاداتك في التواصل الاجتماعي وما ستغيره.", "اكتب عن طبق تقليدي وثقافة الضيافة في بلدك.", "اكتب رسالة شكوى مهذبة عن خدمة عامة واقتراح تحسين.", "اكتب شرحًا مبسطًا لأثر ارتفاع الأسعار على أسرة متوسطة.", "اكتب مقارنة بين دورتين واختيارك مع الأسباب."],
            listeningFocusAR: "متابعة نقاش واضح حول موضوعات الحياة والعمل واستخراج الحجج.",
            readingFocusAR: "قراءة مقالات قصيرة وتمييز الرأي من الحقيقة وتلخيص الفكرة.",
            speakingFocusAR: "مناقشة مزايا وعيوب وتقديم رأي مدعوم بأمثلة دون تحضير طويل.",
            masteryAR: "إتقان B1+: إكمال ١٠ وحدات، ومتوسط دقة ٨٥٪، واختبار انتقال ٧٥٪، ومقال رأي مترابط من ١٥٠ كلمة.",
            test: LevelTest(
                passageEN: "Many people promise themselves they will read more, exercise daily, or finally learn a language. Yet motivation fades after a few busy days. What actually works is smaller and less exciting: attaching a tiny action to an existing routine. Reading two pages after breakfast, for example, rarely feels like a burden. Over months, those two pages become books, and the person who once relied on willpower now simply follows a rhythm.",
                questions: [
                    TestQuestion(questionEN: "What fades after busy days?", optionsEN: ["Routine", "Motivation", "Breakfast"], answerIndex: 1),
                    TestQuestion(questionEN: "What works better?", optionsEN: ["Big promises", "A tiny action attached to a routine", "Willpower"], answerIndex: 1),
                    TestQuestion(questionEN: "What is the example?", optionsEN: ["Running daily", "Reading two pages after breakfast", "Learning a language"], answerIndex: 1),
                    TestQuestion(questionEN: "Why does it work?", optionsEN: ["It rarely feels like a burden", "It is exciting", "It is expensive"], answerIndex: 0),
                    TestQuestion(questionEN: "What replaces willpower?", optionsEN: ["Rhythm", "Money", "Luck"], answerIndex: 0),
                ],
                writingPromptAR: "اكتب مقارنة بين دورتين واختيارك مع الأسباب.",
                passScore: 0.75)),
        .b2: LevelSyllabus(
            canDosAR: ["أستطيع مناقشة قضايا المناخ وسياساته بحجج متوازنة.", "أستطيع تحليل أثر الذكاء الاصطناعي في العمل.", "أستطيع التحدث عن مستقبل التعليم ومهاراته.", "أستطيع تقييم الأخبار وكشف التضليل الإعلامي.", "أستطيع اقتراح حلول لنقل المدن وازدحامها.", "أستطيع مناقشة التوازن بين العمل والراحة علميًا.", "أستطيع مناقشة أزمة السكن وأسبابها وحلولها.", "أستطيع مناقشة الخصوصية الرقمية وحقوق المستخدم.", "أستطيع التحدث عن استكشاف الفضاء وجدواه.", "أستطيع مناقشة دور الفن في الحياة العامة.", "أستطيع تحليل مشكلة هدر الطعام وحلولها.", "أستطيع الدفاع عن رأيي في أسبوع العمل من أربعة أيام."],
            grammarAR: ["الشرط الثاني والثالث: If cities invested earlier, traffic would fall.", "المبني للمجهول المتقدم: Decisions are increasingly automated.", "روابط الحجاج: whereas, in contrast, consequently.", "الجمل الوصلية المحددة وغير المحددة: sources, which we checked, …", "الأسماء المجردة والتراكيب الاسمية: the reduction of waste.", "modals للاستنتاج: This must be / might have been the cause.", "المقارنة المعقدة: the more we build, the more cars appear.", "الكلام المنقول المتقدم مع تغير الأزمنة.", "تراكيب التوكيد: What matters most is… / It is time that…", "المصدر التام والمستمر: to have finished / to be working.", "حروف جر مع أفعال: result in, lead to, account for.", "الشرط المختلط: If we had acted, we would be safer now."],
            pronunciationAR: ["نبر مصطلحات المناخ: SUSTainable, eMISsions, reNEWable.", "تنغيم الحجة: On the one hand… however… بصوت متوازن.", "إيقاع الجمل الطويلة ووقفات المعنى في العرض.", "صوت /ʒ/ في decision وmeasure وvision.", "نبر الأسماء المركبة: TRAFfic jam, BUS lane, rush HOUR.", "وضوح أواخر الكلمات في الكلام السريع: rest, breaks, sleep.", "نبر HOUsing, affordABILITY, deVELopment.", "تنغيم التحذير المهذب: You might want to check…", "نطق أسماء الكواكب والمصطلحات: orbit, gravity, telescope.", "إيقاع الوصف الفني: صفات متتابعة بنبر متناوب.", "صوت /w/ في waste وwater وworld بوضوح.", "تنغيم الخلاصة الحاسمة: In short, the evidence suggests…"],
            writingAR: ["اكتب مقالًا (١٨٠ كلمة) عن سياسة مناخية واحدة بفوائدها وعيوبها.", "اكتب مقال رأي: هل الذكاء الاصطناعي زميل أم منافس؟", "اكتب تصورك لمدرسة المستقبل بعد عشرين عامًا.", "اكتب تحليلًا لخبر قرأته: المصدر والدليل والهدف.", "اكتب خطة نقل لمدينتك بأولويات مبررة.", "اكتب مقالًا عن الراحة كصيانة للعقل لا مكافأة.", "اكتب مقالًا عن أزمة السكن في مدينتك وحلول مقترحة.", "اكتب رسالة رسمية لشركة تقنية عن بياناتك وخصوصيتك.", "اكتب مقالًا: هل يستحق استكشاف الفضاء تكلفته؟", "اكتب مراجعة قصيرة لعمل فني أو جدارية في مدينتك.", "اكتب خطة عملية لتقليل هدر الطعام في بيتك أو عملك.", "اكتب مقالًا حجاجيًا عن أسبوع العمل من أربعة أيام."],
            listeningFocusAR: "فهم محاضرات ونقاشات حول قضايا مجتمع وتقنية واستخراج الحجج المضادة.",
            readingFocusAR: "قراءة مقالات وتقارير وتمييز الموقف والأدلة والافتراضات.",
            speakingFocusAR: "الدفاع عن رأي في قضايا عامة بطلاقة نسبية وربط منطقي.",
            masteryAR: "إتقان B2: إكمال ١٠ وحدات، ومتوسط دقة ٨٥٪، واختبار انتقال ٧٥٪، ومقال حجاجي ٢٠٠ كلمة ببنية واضحة.",
            test: LevelTest(
                passageEN: "Cities that widen roads to cure traffic often discover a paradox: within a few years, the new lanes are as crowded as the old ones. Transport planners call this induced demand. When driving becomes easier, more people drive, trips grow longer, and congestion returns. The cities that succeed instead make alternatives attractive: frequent buses, safe cycling, and neighbourhoods where daily needs are within walking distance.",
                questions: [
                    TestQuestion(questionEN: "What happens after roads are widened?", optionsEN: ["Traffic disappears", "New lanes fill with cars", "Buses stop"], answerIndex: 1),
                    TestQuestion(questionEN: "What is induced demand?", optionsEN: ["More driving when driving gets easier", "A tax on roads", "Fewer trips"], answerIndex: 0),
                    TestQuestion(questionEN: "Why do trips grow longer?", optionsEN: ["People drive more", "Roads shrink", "Fuel is free"], answerIndex: 0),
                    TestQuestion(questionEN: "What do successful cities do?", optionsEN: ["Build wider roads", "Make alternatives attractive", "Ban walking"], answerIndex: 1),
                    TestQuestion(questionEN: "What should be within walking distance?", optionsEN: ["Airports", "Daily needs", "Factories"], answerIndex: 1),
                ],
                writingPromptAR: "اكتب مقالًا حجاجيًا عن أسبوع العمل من أربعة أيام.",
                passScore: 0.75)),
        .b2Plus: LevelSyllabus(
            canDosAR: ["أستطيع التفاوض مهنيًا بأسئلة مفتوحة وبدائل جاهزة.", "أستطيع وصف القيادة الفعالة وتأثيرها دون منصب.", "أستطيع تحليل البيانات ومساءلة لوحات المؤشرات.", "أستطيع العمل عبر الثقافات وتجنب سوء الفهم.", "أستطيع شرح كيفية حدوث الابتكار داخل المنظمات.", "أستطيع تقديم عرض عام منظم بثقة.", "أستطيع قيادة تواصل واضح أثناء أزمة.", "أستطيع إرشاد زميل أصغر وتوجيهه بفعالية.", "أستطيع تقييم مصادر بحثية وتمييز جودتها.", "أستطيع تصميم خدمة من فهم المستخدم حتى الاختبار.", "أستطيع مناقشة أخلاقيات الأعمال ومسؤوليتها.", "أستطيع تقديم تغذية راجعة بناءة وتلقيها."],
            grammarAR: ["لغة التفاوض الشرطية: If you could extend the deadline, we would…", "التراكيب الاسمية الرسمية: the clarification of goals.", "الحذر العلمي hedging: The data suggests / tends to indicate.", "الجمل الوصلية المختصرة: people working across cultures…", "المبني للمجهول مع modals: Experiments should not be punished.", "روابط العرض: Firstly, turning to, to sum up.", "الأمر المهذب في الأزمات: Please remain calm and follow…", "أسئلة التوجيه: What have you tried so far?", "لغة التقييم: This study is limited by its small sample.", "الشرط في التصميم: If users fail here, the design must change.", "modals الالتزام الأخلاقي: Companies ought to disclose…", "تراكيب التغذية الراجعة: One strength is…; one area to develop…"],
            pronunciationAR: ["تنغيم التفاوض الهادئ: وقفات قبل الأرقام والشروط.", "نبر كلمات القيادة: inFLUence, conSISTency, inTEGrity.", "وضوح المصطلحات: dashboard, pattern, intuition.", "إيقاع الشرح الثقافي دون إبطاء مفرط.", "نبر INnovation, protoTYPE, exPERiment.", "وقفات العرض المؤثرة قبل النقاط الرئيسة.", "صوت ثابت وواضح في إعلانات الأزمة دون صراخ.", "تنغيم الإرشاد المشجع: أسئلة مفتوحة بصوت صاعد لطيف.", "نبر eVALuate, METHodology, reLIability.", "إيقاع عرض التصميم: مشكلة، حل، اختبار، نتيجة.", "نبر ETHics, reSPONsibility, transPARENcy.", "تنغيم النقد البناء: حازم في المحتوى، لطيف في الصوت."],
            writingAR: ["اكتب سيناريو تفاوض على راتب أو عقد مع بدائلك.", "اكتب مقالًا عن قائد أثّر فيك وصفاته بالأمثلة.", "اكتب تحليلًا لقرار بالبيانات: ما أظهرته وما أخفته.", "اكتب دليلًا قصيرًا لزائر أجنبي عن آداب العمل في بلدك.", "اكتب مقترح ابتكار: مشكلة ونموذج أولي واختبار.", "اكتب نص عرض من دقيقتين بافتتاحية وثلاث نقاط وخاتمة.", "اكتب بيانًا قصيرًا لإدارة أزمة في شركتك.", "اكتب خطة إرشاد لزميل جديد في أول شهر.", "اكتب تقييمًا لمصدرين بحثيين حول موضوع واحد.", "اكتب وصف خدمة مقترحة ورحلة مستخدمها.", "اكتب مقالًا عن مسؤولية الشركات تجاه المجتمع.", "اكتب تغذية راجعة مكتوبة لزميل بأسلوب بناء."],
            listeningFocusAR: "متابعة اجتماعات وعروض مهنية واستخراج قرارات والتزامات.",
            readingFocusAR: "قراءة تقارير مهنية وتقييم حججها وبياناتها نقديًا.",
            speakingFocusAR: "تفاوض وعرض وقيادة نقاش مهني بمرونة ووضوح.",
            masteryAR: "إتقان B2+: إكمال ١٠ وحدات، ومتوسط دقة ٨٥٪، واختبار انتقال ٨٠٪، وعرض مهني مسجل من ٣ دقائق.",
            test: LevelTest(
                passageEN: "Skilled negotiators rarely win by talking more. They prepare alternatives, research the other side's interests, and ask questions that reveal hidden concerns. A supplier who refuses a lower price, for instance, may actually fear late payment; offering faster payment can unlock an agreement that pressure never could. Listening, in this sense, is not politeness. It is strategy.",
                questions: [
                    TestQuestion(questionEN: "What do skilled negotiators prepare?", optionsEN: ["Threats", "Alternatives", "Long speeches"], answerIndex: 1),
                    TestQuestion(questionEN: "What may a supplier really fear?", optionsEN: ["Lower prices", "Late payment", "Questions"], answerIndex: 1),
                    TestQuestion(questionEN: "What can unlock agreement?", optionsEN: ["Pressure", "Faster payment", "Silence"], answerIndex: 1),
                    TestQuestion(questionEN: "Listening is described as…", optionsEN: ["Politeness only", "Strategy", "Weakness"], answerIndex: 1),
                    TestQuestion(questionEN: "The main idea is…", optionsEN: ["Talk more to win", "Understand interests to agree", "Never concede"], answerIndex: 1),
                ],
                writingPromptAR: "اكتب تغذية راجعة مكتوبة لزميل بأسلوب بناء.",
                passScore: 0.8)),
        .c1: LevelSyllabus(
            canDosAR: ["أستطيع تحليل أخلاقيات الخوارزميات والمساءلة عنها.", "أستطيع شرح المرونة الاقتصادية وسياساتها.", "أستطيع مناقشة عدم اليقين العلمي بصدق ودقة.", "أستطيع تحليل آليات الإقناع في الخطاب العام.", "أستطيع شرح علم الذاكرة وبناء الإتقان.", "أستطيع مناقشة الصحة العامة وبناء الثقة المجتمعية.", "أستطيع مناقشة اللغة والهوية والانتماء.", "أستطيع تحليل اقتصاد الانتباه وتصميم المنصات.", "أستطيع تقييم قابلية تكرار الدراسات العلمية.", "أستطيع مناقشة المساحات الخضراء الحضرية وعدالتها.", "أستطيع مناقشة العدالة والرحمة في القانون والمجتمع.", "أستطيع تحليل الذاكرة الرقمية وحق النسيان."],
            grammarAR: ["التراكيب الاسمية الكثيفة في الكتابة الأكاديمية.", "الحذر والاحتمال: is likely to, may well, tends to.", "الجمل الشرطية الضمنية: Without reform, costs would rise.", "التوكيد والقلب: Rarely does evidence speak for itself.", "المصادر والتراكيب الوصفية المتقدمة: the ability to retrieve…", "المبني للمجهول الأكاديمي مع by وwith بدقة.", "روابط الحجاج الدقيقة: albeit, nonetheless, insofar as.", "الأسماء المجردة المعدودة وغير المعدودة بفروقها.", "الكلام المنقول الأكاديمي: The authors argue that…", "المقارنة المعقدة والتناسب: the greener the district, the…", "modals الماضي للاستنتاج والندم: should have disclosed.", "حروف جر أكاديمية: in light of, with regard to, in terms of."],
            pronunciationAR: ["نبر المصطلحات الأكاديمية: ALgorithm, accountaBILity.", "إيقاع الجمل الكثيفة ووقفات المعنى الدقيقة.", "وضوح كلمات الحذر: likely, probably, roughly, precisely.", "تنغيم الخطاب المقنع دون مبالغة مسرحية.", "نبر reTRIEval, rePETition, conSOLidate.", "نطق مصطلحات الصحة: vaccine, diagnostics, immunity.", "إيقاع النقاش الفلسفي: وقفات قبل المفاهيم المفتاحية.", "نبر atTENtion, enGAGEment, ALgorithmic.", "وضوح أسماء المنهجيات: replication, sample, bias.", "تنغيم الوصف الحضري: من العام إلى التفصيل.", "نبر JUStice, MERCy, proPORtionality.", "إيقاع الخلاصة الأكاديمية الهادئة والحاسمة."],
            writingAR: ["اكتب مقالًا أكاديميًا (٢٥٠ كلمة) عن مساءلة الخوارزميات.", "اكتب تحليلًا لمرونة اقتصاد بلدك أمام صدمة.", "اكتب مقالًا عن التواصل الصادق لعدم اليقين العلمي.", "اكتب تحليلًا لخطاب مقنع: المصداقية والعاطفة والمنطق.", "اكتب خطة مذاكرة قائمة على علم الذاكرة لمادة صعبة.", "اكتب مقالًا عن بناء الثقة في حملة صحة عامة.", "اكتب مقالًا عن علاقتك بلغتك وهويتك.", "اكتب تحليلًا لتصميم منصة تستحوذ على انتباهك.", "اكتب تقييمًا نقديًا لدراسة علمية قرأتها.", "اكتب مقترحًا لمساحة خضراء عادلة في حيّك.", "اكتب مقالًا حجاجيًا عن العدالة والرحمة.", "اكتب مقالًا عن حق النسيان في العصر الرقمي."],
            listeningFocusAR: "فهم محاضرات أكاديمية ونقاشات معقدة واستنتاج المواقف الضمنية.",
            readingFocusAR: "قراءة نصوص أكاديمية وصحفية معقدة وتقييم حججها.",
            speakingFocusAR: "تحليل قضايا معقدة بدقة ومفردات غنية ورد على الاعتراضات.",
            masteryAR: "إتقان C1: إكمال ١٠ وحدات، ومتوسط دقة ٨٥٪، واختبار انتقال ٨٠٪، ومقال أكاديمي ٣٠٠ كلمة.",
            test: LevelTest(
                passageEN: "Algorithms that decide who receives a loan or a job interview are often defended as neutral because they treat everyone by the same formula. Yet a formula trained on yesterday's decisions can quietly reproduce yesterday's discrimination. Neutrality of procedure, in other words, does not guarantee fairness of outcome. Accountability therefore requires auditing results, not merely inspecting intentions.",
                questions: [
                    TestQuestion(questionEN: "How are algorithms defended?", optionsEN: ["As creative", "As neutral", "As cheap"], answerIndex: 1),
                    TestQuestion(questionEN: "What can training data reproduce?", optionsEN: ["Fairness", "Discrimination", "Neutrality"], answerIndex: 1),
                    TestQuestion(questionEN: "Procedure neutrality does not guarantee…", optionsEN: ["Speed", "Fair outcomes", "Formulas"], answerIndex: 1),
                    TestQuestion(questionEN: "Accountability requires auditing…", optionsEN: ["Intentions", "Results", "Prices"], answerIndex: 1),
                    TestQuestion(questionEN: "The author's stance is…", optionsEN: ["Critical of blind trust", "Against all technology", "Indifferent"], answerIndex: 0),
                ],
                writingPromptAR: "اكتب مقالًا عن حق النسيان في العصر الرقمي.",
                passScore: 0.8)),
        .c2: LevelSyllabus(
            canDosAR: ["أستطيع تحليل الدقة الدبلوماسية وإشاراتها الضمنية.", "أستطيع مناقشة فلسفة اللغة وتصنيفاتها للعالم.", "أستطيع تحليل دور الفن كذاكرة وضمير للمجتمع.", "أستطيع شرح الأنظمة المعقدة وآثارها المتسلسلة.", "أستطيع تحليل البلاغة وعلاقتها بالسلطة.", "أستطيع نقد تنبؤات مستقبل العمل بعمق.", "أستطيع تحليل السخرية والفكاهة ووظائفهما الاجتماعية.", "أستطيع مناقشة حدود الترجمة وما لا يُترجم.", "أستطيع مناقشة الجمال والذوق ومعاييرهما.", "أستطيع تحليل الصمت كأداة قوة في الخطاب.", "أستطيع مناقشة الزمن والذاكرة وتشكيل الهوية.", "أستطيع صياغة رؤية لما ندين به للمستقبل."],
            grammarAR: ["التراكيب البلاغية: التوازي والتكرار والقلب الأسلوبي.", "الأسماء المجردة والاستعارة المفاهيمية في الحجاج.", "الجمل الاعتراضية والشرطات لضبط الإيقاع والمعنى.", "الشرط الافتراضي المعقد والاحتمالات المتداخلة.", "أسئلة بلاغية وتراكيب توكيد متقدمة.", "زمن المستقبل التام والمستمر في التنبؤ الدقيق.", "السخرية لغويًا: قول عكس المقصود بعلامات سياقية.", "تراكيب المقارنة الثقافية الدقيقة: untranslatable nuances.", "صفات التقييم الجمالي الدقيقة: sublime, mundane, exquisite.", "الحذف الأسلوبي ellipsis لإحداث أثر بلاغي.", "أزمنة الذاكرة: past perfect continuous للسرد العميق.", "لغة الالتزام الأخلاقي: we owe it to future generations to…"],
            pronunciationAR: ["إيقاع الخطاب الدبلوماسي: وقفات محسوبة قبل الكلمات المفتاحية.", "تنغيم التأمل الفلسفي دون إبطاء مُمل.", "وضوح المصطلحات الجمالية: mural, satire, conscience.", "إيقاع الشرح المعقد: من المبدأ إلى المثال إلى الأثر.", "تنغيم البلاغة: تصاعد محسوب نحو الذروة.", "نبر التنبؤات: oscILLate, utopian, obsolescence.", "توقيت الفكاهة: وقفة قصيرة قبل كلمة المفاجأة.", "نطق كلمات أجنبية الأصل باحترام لأصلها.", "إيقاع الوصف الجمالي: صور متتابعة بنبر متنوع.", "الصمت المقصود في الإلقاء كأداة معنى.", "تنغيم الحنين والتأمل في سرد الذكريات.", "خاتمة مؤثرة: إبطاء تدريجي ووضوح كامل."],
            writingAR: ["اكتب تحليلًا لبيان دبلوماسي وإشاراته الضمنية.", "اكتب مقالًا فلسفيًا عن كيف تصنع اللغة عالمنا.", "اكتب نقدًا لعمل فني بوصفه ذاكرة مجتمع.", "اكتب تحليلًا لنظام معقد وآثار تدخل صغير فيه.", "اكتب تحليلًا بلاغيًا لخطاب سياسي أو إعلاني.", "اكتب مقالًا نقديًا عن تنبؤات مستقبل العمل.", "اكتب مقالًا عن السخرية كسلاح اجتماعي وحدودها.", "اكتب عن كلمة من لغتك يصعب ترجمتها ولماذا.", "اكتب مقالًا عن معايير الجمال بين الذوق والقاعدة.", "اكتب مقالًا عن قوة الصمت في التفاوض والقيادة.", "اكتب نصًا تأمليًا عن ذاكرة شكلت هويتك.", "اكتب خطابًا قصيرًا لجيل المستقبل عما ندين به له."],
            listeningFocusAR: "فهم فروق دقيقة ونبرات ضمنية وسخرية في كلام سريع معقد.",
            readingFocusAR: "قراءة نصوص أدبية وأكاديمية كثيفة وتذوق أسلوبها.",
            speakingFocusAR: "تعبير دقيق وبلاغي بطلاقة شبه كاملة وتكييف الأسلوب للسياق.",
            masteryAR: "إتقان C2: إكمال ١٠ وحدات، ومتوسط دقة ٩٠٪، واختبار انتقال ٨٥٪، ونص حجاجي أو خطاب من ٤٠٠ كلمة.",
            test: LevelTest(
                passageEN: "Diplomatic language is engineered for nuance. A statement that sounds bland to the public may contain precise signals about red lines, concessions, and timing, legible only to those who know the code. To call such language dishonest is to miss its function: it allows opponents to retreat without humiliation and agreements to survive their own announcement. Ambiguity, carefully measured, can be a form of precision.",
                questions: [
                    TestQuestion(questionEN: "Diplomatic language is engineered for…", optionsEN: ["Speed", "Nuance", "Humour"], answerIndex: 1),
                    TestQuestion(questionEN: "Bland statements may contain…", optionsEN: ["Jokes", "Precise signals", "Errors"], answerIndex: 1),
                    TestQuestion(questionEN: "Ambiguity allows opponents to…", optionsEN: ["Win", "Retreat without humiliation", "Delay forever"], answerIndex: 1),
                    TestQuestion(questionEN: "Calling it dishonest misses…", optionsEN: ["Its function", "Its grammar", "Its cost"], answerIndex: 0),
                    TestQuestion(questionEN: "Measured ambiguity can be…", optionsEN: ["Weakness", "A form of precision", "Confusion"], answerIndex: 1),
                ],
                writingPromptAR: "اكتب خطابًا قصيرًا لجيل المستقبل عما ندين به له.",
                passScore: 0.85)),
    ]
}
