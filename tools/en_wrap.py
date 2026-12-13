# 英語版の下ごしらえ（1回だけ使う）: 画面に出る日本語の文字列を Tr.t() / Tr.f() で包む。
#   "日本語 %d" % x            → Tr.f("日本語 %d", x)       （数字や名前を入れる文。入れる名前も訳される）
#   ○○.text = "日本語"          → ○○.text = Tr.t("日本語")
#   ラベル・ボタン・会話・ミニゲームの文字を描くところ → 中で Tr.t()
import io
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
JP = re.compile(r"[　-鿿＀-￯]")
LIT = re.compile(r'"((?:[^"\\]|\\.)*)"')


def take_expr(s, i):
    """s[i:] から、% のうしろの式を1つ取り出す（[...] か、カッコのつりあった式）。終わりの位置を返す"""
    while s[i] == " ":
        i += 1
    depth = 0
    j = i
    inq = False
    while j < len(s):
        c = s[j]
        if inq:
            if c == "\\":
                j += 2
                continue
            if c == '"':
                inq = False
        elif c == '"':
            inq = True
        elif c in "([{":
            depth += 1
        elif c in ")]}":
            if depth == 0:
                break
            depth -= 1
            if depth == 0 and s[i] == "[":
                j += 1
                break
        elif depth == 0 and c in ",\n":
            break
        elif depth == 0 and s[j:j + 4] in (" if ", " els"):
            break
        j += 1
    return i, j


def wrap(src):
    out = []
    pos = 0
    n_f = n_t = 0
    for m in LIT.finditer(src):
        if m.start() < pos:
            continue
        lit = m.group(0)
        if not JP.search(m.group(1)):
            continue
        line_start = src.rfind("\n", 0, m.start()) + 1
        line = src[line_start:m.start()]
        if line.lstrip().startswith("#") or "#" in line.split('"')[0] and line.split('"')[0].count("#"):
            continue
        before = src[max(0, m.start() - 6):m.start()]
        if before.endswith("Tr.t(") or before.endswith("Tr.f("):
            continue
        after = src[m.end():]
        mm = re.match(r"\s*%\s*(?!=)", after)
        if mm:
            a, b = take_expr(src, m.end() + mm.end())
            expr = src[a:b]
            out.append(src[pos:m.start()])
            out.append(f"Tr.f({lit}, {expr})")
            pos = b
            n_f += 1
            continue
        if re.search(r"\.text\s*=\s*$", line):
            out.append(src[pos:m.start()])
            out.append(f"Tr.t({lit})")
            pos = m.end()
            n_t += 1
    out.append(src[pos:])
    return "".join(out), n_f, n_t


def rep(s, a, b):
    assert a in s, a[:60]
    return s.replace(a, b, 1)


for name in ["main", "tea_pick", "dango", "nerikiri", "senbei", "tea_brew", "ranch_help", "daifuku"]:
    p = ROOT / "scenes" / f"{name}.gd"
    s = io.open(p, encoding="utf-8").read()
    s, nf, nt = wrap(s)
    if name == "main":
        s = rep(s, "\tl.text = s\n", "\tl.text = Tr.t(s)\n")
        s = rep(s, "\tb.text = s\n", "\tb.text = Tr.t(s)\n")
        s = rep(s, "\ttalk_name.text = who\n\ttalk_text.text = l[1]\n", "\ttalk_name.text = Tr.t(who)\n\ttalk_text.text = Tr.t(l[1])\n")
    else:
        s = rep(s, "\tdraw_string(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)",
                "\tdraw_string(FONT, p, Tr.t(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)")
    io.open(p, "w", encoding="utf-8", newline="\n").write(s)
    print(name, "Tr.f", nf, "Tr.t", nt)
