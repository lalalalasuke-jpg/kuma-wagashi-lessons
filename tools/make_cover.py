"""公開ページ用の画像を docs/store/images/ に作る（ジャケット絵＋タイトル枠）。
  note-header.png / note-header_en.png … note・X の見出し（1280x670）
  cover_ja.png / cover_en.png         … itch.io などの表紙（630x500）
使い方（kuma-wagashi で）: uv run --native-tls -q --with pillow python -I tools/make_cover.py"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT.parent / "kuma-4koma" / "backgrounds" / "wagashi_title.jpg"   # 和服のららすけ（Gemini、元の大きさ）
OUT = ROOT / "docs" / "store" / "images"
FONT = "C:/Windows/Fonts/NotoSansJP-VF.ttf"
INK = (90, 70, 54)
EDGE = (160, 82, 45)
OUT.mkdir(parents=True, exist_ok=True)


def font(size, weight):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([weight])
    except Exception:
        pass
    return f


def fit(w, h, ax=0.5, ay=0.5):
    """絵を w×h いっぱいに広げて切りとる（ax, ay: どこを残すか 0=左/上 1=右/下）"""
    im = Image.open(SRC).convert("RGB")
    s = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    x = round((im.width - w) * ax)
    y = round((im.height - h) * ay)
    return im.crop((x, y, x + w, y + h)).convert("RGBA")


def plate(im, lines, x, y=None, pad=35, gap=24, radius=30, border=5):
    """lines: [(文字, 大きさ, 太さ)] を、角の丸い白い枠に入れて描く"""
    ov = Image.new("RGBA", im.size)
    d = ImageDraw.Draw(ov)
    fs = [font(s, w) for _, s, w in lines]
    tw = max(d.textlength(t, font=f) for (t, _, _), f in zip(lines, fs))
    h = sum(f.size + gap for f in fs) - gap + pad * 2 + 10
    if y is None:
        y = (im.height - h) // 2
    d.rounded_rectangle((x, y, x + tw + pad * 2, y + h), radius, fill=(255, 248, 236, 238), outline=EDGE, width=border)
    yy = y + pad
    for (t, _, _), f in zip(lines, fs):
        d.text((x + pad, yy), t, font=f, fill=INK)
        yy += f.size + gap
    im.alpha_composite(ov)
    return im


# note・X の見出し（1280x670）。左半分にタイトル
plate(fit(1280, 670, 0.5, 0.45), [("週末1本チャレンジ 6本目", 34, 500), ("くま紳士の", 76, 700), ("和菓子修行", 76, 700), ("和菓子づくり × 7日間の修行 × お話", 32, 500)], 55) \
    .convert("RGB").save(OUT / "note-header.png")
plate(fit(1280, 670, 0.5, 0.45), [("Weekend Game Challenge #6", 32, 500), ("The Bear Gentleman's", 54, 700), ("Wagashi Lessons", 54, 700), ("Japanese sweets × 7-day apprenticeship", 28, 500)], 45) \
    .convert("RGB").save(OUT / "note-header_en.png")
# 表紙（630x500）。くまが見えるように右寄りに切りとって、左上にタイトル
plate(fit(630, 500, 0.62, 0.4), [("くま紳士の", 46, 700), ("和菓子修行", 46, 700)], 18, 18, pad=20, gap=12, radius=22, border=4) \
    .convert("RGB").save(OUT / "cover_ja.png")
plate(fit(630, 500, 0.62, 0.4), [("The Bear Gentleman's", 32, 700), ("Wagashi Lessons", 32, 700)], 18, 18, pad=18, gap=10, radius=22, border=4) \
    .convert("RGB").save(OUT / "cover_en.png")
print("ok")
