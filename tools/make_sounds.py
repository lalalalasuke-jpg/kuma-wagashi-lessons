# このゲームの音（効果音・BGM）をコードで作るスクリプト。素材は使っていない＝全部オリジナル。
# 使い方: uv run --native-tls -q python -I tools/make_sounds.py   → sfx/*.wav, bgm/*.wav
# 和風にするために:
#   ・琴（こと）の音 … 弦をはじいた音をまねる「Karplus-Strong」という作り方（短い雑音をくり返し、だんだん丸くする）
#   ・鈴（すず）の音 … ずれた高い音をいくつも重ねて、シャランと揺らす
#   ・拍子木・小鼓 … 短い高い音／低い音がすっと下がる音
#   ・音階は「ヨナ抜き」（ドレミソラ）や「都節（みやこぶし）」（ミファラシド）にすると、それだけで和っぽく聞こえる
# 曲を直したいときは、下の MELODY / CHORDS を書きかえる。
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
ROOT = Path(__file__).resolve().parent.parent
random.seed(11)

NOTE_INDEX = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}


def freq(name):
    """'C5' 'F#4' 'Bb3' → 周波数（A4=440Hz）"""
    base, rest = name[0], name[1:]
    shift = 0
    while rest and rest[0] in "#b":
        shift += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    n = NOTE_INDEX[base] + shift + (int(rest) - 4) * 12
    return 440.0 * 2 ** (n / 12)


def save(path, samples, peak=0.7):
    m = max(1e-9, max(abs(s) for s in samples))
    k = peak / m
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * k)) * 32767)) for s in samples))
    print(path.relative_to(ROOT), f"{len(samples) / RATE:.2f}s")


def buf(sec):
    return [0.0] * int(RATE * sec)


def add(dst, src, at_sec, vol=1.0, wrap=False):
    o = int(at_sec * RATE)
    n = len(dst)
    for i, s in enumerate(src):
        j = o + i
        if j >= n:
            if not wrap:
                break
            j %= n  # ループの最後からはみ出した響きは、頭に重ねる（つなぎ目が自然になる）
        dst[j] += s * vol


def lowpass(s, k):
    y, out = 0.0, []
    for v in s:
        y += k * (v - y)
        out.append(y)
    return out


_koto_cache = {}


def koto(f, ring=1.6, bright=0.5, bend=0.0):
    """琴の1音。bend>0 だと、はじいたあとに少し音が上がる（「押し手」っぽく）。<0 なら下がる"""
    key = (round(f, 2), ring, bright, bend)
    if key in _koto_cache:
        return _koto_cache[key]
    n = int(RATE * ring)
    out = []
    # 弦の長さ（遅延の長さ）を、ゆらしながら読む。小数のところは前後をまぜる
    size = 4096
    line = [0.0] * size
    period = RATE / f
    p0 = int(period) + 2
    for i in range(p0):  # はじいた瞬間: 雑音を少し丸めて入れる
        line[i] = random.uniform(-1, 1)
    for _ in range(2):
        line[:p0] = [(line[i] + line[i - 1]) * 0.5 for i in range(p0)]
    w = p0  # 書きこむ位置
    damp = math.exp(-2.2 / f)  # 1秒でだいたい e^-2.2 まで小さくなる（高い音も低い音も同じくらい響く）
    mix = 0.5 + 0.45 * bright  # 大きいほど高い音が残る（明るい音）
    prev = 0.0
    for i in range(n):
        t = i / RATE
        per = period / (1.0 + bend * min(1.0, max(0.0, (t - 0.06) / 0.18)))
        r = w - per
        ri = int(math.floor(r))
        fr = r - ri
        a = line[ri % size]
        b = line[(ri + 1) % size]
        v = a + (b - a) * fr
        y = damp * (mix * v + (1 - mix) * prev)
        prev = v
        line[w % size] = y
        w += 1
        out.append(v)
    # 終わりをなめらかに消す
    fade = int(RATE * 0.12)
    for i in range(fade):
        out[n - fade + i] *= 1 - i / fade
    # 弦をはじく「ぴん」という最初の音（ほんの少し）
    for i in range(min(n, int(RATE * 0.01))):
        out[i] += random.uniform(-1, 1) * 0.25 * (1 - i / (RATE * 0.01))
    _koto_cache[key] = out
    return out


def suzu(dur=1.2, base=3300, shakes=3, gap=0.07):
    """鈴: 金属っぽいずれた高い音を重ね、何回か小さく振る"""
    s = buf(dur)
    for k in range(shakes):
        for f, v in ((base, 1.0), (base * 1.47, 0.6), (base * 2.09, 0.35), (base * 2.73, 0.2)):
            ff = f * random.uniform(0.985, 1.015)
            add(s, tone(ff, ff, dur - k * gap, "sine", attack=0.001, decay=7 + k * 2), k * gap, v * (0.85 ** k))
    return s


