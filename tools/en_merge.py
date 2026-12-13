# 台本の英訳チェック: story/story_en.txt（ja: / en: の組）に、台本の文がぜんぶそろっているか。
#   uv run --native-tls -q python -I tools/en_merge.py
# 英訳は story/story_en.txt を直接直す（台本の日本語を直したら、ja: の行も同じに直す）。
# 足りない文・もう台本にない文を出し、ファイルを台本の順番に並べ直す（コメントの見出しは消える）。
import io
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from en_skeleton import strings  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
P = ROOT / "story" / "story_en.txt"
pairs = {}
ja = None
for line in io.open(P, encoding="utf-8"):
    line = line.rstrip("\n")
    if line.startswith("ja: "):
        ja = line[4:].strip()
    elif line.startswith("en: ") and ja is not None:
        pairs[ja] = line[4:].strip()
        ja = None
need = strings()
missing = [s for s in need if s not in pairs]
unused = [s for s in pairs if s not in need]
with io.open(P, "w", encoding="utf-8", newline="\n") as f:
    f.write("# 台本（story.txt）の英語版。ja: の行が台本の文とまったく同じなら、英語のときに en: の文が出る。\n")
    f.write("# 台本を直したら tools/en_merge.py で足りない文を確かめる。ららすけ＝ていねいな英国紳士ふう（前作とそろえる）。\n\n")
    for s in need:
        if s in pairs:
            f.write(f"ja: {s}\nen: {pairs[s]}\n")
print(f"台本 {len(need)} 文 / 英訳あり {len(need) - len(missing)}")
for s in missing:
    print("  英訳がない:", s)
for s in unused:
    print("  もう台本にない（消した）:", s)
