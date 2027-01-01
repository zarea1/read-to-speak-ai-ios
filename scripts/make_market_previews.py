#!/usr/bin/env python3
"""Design previews for the Market pilot (not device screenshots)."""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = (Path.home() / "workspace/your_files"
       / "read-to-speak-ai-v1.5.0-market-pilot")
OUT.mkdir(parents=True, exist_ok=True)
LESSON = json.loads((ROOT / "ReadToSpeakAI/Resources/Lessons/market.json")
                    .read_text(encoding="utf-8"))
ASSETS = ROOT / "ReadToSpeakAI/Assets.xcassets"

W, H = 780, 1688
BG = (250, 247, 240)
CARD = (255, 255, 255)
PRIMARY = (11, 79, 92)
DARK = (7, 51, 61)
SURFACE = (225, 238, 240)
MUTED = (95, 110, 117)
INK = (23, 38, 45)
LINE = (226, 220, 207)
SUCCESS = (23, 114, 69)
DANGER = (180, 35, 24)
AR = "/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf"
EN = "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf"
ENB = "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf"


def font(size, bold=False, arabic=False):
    path = AR if arabic else (ENB if bold else EN)
    return ImageFont.truetype(path, size)


def wrap(draw, text, fnt, width):
    words, lines, current = text.split(), [], ""
    for word in words:
        trial = f"{current} {word}".strip()
        if draw.textlength(trial, font=fnt) <= width or not current:
            current = trial
        else:
            lines.append(current)
            current = word
    if current:
        lines.append(current)
    return lines


def text(draw, xy, value, size=30, color=INK, bold=False, arabic=False,
         width=None, align="left", line_gap=8):
    fnt = font(size, bold, arabic)
    lines = wrap(draw, value, fnt, width) if width else [value]
    x, y = xy
    for line in lines:
        line_width = draw.textlength(line, font=fnt)
        start_x = x
        if align == "right":
            start_x = x - line_width
        elif align == "center":
            start_x = x - line_width / 2
        draw.text((start_x, y), line, font=fnt, fill=color,
                  direction="rtl" if arabic else "ltr")
        y += size + line_gap
    return y


def card(draw, box, fill=CARD):
    draw.rounded_rectangle(box, radius=32, fill=fill, outline=LINE, width=2)


def button(draw, box, label, primary=True, arabic=True):
    draw.rounded_rectangle(box, radius=24,
                           fill=PRIMARY if primary else CARD,
                           outline=None if primary else LINE, width=2)
    text(draw, ((box[0] + box[2]) / 2, box[1] + (box[3]-box[1])/2 - 20), label, 30,
         (255, 255, 255) if primary else PRIMARY, bold=True,
         arabic=arabic, align="center")


def asset(name, size):
    path = ASSETS / f"{name}.imageset" / f"{name}.png"
    return Image.open(path).convert("RGB").resize(size)


def placeholder_chip(draw, x, y):
    draw.rounded_rectangle([x, y, x + 220, y + 52], radius=26, fill=PRIMARY)
    text(draw, (x + 110, y + 8), "صورة مؤقتة", 24,
         (255, 255, 255), bold=True, arabic=True, align="center")


def screen(title, subtitle="", dark=False):
    bg = (13, 27, 31) if dark else BG
    im = Image.new("RGB", (W, H), bg)
    draw = ImageDraw.Draw(im)
    draw.rounded_rectangle([0, 0, W, 64], radius=0, fill=DARK)
    text(draw, (W / 2, 14), "DESIGN PREVIEW — not a device screenshot",
         24, (255, 255, 255), bold=True, align="center")
    text(draw, (W - 40, 92), title, 44, PRIMARY if not dark else (94, 184, 198),
         bold=True, arabic=True, align="right")
    if subtitle:
        text(draw, (W - 40, 152), subtitle, 28,
             MUTED if not dark else (168, 186, 190),
             arabic=True, align="right")
    return im, draw


def tabs(draw, active):
    labels = ["اليوم", "المسار", "كلماتي", "تقدمي"]
    draw.rectangle([0, H - 150, W, H], fill=CARD)
    draw.line([0, H - 150, W, H - 150], fill=LINE, width=2)
    for index, label in enumerate(labels):
        # RTL: first tab on the right
        cx = W - 98 - index * 195
        color = PRIMARY if index == active else MUTED
        draw.ellipse([cx - 16, H - 128, cx + 16, H - 96], outline=color, width=5)
        text(draw, (cx, H - 76), label, 28, color, bold=index == active,
             arabic=True, align="center")


