class_name Tr

# ことばの切り替え（前作と同じしくみ）。日本語をそのまま「見出し」にして、英語のときは英語を出す。
#   画面の文字（ボタン・ミニゲーム・結果など） → 下の UI
#   お話の文（台本 story.txt）               → story/story_en.txt（tools/en_merge.py が作る）
# 辞書にない文はそのまま日本語で出る（tools/check_en.gd が見つけてくれる）。
# 数字や名前を入れる文は Tr.f("…%d…", 値) で。入れる名前（文字列）も訳される。

static var lang := "ja"  # "ja" / "en"
static var story_en := {}
static var missing := {}  # 英語のときに辞書になかった文（チェック用）
static var _jp := RegEx.create_from_string("[\\x{3040}-\\x{30ff}\\x{3400}-\\x{9fff}\\x{ff01}-\\x{ff5e}\\x{3001}-\\x{3002}\\x{300c}-\\x{300d}]")


static func has_jp(s: String) -> bool:
	return _jp.search(s) != null


static func t(s: String) -> String:
	if lang == "ja" or s == "":
		return s
	if UI.has(s):
		return UI[s]
	if story_en.is_empty():
		load_story_en()
	if story_en.has(s):
		return story_en[s]
	if not has_jp(s):
		return s.replace("　", " ")
	missing[s] = true
	return s


# "…%d…" % 値 の英語版。値が文字列なら、それも訳す
static func f(fmt: String, args) -> String:
	if lang == "ja":
		return fmt % args
	var a: Array = args if args is Array else [args]
	var b: Array = []
	for v in a:
		b.append(t(v) if v is String else v)
	return t(fmt) % b


static func load_story_en() -> void:
	var fa := FileAccess.open("res://story/story_en.txt", FileAccess.READ)
	if fa == null:
		return
	var ja := ""
	while not fa.eof_reached():
		var l := fa.get_line()
		if l.begins_with("ja: "):
			ja = l.substr(4).strip_edges().replace("\\n", "\n")
		elif l.begins_with("en: ") and ja != "":
			story_en[ja] = l.substr(4).strip_edges().replace("\\n", "\n")
			ja = ""


