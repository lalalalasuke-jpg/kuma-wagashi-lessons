# お茶会の日の背景を「飾りなし」＋「飾りごとの重ね絵」に分けるスクリプト。
# 元の絵（kuma-4koma/backgrounds/）:
#   wagashi_shop_party.jpg        … 飾りぜんぶ
#   wagashi_shop_party_nokasa.jpg … 和傘と風鈴だけ消した版（傘のうしろの、のれん・掛け軸が見える）
#   wagashi_shop_party_bare.jpg   … 飾りなし
# 3枚はほぼぴったり重なるので、「ちがうところ」だけを飾りの形として切りぬく。
# 出力: art/bg/momiji_shop_party_bare.jpg と art/bg/party_<飾り>.png（1440×1080 と同じ大きさ、透明つき）
# 使い方: uv run --native-tls -q --with pillow --with scipy python -I tools/make_party_layers.py
from pathlib import Path
import numpy as np
from PIL import Image, ImageChops, ImageFilter
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT.parent / "kuma-4koma" / "backgrounds"
OUT = ROOT / "art" / "bg"
SIZE = (1440, 1080)

full = Image.open(SRC / "wagashi_shop_party.jpg").convert("RGB")
nokasa = Image.open(SRC / "wagashi_shop_party_nokasa.jpg").convert("RGB")
bare = Image.open(SRC / "wagashi_shop_party_bare.jpg").convert("RGB")
W, H = full.size

# 飾りの場所（元の絵 2336×1752 の座標）。(左, 上, 右, 下) をいくつか
ITEMS = {
    # 飾りなし ↔ 傘なし版 のちがい
    "chochin": ("nokasa", [(470, 330, 850, 610), (1030, 300, 1530, 475), (2060, 40, 2336, 400)]),
    "noren": ("nokasa", [(1010, 475, 1560, 780)]),
    "kakejiku": ("nokasa", [(1700, 400, 1910, 950)]),
    "ichirin": ("nokasa", [(1912, 740, 2090, 1060)]),
    # 傘なし版 ↔ 飾りぜんぶ のちがい
    "wagasa": ("full", [(1220, 470, 1870, 1320)]),
    "furin": ("full", [(1030, 460, 1160, 730), (1930, 380, 2060, 670)]),
}


def diff_mask(a, b, boxes, min_area):
    d = ImageChops.difference(a, b)
    r, g, bb = d.split()
    m = ImageChops.lighter(ImageChops.lighter(r, g), bb).point(lambda v: 255 if v > 28 else 0)
    keep = Image.new("L", m.size, 0)
    for box in boxes:
        keep.paste(255, box)
    m = ImageChops.multiply(m, keep)
    m = m.filter(ImageFilter.MaxFilter(5))
    # 描き直しで出た小さな点々（飾りじゃないところ）は捨てる: つながったかたまりが小さいものを消す
    arr = np.array(m) > 0
    lab, n = ndimage.label(arr)
    sizes = ndimage.sum(arr, lab, range(1, n + 1))
    big = np.isin(lab, [i + 1 for i, z in enumerate(sizes) if z >= min_area])
    m = Image.fromarray((big * 255).astype("uint8"))
    m = m.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))  # すきまをうめる
    m = ImageChops.multiply(m.filter(ImageFilter.GaussianBlur(3)), keep)     # ふちをぼかす（箱の外には出さない）
    return m


bare.resize(SIZE, Image.LANCZOS).save(OUT / "momiji_shop_party_bare.jpg", quality=88)
for name, (src, boxes) in ITEMS.items():
    top, under = (nokasa, bare) if src == "nokasa" else (full, nokasa)
    m = diff_mask(top, under, boxes, 400 if name == "furin" else 3000)
    layer = top.copy()
    layer.putalpha(m)
    layer = layer.resize(SIZE, Image.LANCZOS)
    layer.save(OUT / f"party_{name}.png", optimize=True)
    print(name, layer.getbbox())
