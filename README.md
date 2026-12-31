# Read to Speak AI — iOS

تطبيق iPhone أصلي (SwiftUI) لتعلم الإنجليزية بالقراءة والتحدث، بهوية كحلي وذهبي وفيروزي وعاجي، وواجهة عربية RTL مع نصوص إنجليزية LTR.

- **الإصدار:** 1.0 (بناء 1)
- **Bundle ID:** `com.ahmed.readtospeakai`
- **الحد الأدنى:** iOS 17
- **التبويبات:** اليوم / المسار / النطق / المحادثة / تقدمي

## المنهج والمحتوى

7 مستويات: **A2 → B1 → B1+ → B2 → B2+ → C1 → C2**، في كل مستوى 6 وحدات أصلية (المجموع **42 وحدة**).
كل وحدة ست خطوات: **Listen → Shadow → Read aloud → Active Vocabulary → Speak → Review**،
وتشمل نصًا إنجليزيًا أصليًا، وترجمة عربية، و5 كلمات نشطة بمعانيها وعباراتها، و3 أسئلة محادثة، ومهمة مراجعة.

## الإمكانات

- نطق صوتي `AVSpeechSynthesizer` بثلاث سرعات (بطيء للظل / طبيعي / سريع).
- تسجيل وتشغيل `AVAudioRecorder` / `AVAudioPlayer`.
- تحويل الكلام إلى نص `Speech` framework (en-US) بعد إذن المستخدم، مع تفضيل المعالجة على الجهاز متى توفرت.
- تحليل قراءة: كلمات ملونة (مطابقة/فاتت)، دقة مطابقة، طلاقة تقريبية، كلمات/دقيقة، وأخطاء متكررة محفوظة.
- تمارين نطق: minimal pairs وstress وconnected speech وintonation، مع تسجيل وتحليل.
- تقدم محلي محفوظ على الجهاز، وتصدير/استيراد JSON للمزامنة اليدوية مع الموقع (الاستيراد يدمج ولا يمسح الأفضل).

## حدّ المحادثة والتصحيح AI — بصدق

**لا يوجد أي مفتاح API داخل التطبيق، ولا يجب وضعه فيه**: أي مفتاح مضمّن في تطبيق موزّع يمكن استخراجه وإساءة استخدامه على حساب صاحبه.
المحادثة الذكية الحقيقية تحتاج خادمًا وسيطًا (خادم موقع Read to Speak AI) يحتفظ بالمفتاح ويتحقق من المستخدم ويحدّ من الاستخدام والتكلفة.

- التطبيق جاهز للربط: ضع عنوان خادمك HTTPS في تبويب «تقدمي»، فيرسل نص المحادثة فقط إليه. عقد الخادم في [`docs/AI-SERVER.md`](docs/AI-SERVER.md).
- عند غياب الخادم أو فشل الاتصال يعمل **مدرّب محلي شفاف** على الجهاز: تصحيحات قاعدية لأخطاء شائعة وأسئلة متابعة جاهزة. الواجهة تُعلن هذا الوضع صراحة، ولا يدّعي أنه ذكاء اصطناعي سحابي.
- دقة القراءة هي مطابقة كلمات من التعرف على الكلام، وليست حكمًا كاملًا على مخارج الحروف أو اللهجة.

## البناء

المشروع يُولَّد بـ [XcodeGen](https://github.com/yonaskolb/XcodeGen) من `project.yml` (مصدر الحقيقة للنسخة والبناء والـbundle).

```bash
brew install xcodegen
xcodegen generate
open ReadToSpeakAI.xcodeproj
```

### IPA غير موقّع عبر GitHub Actions

الـworkflow في `.github/workflows/build-unsigned-ipa.yml` يعمل على macOS عند الدفع إلى `main` أو يدويًا (`workflow_dispatch`) أو عند وسم `v*`:

1. يتحقق من المحتوى والملفات (`scripts/validate.py`).
2. يولّد المشروع ويبني Release دون توقيع.
3. يتحقق من الإصدار 1.0 والبناء 1 والـbundle والأيقونة داخل الحزمة.
4. يرفع artifact باسم `ReadToSpeakAI-v1.0-build1-unsigned` يحتوي `ReadToSpeakAI-v1.0-build1-unsigned.ipa`.
5. عند دفع وسم مثل `v1.0` يرفق الـIPA أيضًا بـGitHub Release.

الـIPA غير موقّع: يحتاج توقيعًا بحساب Apple ID الخاص بك (مثل AltStore/SideStore) قبل التثبيت، والتوقيع المجاني ينتهي عادة بعد نحو 7 أيام. **ثبّت فوق النسخة الحالية دون حذفها** حتى لا يضيع تقدمك المحلي.

## النشر على GitHub (يدويًا)

```bash
cd read-to-speak-ai-ios
git init
git add .
git commit -m "Read to Speak AI iOS v1.0 build 1"
git branch -M main
git remote add origin https://github.com/<حسابك>/read-to-speak-ai-ios.git
git push -u origin main
# اختياري: إصدار مع IPA مرفق
git tag v1.0 && git push origin v1.0
```

ثم من تبويب **Actions** تابع بناء «Build unsigned IPA» ونزّل الـartifact.

## التحقق المحلي

```bash
python3 scripts/validate.py
```

يفحص: عدد الوحدات (42 = 7×6)، اكتمال حقول كل وحدة، غياب الأسرار/المفاتيح، سلامة JSON/plist، توازن أقواس Swift تقريبيًا، ووجود ملفات المشروع والأيقونة والـworkflow.
لا يوجد مترجم Swift على بيئة التطوير الحالية، فالبناء الحقيقي واختبار الجهاز يحدثان على macOS runner وعلى آيفونك.

## بنية المشروع

```
project.yml                  # XcodeGen: النسخة/البناء/bundle/الأذونات
ReadToSpeakAI/
  ReadToSpeakAIApp.swift     # نقطة البداية
  Models.swift               # المستويات والوحدات والتقدم والتحليل
  Content.swift              # 42 وحدة أصلية + تمارين النطق
  Services.swift             # TTS + تسجيل + تعرف على الكلام + تحليل + طبقة AI
  Store.swift                # تقدم محلي + تصدير/استيراد JSON
  Theme.swift                # الهوية والمكونات
  Views.swift                # اليوم / المسار / تقدمي
  UnitView.swift             # خطوات الوحدة الست
  PracticeViews.swift        # النطق / المحادثة
  Assets.xcassets/           # الأيقونة واللون
  PrivacyInfo.xcprivacy
.github/workflows/build-unsigned-ipa.yml
scripts/validate.py
docs/AI-SERVER.md
```
