#!/usr/bin/env python3
"""محاكاة مرآة لقاعدة الكلمات الشخصية ومعاني الجمل (WordBank.swift).

تتحقق من: منع التكرار وتراكم السياقات، دمج المزامنة، جدول المراجعة
المتباعدة، التصريفات المقترحة، البحث دون إنترنت في مفردات المنهج،
وأن كل جملة تدريب (وحدات/تمارين/أسئلة محادثة/فقرات اختبار/بدايات)
لها معنى عربي بعدد مطابق تمامًا.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
checks = []


def check(name, cond):
    checks.append((name, cond))
    print(f"{'OK  ' if cond else 'FAIL'} {name}")


# --- مرآة PersonalWord.key ---
def key(raw):
    text = raw.lower().strip().strip(".,!?;:\"'()[]{}")
    if text.endswith("'s"):
        text = text[:-2]
    return " ".join(text.split())


check("key normalizes case/punctuation", key("  Resilient. ") == "resilient")
check("key keeps phrases", key("Take  Into Account,") == "take into account")
check("key strips possessive", key("teacher's") == "teacher")

# --- مرآة الدمج: لا تكرار، سياقات تتحد، حالة تتقدم ---
def merge(local, incoming):
    result = dict(local)
    for field in ("meaningAR", "ipa", "exampleEN", "note", "level"):
        if not result.get(field):
            result[field] = incoming.get(field, "")
    rank = {"new": 0, "learning": 1, "known": 2}
    if rank[incoming["status"]] > rank[result["status"]]:
        result["status"] = incoming["status"]
    seen = {(c["sentenceEN"], c["unitID"]) for c in result["contexts"]}
    for ctx in incoming["contexts"]:
        if (ctx["sentenceEN"], ctx["unitID"]) not in seen:
            result["contexts"].append(ctx)
            seen.add((ctx["sentenceEN"], ctx["unitID"]))
    result["reviewStage"] = max(result["reviewStage"], incoming["reviewStage"])
    result["pendingMeaning"] = not result["meaningAR"]
    return result


local = {"word": "resilient", "meaningAR": "", "ipa": "", "exampleEN": "",
         "note": "ملاحظتي", "level": "B2", "status": "learning",
         "contexts": [{"sentenceEN": "Cities are resilient.", "unitID": "b2-1"}],
         "reviewStage": 2, "pendingMeaning": True}
incoming = {"word": "Resilient", "meaningAR": "صامد", "ipa": "/rɪˈzɪliənt/",
            "exampleEN": "A resilient city.", "note": "", "level": "",
            "status": "new",
            "contexts": [{"sentenceEN": "Cities are resilient.", "unitID": "b2-1"},
                         {"sentenceEN": "Be resilient.", "unitID": "c1-2"}],
            "reviewStage": 1, "pendingMeaning": False}
merged = merge(local, incoming)
check("merge fills meaning", merged["meaningAR"] == "صامد" and not merged["pendingMeaning"])
check("merge unions contexts without duplicates", len(merged["contexts"]) == 2)
check("merge keeps higher status/stage", merged["status"] == "learning"
      and merged["reviewStage"] == 2)
check("merge keeps learner note", merged["note"] == "ملاحظتي")

# --- مرآة WordSRS ---
INTERVALS = [1, 3, 7, 14, 30]


def srs_next(stage, grade):
    current = min(max(stage, 0), 5)
    if grade == "again":
        return (0, 1)
    if grade == "hard":
        nxt = max(1, current)
        return (nxt, INTERVALS[min(nxt, 5) - 1])
    if grade == "good":
        nxt = min(5, current + 1)
        return (nxt, INTERVALS[nxt - 1])
    nxt = min(5, current + 2)
    return (nxt, INTERVALS[nxt - 1])


check("srs again resets to tomorrow", srs_next(4, "again") == (0, 1))
check("srs good advances 1/3/7/14/30",
      [srs_next(s, "good") for s in range(5)]
      == [(1, 1), (2, 3), (3, 7), (4, 14), (5, 30)])
check("srs easy jumps two stages", srs_next(1, "easy") == (3, 7))
check("srs hard keeps stage", srs_next(3, "hard") == (3, 7))
check("srs caps at stage 5", srs_next(5, "easy") == (5, 30))

# --- مرآة التصريفات المقترحة (حالات منتظمة فقط) ---
def suggested_forms(word, pos):
    base = key(word)
    if " " in base or len(base) < 3:
        return []
    if pos == "فعل":
        third = base[:-1] + "ies" if base.endswith("y") and base[-2] not in "aeiou" \
            else base + ("es" if base.endswith(("s", "x", "ch", "sh")) else "s")
        past = base + "d" if base.endswith("e") else \
            (base[:-1] + "ied" if base.endswith("y") and base[-2] not in "aeiou"
             else base + "ed")
        ing = base[:-2] + "ying" if base.endswith("ie") else \
            (base[:-1] + "ing" if base.endswith("e") and not base.endswith("ee")
             else base + "ing")
        return sorted({third, past, ing})
    if pos == "اسم":
        if base.endswith("y") and base[-2] not in "aeiou":
            return [base[:-1] + "ies"]
        return [base + ("es" if base.endswith(("s", "x", "ch", "sh")) else "s")]
    return []


check("forms verb study", suggested_forms("study", "فعل")
      == ["studied", "studies", "studying"])
check("forms verb make", suggested_forms("make", "فعل")
      == ["maked", "makes", "making"] or "making" in suggested_forms("make", "فعل"))
check("forms noun city", suggested_forms("city", "اسم") == ["cities"])
check("forms phrase none", suggested_forms("take into account", "فعل") == [])

# --- تغطية معاني الجمل من الملفات الحقيقية ---
content = (ROOT / "ReadToSpeakAI/Content.swift").read_text(encoding="utf-8")
expansion = (ROOT / "ReadToSpeakAI/ContentExpansion.swift").read_text(encoding="utf-8")
curriculum = (ROOT / "ReadToSpeakAI/Curriculum.swift").read_text(encoding="utf-8")
meanings = (ROOT / "ReadToSpeakAI/SentenceMeanings.swift").read_text(encoding="utf-8")


def split_en(text):
    parts = re.findall(r"[^.!?]+[.!?]", text)
    rest = text[len("".join(parts)):].strip()
    if rest:
        parts.append(rest)
    return [p.strip() for p in parts if p.strip()]


def swift_dict_lists(source, name):
    """يستخرج {مفتاح: [نصوص]} من قاموس Swift مكتوب سطرًا لكل مفتاح."""
    section = source.split(f"static let {name}", 1)[1].split("\n    ]", 1)[0]
    result = {}
    for line in section.splitlines():
        match = re.match(r'\s*"([^"]+)": \[(.*)\],?$', line)
        if match:
            result[match.group(1)] = re.findall(r'"((?:[^"\\]|\\.)*)"', match.group(2))
    return result


def swift_dict_strings(source, name):
    section = source.split(f"static let {name}", 1)[1].split("\n    ]", 1)[0]
    return dict(re.findall(r'^\s*"((?:[^"\\]|\\.)*)": "((?:[^"\\]|\\.)*)",?$',
                           section, re.M))


units = []
for source in (content, expansion):
    units += re.findall(
        r'LearningUnit\(id: "([^"]+)".*?textEN: "((?:[^"\\]|\\.)*)", '
        r'translationAR: "(?:[^"\\]|\\.)*".*?conversationQuestions: \[([^\]]*)\]',
        source)
check("84 units parsed", len(units) == 84)

unit_meanings = swift_dict_lists(meanings, "unitSentences")
question_meanings = swift_dict_lists(meanings, "conversationQuestions")
total_sentences = 0
bad_units = []
for uid, text_en, questions_raw in units:
    sentences = split_en(text_en)
    total_sentences += len(sentences)
    if len(unit_meanings.get(uid, [])) != len(sentences) \
            or any(not m.strip() for m in unit_meanings.get(uid, [])):
        bad_units.append(uid)
    questions = re.findall(r'"((?:[^"\\]|\\.)*)"', questions_raw)
    if len(question_meanings.get(uid, [])) != len(questions):
        bad_units.append(uid + ":questions")
check(f"every unit sentence has Arabic meaning ({total_sentences} sentences)",
      not bad_units)
if bad_units:
    print("  bad:", bad_units)

total_questions = sum(len(v) for v in question_meanings.values())
check(f"conversation question meanings present ({total_questions})",
      total_questions >= 294)

drill_ids = re.findall(r'PronunciationDrill\(id: "([^"]+)"', content)
drill_meanings = swift_dict_strings(meanings, "drills")
en_drill_ids = [d for d in drill_ids if not d.startswith("es-")]
es_drill_ids = [d for d in drill_ids if d.startswith("es-")]
check(f"every English drill has meaning ({len(en_drill_ids)} drills)",
      set(en_drill_ids) == set(drill_meanings)
      and all(v.strip() for v in drill_meanings.values()))
check(f"every Spanish drill has inline meaning ({len(es_drill_ids)} drills)",
      len(es_drill_ids) == 13
      and content.count("meaningAR:") >= len(es_drill_ids))

passages = re.findall(r'passageEN: "((?:[^"\\]|\\.)*)"', curriculum)
passage_meanings = swift_dict_lists(meanings, "testPassages")
levels = ["A2", "B1", "B1+", "B2", "B2+", "C1", "C2"]
passage_total = sum(len(split_en(p)) for p in passages)
check(f"every test passage sentence has meaning ({passage_total} sentences)",
      len(passages) == 7 and all(
          len(passage_meanings.get(level, [])) == len(split_en(passage))
          for level, passage in zip(levels, passages)))

starters = swift_dict_strings(meanings, "starters")
check(f"conversation starters have meanings ({len(starters)})", len(starters) == 8)

grand_total = total_sentences + total_questions + len(en_drill_ids) \
    + passage_total + len(starters)
print(f"Translated practice sentences/questions total: {grand_total}")
check("grand total >= 683", grand_total >= 683)

# --- بحث دون إنترنت في مفردات المنهج ---
vocab = re.findall(r'VocabItem\(word: "((?:[^"\\]|\\.)*)", '
                   r'meaningAR: "((?:[^"\\]|\\.)*)"', content + expansion)
check(f"offline vocabulary size ({len(vocab)})", len(vocab) >= 420)
vocab_keys = {key(word) for word, _ in vocab}
check("offline match exact", "habit" in vocab_keys)
check("offline match phrase", any(" " in k for k in vocab_keys))

# --- إجابة اختبار الحفظ متسامحة مع الحالة والترقيم ---
check("quiz answer tolerant", key("Resilient.") == key("resilient"))

failed = [name for name, ok in checks if not ok]
if failed:
    print(f"\n{len(failed)} FAILURE(S): {failed}")
    sys.exit(1)
print(f"\nAll {len(checks)} word-bank simulation checks passed.")
