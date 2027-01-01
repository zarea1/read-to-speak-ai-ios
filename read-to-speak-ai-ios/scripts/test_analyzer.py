#!/usr/bin/env python3
"""محاكاة مرآة لمنطق Analyzer.swift (تطبيع + محاذاة) بنصوص معروفة وأخطاء متعمدة.

لا يوجد مترجم Swift في بيئة التطوير، فهذه المحاكاة تتحقق من خوارزمية
المطابقة نفسها: الاختصارات، الأرقام، الإملاء البريطاني، المتشابهات،
وأن حذف/إضافة كلمة لا يعاقب بقية النص بسلسلة.
"""
import re
import sys

CONTRACTIONS = {
    "can't": ["can", "not"], "cannot": ["can", "not"], "won't": ["will", "not"],
    "let's": ["let", "us"], "it's": ["it", "is"], "that's": ["that", "is"],
    "what's": ["what", "is"], "there's": ["there", "is"], "here's": ["here", "is"],
    "who's": ["who", "is"], "how's": ["how", "is"], "i'm": ["i", "am"],
}
INFORMAL = {"gonna": ["going", "to"], "wanna": ["want", "to"], "gotta": ["got", "to"],
            "kinda": ["kind", "of"], "yeah": ["yes"], "okay": ["ok"],
            "mr": ["mister"], "mrs": ["misses"], "dr": ["doctor"]}
SPELLING = {
    "neighbour": "neighbor", "neighbours": "neighbors", "neighbourhood": "neighborhood",
    "favourite": "favorite", "behaviour": "behavior", "colour": "color",
    "centre": "center", "theatre": "theater", "programme": "program",
    "cheque": "check", "grey": "gray", "practise": "practice",
    "organise": "organize", "memorise": "memorize", "recognise": "recognize",
    "realise": "realize", "utilise": "utilize", "whilst": "while",
}
HOMOPHONES = [["there", "their"], ["to", "too", "two"], ["for", "four"],
              ["here", "hear"], ["where", "wear"], ["right", "write"],
              ["see", "sea"], ["know", "no"], ["week", "weak"],
              ["weather", "whether"], ["than", "then"], ["lose", "loose"]]
ONES = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight",
        "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen",
        "sixteen", "seventeen", "eighteen", "nineteen"]
TENS = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]


