# مزامنة التقدم اليدوية JSON — صيغة v4 (لغتان منفصلتان)

المزامنة بين تطبيق iPhone والموقع يدوية بملف JSON: تصدير من أحدهما
واستيراد في الآخر. الاستيراد **يدمج ولا يمسح الأفضل** ولا يخفّض المستوى.

## ما يصدّره التطبيق (v4)

```json
{
  "app": "ReadToSpeakAI",
  "version": 4,
  "appVersion": "1.4.0",
  "exportedAt": "2027-01-01T10:00:00Z",
  "currentLevel": "B1",
  "totalUnits": 84,
  "selectedLanguage": "en",
  "totalUnitsByLanguage": {"en": 84, "es": 48},
  "languages": {
    "en": {"currentLevel": "B1", "totalUnits": 84, "units": {},
           "personalWords": [], "recognitionLocale": "en-US",
           "voiceLocale": "en-GB"},
    "es": {"currentLevel": "A1", "totalUnits": 48, "units": {},
           "personalWords": [], "recognitionLocale": "es-ES",
           "voiceLocale": "es-MX"}
  },
  "units": {
    "a2-1": {
      "completedSteps": [0, 1, 2, 3, 4, 5],
      "bestAccuracy": 0.92,
      "lastAccuracy": 0.88,
      "bestFluency": 0.85,
      "attempts": 3,
      "lastStudied": "2026-12-30T09:00:00Z"
    }
  },
  "knownWords": ["habit"],
  "wordErrors": { "energy": 2 },
  "drillAttempts": { "mp1": 4 },
  "streakDays": ["2026-12-30"],
  "vocabMastery": { "habit": 3 },
  "reviewDue": { "habit": "2027-01-07" },
  "writingAnswers": { "a2-1": "My morning starts..." },
  "speakAnswers": { "a2-1": { "What time do you usually wake up?": "At six." } },
  "assessments": {
    "A2": { "score": 0.81, "readingAccuracy": 0.9,
            "comprehensionScore": 0.8, "date": "2027-01-01T10:00:00Z",
            "recommendationAR": "..." }
  },
  "recognitionLocale": "en-US",
  "voiceLocale": "en-GB",
  "personalWords": [
    {
      "word": "resilient",
      "meaningAR": "صامد، قادر على التعافي",
      "ipa": "/rɪˈzɪliənt/",
      "partOfSpeechAR": "صفة",
      "exampleEN": "A resilient city recovers quickly.",
      "exampleAR": "المدينة الصامدة تتعافى بسرعة.",
      "synonyms": ["tough", "adaptable"],
      "antonyms": ["fragile"],
      "forms": ["resilience", "resiliently"],
      "formsAreSuggested": false,
      "audioURL": "",
      "note": "",
      "status": "learning",
      "source": "ذكاء اصطناعي عبر خادم موقعك، حسب سياق الجملة",
      "pendingMeaning": false,
      "level": "B2",
      "contexts": [
        {"sentenceEN": "Cities are resilient.", "sentenceAR": "المدن صامدة.",
         "unitID": "b2-1", "unitTitle": "المناخ — Climate", "level": "B2",
         "date": "2027-01-01T10:00:00Z"}
      ],
      "createdAt": "2027-01-01T10:00:00Z",
      "updatedAt": "2027-01-01T10:00:00Z",
      "reviewStage": 2,
      "reviewDue": "2027-01-04",
      "reviewCount": 2,
      "correctCount": 1
    }
  ]
}
```

- `completedSteps`: خطوات الوحدة الست `0...5`
  (Listen, Shadow, Read aloud, Vocabulary, Speak, Review).
- الدقات `0...1`. وحدة مكتملة = 6 خطوات، ومتقنة = مكتملة وأفضل دقة ≥ 0.85.
- معرّفات الوحدات ثابتة: `a2-1...a2-12`, `b1-1...`, `b1plus-...`,
  `b2-...`, `b2plus-...`, `c1-...`, `c2-1...c2-12` (84 وحدة).
  معرّفات v1.0 (`*-1...*-6`) لم تتغير حتى لا يضيع تقدم قديم.
- `vocabMastery`: إتقان الكلمة `1...5`، و`reviewDue` موعد مراجعتها
  المتباعدة (`yyyy-MM-dd`) بفترات 1، 3، 7، 14، 30 يومًا.
