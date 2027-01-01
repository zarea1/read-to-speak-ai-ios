#!/usr/bin/env python3
"""محاكاة مرآة لفك ترميز المزامنة المتسامح ودمجها (SyncCoding.swift + Store.swift).

تتحقق أن ملفات v1 القديمة وصيغ الموقع المختلفة (snake_case، دقة ٠–١٠٠،
تواريخ epoch، تغليف داخل progress) تُقرأ وتُدمج دون مسح الأفضل
ودون تخفيض المستوى.
"""
import json
import sys
from datetime import datetime, timezone

LEVELS = ["A2", "B1", "B1+", "B2", "B2+", "C1", "C2"]


def pick(obj, keys):
    for key in keys:
        if key in obj:
            return obj[key]
    return None


def norm_score(value):
    if value is None:
        return 0.0
    value = float(str(value).replace("%", ""))
    return min(1.0, max(0.0, value / 100 if value > 1 else value))


def parse_date(value):
    if value is None:
        return None
    if isinstance(value, (int, float)):
        return datetime.fromtimestamp(value / 1000 if value > 10_000_000_000 else value,
                                      tz=timezone.utc)
    for fmt in ("%Y-%m-%dT%H:%M:%SZ", "%Y-%m-%d"):
        try:
            return datetime.strptime(value, fmt).replace(tzinfo=timezone.utc)
        except ValueError:
            continue
    return None


def parse_unit(obj):
    steps = pick(obj, ["completedSteps", "completed_steps", "steps"]) or []
    return {
        "completedSteps": sorted({int(s) for s in steps if 0 <= int(s) <= 5}),
        "bestAccuracy": norm_score(pick(obj, ["bestAccuracy", "best_accuracy", "best"])),
        "lastAccuracy": norm_score(pick(obj, ["lastAccuracy", "last_accuracy", "last"])),
        "bestFluency": norm_score(pick(obj, ["bestFluency", "best_fluency"])),
        "attempts": max(0, int(pick(obj, ["attempts", "tries"]) or 0)),
        "lastStudied": parse_date(pick(obj, ["lastStudied", "last_studied", "updatedAt"])),
    }


def parse_personal_words(obj):
    raw = pick(obj, ["personalWords", "personal_words", "myWords",
                     "my_words", "wordBank", "word_bank", "words"])
    if raw is None:
        return []
    if isinstance(raw, dict):
        items = [(word, value) for word, value in raw.items()]
    else:
        items = [(None, value) for value in raw]
    words = []
    for fallback, value in items:
        if isinstance(value, str):
            words.append({"word": fallback, "meaningAR": value, "contexts": []})
            continue
        contexts = value.get("contexts") or []
        if not contexts and (value.get("sentence") or value.get("context_sentence")):
            contexts = [{"sentenceEN": value.get("sentence")
                         or value.get("context_sentence"),
                         "unitID": value.get("unit_id", "")}]
        words.append({
            "word": value.get("word") or value.get("term") or fallback,
            "meaningAR": (value.get("meaningAR") or value.get("meaning_ar")
                          or value.get("arabic") or value.get("meaning") or ""),
            "status": value.get("status", "new"),
            "contexts": [{"sentenceEN": c.get("sentenceEN") or c.get("sentence", ""),
                          "unitID": c.get("unitID") or c.get("unit_id", "")}
                         for c in contexts],
            "reviewStage": int(value.get("reviewStage")
                               or value.get("review_stage") or 0),
        })
    return [w for w in words if w["word"]]


def merge_words(local_words, incoming_words):
    by_key = {w["word"].lower().strip(".,!?"): dict(w) for w in local_words}
    for word in incoming_words:
        k = word["word"].lower().strip(".,!?")
        if k not in by_key:
            by_key[k] = word
            continue
        cur = by_key[k]
        if not cur["meaningAR"]:
            cur["meaningAR"] = word["meaningAR"]
        seen = {(c["sentenceEN"], c["unitID"]) for c in cur["contexts"]}
        for ctx in word["contexts"]:
            if (ctx["sentenceEN"], ctx["unitID"]) not in seen:
                cur["contexts"].append(ctx)
        cur["reviewStage"] = max(cur["reviewStage"], word["reviewStage"])
    return list(by_key.values())