def tone(f0, f1, dur, kind="sine", attack=0.005, decay=None):
    n = int(RATE * dur)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / RATE
        f = f0 + (f1 - f0) * i / n
        ph += 2 * math.pi * f / RATE
        if kind == "sine":
            v = math.sin(ph)
        elif kind == "tri":
            v = 2 / math.pi * math.asin(math.sin(ph))
        else:
            v = random.uniform(-1, 1)
        env = min(1.0, t / attack) if attack else 1.0
        env *= math.exp(-t * decay) if decay else max(0.0, 1 - t / dur)
        out.append(v * env)
    return out


def wood(f=1100, dur=0.09):
    """拍子木・木魚っぽい「ぽくっ」: 高めの音がすぐ消える＋ちょっとだけカッという雑音"""
    s = tone(f, f * 0.92, dur, "sine", attack=0.001, decay=55)
    s2 = tone(f * 2.6, f * 2.5, dur, "sine", attack=0.001, decay=90)
    nz = lowpass(tone(0, 0, 0.015, "noise", attack=0.0005, decay=300), 0.5)
    out = [a + 0.3 * b for a, b in zip(s, s2)]
    for i, v in enumerate(nz):
        out[i] += v * 0.5
    return out


def tsuzumi(dur=0.5):
    """小鼓（つづみ）っぽい「ぽん」: 音がすっと下がる"""
    return tone(320, 190, dur, "sine", attack=0.002, decay=9)


def taiko(dur=0.45):
    """太鼓の「どん」: 低い音＋にぶい雑音"""
    s = tone(110, 70, dur, "sine", attack=0.002, decay=8)
    nz = lowpass(tone(0, 0, 0.08, "noise", attack=0.001, decay=40), 0.12)
    for i, v in enumerate(nz):
        s[i] += v * 1.2
    return s


def song(name, bpm, beats_per_bar, melody, chords, out_peak=0.55, bright=0.5, perc=None, bass_beats=(0,), arp=True):
    """melody: [(音 or 'R', 拍)]、chords: 小節ごとの (低音, [和音の音])。perc: [(拍, 'don'/'pon'/'kon')] を毎小節"""
    beat = 60 / bpm
    bars = len(chords)
    total = bars * beats_per_bar * beat
    s = buf(total)
    t = 0.0
    for nm, b in melody:
        if nm != "R":
            for one in nm.split("+"):  # "E5+A5" で2音いっしょ
                bend = 0.0
                if one.endswith("^"):  # 「^」は押し手（少し上がる）
                    one, bend = one[:-1], 0.06
                add(s, koto(freq(one), ring=min(2.2, max(1.0, b * beat * 2.2)), bright=bright, bend=bend), t, 0.5, wrap=True)
        t += b * beat
    assert abs(t - total) < 1e-6, f"{name}: メロディの長さ {t / beat} 拍 ≠ {bars * beats_per_bar} 拍"
    for i, (root, notes) in enumerate(chords):
        bar_t = i * beats_per_bar * beat
        for k in bass_beats:  # 低い弦
            add(s, koto(freq(root), ring=2.0, bright=0.2), bar_t + k * beat, 0.32, wrap=True)
        if arp:
            for k, nm in enumerate(notes):  # 和音を小さく分散して鳴らす
                add(s, koto(freq(nm), ring=1.6, bright=0.25), bar_t + (0.5 + k * (beats_per_bar - 0.5) / len(notes)) * beat, 0.16, wrap=True)
        for at, kind in (perc or []):
            snd = {"don": taiko(), "pon": tsuzumi(), "kon": wood(900, 0.08)}[kind]
            add(s, snd, bar_t + at * beat, {"don": 0.35, "pon": 0.22, "kon": 0.12}[kind], wrap=True)
    save(ROOT / "bgm" / f"{name}.wav", s, peak=out_peak)


# ================================================================ 効果音
S = ROOT / "sfx"
save(S / "click.wav", wood(1150, 0.08), 0.55)                 # ボタン: ぽくっ
save(S / "tap.wav", wood(1500, 0.05), 0.3)                    # 会話を送る: ちいさく、こつ
save(S / "pick.wav", koto(freq("A6"), ring=0.35, bright=0.8), 0.45)   # 新芽を摘む・できた: ぴん
ok = buf(0.9)                                                  # いい感じ（2点）: ぽろん
add(ok, koto(freq("D5"), ring=0.8, bright=0.6), 0.0, 0.6)
add(ok, koto(freq("A5"), ring=0.8, bright=0.6), 0.07, 0.5)
save(S / "ok.wav", ok, 0.55)
good = buf(1.3)                                                # ぴったり（3点）: ぽろろん＋鈴
for i, nm in enumerate(["D5", "G5", "A5", "D6"]):
    add(good, koto(freq(nm), ring=1.0, bright=0.7), i * 0.06, 0.55)