def cardinal(n):
    if n < 20:
        return [ONES[n]]
    if n < 100:
        return [TENS[n // 10]] + ([] if n % 10 == 0 else [ONES[n % 10]])
    if n < 1000:
        return [ONES[n // 100], "hundred"] + ([] if n % 100 == 0 else cardinal(n % 100))
    if n < 1_000_000:
        return cardinal(n // 1000) + ["thousand"] + ([] if n % 1000 == 0 else cardinal(n % 1000))
    return cardinal(n // 1_000_000) + ["million"] + ([] if n % 1_000_000 == 0 else cardinal(n % 1_000_000))


def ordinal(n):
    fixed = {1: "first", 2: "second", 3: "third", 4: "fourth", 5: "fifth",
             6: "sixth", 7: "seventh", 8: "eighth", 9: "ninth", 10: "tenth",
             11: "eleventh", 12: "twelfth", 13: "thirteenth", 15: "fifteenth",
             18: "eighteenth", 20: "twentieth", 30: "thirtieth"}
    if n in fixed:
        return [fixed[n]]
    if n < 20:
        return [ONES[n] + "th"]
    if n < 100:
        if n % 10 == 0:
            return [TENS[n // 10][:-1] + "ieth"]
        return [TENS[n // 10]] + ordinal(n % 10)
    return cardinal(n) + ["th"]


def number_words(word):
    cleaned = word.replace(",", "")
    for suffix in ("st", "nd", "rd", "th"):
        if cleaned.endswith(suffix) and cleaned[:-2].isdigit():
            return ordinal(int(cleaned[:-2]))
    if "." in cleaned:
        parts = cleaned.split(".")
        if len(parts) == 2 and parts[0].isdigit() and parts[1].isdigit():
            words = cardinal(int(parts[0])) + ["point"]
            for d in parts[1]:
                words += cardinal(int(d))
            return words
        return None
    if cleaned.isdigit():
        return cardinal(int(cleaned))
    return None


def canonical_spelling(word):
    if word in SPELLING:
        return SPELLING[word]
    w = word
    if w.endswith("isation"):
        w = w[:-7] + "ization"
    elif w.endswith("ising"):
        w = w[:-5] + "izing"
    elif w.endswith("ised"):
        w = w[:-4] + "ized"
    elif w.endswith("ise") and len(w) > 4:
        w = w[:-3] + "ize"
    elif w.endswith("yse"):
        w = w[:-3] + "yze"
    if w.endswith("our") and w not in {"your", "our", "four", "pour", "tour", "flour", "hour", "sour"} and len(w) > 4:
        w = w[:-3] + "or"
    if w.endswith("ogue"):
        w = w[:-4] + "og"
    for suffix in ("lled", "lling", "ller", "llest"):
        if w.endswith(suffix):
            w = w[:-len(suffix)] + "l" + suffix[2:]
            break
    return w


def canonical_tokens(raw):
    word = raw.lower().replace("’", "'")
    if "-" in word:
        out = []
        for part in word.split("-"):
            out += canonical_tokens(part)
        return out
    if word in CONTRACTIONS:
        return CONTRACTIONS[word]
    if word in INFORMAL:
        return INFORMAL[word]
    nums = number_words(word)
    if nums:
        return nums
    if word.endswith("n't") and len(word) > 3:
        return [canonical_spelling(word[:-3]), "not"]
    for suffix, expansion in (("'re", "are"), ("'ve", "have"), ("'ll", "will"), ("'m", "am")):
        if word.endswith(suffix):
            return [canonical_spelling(word[:-len(suffix)]), expansion]
    if word.endswith("'d") and len(word) > 2:
        return [canonical_spelling(word[:-2]), "would"]
    if word.endswith("'s") and len(word) > 2:
        stem = word[:-2]
        if stem in {"it", "that", "what", "there", "here", "who", "how", "he", "she", "this", "let"}:
            return [stem, "is"]
        return [canonical_spelling(stem)]
    return [canonical_spelling(word.replace("'", ""))]


def display_words(text):
    prepared = text
    for symbol, word in [("%", " percent "), ("&", " and "), ("+", " plus "),
                         ("=", " equals "), ("$", " dollars "), ("£", " pounds "),
                         ("€", " euros "), ("—", " "), ("–", " "), ("/", " ")]:
        prepared = prepared.replace(symbol, word)
    return [w.strip(".,!?;:\"()[]{}«»“”‘’") for w in prepared.split() if w.strip(".,!?;:\"()[]{}«»“”‘’")]


def tokenize(text):
    tokens = []
    for word in display_words(text):
        tokens += canonical_tokens(word)
    return tokens


def stem(word):
    w = word
    for suffix in ("ing", "edly", "ed", "es", "ly", "s"):
        if w.endswith(suffix) and len(w) - len(suffix) >= 3:
            w = w[:-len(suffix)]
            if w.endswith("i"):
                w = w[:-1] + "y"
            break
    return w


def skeleton(word):
    w = (word.replace("ph", "f").replace("ck", "k").replace("c", "k")
         .replace("q", "k").replace("x", "ks").replace("h", ""))
    if not w:
        return w
    result = w[0]
    for ch in w[1:]:
        if ch not in "aeiouy" and result[-1] != ch:
            result += ch
    return result


def edit_distance(a, b):
    previous = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        current = [i]
        for j, cb in enumerate(b, 1):
            current.append(min(previous[j] + 1, current[j - 1] + 1,
                               previous[j - 1] + (0 if ca == cb else 1)))
        previous = current
    return previous[-1]


def similarity_cost(a, b):
    if a == b:
        return 0.0
    ga = next((i for i, g in enumerate(HOMOPHONES) if a in g), None)
    gb = next((i for i, g in enumerate(HOMOPHONES) if b in g), None)
    if ga is not None and ga == gb:
        return 0.15
    if a in {"a", "an", "the"} and b in {"a", "an", "the"}:
        return 0.4
    if stem(a) == stem(b) and len(stem(a)) >= 3:
        return 0.3
    if skeleton(a) == skeleton(b) and len(a) >= 3:
        return 0.3
    d = edit_distance(a, b)
    if d == 1 and max(len(a), len(b)) >= 4:
        return 0.35
    if d == 2 and max(len(a), len(b)) >= 8:
        return 0.5
    if (a.startswith(b) or b.startswith(a)) and min(len(a), len(b)) >= 4:
        return 0.45
    return 1.0


def analyze(target, transcript):
    t, s = tokenize(target), tokenize(transcript)
    n, m = len(t), len(s)
    dp = [[0.0] * (m + 1) for _ in range(n + 1)]
    choice = [[0] * (m + 1) for _ in range(n + 1)]
    for i in range(1, n + 1):
        dp[i][0] = i * 1.0
        choice[i][0] = 1
    for j in range(1, m + 1):
        dp[0][j] = j * 0.8
        choice[0][j] = 2
    for i in range(1, n + 1):
        for j in range(1, m + 1):
            sub = dp[i - 1][j - 1] + similarity_cost(t[i - 1], s[j - 1])
            dele = dp[i - 1][j] + 1.0
            ins = dp[i][j - 1] + 0.8
            if sub <= dele and sub <= ins:
                dp[i][j], choice[i][j] = sub, 0
            elif dele <= ins:
                dp[i][j], choice[i][j] = dele, 1
            else:
                dp[i][j], choice[i][j] = ins, 2
    credit = correct_near = missing = extra = substituted = 0
    i, j = n, m
    while i > 0 or j > 0:
        if i > 0 and j > 0 and choice[i][j] == 0:
            cost = similarity_cost(t[i - 1], s[j - 1])
            if cost < 1:
                correct_near += 1
                credit += 1 - cost
            else:
                substituted += 1
            i -= 1
            j -= 1
        elif i > 0 and (j == 0 or choice[i][j] == 1):
            missing += 1
            i -= 1
        else:
            extra += 1
            j -= 1
    return {
        "accuracy": credit / max(1, n),
        "completeness": correct_near / max(1, n),
        "missing": missing, "extra": extra, "substituted": substituted,
    }


CASES = [
    # (الاسم, الهدف, المنطوق, حد أدنى للدقة, حد أقصى)
    ("exact", "I wake up at six every day.", "I wake up at six every day", 1.0, 1.0),
    ("contraction", "I do not agree with you.", "I don't agree with you", 1.0, 1.0),
    ("contraction-reverse", "She can't come today.", "She cannot come today", 1.0, 1.0),
    ("number-digit", "I wake up at six.", "I wake up at 6", 1.0, 1.0),
    ("number-ordinal", "It is the twenty first day.", "It is the 21st day", 1.0, 1.0),
    ("number-decimal", "The price is three point five dollars.", "The price is 3.5 dollars", 1.0, 1.0),
    ("percent", "Prices rose by fifteen percent.", "Prices rose by 15%", 1.0, 1.0),
    ("british-spelling", "My neighbour organised a party.", "My neighbor organized a party", 1.0, 1.0),
    ("practise-practice", "You should practise every day.", "You should practice every day", 1.0, 1.0),
    ("hyphen", "It is a well-known story.", "It is a well known story", 1.0, 1.0),
    ("deletion-no-cascade", "First I drink water and open the window then I read.",
     "First I water and open the window then I read", 0.88, 0.92),
    ("insertion-no-cascade", "First I drink water and open the window then I read.",
     "First I really drink water and open the window then I read", 0.98, 1.0),
    ("substitution-one", "The seller gives her a good price.",
     "The seller gives her a bad price", 0.85, 0.88),
    ("homophone-near", "Their house is over there.", "There house is over their", 0.9, 0.99),
    ("repeated-words", "The cat and the dog and the bird.",
     "The cat and the dog and the bird", 1.0, 1.0),
    ("repeated-deletion", "The cat and the dog and the bird.",
     "The cat and dog and the bird", 0.86, 0.9),
    ("empty-transcript", "I read English every day.", "", 0.0, 0.0),
    ("half-read", "I wake up early and drink water and read English books.",
     "I wake up early", 0.35, 0.45),
    ("many-errors", "Climate change affects food prices and public health.",
     "Weather changes food and health people", 0.3, 0.65),
    ("informal-gonna", "I am going to read it.", "I'm gonna read it", 1.0, 1.0),
    ("possessive", "The teacher's book is new.", "The teacher book is new", 1.0, 1.0),
    ("article-swap", "She bought a book.", "She bought the book", 0.85, 0.95),
    ("stem-near", "He walked to school.", "He walk to school", 0.9, 0.99),
    ("extra-filler", "I live in a small city.", "Um I live in a small city you know", 0.98, 1.0),
]

failures = []
for name, target, spoken, low, high in CASES:
    result = analyze(target, spoken)
    ok = low - 1e-9 <= result["accuracy"] <= high + 1e-9
    print(f"{'OK  ' if ok else 'FAIL'} {name}: accuracy={result['accuracy']:.3f} "
          f"completeness={result['completeness']:.3f} missing={result['missing']} "
          f"extra={result['extra']} substituted={result['substituted']}")
    if not ok:
        failures.append(name)

# فحوص بنيوية إضافية
deletion = analyze("First I drink water and open the window then I read.",
                   "First I water and open the window then I read")
assert deletion["missing"] == 1, deletion
insertion = analyze("First I drink water and open the window then I read.",
                    "First I really drink water and open the window then I read")
assert insertion["extra"] == 1 and insertion["missing"] == 0, insertion
print("OK   deletion counts exactly one missing word, no cascade")
print("OK   insertion counts exactly one extra word, no cascade")

if failures:
    print(f"\n{len(failures)} FAILURE(S): {failures}")
    sys.exit(1)
print(f"\nAll {len(CASES) + 2} analyzer simulation checks passed.")