def parse_export(data):
    root = json.loads(data)
    if isinstance(root, list):  # ملف كلمات فقط كمصفوفة عارية
        root = {"app": "ReadToSpeakAI", "personalWords": root}
    obj = root
    wrapped = pick(obj, ["progress", "data", "export"])
    if isinstance(wrapped, dict) and "units" not in obj and "unitProgress" not in obj:
        obj = wrapped
    units_obj = pick(obj, ["units", "unitProgress", "unit_progress"]) or {}
    return {
        "app": pick(obj, ["app", "application"]) or "ReadToSpeakAI",
        "version": int(pick(obj, ["version", "schemaVersion", "schema_version"]) or 1),
        "currentLevel": pick(obj, ["currentLevel", "current_level", "level"]) or "A2",
        "units": {k: parse_unit(v) for k, v in units_obj.items()},
        "knownWords": pick(obj, ["knownWords", "known_words", "masteredWords"]) or [],
        "wordErrors": pick(obj, ["wordErrors", "word_errors", "errors"]) or {},
        "streakDays": pick(obj, ["streakDays", "streak_days", "studyDays"]) or [],
        "personalWords": parse_personal_words(obj),
    }


def merge(local, incoming):
    merged = json.loads(json.dumps(local, default=str))
    for uid, prog in incoming["units"].items():
        cur = merged["units"].get(uid, {"completedSteps": [], "bestAccuracy": 0,
                                        "lastAccuracy": 0, "bestFluency": 0,
                                        "attempts": 0, "lastStudied": None})
        cur["completedSteps"] = sorted(set(cur["completedSteps"]) | set(prog["completedSteps"]))
        cur["bestAccuracy"] = max(cur["bestAccuracy"], prog["bestAccuracy"])
        cur["bestFluency"] = max(cur.get("bestFluency", 0), prog["bestFluency"])
        cur["attempts"] = max(cur["attempts"], prog["attempts"])
        merged["units"][uid] = cur
    merged["knownWords"] = sorted(set(merged["knownWords"]) | set(incoming["knownWords"]))
    for word, count in incoming["wordErrors"].items():
        merged["wordErrors"][word] = max(merged["wordErrors"].get(word, 0), count)
    merged["streakDays"] = sorted(set(merged["streakDays"]) | set(incoming["streakDays"]))
    merged["personalWords"] = merge_words(merged.get("personalWords", []),
                                          incoming.get("personalWords", []))
    if LEVELS.index(incoming["currentLevel"]) > LEVELS.index(merged["currentLevel"]):
        merged["currentLevel"] = incoming["currentLevel"]
    return merged


checks = []
def check(name, cond):
    checks.append((name, cond))
    print(f"{'OK  ' if cond else 'FAIL'} {name}")


# ١) ملف v1.0 القديم كما كان يُصدَّر
v1 = json.dumps({
    "app": "ReadToSpeakAI", "version": 1, "exportedAt": "2026-12-31T10:00:00Z",
    "currentLevel": "B1",
    "units": {"a2-1": {"completedSteps": [0, 1, 2, 3, 4, 5], "bestAccuracy": 0.92,
                       "lastAccuracy": 0.88, "attempts": 3,
                       "lastStudied": "2026-12-30T09:00:00Z"}},
    "knownWords": ["habit"], "wordErrors": {"energy": 2},
    "drillAttempts": {"mp1": 4}, "streakDays": ["2026-12-30"],
})
parsed = parse_export(v1)
check("v1 file parses", parsed["version"] == 1 and parsed["units"]["a2-1"]["bestAccuracy"] == 0.92)