add(good, suzu(1.0, 3600, 2), 0.18, 0.18)
save(S / "good.wav", good, 0.6)
save(S / "miss.wav", koto(freq("E3"), ring=0.7, bright=0.3, bend=-0.08), 0.5)   # ちょっとずれた: ぼよん（下がる）
sz = lowpass(tone(0, 0, 0.35, "noise", attack=0.01, decay=9), 0.35)            # おせんべいを返す: じゅっ
save(S / "sizzle.wav", [v * (0.7 + 0.3 * random.random()) for v in sz], 0.35)
save(S / "paper.wav", lowpass(tone(0, 0, 0.16, "noise", decay=22), 0.55), 0.4)   # カードをめくる: かさっ
save(S / "pon.wav", tsuzumi(0.4), 0.55)                        # 始まり・置く: ぽん
save(S / "suzu.wav", suzu(1.4, 3300, 4), 0.5)                  # レアの飾り・気づき: しゃらん
msg = buf(0.8)                                                 # メッセージが届いた: ぴこん（琴2音）
add(msg, koto(freq("E6"), ring=0.6, bright=0.8), 0.0, 0.6)
add(msg, koto(freq("B6"), ring=0.7, bright=0.8), 0.12, 0.6)
save(S / "msg.wav", msg, 0.5)
star = buf(1.6)                                                # 結果の★: 上がっていく琴
for i, nm in enumerate(["D5", "E5", "G5", "A5", "B5", "D6"]):
    add(star, koto(freq(nm), ring=1.1, bright=0.6), i * 0.075, 0.5)
save(S / "star.wav", star, 0.55)
jg = buf(3.4)                                                  # 免許皆伝・合格: ぽん・ぽん・琴のフレーズ・鈴
add(jg, tsuzumi(0.5), 0.0, 0.5)
add(jg, tsuzumi(0.5), 0.3, 0.5)
for at, nm in [(0.6, "A4"), (0.78, "D5"), (0.96, "E5"), (1.14, "G5"), (1.32, "A5"), (1.6, "D5+A5+D6")]:
    for one in nm.split("+"):
        add(jg, koto(freq(one), ring=1.8, bright=0.6), at, 0.5)
add(jg, koto(freq("D3"), ring=1.8, bright=0.2), 1.6, 0.4)
add(jg, suzu(1.6, 3400, 4), 1.6, 0.25)
save(S / "jingle.wav", jg, 0.6)
door = buf(1.0)                                                # 隠し師匠に気づいた: ぽろろん（下から）
for i, nm in enumerate(["E4", "F4", "A4", "B4", "E5"]):
    add(door, koto(freq(nm), ring=0.9, bright=0.5), i * 0.09, 0.5)
save(S / "secret.wav", door, 0.55)

# ================================================================ BGM（どれもループ）
# お店・お話（昼）: ヨナ抜き（D E F# A B）の明るい琴。4拍子・ゆったり。8小節でひとまわり
DAY_CHORDS = [
    ("D3", ["D4", "A4", "D5"]), ("B2", ["B3", "F#4", "B4"]), ("G2", ["G3", "D4", "B4"]), ("A2", ["A3", "E4", "A4"]),
    ("D3", ["D4", "A4", "D5"]), ("B2", ["B3", "F#4", "B4"]), ("E3", ["E4", "B4", "E5"]), ("A2", ["A3", "E4", "A4"]),
]
DAY_MELODY = [
    ("A5", 1), ("F#5", 0.5), ("E5", 0.5), ("D5", 1), ("E5", 1),
    ("F#5", 1.5), ("A5", 0.5), ("B5", 2),
    ("A5", 1), ("B5", 0.5), ("A5", 0.5), ("F#5", 1), ("E5", 1),
    ("E5", 3), ("R", 1),
    ("D6", 1), ("B5", 0.5), ("A5", 0.5), ("B5", 1), ("A5", 1),
    ("F#5", 1.5), ("E5", 0.5), ("D5", 2),
    ("E5", 1), ("F#5", 1), ("A5", 1), ("B5", 0.5), ("A5", 0.5),
    ("D5", 3), ("R", 1),
]
song("day", 84, 4, DAY_MELODY, DAY_CHORDS, bright=0.55, bass_beats=(0, 2))