const UI := {
	# ---- タイトル・メニュー
	"くま紳士の\n和菓子修行": "The Bear Gentleman's\nWagashi Lessons",
	"もみじさんのお店で、7日間の修行": "Seven days of training at Momiji's shop",
	"はじめる": "Start",
	"練習（修行だけ遊ぶ）": "Practice (lessons only)",
	"練習": "Practice",
	"はじまりのお話": "The Opening Story",
	"もみじさんのお店に来るまでのお話を、もう一度見る？": "Watch the story of how you came to Momiji's shop again?",
	"お話を見る": "Watch the story",
	"とばして、修行から始める": "Skip to the training",
	"午前と午後に1回ずつ、行き先を選べるよ。\n「ふつう」以上で★3を取ると皆伝試験に挑戦できて、合格すると免許皆伝！": "Each morning and afternoon, choose where to go.\nGet ★3 on Normal or higher to unlock the Mastery Exam. Pass it to earn full mastery!",
	"タイトルへ": "Back to title",
	"日本語": "日本語",
	"もどる": "Back",
	"つぎへ": "Next",
	"とじる": "Close",
	"タップで次へ": "Tap to continue",
	"メッセージ": "Message",
	"（%sの絵）": "(%s)",
	# ---- 修行の名前・もみじのひとこと
	"お茶摘み": "Tea Picking",
	"お団子": "Dango",
	"練り切り": "Nerikiri",
	"おせんべい": "Rice Crackers",
	"お茶をいれる": "Brewing Tea",
	"新芽だけを、やさしく摘んでくださいね": "Please pick only the new buds, gently.",
	"生地はくるくる、まんまるに。串はまっすぐ、まん中に": "Roll the dough nice and round. Skewer it straight through the middle.",
	"見本をよーく見て。色と、花びらの切れ目と、まん中の花芯ですよ": "Look closely at the sample: the color, the petal cuts, and the stamen.",
	"きつね色になったら、くるっと。仕上げはお醤油をぬりぬり": "Flip them when golden brown. Finish with a brush of soy sauce.",
	"お茶によって、ちょうどいいお湯の温度がちがうんですよ": "Each tea likes a different water temperature.",
	"はちみつだれのお団子": "Honey-glazed dango",
	"卵せんべい": "Egg rice crackers",
	"やさしい": "Easy",
	"ふつう": "Normal",
	"むずかしい": "Hard",
	"皆伝試験": "Mastery Exam",
	"免許皆伝": "Mastered",
	"試験に挑戦できる": "Exam unlocked",
	"まだ": "Not yet",
	# ---- 日付・行き先
	"午前": "Morning",
	"午後": "Afternoon",
	"%d日目　%s　　（のこり %d 回）": "Day %d  %s   (%d turns left)",
	"どこへ行く？": "Where to?",
	"%s　　%s": "%s   %s",
	"カードショップ": "Card Shop",
	"コマさんの牧場": "Koma's Ranch",
	"喫茶店": "Cafe",
	"免許皆伝: %d / 5": "Mastered: %d / 5",
	"もみじ「%s」": "Momiji: \"%s\"",
	"　（さいこう ★%d）": "  (best ★%d)",
	"皆伝試験（合格ずみ）": "Mastery Exam (passed)",
	"皆伝試験（ふつう以上で★3）": "Mastery Exam (★3 on Normal+)",
	# ---- 結果
	"合格！ %s 免許皆伝": "Passed! %s mastered",
	"おしい…不合格": "So close... not passed",
	"皆伝試験に挑戦できるようになった！": "The Mastery Exam is now unlocked!",
	"お茶会用のお茶っ葉が手に入った！": "You got tea leaves for the tea party!",
	"%s（%s）\n\n": "%s (%s)\n\n",
	"合格！": "Passed!",
	"お手伝い\n\n": "Ranch Help\n\n",
	"成功！": "Success!",
	"失敗…": "Failed...",
	"ひみつの大福\n\n": "Secret Daifuku\n\n",
	# ---- 7日間の記録
	"%d日目%s 寄り道（準備中）": "Day %d %s: Detour",
	"%d日目%s 喫茶店（妹ぐまを誘った）": "Day %d %s: Cafe (invited Little Sis)",
	"%d日目%s 喫茶店": "Day %d %s: Cafe",
	"%d日目%s %s（%s）★%d%s": "Day %d %s: %s (%s) ★%d%s",
	"　合格": "  Passed",
	"%d日目%s 牧場": "Day %d %s: Ranch",
	"%d日目%s 牧場のお手伝い（%s）": "Day %d %s: Ranch help (%s)",
	"成功": "success",
	"失敗": "failed",
	"%d日目%s カードショップ（わらび餅）": "Day %d %s: Card Shop (warabi mochi)",
	"%d日目%s カードショップ": "Day %d %s: Card Shop",
	"%d日目%s カードショップ（特別オリパ）": "Day %d %s: Card Shop (special pack)",
	"%d日目%s 帰り道でカメの大師匠に出会った": "Day %d %s: Met Grand Master Turtle on the way home",
	"お茶会（メイン: %s）": "Tea party (main sweet: %s)",
	"もみじのお菓子": "Momiji's sweets",
	# ---- お茶会・まとめ
	"どれもよくできた！\nメインのお菓子はどれにする？": "They all turned out great!\nWhich should be the main sweet?",
	"おしまい（仮）": "The End",
	"免許皆伝 %d / 5": "Mastered %d / 5",
	"妹ぐま": "Little Sis",
	"コマさん": "Koma",
	"カメのおじいさん": "Old Turtle",
	"カメの大師匠": "Grand Master Turtle",
	"来てくれた人（寄り道）: %s": "Special guests: %s",
	"、": ", ",
	"なし": "none",
	"おまけ: %s　／　飾り: %dこ": "Bonus: %s  /  Decorations: %d",
	"隠し師匠: %s": "Hidden master: %s",
	"カメの大師匠（ひみつの大福）": "Grand Master Turtle (secret daifuku)",
	"？？？": "???",
	"%s：%s（%d回）": "%s: %s (%d tries)",
	"7日間の記録を見る": "See the 7-day log",
	"7日間の記録": "7-Day Log",
	# ---- 練習メニュー
	"牧場のお手伝い": "Ranch Help",
	"ひみつの大福": "Secret Daifuku",
	# ---- 応援オリパ
	"うさぎさんからメッセージ": "A message from Bunny",
	"お茶会応援オリパ、記念の1回目です！": "Here's your very first Tea Party Cheer Pack!",
	"おはようございます！ 今日の応援オリパです。修行、がんばってくださいね": "Good morning! Here's today's cheer pack. Good luck with your training!",
	"おはようございます。今日はなにが出るかな？ どうぞ！": "Good morning. I wonder what you'll get today? Go ahead!",
	"お茶会まで、あと%d日ですね。今日の1枚、引いてください！": "Only %d days until the tea party. Pull today's card!",
	"おはようございます！ 店長もお茶会、楽しみにしてるそうですよ。今日の1枚です": "Good morning! The manager says he's looking forward to the tea party too. Here's today's card.",
	"お店に来てくれたお礼の1回です": "A thank-you pull for coming to the shop.",
	"うさぎさん「%s」": "Bunny: \"%s\"",
	"お茶会応援オリパ\n\n？\n\nタップしてめくる": "Tea Party Cheer Pack\n\n?\n\nTap to open",
	"レア！": "Rare!",
	"すごくレア！！": "Super rare!!",
	"\nこれで全部そろった！": "\nYou've got them all!",
	"一輪挿し": "Bud Vase",
	"のれん": "Noren Curtain",
	"風鈴": "Wind Chime",
	"ちょうちん": "Paper Lanterns",
	"和傘": "Paper Umbrella",
	"掛け軸": "Hanging Scroll",
	# ---- わらび餅
	"お家に帰って、さっそくわらび餅を作ってみよう": "Back home, let's try making warabi mochi right away.",
	"わらび餅づくり（%d / %d）": "Making warabi mochi (%d / %d)",
	"次はどうする？": "What's next?",
	"あれ？ うさぎさん、なんて言ってたっけ…": "Hmm? What did Bunny say again...",
	"わらび餅粉と砂糖と水を、よく混ぜる": "Mix warabi starch, sugar and water well",
	"わらび餅粉だけを電子レンジに入れる": "Microwave the warabi starch alone",
	"わらび餅粉に、きなこを混ぜる": "Mix kinako into the warabi starch",
	"電子レンジで1分温める": "Microwave for 1 minute",
	"電子レンジで10分温める": "Microwave for 10 minutes",
	"冷凍庫で冷やす": "Chill it in the freezer",
	"取り出して混ぜて、もう一度温める": "Take it out, stir, and heat it again",
	"そのまま置いておく": "Just leave it as it is",
	"取り出して、きなこをかける": "Take it out and sprinkle kinako",
	"透明になったら、水で冷やす": "When it turns clear, cool it in water",
	"白いうちに、水で冷やす": "Cool it in water while it's still white",
	"熱いまま、手でこねる": "Knead it by hand while it's hot",
	"ちぎって、きなこをかける": "Tear it up and sprinkle kinako",
	"お醤油をかける": "Pour soy sauce on it",
	"そのままお皿にのせる": "Put it on a plate as it is",
	"%sわらび餅ができた！": "You made %s warabi mochi!",
	"ぷるぷるで透明な": "jiggly, crystal-clear",
	"ちょっとかためだけど、おいしい": "slightly firm but tasty",
	"もちもちの": "soft and chewy",
	"（お茶会に、おまけで出せる）": "(You can serve it at the tea party as a bonus.)",
	"はちみつがけのわらび餅": "Honey warabi mochi",
	"きなこのわらび餅": "Kinako warabi mochi",
	# ---- 帰り道・大福
	"帰り道": "The Way Home",
	"どこからか、いいお茶の香りがする…\nだれかいるのかな？": "The scent of fine tea drifts from somewhere...\nIs someone there?",
	"また、あのお茶の香り…\n道のどこかに、だれかいる気がする": "That scent of tea again...\nSomeone seems to be somewhere along the path.",
	"お家に帰る": "Go home",
	"ふっくらおいしい": "plump and tasty",
	"まんまるできれいな": "perfectly round and pretty",
	# ---- 名前（会話の名前は story_en.txt）
	"ららすけ": "Lalasuke",
	"もみじ": "Momiji",
	"うさぎ": "Bunny",
	"コマ": "Koma",
	# ---- ミニゲーム（共通）
	"合格: %d 点以上": "To pass: %d+ points",
	"もう少し": "Almost",
	"いい感じ": "Nice",
	"ちょうどいい！": "Just right!",
	"ちょうどいい色": "Just-right color",
	"%s　%s": "%s  %s",
	# お茶摘み
	"摘んだ新芽 %d こ": "Buds picked: %d",
	"ミス %d 回": "Misses: %d",
	"%s　摘んだ新芽 %d": "%s  Buds %d",
	"ミス %d": "Miss %d",
	"合格: %d こ以上・ミス %d 回まで": "To pass: %d+ buds, %d misses max",
	"明るい黄緑の新芽だけ摘んでね": "Pick only the bright green buds",
	"（濃い緑の古い葉はだめ）": "(Not the old dark green leaves)",
	# お団子
	"緑": "green",
	"白": "white",
	"ピンク": "pink",
	"まんまる！": "So round!",
	"ずれちゃった": "Off target",
	"ぴったり！": "Perfect!",
	"ちょっとずれた": "A bit off",
	"できたお団子 %d / 3 こ": "Dango made: %d / 3",
	"まっすぐ度 %d / 9 点": "Straightness: %d / 9",
	"%s　お団子 %d / 3": "%s  Dango %d / 3",
	"合格: 3こ作って %d 点以上": "To pass: make 3, %d+ points",
	"生地をくるくるなぞって丸めてね": "Trace circles to roll the dough",
	"丸めたら、串のまん中でタップ": "Then tap when it's at the skewer's center",
	"%sの生地を、くるくる丸めて": "Roll the %s dough round and round",
	"串のまん中に来たらタップ！": "Tap when it reaches the skewer!",
	# 練り切り
	"桜": "Cherry Blossom",
	"梅": "Plum Blossom",
	"桔梗": "Bellflower",
	"菊": "Chrysanthemum",
	"椿": "Camellia",
	"いい色！": "Nice color!",
	"ちょっと違う色かも…": "Hmm, wrong color...",
	"切れ目がばらばら…": "Uneven cuts...",
	"きれいにそろった！": "Beautifully even!",
	"%sの練り切り": "%s nerikiri",
	"色 %d・切れ目 %d・花芯 %d（%d / 9 点）": "Color %d, Cuts %d, Stamen %d (%d / 9)",
	"見本": "Sample",
	"？": "?",
	"%s　%sの練り切り": "%s  %s nerikiri",
	"見本と同じ練り切りを作ってね": "Make a nerikiri just like the sample",
	"\n（見本はとちゅうで隠れるよ）": "\n(The sample hides partway through)",
	"（見本はとちゅうで隠れるよ）": "(The sample hides partway through)",
	"1. 見本と同じ色の生地をえらんでね": "1. Choose dough the same color as the sample",
	"2. 外から中へなぞって切れ目を入れてね\n（%d / %d）": "2. Swipe from outside in to cut the petals\n(%d / %d)",
	"3. まん中をタップして花芯をのせてね": "3. Tap the center to place the stamen",
	# おせんべい
	"こげちゃった…": "Burnt...",
	"まだ早いかな": "Too soon",
	"いい色": "Nice color",
	"ちょっと白い": "A bit pale",
	"ちょっと濃い": "A bit dark",
	"生焼け…": "Undercooked...",
	"こげ気味…": "A bit burnt...",
	"焼き加減 %d / %d 点": "Grilling: %d / %d",
	"お醤油 %d ％": "Soy sauce: %d%%",
	"できばえ %d ％": "Quality: %d%%",
	"つやつや！": "Glossy!",
	"できあがり": "Done",
	"%s　焼けた %d / %d 枚": "%s  Grilled %d / %d",
	"合格: できばえ %d ％以上": "To pass: %d%%+ quality",
	"きつね色になったらタップしてひっくり返してね": "Tap to flip when golden brown",
	"裏もきつね色になったら、もう一回タップ": "Tap again when the other side is golden",
	"仕上げ: はけでお醤油をぬってね（なぞる）": "Finish: brush on soy sauce (swipe)",
	# お茶をいれる
	"ほうじ茶": "Roasted tea",
	"煎茶": "Sencha",
	"玉露": "Gyokuro",
	"熱すぎたかも…": "Too hot, maybe...",
	"冷めすぎたかも…": "Too cool, maybe...",
	"いい香り": "Lovely aroma",
	"まだ薄いかな…": "Still weak...",
	"ちょっと苦いかも…": "A bit bitter...",
	"ばらばら…": "Uneven...",
	"ぴったりそろった！": "Perfectly even!",
	"温度 %d・蒸らし %d・そろい方 %d（%d / 9 点）": "Temp %d, Steep %d, Pour %d (%d / 9)",
	"きゅうすへ": "To teapot",
	"湯のみに移す": "Pour into cup",
	"きゅうすのお茶": "Tea in the pot",
	"%sは %d℃ くらいのお湯で\n湯のみに移すと、お湯が冷めるよ": "%s likes water around %d°C.\nPour it into a cup to cool it down.",
	"1. %d℃ くらいになったら、きゅうすへ": "1. At about %d°C, pour into the teapot",
	"2. 茶葉が開いたら、タップ": "2. Tap when the leaves open",
	"3. 湯のみを長押しして注いでね\n（3つの量をそろえよう）": "3. Hold a cup to pour\n(Make all three even)",
	# 牧場のお手伝い
	"小": "S",
	"ひび": "Cracked",
	"大": "L",
	"お手伝い": "Ranch Help",
	"よし！": "Good!",
	"ひびが入ってた…": "That one was cracked...",
	"あれ、ちがうかも": "Hmm, wrong one",
	"合ってる！": "Correct!",
	"あれ…？": "Huh...?",
	"わけた卵 %d / %d こ（まちがい %d）": "Eggs sorted: %d / %d (mistakes %d)",
	"帳簿 %d / 2 問 正解": "Ledger: %d / 2 correct",
	"帳簿": "Ledger",
	"大きい": "large",
	"小さい": "small",
	"コマさん「%s卵は、何こだった？」": "Koma: \"How many %s eggs were there?\"",
	"（かごを見て数えてね）": "(Count them in the baskets)",
	"大 … %s": "L ... %s",
	"小 … %s": "S ... %s",
	"お手伝い　卵 %d / %d": "Ranch Help  Eggs %d / %d",
	"卵を大きさでわけて、かごへ入れてね": "Sort the eggs by size into the baskets",
	"ひびの入った卵は、まん中の箱へ": "Cracked eggs go in the middle box",
	"卵を引っぱって、かごへ": "Drag the egg into a basket",
	# ひみつの大福
	"もうちょっとまん中へ": "A little closer to the center",
	"まんまる、きれい！": "Round and lovely!",
	"いい感じ！": "Nice!",
	"ちょっといびつ…": "A bit lopsided...",
	"できた大福 %d / %d こ": "Daifuku made: %d / %d",
	"きれいさ %d / %d 点": "Neatness: %d / %d",
	"ひみつの大福　%d / %d こ": "Secret Daifuku  %d / %d",
	"おもちの端を、まん中のあんこへ": "Fold the mochi over the bean paste",
	"引っぱって包んでね（6か所）": "Drag to wrap it (6 edges)",
	"端を、まん中の丸へ引っぱって": "Drag the edges to the center circle",
}