def progress(draw, step):
    text(draw, (W - 40, 92), f"في السوق: الخطوة {step} من 5", 40,
         PRIMARY, bold=True, arabic=True, align="right")
    draw.rounded_rectangle([40, 158, W - 40, 176], radius=9, fill=SURFACE)
    draw.rounded_rectangle([40, 158, 40 + (W - 80) * step / 5, 176],
                           radius=9, fill=PRIMARY)
    steps = ["شاهد", "الكلمات", "اقرأ وسجّل", "تحدّث", "راجع"]
    for index, label in enumerate(steps):
        x = W - 40 - (index + 1) * 140
        fill = PRIMARY if index + 1 == step else CARD
        draw.rounded_rectangle([x, 196, x + 132, 292], radius=24,
                               fill=fill, outline=LINE, width=2)
        text(draw, (x + 66, 226), label, 25,
             (255, 255, 255) if index + 1 == step else PRIMARY,
             bold=True, arabic=True, align="center")


def footer(draw, label="أتممت الخطوة: التالي"):
    button(draw, [40, H - 150, W - 40, H - 48], label)


def save(im, name):
    path = OUT / name
    im.save(path)
    print(path)
    return path


paths = []

# 01 Today
im, d = screen("اليوم", "درس واحد واضح لليوم")
card(d, [40, 230, W - 40, 520])
text(d, (W - 76, 262), "لغة التعلم", 34, PRIMARY, bold=True,
     arabic=True, align="right")
button(d, [420, 330, W - 76, 438], "English", arabic=False)
button(d, [76, 330, 400, 438], "Español", primary=False, arabic=False)
text(d, (W - 76, 462), "تقدم وكلمات كل لغة منفصلة تمامًا", 26, MUTED,
     arabic=True, align="right")
card(d, [40, 556, W - 40, 1420])
text(d, (W - 76, 588), "درس تجريبي: في السوق", 34, PRIMARY,
     bold=True, arabic=True, align="right")
im.paste(asset("MarketCover", (628, 354)), (76, 652))
placeholder_chip(d, 96, 672)
text(d, (76, 1030), "At the Market", 40, PRIMARY, bold=True)
text(d, (W - 76, 1092), "تشتري طعامًا، تسأل عن السعر، وتستلم الباقي بأدب",
     29, MUTED, arabic=True, align="right", width=628)
draw_progress = ImageDraw.Draw(im)
draw_progress.rounded_rectangle([76, 1190, W - 76, 1208], radius=9, fill=SURFACE)
draw_progress.rounded_rectangle([76, 1190, 202, 1208], radius=9, fill=PRIMARY)
text(d, (W - 76, 1228), "أنجزت 1 من 5 خطوات، حوالي 5 دقائق", 27, MUTED,
     arabic=True, align="right")
button(d, [76, 1290, W - 76, 1396], "Continue lesson", arabic=False)
tabs(d, 0)
paths.append(save(im, "01-today-continue-lesson.png"))

# 02 Path
im, d = screen("المسار", "المستوى، الوحدة، درس 5 دقائق")
text(d, (W - 40, 230), "وحدة السوق التجريبية", 34, PRIMARY,
     bold=True, arabic=True, align="right")
card(d, [40, 300, W - 40, 760])
im.paste(asset("MarketCover", (628, 300)), (76, 336))
placeholder_chip(d, 96, 356)
text(d, (76, 660), "At the Market", 34, PRIMARY, bold=True)
for index, level in enumerate(["الأساسيات اليومية", "التواصل بثقة",
                               "نحو الاستقلال", "نقاش وآراء"]):
    y = 800 + index * 150
    card(d, [40, y, W - 40, y + 126])
    text(d, (W - 76, y + 36), level, 32, INK, bold=True,
         arabic=True, align="right")
    text(d, (76, y + 42), "‹", 44, MUTED)
tabs(d, 1)
paths.append(save(im, "02-path-level-unit-lesson.png"))

