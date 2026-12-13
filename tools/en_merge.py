# 台本の英訳（tools/en_story.txt: 「番号<TAB>英語」）を、ゲームが読む story/story_en.txt（ja: / en: の組）にする。
#   uv run --native-tls -q python -I tools/en_merge.py
# 番号は tools/en_skeleton.py が出す順番。台本の日本語を直したら、skeleton を出し直して番号を確かめること。
import io
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from en_skeleton import strings  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
ja = strings()
en = {}
for line in io.open(ROOT / "tools" / "en_story.txt", encoding="utf-8"):
    line = line.rstrip("\n")
    if not line.strip():
        continue
    n, t = line.split("\t", 1)
    en[int(n)] = t
missing = [i for i in range(1, len(ja) + 1) if i not in en]
extra = [i for i in en if i > len(ja)]
with io.open(ROOT / "story" / "story_en.txt", "w", encoding="utf-8", newline="\n") as f:
    f.write("# 台本（story.txt）の英語版。tools/en_merge.py が tools/en_story.txt から作る（ここは直接直さない）。\n")
    f.write("# ららすけ＝ていねいな英国紳士ふう（前作とそろえる）。\n\n")
    for i, s in enumerate(ja, 1):
        if i in en:
            f.write(f"ja: {s}\nen: {en[i]}\n")
print(f"{len(ja)} 文、英訳 {len(en)}、足りない {missing}、多い {extra}")