- **v4 — فصل اللغتين**: `selectedLanguage` (`en`/`es`) وقسما
  `languages.en` و`languages.es`، كل قسم بنفس حقول التقدم كاملة
  (مستوى/وحدات/كلمات معروفة/أخطاء/تمارين/سلسلة/إتقان/مراجعة/
  كتابة/محادثة/اختبارات/لهجتا تعرف ونطق/`personalWords`) منفصلًا
  عن الآخر دون خلط. الحقول العلوية مرآة للإنجليزية للتوافق الرجعي،
  و`personalWords` العلوية تجمع كلمات اللغتين وكل كلمة وسياق موسوم
  بـ`language` (`en`/`es`)؛ نفس اللفظ بلغتين كلمتان منفصلتان.
  معرّفات وحدات الإسبانية `es-a1-1...es-c2-8` (48 وحدة).
- `personalWords`: قاعدة «كلماتي». `status` إحدى
  `new`/`learning`/`known`، و`reviewStage` من 0 إلى 5، و`contexts`
  كل جملة ظهرت فيها الكلمة بدرسها ومستواها وتاريخها. الكلمة الواحدة
  تظهر مرة واحدة مهما تعددت سياقاتها. تصدير الكلمات وحدها من شاشة
  «كلماتي» يستخدم الحقول نفسها داخل `{app, version, personalWords}`.

## ما يقبله الاستيراد (متسامح عمدًا)

حتى لا يكسر اختلاف صيغة الموقع الاستيراد كاملًا كما في v1.0، يقبل التطبيق:

- صيغ **v1 وv2 وv3** القديمة كاملة: بلا أقسام لغات تُقرأ كلها
  كإنجليزية، وتبدأ الإسبانية فارغة A1 بلهجة es-ES، فلا يضيع أي
  تقدم أو كلمات إنجليزية قديمة. كلمات موسومة `language: "es"` في
  ملف بلا أقسام تذهب لقسم الإسبانية، وغير الموسومة للإنجليزية.
- ملف **كلمات فقط**: `{personalWords: [...]}` أو مصفوفة عارية
  `[{word, meaning}, ...]` أو قاموس `{"habit": "عادة"}` أو
  `my_words`/`word_bank` بمفاتيح snake_case وحالة نصية.
- مفاتيح `snake_case`: `current_level`, `completed_steps`, `best_accuracy`,
  `known_words`, `word_errors`, `streak_days`, `last_studied`... إلخ.
- الدقة كنسبة `0...100` أو نص `"88%"` (تُحوَّل إلى `0...1`).
- التواريخ ISO8601، أو `yyyy-MM-dd`، أو epoch بالثواني/المللي ثانية.
- تغليف الكل داخل `{"progress": {...}}` أو `data` أو `export`.
- حقول زائدة مجهولة (تُتجاهل) وحقول ناقصة (افتراضية).
- خطوات خارج `0...5` تُصفّى، والمكرر يُدمج.

## قواعد الدمج

- خطوات الوحدة: اتحاد المجموعتين. أفضل دقة/طلاقة: الأعلى. المحاولات: الأعلى.
- آخر دقة: من الأحدث `lastStudied`.
- الكلمات المعروفة وأيام الدراسة: اتحاد. أخطاء الكلمات والتمارين والإتقان: الأعلى.
- الكتابة وإجابات المحادثة: تُملأ الفارغة فقط، لا تُستبدل كتابة موجودة.
- نتائج الاختبارات: الأحدث تاريخًا لكل مستوى.
- `currentLevel`: يُرفع فقط ولا يُخفَّض أبدًا بسبب ملف أقدم، وداخل
  لغته فقط؛ مستوى الإسبانية لا يمس الإنجليزية والعكس. لهجة التعرف
  المستوردة تُعتمد فقط إن حمل القسم وحدات مدروسة حتى لا يمحو قسم
  فارغ لهجتك الحالية. الدمج كله داخل كل لغة على حدة.
- الكلمات الشخصية: دمج بمفتاح `language:normalized` (حروف صغيرة
  بلا ترقيم، مع بقاء á é í ó ú ñ ü مميزة: año ≠ ano)
  فلا تكرار؛ السياقات تتحد، والحالة ومرحلة المراجعة تتقدمان ولا
  تتراجعان، والحقول الفارغة تُملأ من النسخة الأخرى، ولا تُحذف كلمة.

## للموقع

ليتوافق الموقع تمامًا: اقرأ الحقول أعلاه عند الاستيراد، وصدّر بنفس
الأسماء (`camelCase`) والدقات `0...1` والتواريخ ISO8601. أي صيغة من
قائمة «ما يقبله الاستيراد» ستعمل أيضًا، لكن الصيغة القياسية أعلاه هي
الأضمن في الاتجاهين.