# 03 Watch
im, d = screen("")
progress(d, 1)
card(d, [40, 330, W - 40, 1320])
text(d, (W - 76, 362), "شاهد الحوار: سارة تشتري من عمر", 34, PRIMARY,
     bold=True, arabic=True, align="right")
im.paste(asset("MarketCover", (628, 354)), (76, 430))
placeholder_chip(d, 96, 450)
d.rounded_rectangle([96, 716, 610, 768], radius=26, fill=PRIMARY)
text(d, (353, 726), "بديل مؤقت: صورة وصوت", 26, (255, 255, 255),
     bold=True, arabic=True, align="center")
text(d, (76, 816), "Sara", 26, PRIMARY, bold=True)
text(d, (76, 856), "Good morning. How much", 40, INK, bold=True)
d.rounded_rectangle([76, 916, 150, 976], radius=12, fill=PRIMARY)
text(d, (113, 926), "are", 34, (255, 255, 255), bold=True, align="center")
text(d, (166, 926), "the apples?", 40, INK, bold=True)
text(d, (W - 76, 1000), "صباح الخير. كم سعر التفاح؟", 32, MUTED,
     arabic=True, align="right")
text(d, (W - 76, 1062), "اضغط أي كلمة لمعناها وصورتها", 26, MUTED,
     arabic=True, align="right")
d.rounded_rectangle([76, 1130, W - 76, 1148], radius=9, fill=SURFACE)
d.rounded_rectangle([76, 1130, 180, 1148], radius=9, fill=PRIMARY)
text(d, (76, 1168), "0:04 / 0:54", 26, MUTED)
button(d, [420, 1220, W - 76, 1300], "تشغيل")
button(d, [76, 1220, 400, 1300], "أعد السطر", primary=False)
text(d, (76, 1348), "0.75x   1x   EN", 30, PRIMARY, bold=True)
text(d, (W - 76, 1348), "عربي", 30, PRIMARY, bold=True,
     arabic=True, align="right")
footer(d)
paths.append(save(im, "03-watch-video-placeholder-subtitles.png"))

# 04 Tap word
im, d = screen("معنى الكلمة", "توقف التشغيل عند ضغط الكلمة")
card(d, [40, 240, W - 40, 1280])
im.paste(asset("MarketApple", (628, 470)), (76, 276))
placeholder_chip(d, 96, 296)
text(d, (76, 786), "apples", 58, PRIMARY, bold=True)
text(d, (W - 76, 878), "تفاح", 44, INK, bold=True,
     arabic=True, align="right")
text(d, (76, 966), "I eat an apple every day.", 34, INK)
text(d, (W - 76, 1030), "آكل تفاحة كل يوم.", 32, MUTED,
     arabic=True, align="right")
button(d, [76, 1130, W - 76, 1236], "انطق الكلمة")
footer(d, "إغلاق ومتابعة الحوار")
paths.append(save(im, "04-tap-word-meaning-picture.png"))

# 05 Pause question
im, d = screen("")
progress(d, 1)
card(d, [40, 330, W - 40, 1400])
text(d, (W - 76, 362), "توقف وفكّر", 40, PRIMARY, bold=True,
     arabic=True, align="right")
text(d, (76, 442), "Omar asks: “Would you like", 34, INK, bold=True)
text(d, (76, 492), "anything else?” What does Sara say?", 34, INK, bold=True)
text(d, (W - 76, 566), "ماذا تقول سارة؟", 32, MUTED,
     arabic=True, align="right")
choices = [
    ("Yes, I need some bread and cheese.", "نعم، أحتاج خبزًا وجبنًا", SUCCESS),
    ("I am six dollars.", "أنا ستة دولارات", CARD),
    ("How much are you?", "كم سعرك؟", CARD),
]
y = 650
for en, ar, fill in choices:
    d.rounded_rectangle([76, y, W - 76, y + 150], radius=24, fill=fill,
                        outline=LINE, width=2)
    color = (255, 255, 255) if fill == SUCCESS else INK
    text(d, (100, y + 24), en, 30, color, bold=True, width=580)
    text(d, (W - 100, y + 92), ar, 28,
         (255, 255, 255) if fill == SUCCESS else MUTED,
         arabic=True, align="right")
    y += 182