# ٢) صيغة موقع: snake_case + دقة بالمئة + epoch + حقول زائدة
website = json.dumps({
    "current_level": "A2",
    "units": {"a2-1": {"completed_steps": [0, 1], "best_accuracy": 70,
                       "last_accuracy": "65%", "attempts": 1,
                       "last_studied": 1767225600, "extraField": True}},
    "known_words": ["simple"], "word_errors": {"energy": 5},
    "studyDays": ["2027-01-01"], "unknownTopLevel": {"x": 1},
})
parsed_web = parse_export(website)
check("website snake_case parses", parsed_web["units"]["a2-1"]["completedSteps"] == [0, 1])
check("percent accuracy normalized", parsed_web["units"]["a2-1"]["bestAccuracy"] == 0.70)
check("epoch date parsed", parsed_web["units"]["a2-1"]["lastStudied"] is not None)

# ٣) تغليف داخل progress
wrapped = json.dumps({"progress": {"currentLevel": "B2", "units": {}, "knownWords": ["x"]}})
check("wrapped progress unwraps", parse_export(wrapped)["currentLevel"] == "B2")

# ٤) دمج لا يمسح الأفضل ولا يخفّض المستوى
local = parse_export(v1)
merged = merge(local, parsed_web)
check("merge keeps best accuracy", merged["units"]["a2-1"]["bestAccuracy"] == 0.92)
check("merge unions steps", merged["units"]["a2-1"]["completedSteps"] == [0, 1, 2, 3, 4, 5])
check("merge does not downgrade level", merged["currentLevel"] == "B1")
check("merge unions known words", set(merged["knownWords"]) == {"habit", "simple"})
check("merge keeps max word errors", merged["wordErrors"]["energy"] == 5)
check("merge unions streak days", merged["streakDays"] == ["2026-12-30", "2027-01-01"])

# ٥) ملف ناقص الحقول لا يكسر الاستيراد
sparse = parse_export(json.dumps({"units": {"b1-1": {"bestAccuracy": 0.5}}}))
check("sparse file parses with defaults", sparse["units"]["b1-1"]["attempts"] == 0)

# ٦) خطوات خارج النطاق تُصفّى
weird = parse_export(json.dumps({"units": {"a2-1": {"completedSteps": [0, 7, -1, 3, 3]}}}))
check("out-of-range steps filtered", weird["units"]["a2-1"]["completedSteps"] == [0, 3])

# ٧) قاعدة الكلمات v3: صيغة التطبيق وصيغ الموقع وملف كلمات فقط
v3 = json.dumps({
    "app": "ReadToSpeakAI", "version": 3, "appVersion": "1.2.0",
    "currentLevel": "B2", "units": {}, "knownWords": [], "wordErrors": {},
    "streakDays": [],
    "personalWords": [{
        "word": "resilient", "meaningAR": "صامد", "ipa": "/rɪˈzɪliənt/",
        "status": "learning", "level": "B2", "reviewStage": 2,
        "contexts": [{"sentenceEN": "Cities are resilient.", "unitID": "b2-1"}],
    }],
})
parsed_v3 = parse_export(v3)
check("v3 personal words parse", parsed_v3["version"] == 3
      and parsed_v3["personalWords"][0]["meaningAR"] == "صامد")

website_words = json.dumps({
    "my_words": {
        "Resilient": {"meaning_ar": "قادر على الصمود", "review_stage": 3,
                      "context_sentence": "Be resilient.", "unit_id": "c1-2"},
        "habit": "عادة",
    },
})
parsed_site_words = parse_export(website_words)
check("website word dict + shorthand parse",
      len(parsed_site_words["personalWords"]) == 2)
merged_words = merge_words(parsed_v3["personalWords"],
                           parsed_site_words["personalWords"])
resilient = [w for w in merged_words if w["word"].lower() == "resilient"]
check("word merge dedupes case-insensitively", len(resilient) == 1)
check("word merge unions contexts", len(resilient[0]["contexts"]) == 2)
check("word merge keeps max stage", resilient[0]["reviewStage"] == 3)

bare = parse_export(json.dumps([{"word": "energy", "meaning": "طاقة"}]))
check("bare words-only array parses",
      bare["personalWords"][0]["word"] == "energy")

failed = [name for name, ok in checks if not ok]
if failed:
    print(f"\n{len(failed)} FAILURE(S): {failed}")
    sys.exit(1)
print(f"\nAll {len(checks)} sync simulation checks passed.")