# 修行（ミニゲーム）: 同じ音階で、少し速く・軽く。拍子木が「こん」と刻む。じゃましないよう音は少なめ
SHU_CHORDS = [
    ("G2", ["G3", "D4", "G4"]), ("E2", ["E3", "B3", "E4"]), ("C3", ["C4", "G4", "C5"]), ("D3", ["D4", "A4", "D5"]),
    ("G2", ["G3", "D4", "G4"]), ("E2", ["E3", "B3", "E4"]), ("A2", ["A3", "E4", "A4"]), ("D3", ["D4", "A4", "D5"]),
]
SHU_MELODY = [
    ("D5", 0.5), ("E5", 0.5), ("G5", 1), ("R", 1), ("A5", 0.5), ("G5", 0.5),
    ("E5", 1), ("D5", 1), ("R", 2),
    ("E5", 0.5), ("G5", 0.5), ("A5", 1), ("R", 1), ("B5", 0.5), ("A5", 0.5),
    ("A5", 2), ("R", 2),
    ("D6", 0.5), ("B5", 0.5), ("A5", 1), ("R", 1), ("G5", 0.5), ("E5", 0.5),
    ("E5", 1), ("G5", 1), ("R", 2),
    ("A5", 0.5), ("G5", 0.5), ("E5", 1), ("D5", 1), ("E5", 1),
    ("D5", 2), ("R", 2),
]
song("shugyo", 108, 4, SHU_MELODY, SHU_CHORDS, out_peak=0.45, bright=0.5, perc=[(0, "kon"), (2, "kon")], arp=False)

# 帰り道（夕方）・カメのおじいさん: 都節（E F A B C）の、少しさみしくてふしぎな曲。ゆっくり
EVE_CHORDS = [
    ("A2", ["A3", "E4", "A4"]), ("F2", ["F3", "C4", "F4"]), ("A2", ["A3", "E4", "A4"]), ("E2", ["E3", "B3", "E4"]),
    ("A2", ["A3", "E4", "A4"]), ("F2", ["F3", "C4", "F4"]), ("D3", ["D4", "A4", "D5"]), ("E2", ["E3", "B3", "E4"]),
]
EVE_MELODY = [
    ("E5", 1), ("F5", 1), ("A5", 2),
    ("B5", 1), ("C6", 1), ("B5", 1), ("A5", 1),
    ("F5", 1.5), ("E5", 0.5), ("F5", 1), ("A5", 1),
    ("E5", 3), ("R", 1),
    ("A5", 1), ("B5", 1), ("C6", 1), ("E6", 1),
    ("D6", 1.5), ("C6", 0.5), ("B5", 2),
    ("A5", 1), ("F5", 1), ("E5", 1), ("F5", 0.5), ("B4", 0.5),
    ("A4", 3), ("R", 1),
]
song("evening", 66, 4, EVE_MELODY, EVE_CHORDS, out_peak=0.5, bright=0.4)

# お茶会: ヨナ抜きの にぎやかな曲。太鼓・小鼓・拍子木つき。2拍子っぽく弾む
PARTY_CHORDS = [
    ("C3", ["C4", "G4", "C5"]), ("A2", ["A3", "E4", "A4"]), ("F2", ["F3", "C4", "F4"]), ("G2", ["G3", "D4", "G4"]),
    ("C3", ["C4", "G4", "C5"]), ("A2", ["A3", "E4", "A4"]), ("D3", ["D4", "A4", "D5"]), ("G2", ["G3", "D4", "G4"]),
]
PARTY_MELODY = [
    ("C6", 0.5), ("A5", 0.5), ("G5", 0.5), ("A5", 0.5), ("C6", 1), ("D6", 1),
    ("E6", 0.5), ("D6", 0.5), ("C6", 0.5), ("A5", 0.5), ("G5", 2),
    ("A5", 0.5), ("C6", 0.5), ("D6", 0.5), ("C6", 0.5), ("A5", 1), ("G5", 1),
    ("E5", 0.5), ("G5", 0.5), ("A5", 0.5), ("G5", 0.5), ("D5", 2),
    ("E5", 0.5), ("G5", 0.5), ("A5", 0.5), ("C6", 0.5), ("D6", 1), ("E6", 1),
    ("G6", 0.5), ("E6", 0.5), ("D6", 0.5), ("C6", 0.5), ("A5", 2),
    ("G5", 0.5), ("A5", 0.5), ("C6", 0.5), ("D6", 0.5), ("E6", 0.5), ("D6", 0.5), ("C6", 0.5), ("A5", 0.5),
    ("C6", 2), ("G5", 1), ("R", 1),
]
song("party", 100, 4, PARTY_MELODY, PARTY_CHORDS, out_peak=0.55, bright=0.6,
     perc=[(0, "don"), (1, "kon"), (1.5, "pon"), (2, "don"), (3, "kon")], bass_beats=(0, 2))