text(d, (W - 76, y + 8),
     "صحيح: تجيب سارة بنعم ثم تذكر ما تحتاجه بأدب ووضوح.",
     29, SUCCESS, bold=True, arabic=True, align="right", width=628)
footer(d, "تابع الحوار")
paths.append(save(im, "05-pause-question-explanation.png"))

# 06 Words step
im, d = screen("")
progress(d, 2)
text(d, (W - 40, 340), "الكلمات الثماني", 42, PRIMARY, bold=True,
     arabic=True, align="right")
words = LESSON["words"][:4]
for index, word in enumerate(words):
    x = 40 + (index % 2) * 360
    y = 430 + (index // 2) * 470
    card(d, [x, y, x + 340, y + 430])
    im.paste(asset(word["picture"]["assetName"], (292, 220)), (x + 24, y + 24))
    text(d, (x + 24, y + 268), word["word"], 40, PRIMARY, bold=True)
    text(d, (x + 316, y + 330), word["meaningAR"], 32, INK,
         arabic=True, align="right")
    text(d, (x + 316, y + 382), "صورة مؤقتة", 24, MUTED,
         arabic=True, align="right")
text(d, (W - 40, 1400), "و4 كلمات أخرى في الدرس", 30, MUTED,
     arabic=True, align="right")
footer(d)
paths.append(save(im, "06-words-step.png"))

# 07 Read & Record
im, d = screen("")
progress(d, 3)
card(d, [40, 330, W - 40, 1390])
text(d, (W - 76, 362), "اقرأ الحوار بصوت عالٍ وسجّل", 38, PRIMARY,
     bold=True, arabic=True, align="right")
lines = LESSON["video"]["lines"][:3]
y = 460
for line in lines:
    text(d, (76, y), line["textEN"], 34, INK, bold=True, width=628)
    text(d, (W - 76, y + 58), line["textAR"], 30, MUTED,
         arabic=True, align="right", width=628)
    y += 170
d.ellipse([300, 1010, 480, 1190], fill=DANGER)
d.ellipse([365, 1065, 415, 1115], fill=(255, 255, 255))
text(d, (W / 2, 1224), "مستوى الصوت ممتاز، الميكروفون يسمعك", 29,
     MUTED, arabic=True, align="center")
text(d, (W / 2, 1288), "التقييم مطابقة كلمات، لا تحليل فونيمات", 27,
     MUTED, arabic=True, align="center")
footer(d)
paths.append(save(im, "07-read-and-record.png"))

# 08 Speak
im, d = screen("")
progress(d, 4)
card(d, [40, 330, W - 40, 1390])
text(d, (W - 76, 362), "تحدّث: مثّل دور سارة", 40, PRIMARY,
     bold=True, arabic=True, align="right")
text(d, (76, 452), "Ask the price, buy one kilo of", 34, INK, bold=True)
text(d, (76, 502), "apples, then ask for a bag.", 34, INK, bold=True)
text(d, (W - 76, 576), "اسأل عن السعر، اشترِ كيلو تفاح، ثم اطلب كيسًا.",
     30, MUTED, arabic=True, align="right", width=628)
for index, line in enumerate(LESSON["speak"]["rolePlayLines"][:3]):
    y = 700 + index * 150
    d.ellipse([W - 132, y, W - 76, y + 56], fill=PRIMARY)
    text(d, (W - 104, y + 8), str(index + 1), 30, (255, 255, 255),
         bold=True, align="center")
    text(d, (76, y + 4), line["textEN"], 32, INK, width=520)
button(d, [76, 1180, W - 76, 1286], "سجّل تمثيل الأدوار")
text(d, (W - 76, 1320), "النطق والمحادثة متاحان أيضًا من هنا", 28,
     MUTED, arabic=True, align="right")
footer(d)
paths.append(save(im, "08-speak-role-play.png"))

# 09 Review
im, d = screen("")
progress(d, 5)
card(d, [40, 330, W - 40, 1390])
text(d, (W - 76, 362), "راجع دون النظر إلى المعنى أولًا", 38, PRIMARY,
     bold=True, arabic=True, align="right")
y = 470
for word in LESSON["words"]:
    text(d, (76, y), word["word"], 34, PRIMARY, bold=True)
    text(d, (W - 76, y), word["meaningAR"], 32, INK,
         arabic=True, align="right")
    y += 82
button(d, [76, 1160, W - 76, 1252], "أضف الكلمات الثماني إلى كلماتي",
       primary=False)
text(d, (W - 76, 1296), "هل تستطيع الشراء دون قراءة الحوار؟", 29,
     MUTED, arabic=True, align="right")
footer(d, "إنهاء الدرس")
paths.append(save(im, "09-review.png"))

# 10 Words tab
im, d = screen("كلماتي", "قاعدة كلماتك الشخصية")
card(d, [40, 240, W - 40, 560])
text(d, (W - 76, 276), "الكلمة دي معناها إيه؟", 38, PRIMARY,
     bold=True, arabic=True, align="right")
d.rounded_rectangle([76, 360, W - 76, 452], radius=24, fill=BG,
                    outline=LINE, width=2)
text(d, (100, 386), "example: basket", 30, MUTED)
button(d, [76, 476, W - 76, 548], "اسأل واحفظ")
y = 610
for word in LESSON["words"][:4]:
    card(d, [40, y, W - 40, y + 150])
    im.paste(asset(word["picture"]["assetName"], (150, 112)), (76, y + 20))
    text(d, (260, y + 28), word["word"], 36, PRIMARY, bold=True)
    text(d, (W - 76, y + 82), word["meaningAR"], 30, MUTED,
         arabic=True, align="right")
    y += 182
tabs(d, 2)
paths.append(save(im, "10-words-tab.png"))

# 11 Progress
im, d = screen("تقدمي", "أرقام حقيقية من عملك داخل التطبيق")
card(d, [40, 240, W - 40, 620])
text(d, (W - 76, 276), "النطق والمحادثة", 38, PRIMARY, bold=True,
     arabic=True, align="right")
button(d, [76, 350, W - 76, 442], "تمارين النطق", primary=False)
button(d, [76, 470, W - 76, 562], "المحادثة", primary=False)
card(d, [40, 660, W - 40, 1240])
text(d, (W - 76, 696), "ما أنجزته حتى الآن", 38, PRIMARY, bold=True,
     arabic=True, align="right")
metrics = [("درس السوق التجريبي", "4 من 5 خطوات"),
           ("وحدات مكتملة", "12 من 84"),
           ("كلماتي الإنجليزية", "38 كلمة"),
           ("مراجعة مستحقة اليوم", "6 كلمات")]
y = 790
for label, value in metrics:
    text(d, (W - 76, y), label, 32, INK, arabic=True, align="right")
    text(d, (76, y), value, 30, PRIMARY, bold=True, arabic=True)
    y += 104
tabs(d, 3)
paths.append(save(im, "11-progress-tab.png"))

# 12 Dark mode watch
im, d = screen("الوضع الداكن: شاهد", "نفس لون التمييز البترولي", dark=True)
card_fill = (22, 42, 47)
d.rounded_rectangle([40, 240, W - 40, 1280], radius=32, fill=card_fill,
                    outline=(48, 74, 80), width=2)
im.paste(asset("MarketCover", (628, 354)), (76, 286))
placeholder_chip(d, 96, 306)
text(d, (76, 700), "Good morning. How much", 40, (238, 244, 242), bold=True)
text(d, (76, 760), "are the apples?", 40, (238, 244, 242), bold=True)
text(d, (W - 76, 844), "صباح الخير. كم سعر التفاح؟", 34,
     (168, 186, 190), arabic=True, align="right")
button(d, [76, 980, W - 76, 1086], "تشغيل")
text(d, (76, 1140), "EN   0.75x   1x", 32, (94, 184, 198), bold=True)
text(d, (W - 76, 1140), "عربي", 32, (94, 184, 198), bold=True,
     arabic=True, align="right")
paths.append(save(im, "12-dark-mode-watch.png"))

# Contact sheet
thumb_w, thumb_h = 390, 844
sheet = Image.new("RGB", (thumb_w * 4, thumb_h * 3), (255, 255, 255))
for index, path in enumerate(paths):
    thumb = Image.open(path).resize((thumb_w, thumb_h))
    sheet.paste(thumb, ((index % 4) * thumb_w, (index // 4) * thumb_h))
sheet.save(OUT / "00-contact-sheet.png")
print(OUT / "00-contact-sheet.png")
