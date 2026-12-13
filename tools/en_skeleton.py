# 台本（story/story.txt）から、訳す文（話す人の名前・せりふ・地の文・選択肢）を順番に取り出す。
#   uv run --native-tls -q python -I tools/en_skeleton.py <出力ファイル>
# 出力: 「番号<TAB>日本語」の一覧。英訳は tools/en_story.txt に「番号<TAB>英語」で書き、
# tools/en_merge.py で story/story_en.txt（ja: / en: の組）にまとめる。
import io
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SAY = re.compile(r"^(.+?)「(.*)」$")
CHOICE = re.compile(r"^-\s*「(.*)」\s*->")


def strings():
    seen = []
    names = []
    for line in io.open(ROOT / "story" / "story.txt", encoding="utf-8"):
        line = line.rstrip("\n").strip()
        if not line or line.startswith("#") or line.startswith("*") or line.startswith("@"):
            continue
        m = CHOICE.match(line)
        if m:
            seen.append(m.group(1))
            continue
        # ゲームと同じ決まり: 「 が16文字以内にあり、その前に 。、 がなく、」で終わる行がせりふ
        q = line.find("「")
        if 0 < q <= 16 and line.endswith("」") and "。" not in line[:q] and "、" not in line[:q]:
            who = line[:q]
            if who not in names:
                names.append(who)
            seen.append(line[q + 1:-1])
            continue
        seen.append(line)
    out = []
    for s in names + seen:
        if s not in out:
            out.append(s)
    return out


if __name__ == "__main__":
    with io.open(sys.argv[1], "w", encoding="utf-8", newline="\n") as f:
        for i, s in enumerate(strings(), 1):
            f.write(f"{i}\t{s}\n")
    print(len(strings()))
