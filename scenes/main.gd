extends Node2D
# 本編の骨組み: タイトル → はじまりのお話 → 7日間（午前・午後）の行き先選び → お茶会エンディング。
# 会話は仮。寄り道は喫茶店（妹ぐま）だけ。ほかは「準備中」で1回分使うだけ。あとで中身（お話・絵・寄り道）を足していく。
# タイトルから「練習」で、修行だけ遊べる（ひみつの大福・お手伝いは本編で出会ってから）。

const GAMES := {
	"tea": {"name": "お茶摘み", "script": preload("res://scenes/tea_pick.gd"),
		"hint": "新芽だけを、やさしく摘んでくださいね"},
	"dango": {"name": "お団子", "script": preload("res://scenes/dango.gd"),
		"hint": "生地はくるくる、まんまるに。串はまっすぐ、まん中に"},
	"neri": {"name": "練り切り", "script": preload("res://scenes/nerikiri.gd"),
		"hint": "見本をよーく見て。色と、花びらの切れ目と、まん中の花芯ですよ"},
	"senbei": {"name": "おせんべい", "script": preload("res://scenes/senbei.gd"),
		"hint": "きつね色になったら、くるっと。仕上げはお醤油をぬりぬり"},
	"brew": {"name": "お茶をいれる", "script": preload("res://scenes/tea_brew.gd"),
		"hint": "お茶によって、ちょうどいいお湯の温度がちがうんですよ"},
}
const ORDER := ["tea", "dango", "neri", "senbei", "brew"]
const LV_ORDER := ["easy", "normal", "hard", "exam"]
const SWEETS := ["dango", "neri", "senbei"]   # お茶会のメインになれるお菓子
const HELP := preload("res://scenes/ranch_help.gd")   # 牧場のお手伝い
# 牧場の材料をもらったあとのお菓子の名前
const RANCH_NAMES := {"dango": "はちみつだれのお団子", "senbei": "卵せんべい"}
const RANCH_HINTS := {
	"senbei": "もっといい卵があれば、卵せんべいにできるんですけど…",
	"dango": "はちみつがあれば、はちみつだれのお団子も作れるのに…",
}
const DAYS := 7
const SLOT_NAMES := ["午前", "午後"]
# お客さんと好きなもの（仮）
const GUESTS := [
	{"name": "うさぎさん", "fav": "neri"},
	{"name": "たぬきさん", "fav": "dango"},
	{"name": "きつねさん", "fav": "brew"},
	{"name": "ふくろうさん", "fav": "brew"},
	{"name": "ポン吉", "fav": "senbei"},
]

const INK := Color("3a2a20")
const BROWN := Color("5a4636")
const ACCENT := Color("a0522d")
const PAPER := Color("f3ead2")

var ui: CanvasLayer
var screen: Control
var game: Node2D
var mode := "game"          # game（本編）/ test（修行だけ）
var day := 1
var slot := 0
var prog := {}              # id -> {"best": {lv: ★}, "exam_ok": bool, "master": bool, "tries": int}
var log_lines: Array = []   # 遊んだ記録（エンディングのまとめ用）
# 妹ぐま: 7日間で2回だけ、合図が出た回に喫茶店へ行くと会えて、お茶会に誘える
var imo_slots: Array = []   # 合図が出る回（0＝1日目午前 … 13＝7日目午後）
var imo_joined := false
var imo_signals := 0        # 合図を何回見たか（1回目はわかりやすい言葉にする）
# 牧場: お手伝いに成功すると卵とはちみつ（お団子・おせんべいが1段アップ）＋コマさんがお茶会に来る
var ranch_done := false
var ranch_tries := 0
# カードショップ: はじめて行くと、わらび餅の作り方を教わる＋「お茶会応援オリパ」がはじまる
# 次の日から毎朝、うさぎさんからメッセージが来て1回引ける。お店に行くと特別にもう1回
var shop_visits := 0
var oripa_day := 0          # さいごにメッセージで引いた日（0＝まだ会員じゃない）
var oripa_started := false  # 応援オリパのメッセージが届いたか
var oripa_complete_told := false   # コンプリートの朝のメッセージを出したか（出すのは1回だけ）
var decor: Array = []       # 当たった飾りの名前（かぶりもそのまま）
var warabi := ""            # できたわらび餅（"" はまだ）
var warabi_step := 0
var warabi_miss := 0
# 隠し師匠（カメのおじいさん）: お茶をいれるで免許皆伝したあと、★3のおいしいお茶をいれた帰り道に現れる
var kame_met := false
var kame_seen := 0          # 帰り道で見かけた回数
var daifuku := ""           # ひみつの大福のできばえ（"" はまだ）
var daifuku_stars := 0
var party_main := ""        # お茶会のメインのお菓子（"" は、もみじが用意）
var seen_first := {}        # はじめての修行の説明を見たか
var talk_lines: Array = []
var talk_i := 0
var talk_cb: Callable
var talk_name: Label
var talk_text: Label


# ---- セーブ（ブラウザに残る小さなメモ）: 遊んだことがあるか・練習に出してよいもの
const SAVE_PATH := "user://save.cfg"
var save := ConfigFile.new()
var skip_intro := false


func seen(key: String) -> bool:
	return bool(save.get_value("seen", key, false))


func mark_seen(key: String) -> void:
	if seen(key):
		return
	save.set_value("seen", key, true)
	save.save(SAVE_PATH)


func _ready() -> void:
	save.load(SAVE_PATH)
	# ことば: えらんだことがあればそれ、なければブラウザの言語（日本語以外なら英語）
	Tr.lang = str(save.get_value("seen", "lang", "ja" if OS.get_locale_language() == "ja" else "en"))
	_load_story()
	ui = CanvasLayer.new()
	add_child(ui)
	var top := CanvasLayer.new()
	top.layer = 5
	add_child(top)
	sound_btn = Button.new()
	sound_btn.text = "♪"
	sound_btn.position = Vector2(652, 10)
	sound_btn.size = Vector2(58, 54)
	sound_btn.add_theme_font_size_override("font_size", 28)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		sound_btn.add_theme_color_override(k, INK)
	sound_btn.add_theme_stylebox_override("normal", _sbox(Color(1, 0.95, 0.86, 0.85), ACCENT))
	sound_btn.add_theme_stylebox_override("hover", _sbox(Color(1, 0.91, 0.76, 0.9), ACCENT))
	sound_btn.add_theme_stylebox_override("pressed", _sbox(Color(0.96, 0.85, 0.66, 0.9), ACCENT))
	sound_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	sound_btn.pressed.connect(_toggle_sound)
	top.add_child(sound_btn)
	_title()


var sound_btn: Button


# 修行中は時間のバーとかさならないよう、♪ボタンをかくす
func _process(_d: float) -> void:
	if sound_btn:
		sound_btn.visible = not (is_instance_valid(game) and game.is_inside_tree() and not game.is_queued_for_deletion())


func _toggle_sound() -> void:
	Snd.toggle()
	sound_btn.text = "♪" if Snd.on else "×"
	sound_btn.modulate = Color.WHITE if Snd.on else Color(1, 1, 1, 0.55)


# ---------------- 画面の部品 ----------------

func _clear() -> Control:
	if is_instance_valid(screen):
		screen.queue_free()
	screen = Control.new()
	screen.size = Vector2(720, 1280)
	ui.add_child(screen)
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.size = Vector2(720, 1280)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(bg)
	return screen


func _vbox(y: float, sep := 14) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.position = Vector2(60, y)
	v.size = Vector2(600, 0)
	v.add_theme_constant_override("separation", sep)
	screen.add_child(v)
	return v


func _label(s: String, size: int, col := INK) -> Label:
	var l := Label.new()
	l.text = Tr.t(s)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(600, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(s: String, size := 30, h := 88.0) -> Button:
	var b := Button.new()
	b.text = Tr.t(s)
	b.custom_minimum_size = Vector2(600, h)
	b.add_theme_font_size_override("font_size", size)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, INK)
	b.add_theme_color_override("font_disabled_color", Color(0.23, 0.16, 0.12, 0.4))
	b.add_theme_stylebox_override("normal", _sbox(Color("fff3dc"), ACCENT))
	b.add_theme_stylebox_override("hover", _sbox(Color("ffe9c2"), ACCENT))
	b.add_theme_stylebox_override("pressed", _sbox(Color("f5d9a8"), ACCENT))
	b.add_theme_stylebox_override("disabled", _sbox(Color("eee6d6"), Color("c9b79a")))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(Snd.sfx.bind("click"))
	return b


func _sbox(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(3)
	s.set_corner_radius_all(16)
	s.content_margin_left = 12
	s.content_margin_right = 12
	return s


# ---------------- 会話（仮） ----------------
# lines: [[話す人, せりふ], ...]。画面のどこをタップしても次へ。最後まで行ったら cb をよぶ

func _talk(lines: Array, cb: Callable) -> void:
	_clear()
	talk_lines = lines
	talk_i = 0
	talk_cb = cb
	_hud()
	# 立ち絵のかわりの札（絵はあとで）
	var pic := _label("", 40, Color("b09a80"))
	pic.name = "pic"
	pic.position = Vector2(60, 420)
	screen.add_child(pic)
	# 背景（台本の @bg。ラベルに @bg がないときは前の背景のまま）
	var bgr := TextureRect.new()
	bgr.name = "bg_img"
	bgr.position = Vector2(0, BG_Y)
	bgr.size = Vector2(720, 540)
	bgr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bgr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bgr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(bgr)
	screen.move_child(bgr, 1)   # うすい紙の色のすぐ上
	_apply_bg()
	# 立ち絵（話している人。絵がない人は「（○○の絵）」の札）
	var ch := TextureRect.new()
	ch.name = "ch"
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(ch)
	# 一枚絵（お茶会のお菓子など。台本の @pic）
	var pl := Control.new()
	pl.name = "pic_layer"
	pl.position = Vector2(0, BG_Y)
	pl.size = Vector2(720, 540)
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(pl)
	var panel := Panel.new()
	panel.position = Vector2(30, 840)
	panel.size = Vector2(660, 360)
	var st := _sbox(Color(1, 0.98, 0.94, 0.97), BROWN)
	st.set_border_width_all(4)
	panel.add_theme_stylebox_override("panel", st)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(panel)
	talk_name = _label("", 32, ACCENT)
	talk_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	talk_name.position = Vector2(60, 860)
	screen.add_child(talk_name)
	talk_text = _label("", 32)
	talk_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	talk_text.position = Vector2(60, 915)
	screen.add_child(talk_text)
	var mark := _label("タップで次へ", 22, Color("8a6a5a"))
	mark.name = "mark"
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mark.position = Vector2(60, 1150)
	screen.add_child(mark)
	var tap := Button.new()
	tap.flat = true
	tap.size = Vector2(720, 1280)
	tap.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	tap.pressed.connect(talk_next)
	tap.name = "tap"
	screen.add_child(tap)
	_show_line()


func _show_line() -> void:
	var l: Array = talk_lines[talk_i]
	var who: String = l[0]
	if who.ends_with("（メッセージ）") and (talk_i == 0 or talk_lines[talk_i - 1][0] != who):
		Snd.sfx("msg")
	talk_name.text = Tr.t(who)
	talk_text.text = Tr.t(l[1])
	if l.size() > 2 and l[2] != "":
		cur_bg = l[2]
		_apply_bg()
	Snd.bgm(BG_MUSIC.get(cur_bg, "day"))
	_set_pic(l[3] if l.size() > 3 else "")
	var pic: Label = screen.get_node("pic")
	var ch: TextureRect = screen.get_node("ch")
	var msg := who.ends_with("（メッセージ）")
	_set_wipe(CH_FILES.get(who, "") if msg else "")
	# メッセージのときは、まん中にスマホを見ているららすけ。送り主は左上のワイプに
	var tex := ch_texture("ららすけ" if msg else who)
	if tex:
		ch.texture = tex
		ch.size = tex.get_size()
		ch.position = Vector2(360 - tex.get_width() / 2.0, 830 - tex.get_height())
		ch.visible = true
		pic.text = ""
	elif who != "":
		pic.text = Tr.f("（%sの絵）", who)
	else:
		pic.text = ""
	# 地の文のときは、ひとつ前の立ち絵をそのまま出しておく
	# お菓子などの一枚絵が出ているあいだは、立ち絵はかくす（絵のうしろからはみ出さないように）
	var has_pic: bool = l.size() > 3 and l[3] != ""
	if has_pic:
		ch.visible = false
		pic.text = ""
	elif ch.texture:
		ch.visible = true


# メッセージの送り主を、左上の小さな丸い枠（ワイプ）に顔だけ出す。"" で消す
func _set_wipe(file: String) -> void:
	var old := screen.get_node_or_null("wipe")
	if file == "":
		if old:
			old.queue_free()
		return
	if old and old.get_meta("file", "") == file:
		return
	if old:
		old.queue_free()
	var tex: Texture2D = load("res://art/ch/%s.png" % file)
	var w := Panel.new()
	w.name = "wipe"
	w.set_meta("file", file)
	w.position = Vector2(24, BG_Y + 20)
	w.size = Vector2(200, 200)
	w.clip_contents = true
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := _sbox(Color("fffaf2"), ACCENT)
	st.set_border_width_all(5)
	st.set_corner_radius_all(28)
	st.shadow_color = Color(0, 0, 0, 0.3)
	st.shadow_size = 8
	w.add_theme_stylebox_override("panel", st)
	screen.add_child(w)
	# 顔のあたり（立ち絵の上のほう）が枠に入るように、少し大きめにして上をあわせる
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.texture = tex
	var k := 190.0 / tex.get_width()
	t.size = tex.get_size() * k
	t.position = Vector2(100 - t.size.x / 2, -38)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.add_child(t)
	var cap := _label("メッセージ", 20, Color("fff6e0"))
	cap.custom_minimum_size = Vector2(200, 0)
	var bar := ColorRect.new()
	bar.color = Color(0.63, 0.32, 0.18, 0.9)
	bar.position = Vector2(0, 166)
	bar.size = Vector2(200, 34)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.add_child(bar)
	cap.position = Vector2(0, 167)
	w.add_child(cap)
	var rim := Panel.new()   # 枠線は絵の上に重ねる（中の絵で隠れないように）
	rim.size = w.size
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rs := _sbox(Color(0, 0, 0, 0), ACCENT)
	rs.set_border_width_all(5)
	rs.set_corner_radius_all(28)
	rim.add_theme_stylebox_override("panel", rs)
	w.add_child(rim)
	w.pivot_offset = w.size / 2
	w.scale = Vector2(0.8, 0.8)
	create_tween().tween_property(w, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# 話す人の名前 → 立ち絵（art/ch/）
const CH_FILES := {
	"もみじ": "momiji", "マスター": "hitsuji", "ひつじマスター": "hitsuji", "妹ぐま": "imouto",
	"うさぎ": "usagi", "うさぎ（メッセージ）": "usagi", "コマ": "uma", "たぬき": "tanuki",
	"ポン吉": "ponkichi", "きつね": "kitsune", "ふくろう": "fukurou", "ららすけ": "kuma",
	"カメのおじいさん": "kame", "カメの大師匠": "kame",
}
var ch_cache := {}
const TRAIN_BG := {"tea": "tea_field", "dango": "momiji_kitchen", "neri": "momiji_kitchen", "senbei": "momiji_kitchen", "brew": "momiji_shop"}
const BG_MUSIC := {"way_home": "evening", "home": "evening", "momiji_shop_party": "party"}  # 背景ごとの曲（ないものは day）
const BG_Y := 290.0          # 背景の帯（720×540）の上のはし。立ち絵の足もと（830）にそろう
var cur_bg := ""             # いまの背景（art/bg/<名前>.jpg。ないときは紙の色のまま）


func _apply_bg() -> void:
	if not is_instance_valid(screen):
		return
	var bgr := screen.get_node_or_null("bg_img") as TextureRect
	if bgr == null:
		return
	var path := "res://art/bg/%s.jpg" % cur_bg
	if cur_bg != "" and not ch_cache.has(path):
		ch_cache[path] = load(path) if ResourceLoader.exists(path) else null
	bgr.texture = ch_cache.get(path) if cur_bg != "" else null
	if cur_bg == "momiji_shop_party":
		bgr.texture = party_texture()


# お茶会の日のお店: 飾りなしの絵に、応援オリパで当たった飾りだけを重ねる（tools/make_party_layers.py で作った絵）
const PARTY_LAYERS := ["noren", "kakejiku", "ichirin", "chochin", "wagasa", "furin"]   # 重ねる順（奥から）
var party_tex: Texture2D
var party_key := "-"


func party_texture() -> Texture2D:
	var have: Array = []
	for img in PARTY_LAYERS:
		for d in DECOR:
			if d.img == img and decor.has(d.name):
				have.append(img)
	var key := ",".join(have)
	if key == party_key and party_tex:
		return party_tex
	var base: Image = (load("res://art/bg/momiji_shop_party_bare.jpg") as Texture2D).get_image()
	base.decompress()
	base.convert(Image.FORMAT_RGBA8)
	for img in have:
		var layer: Image = (load("res://art/bg/party_%s.png" % img) as Texture2D).get_image()
		layer.decompress()
		layer.convert(Image.FORMAT_RGBA8)
		base.blend_rect(layer, Rect2i(Vector2i.ZERO, layer.get_size()), Vector2i.ZERO)
	party_tex = ImageTexture.create_from_image(base)
	party_key = key
	return party_tex


func ch_texture(who: String) -> Texture2D:
	if not CH_FILES.has(who):
		return null
	var file: String = CH_FILES[who]
	# お茶会の日のららすけは、和服（紺の着物＋白いたすき）
	if who == "ららすけ" and cur_bg == "momiji_shop_party":
		file = "kuma_wafuku"
	var path := "res://art/ch/%s.png" % file
	if not ch_cache.has(path):
		ch_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return ch_cache[path]


func talk_next() -> void:
	Snd.sfx("tap")
	talk_i += 1
	if talk_i >= talk_lines.size():
		talk_cb.call()
	else:
		_show_line()


# 日付と、のこり回数
func _hud() -> void:
	if mode != "game" or day > DAYS:
		return
	var left := (DAYS - day) * 2 + (2 - slot)
	var h := _label(Tr.f("%d日目　%s　　（のこり %d 回）", [day, SLOT_NAMES[slot], left]), 30, BROWN)
	h.position = Vector2(60, 40)
	screen.add_child(h)
	# 7日分のめもり
	for d in DAYS:
		for s in 2:
			var c := ColorRect.new()
			var i := d * 2 + s
			var done := i < (day - 1) * 2 + slot
			var now := i == (day - 1) * 2 + slot
			c.color = Color("c9b79a") if done else (ACCENT if now else Color("fff3dc"))
			c.position = Vector2(60 + d * 86 + s * 38, 95)
			c.size = Vector2(34, 16)
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			screen.add_child(c)


# ---------------- タイトル ----------------

func _title() -> void:
	_clear()
	Snd.bgm("day")
	mode = "game"
	# 題名 → 一枚絵（和服のららすけ）→ ひとこと → ボタン
	var tl := _label("くま紳士の\n和菓子修行", 66 if Tr.lang == "ja" else 50, BROWN)
	tl.position = Vector2(60, 110)
	screen.add_child(tl)
	var frame := Panel.new()
	frame.position = Vector2(0, 345)
	frame.size = Vector2(720, 417)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fs := StyleBoxFlat.new()
	fs.bg_color = ACCENT
	frame.add_theme_stylebox_override("panel", fs)
	screen.add_child(frame)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture = load("res://art/pic/title.jpg")
	art.position = Vector2(0, 351)
	art.size = Vector2(720, 405)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(art)
	var sub := _label("もみじさんのお店で、7日間の修行", 30, Color("8a6a5a"))
	sub.position = Vector2(60, 790)
	screen.add_child(sub)
	var v := _vbox(880, 22)
	var b := _button("はじめる", 36, 100)
	b.pressed.connect(new_game)
	v.add_child(b)
	var t := _button("練習（修行だけ遊ぶ）", 28)
	t.pressed.connect(_test_menu)
	v.add_child(t)
	var lg := _button("English" if Tr.lang == "ja" else "日本語", 26, 70)
	lg.custom_minimum_size = Vector2(300, 70)
	lg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lg.pressed.connect(func():
		Tr.lang = "en" if Tr.lang == "ja" else "ja"
		save.set_value("seen", "lang", Tr.lang)
		save.save(SAVE_PATH)
		_title())
	v.add_child(lg)


# ---------------- 本編 ----------------

func new_game() -> void:
	mode = "game"
	day = 1
	slot = 0
	log_lines.clear()
	prog.clear()
	imo_joined = false
	ranch_done = false
	ranch_tries = 0
	shop_visits = 0
	oripa_day = 0
	oripa_started = false
	oripa_complete_told = false
	decor.clear()
	warabi = ""
	kame_met = false
	kame_seen = 0
	daifuku = ""
	imo_signals = 0
	# 前半（2〜4日目）と後半（5〜6日目）に1回ずつ、午前か午後
	imo_slots = [(randi_range(2, 4) - 1) * 2 + randi_range(0, 1),
		(randi_range(5, 6) - 1) * 2 + randi_range(0, 1)]
	for id in ORDER:
		prog[id] = {"best": {}, "exam_ok": false, "master": false, "tries": 0}
	seen_first.clear()
	party_main = ""
	daifuku_stars = 0
	if seen("intro"):
		_ask_skip()
		return
	_intro()


# 2回目からは、はじまりのお話をとばせる
func _ask_skip() -> void:
	_clear()
	var v := _vbox(330, 22)
	v.add_child(_label("はじまりのお話", 44, BROWN))
	v.add_child(_label("もみじさんのお店に来るまでのお話を、もう一度見る？", 28, Color("6a5040")))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 40)
	v.add_child(sp)
	var a := _button("お話を見る", 32, 96)
	a.pressed.connect(_intro)
	v.add_child(a)
	var b := _button("とばして、修行から始める", 32, 96)
	b.pressed.connect(func():
		skip_intro = true
		_slot_start())
	v.add_child(b)


func _intro() -> void:
	skip_intro = false
	story("start", _talk.bind([["", "午前と午後に1回ずつ、行き先を選べるよ。\n「ふつう」以上で★3を取ると皆伝試験に挑戦できて、合格すると免許皆伝！"]], _slot_start))


func _slot_start() -> void:
	# 朝いちばんに、うさぎさんからオリパのメッセージ
	if slot == 0 and oripa_day > 0 and oripa_day < day:
		oripa_day = day
		if not oripa_started:
			# 最初のメッセージ: 応援のためのオリパを作ったので、1日1回引いてね
			oripa_started = true
			story("oripa_first", _oripa.bind("うさぎさんからメッセージ", "お茶会応援オリパ、記念の1回目です！", _slot_start))
			return
		if not decor_complete():
			_oripa_morning()
			return
		# 全部そろえた次の朝に1回だけ、お祝いのメッセージ（オリパはなし）。そのあとはメッセージなし
		if not oripa_complete_told:
			oripa_complete_told = true
			story("oripa_complete", _slot_start)
			return
	if day == 1 and slot == 0:
		seen_first["tea"] = true
		mark_seen("intro")   # ここまで来たら、次からはお話をとばせる
		if skip_intro:
			_choose_level("tea")
		else:
			story("first_tea", _choose_level.bind("tea"))
	elif imo_here():
		imo_signals += 1
		story("imo_signal_%d" % mini(imo_signals, 2), _select)
	else:
		_select()


# 朝のうさぎさんのメッセージ＋オリパ1回
func _oripa_morning() -> void:
	var msgs := [
		"おはようございます！ 今日の応援オリパです。修行、がんばってくださいね",
		"おはようございます。今日はなにが出るかな？ どうぞ！",
		Tr.f("お茶会まで、あと%d日ですね。今日の1枚、引いてください！", (DAYS - day + 1)),
		"おはようございます！ 店長もお茶会、楽しみにしてるそうですよ。今日の1枚です",
	]
	_oripa("うさぎさんからメッセージ", msgs[day % msgs.size()], _slot_start)


func slot_index() -> int:
	return (day - 1) * 2 + slot


# この回、喫茶店に妹ぐまがいる？
func imo_here() -> bool:
	return not imo_joined and slot_index() in imo_slots


func _status(id: String) -> String:
	var p: Dictionary = prog[id]
	if p.master:
		return "免許皆伝"
	if p.exam_ok:
		return "試験に挑戦できる"
	var best := ""
	for lv in ["hard", "normal", "easy"]:
		if p.best.has(lv):
			var s: int = p.best[lv]
			best = "%s ★%d" % [Tr.t(GAMES.tea.script.LEVELS[lv].name), s]
			break
	return best if best != "" else "まだ"


func _select() -> void:
	_clear()
	Snd.bgm("day")
	_hud()
	var v := _vbox(150, 12)
	v.add_child(_label("どこへ行く？", 40, BROWN))
	for id in ORDER:
		var b := _button(Tr.f("%s　　%s", [GAMES[id].name, _status(id)]), 28, 104)
		b.pressed.connect(_choose_level.bind(id))
		v.add_child(b)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 16)
	v.add_child(sp)
	var k := _button("カードショップ", 28)
	k.pressed.connect(shop)
	v.add_child(k)
	var r := _button("コマさんの牧場", 28)
	r.pressed.connect(ranch)
	v.add_child(r)
	var c := _button("喫茶店", 28)
	c.pressed.connect(cafe)
	v.add_child(c)
	var m := 0
	for id in ORDER:
		if prog[id].master:
			m += 1
	v.add_child(_label(Tr.f("免許皆伝: %d / 5", m), 28, BROWN))


func _detour() -> void:
	log_lines.append(Tr.f("%d日目%s 寄り道（準備中）", [day, SLOT_NAMES[slot]]))
	_talk([["", "（寄り道はまだ準備中。ここで1回分使ったことにするよ）"]], _advance)


# 喫茶店。合図の回なら妹ぐまがいてお茶会に誘える。いなければひつじマスターとお話（おみやげは仮）
const CAFE_TALKS := [
	["ひつじマスター", "やあ、修行はどうだい？ もみじさん、きみのことをほめていたよ"],
	["ひつじマスター", "お茶会の招待状、みんなに届けておいたよ。楽しみにしてるってさ"],
	["ひつじマスター", "ひと休みも大事だよ。はい、焼きたてのクッキー"],
]


func cafe() -> void:
	if imo_here():
		imo_joined = true
		log_lines.append(Tr.f("%d日目%s 喫茶店（妹ぐまを誘った）", [day, SLOT_NAMES[slot]]))
		story("cafe_imo", _advance)
		return
	log_lines.append(Tr.f("%d日目%s 喫茶店", [day, SLOT_NAMES[slot]]))
	story("cafe_%d" % (randi() % 3 + 1), _advance)


func _choose_level(id: String) -> void:
	if mode == "game" and not seen_first.has(id):
		seen_first[id] = true
		story("first_" + id, _choose_level.bind(id))
		return
	_clear()
	_hud()
	var v := _vbox(160, 14)
	v.add_child(_label(GAMES[id].name, 44, BROWN))
	v.add_child(_label(Tr.f("もみじ「%s」", GAMES[id].hint), 26, Color("6a5040")))
	var p: Dictionary = prog.get(id, {})
	for lv in LV_ORDER:
		var info: Dictionary = GAMES[id].script.LEVELS[lv]
		var txt: String = info.name
		if mode == "game" and p.best.has(lv):
			txt += Tr.f("　（さいこう ★%d）", p.best[lv])
		var b := _button(txt, 30)
		if lv == "exam" and mode == "game":
			if p.master:
				b.text = Tr.t("皆伝試験（合格ずみ）")
				b.disabled = true
			elif not p.exam_ok:
				b.text = Tr.t("皆伝試験（ふつう以上で★3）")
				b.disabled = true
		b.pressed.connect(_play.bind(id, lv))
		v.add_child(b)
	# 1日目の朝のお茶摘みは必ず行く
	if not (mode == "game" and day == 1 and slot == 0):
		var back := _button("もどる", 28, 80)
		back.pressed.connect(_select if mode == "game" else _test_menu)
		v.add_child(back)


func _play(id: String, lv: String) -> void:
	if is_instance_valid(screen):
		screen.queue_free()
	Snd.bgm("shugyo")
	Snd.sfx("pon")
	game = GAMES[id].script.new()
	game.setup(lv)
	game.finished.connect(_on_finished.bind(id))
	add_child(game)


func _on_finished(r: Dictionary, id: String) -> void:
	if is_instance_valid(game):
		game.queue_free()
	Snd.bgm("day")
	if mode == "test":
		_show_result(_result_text(r, id, ""), _test_menu)
		_result_sound(r, false)
		return
	var unlocked := apply_result(id, r)
	_result_sound(r, unlocked)
	# 結果のあとのもみじのひとことは、修行した場所で（台本に @bg がないので、ここで決める）
	cur_bg = TRAIN_BG[id]
	var note := ""
	var after: Array = []        # 結果のあとに流す台本のラベル
	var p: Dictionary = prog[id]
	if r.has("pass"):
		note = Tr.f("合格！ %s 免許皆伝", GAMES[id].name) if r.pass else Tr.t("おしい…不合格")
		after.append("master_" + id if r.pass else "exam_ng")
	elif unlocked:
		note = Tr.t("皆伝試験に挑戦できるようになった！")
		after.append("unlock")
	if id == "tea" and p.tries == 1:
		note += ("\n" if note != "" else "") + Tr.t("お茶会用のお茶っ葉が手に入った！")
	# おせんべい・お団子をはじめて遊んだら、もみじが牧場の材料のことをつぶやく
	if RANCH_HINTS.has(id) and p.tries == 1 and not ranch_done:
		after.append("hint_" + id)
	# おいしいお茶の香りにつられて、帰り道にだれかが…
	var next: Callable = _advance
	if id == "brew" and p.master and r.stars == 3 and not kame_met:
		next = _way_home
	_show_result(_result_text(r, id, note), story_seq.bind(after, next))


func _result_sound(r: Dictionary, unlocked: bool) -> void:
	if r.get("pass", false):
		Snd.sfx("jingle")
	elif r.has("pass"):
		Snd.sfx("miss")
	elif unlocked or r.stars == 3:
		Snd.sfx("star")
	else:
		Snd.sfx("ok")


# 結果を記録する（テストからも呼ぶ）。試験がはじめて解放されたら true
func apply_result(id: String, r: Dictionary) -> bool:
	var unlocked := false
	var p: Dictionary = prog[id]
	p.tries += 1
	var lv: String = r.level
	p.best[lv] = maxi(int(p.best.get(lv, 0)), int(r.stars))
	if lv != "exam" and lv != "easy" and r.stars == 3 and not p.exam_ok:
		p.exam_ok = true
		unlocked = true
	if r.has("pass") and r.pass:
		p.master = true
	log_lines.append(Tr.f("%d日目%s %s（%s）★%d%s", [day, SLOT_NAMES[slot], GAMES[id].name,
		GAMES[id].script.LEVELS[lv].name, r.stars, ("　合格" if r.get("pass", false) else "")]))
	return unlocked


func _result_text(r: Dictionary, id: String, note: String) -> String:
	var s := Tr.f("%s（%s）\n\n", [GAMES[id].name, GAMES[id].script.LEVELS[r.level].name])
	s += lines_text(r.lines)
	s += "\n\n" + "★".repeat(r.stars) + "☆".repeat(3 - r.stars)
	if note != "":
		s += "\n\n" + note
	elif mode == "test" and r.has("pass"):
		s += "\n\n" + Tr.t("合格！" if r.pass else "おしい…不合格")
	return s


# 結果の行（ミニゲームの r.lines）を1行ずつ訳してつなぐ
func lines_text(lines: Array) -> String:
	var out: Array = []
	for l in lines:
		out.append(Tr.t(l))
	return "\n".join(out)


func _show_result(text: String, cb: Callable) -> void:
	_clear()
	_hud()
	var v := _vbox(300, 30)
	v.add_child(_label(text, 34))
	var b := _button("つぎへ" if mode == "game" else "もどる", 32, 96)
	b.pressed.connect(cb)
	v.add_child(b)


func _advance() -> void:
	slot += 1
	if slot >= 2:
		slot = 0
		day += 1
		if day > DAYS:
			_party()
			return
		story("morning_%d" % day, _slot_start)
		return
	_slot_start()


# ---------------- お茶会 ----------------

# お菓子の出来ぐあい（メインを決める用）。免許皆伝がいちばん上
func rating(id: String) -> int:
	var p: Dictionary = prog[id]
	var best := 0
	if p.master:
		best = 20
	else:
		for i in 3:
			var lv: String = LV_ORDER[i]
			if p.best.has(lv) and int(p.best[lv]) > 0:
				best = maxi(best, i * 3 + int(p.best[lv]))
	# 牧場の材料で1段アップ（作ったことがあるお菓子だけ）
	if best > 0 and ranch_done and RANCH_NAMES.has(id):
		best += 1
	return best


func sweet_name(id: String) -> String:
	if ranch_done and RANCH_NAMES.has(id):
		return RANCH_NAMES[id]
	return GAMES[id].name


# ---------------- 牧場 ----------------

func ranch() -> void:
	if ranch_done:
		log_lines.append(Tr.f("%d日目%s 牧場", [day, SLOT_NAMES[slot]]))
		story("ranch_after", _advance)
		return
	story("ranch_first" if ranch_tries == 0 else "ranch_again", _play_help)


func _play_help() -> void:
	if is_instance_valid(screen):
		screen.queue_free()
	Snd.bgm("shugyo")
	Snd.sfx("pon")
	game = HELP.new()
	game.setup()
	game.finished.connect(_on_help)
	add_child(game)


func _on_help(r: Dictionary) -> void:
	if is_instance_valid(game):
		game.queue_free()
	if mode == "test":
		_show_result(Tr.t("お手伝い\n\n") + lines_text(r.lines) + "\n\n" + Tr.t("成功！" if r.success else "失敗…"), _test_menu)
		return
	mark_seen("help")
	ranch_tries += 1
	log_lines.append(Tr.f("%d日目%s 牧場のお手伝い（%s）", [day, SLOT_NAMES[slot], "成功" if r.success else "失敗"]))
	if r.success:
		ranch_done = true
	_talk([["", lines_text(r.lines)]], story.bind("ranch_ok" if r.success else "ranch_ng", _advance))


func masters() -> int:
	var m := 0
	for id in ORDER:
		if prog[id].master:
			m += 1
	return m


func _party() -> void:
	var top := 0
	for id in SWEETS:
		top = maxi(top, rating(id))
	var cands: Array = []
	if top > 0:
		for id in SWEETS:
			if rating(id) == top:
				cands.append(id)
	if cands.size() > 1:
		_pick_main(cands)
	else:
		_party_talk(cands[0] if cands.size() == 1 else "")


func _pick_main(cands: Array) -> void:
	_clear()
	Snd.bgm("party")
	var v := _vbox(300, 18)
	v.add_child(_label("どれもよくできた！\nメインのお菓子はどれにする？", 36, BROWN))
	for id in cands:
		var b := _button(GAMES[id].name, 32)
		b.pressed.connect(_party_talk.bind(id))
		v.add_child(b)


func _party_talk(main: String) -> void:
	party_main = main
	log_lines.append(Tr.f("お茶会（メイン: %s）", (sweet_name(main) if main != "" else "もみじのお菓子")))
	story("party", _summary)


func _summary() -> void:
	_clear()
	Snd.bgm("party")
	var v := _vbox(80, 10)
	v.add_child(_label("おしまい（仮）", 44, BROWN))
	v.add_child(_label(Tr.f("免許皆伝 %d / 5", masters()), 34))
	var extra: Array = []
	if imo_joined:
		extra.append("妹ぐま")
	if ranch_done:
		extra.append("コマさん")
	if kame_met:
		extra.append("カメの大師匠")
	v.add_child(_label(Tr.f("来てくれた人（寄り道）: %s", (Tr.t("、").join(extra.map(func(x): return Tr.t(x))) if extra.size() > 0 else "なし")), 26))
	v.add_child(_label(Tr.f("おまけ: %s　／　飾り: %dこ", [warabi_name() if warabi != "" else "なし", decor.size()]), 26))
	v.add_child(_label(Tr.f("隠し師匠: %s", ("カメの大師匠（ひみつの大福）" if kame_met else "？？？")), 26))
	for id in ORDER:
		v.add_child(_label(Tr.f("%s：%s（%d回）", [GAMES[id].name, _status(id), prog[id].tries]), 26))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 20)
	v.add_child(sp)
	var lb := _button("7日間の記録を見る", 30)
	lb.pressed.connect(_show_log)
	v.add_child(lb)
	var b := _button("タイトルへ", 30)
	b.pressed.connect(_title)
	v.add_child(b)


# 7日間の記録（ポップアップ）。うしろを暗くして、とじるで消す
func _show_log() -> void:
	var pop := Control.new()
	pop.name = "log_popup"
	pop.size = Vector2(720, 1280)
	screen.add_child(pop)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.size = Vector2(720, 1280)
	pop.add_child(dim)       # うしろのボタンを押せないようにする
	var panel := Panel.new()
	panel.position = Vector2(30, 90)
	panel.size = Vector2(660, 1100)
	var st := _sbox(Color(1, 0.98, 0.94), BROWN)
	st.set_border_width_all(4)
	panel.add_theme_stylebox_override("panel", st)
	pop.add_child(panel)
	var title := _label("7日間の記録", 36, BROWN)
	title.position = Vector2(60, 120)
	pop.add_child(title)
	var body := _label("\n".join(log_lines), 25, Color("5a4030"))
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.add_theme_constant_override("line_spacing", 6)
	body.position = Vector2(70, 200)
	body.custom_minimum_size = Vector2(580, 0)
	pop.add_child(body)
	var close := _button("とじる", 30)
	close.position = Vector2(60, 1060)
	close.custom_minimum_size = Vector2(600, 96)
	close.pressed.connect(pop.queue_free)
	pop.add_child(close)


# ---------------- 練習（修行だけ遊ぶ） ----------------
# ひみつの大福・牧場のお手伝いは、本編で一度出会ってから並ぶ（ネタバレしないように）

func _test_menu() -> void:
	mode = "test"
	_clear()
	var v := _vbox(80, 12)
	v.add_child(_label("練習", 44, BROWN))
	for id in ORDER:
		var b := _button(GAMES[id].name, 30, 92)
		b.pressed.connect(_choose_level.bind(id))
		v.add_child(b)
	if seen("help"):
		var h := _button("牧場のお手伝い", 30, 92)
		h.pressed.connect(_play_help)
		v.add_child(h)
	if seen("daifuku"):
		var df := _button("ひみつの大福", 30, 92)
		df.pressed.connect(_play_daifuku)
		v.add_child(df)
	var back := _button("タイトルへ", 28, 80)
	back.pressed.connect(_title)
	v.add_child(back)


# 修行の画面写真スクリプト（tools/shot_*.gd）用: 修行だけをすぐ始める
func _start(id: String, lv: String) -> void:
	mode = "test"
	_play(id, lv)


# ---------------- カードショップ ----------------

# 飾り（★の数がレア度）。weight は出やすさ
const DECOR := [
	{"name": "一輪挿し", "rank": 1, "weight": 22, "img": "ichirin"},
	{"name": "のれん", "rank": 1, "weight": 22, "img": "noren"},
	{"name": "風鈴", "rank": 1, "weight": 22, "img": "furin"},
	{"name": "ちょうちん", "rank": 2, "weight": 12, "img": "chochin"},
	{"name": "和傘", "rank": 2, "weight": 12, "img": "wagasa"},
	{"name": "掛け軸", "rank": 3, "weight": 10, "img": "kakejiku"},
]
# わらび餅の手順: [正しい手順, まちがい, まちがい]
const WARABI := [
	["わらび餅粉と砂糖と水を、よく混ぜる", "わらび餅粉だけを電子レンジに入れる", "わらび餅粉に、きなこを混ぜる"],
	["電子レンジで1分温める", "電子レンジで10分温める", "冷凍庫で冷やす"],
	["取り出して混ぜて、もう一度温める", "そのまま置いておく", "取り出して、きなこをかける"],
	["透明になったら、水で冷やす", "白いうちに、水で冷やす", "熱いまま、手でこねる"],
	["ちぎって、きなこをかける", "お醤油をかける", "そのままお皿にのせる"],
]


func decor_rank(n: String) -> int:
	for d in DECOR:
		if d.name == n:
			return d.rank
	return 0


func best_decor() -> String:
	var best := ""
	for n in decor:
		if best == "" or decor_rank(n) > decor_rank(best):
			best = n
	return best


var force_decor := {}       # テスト用: 引く飾りを決めうちにする


func pull_decor() -> Dictionary:
	if not force_decor.is_empty():
		return force_decor
	var left: Array = DECOR.filter(func(d): return not decor.has(d.name))
	if left.is_empty():
		return DECOR[0]
	var total := 0
	for d in left:
		total += int(d.weight)
	var x := randi() % total
	for d in left:
		x -= int(d.weight)
		if x < 0:
			return d
	return left[0]


func decor_complete() -> bool:
	for d in DECOR:
		if not decor.has(d.name):
			return false
	return true


func shop() -> void:
	shop_visits += 1
	if shop_visits == 1:
		log_lines.append(Tr.f("%d日目%s カードショップ（わらび餅）", [day, SLOT_NAMES[slot]]))
		# 最終日に来たときは、次の朝が来ないのでオリパの話はしない（台本の last_day）
		if day < DAYS:
			oripa_day = day
		story("shop_first", _warabi_start)
	elif oripa_started and decor_complete():
		log_lines.append(Tr.f("%d日目%s カードショップ", [day, SLOT_NAMES[slot]]))
		story("shop_complete", _advance)
	elif oripa_started:
		log_lines.append(Tr.f("%d日目%s カードショップ（特別オリパ）", [day, SLOT_NAMES[slot]]))
		story("shop_special", _oripa.bind("カードショップ", "お店に来てくれたお礼の1回です", _advance))
	else:
		log_lines.append(Tr.f("%d日目%s カードショップ", [day, SLOT_NAMES[slot]]))
		story("shop_thinking", _advance)


# オリパを1回引く画面。カードをタップでめくる → つぎへ で cb
func _oripa(head: String, msg: String, cb: Callable) -> void:
	_clear()
	_hud()
	var v := _vbox(150, 18)
	if head.ends_with("メッセージ"):
		Snd.sfx("msg")
	v.add_child(_label(head, 30, Color("8a6a5a")))
	var bubble := PanelContainer.new()
	bubble.custom_minimum_size = Vector2(600, 0)
	var st := _sbox(Color("ffffff"), Color("c9b79a"))
	st.content_margin_top = 14
	st.content_margin_bottom = 14
	bubble.add_theme_stylebox_override("panel", st)
	var ml := _label(Tr.f("うさぎさん「%s」", msg), 28)
	ml.custom_minimum_size = Vector2(560, 0)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bubble.add_child(ml)
	v.add_child(bubble)
	var card := _button("お茶会応援オリパ\n\n？\n\nタップしてめくる", 34, 520)
	card.custom_minimum_size = Vector2(600, 520)
	card.add_theme_stylebox_override("normal", _sbox(Color("8a5a8a"), Color("e0c060")))
	card.add_theme_stylebox_override("hover", _sbox(Color("9a6a9a"), Color("e0c060")))
	card.add_theme_stylebox_override("pressed", _sbox(Color("7a4a7a"), Color("e0c060")))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		card.add_theme_color_override(k, Color("fff6e0"))
	v.add_child(card)
	var next := _button("つぎへ", 30)
	next.visible = false
	next.pressed.connect(cb)
	v.add_child(next)
	card.pressed.connect(_flip.bind(card, next))


func _flip(card: Button, next: Button) -> void:
	if next.visible:
		return
	var d := pull_decor()
	var n: String = d.name
	var rank: int = d.rank
	var dup := decor.has(n)
	decor.append(n)
	var rare: String = ["", "", "レア！", "すごくレア！！"][rank]
	Snd.sfx("paper")
	Snd.sfx("suzu" if rank >= 2 else "pick")
	# めくったカード: 上に★、まん中に飾りの絵、下に名前（art/decor/ の絵）
	card.text = ""
	var top := _label("★".repeat(rank) + ("　" + Tr.t(rare) if rare != "" else ""), 32, ACCENT)
	top.custom_minimum_size = Vector2(600, 0)
	top.position = Vector2(0, 22)
	card.add_child(top)
	var img := TextureRect.new()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.texture = load("res://art/decor/%s.png" % d.img)
	img.position = Vector2(150, 80)
	img.size = Vector2(300, 300)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(img)
	var done := decor_complete()
	var bottom := _label(Tr.t(n) + (Tr.t("\nこれで全部そろった！") if done else ""), 34)
	bottom.custom_minimum_size = Vector2(600, 0)
	bottom.position = Vector2(0, 395 if not done else 382)
	card.add_child(bottom)
	# ぽんっと出る
	img.pivot_offset = img.size / 2
	img.scale = Vector2(0.7, 0.7)
	create_tween().tween_property(img, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var col: Color = [Color("fff3dc"), Color("fff3dc"), Color("dcefff"), Color("fff0b0")][rank]
	card.add_theme_stylebox_override("normal", _sbox(col, Color("e0c060")))
	card.add_theme_stylebox_override("hover", _sbox(col, Color("e0c060")))
	card.add_theme_stylebox_override("pressed", _sbox(col, Color("e0c060")))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		card.add_theme_color_override(k, INK)
	next.visible = true


# お家でわらび餅。「次はどうする？」を3択で5回
func _warabi_start() -> void:
	warabi_step = 0
	warabi_miss = 0
	_talk([["", "お家に帰って、さっそくわらび餅を作ってみよう"]], _warabi_q)


func _warabi_q() -> void:
	_clear()
	_hud()
	var v := _vbox(170, 16)
	v.add_child(_label(Tr.f("わらび餅づくり（%d / %d）", [warabi_step + 1, WARABI.size()]), 36, BROWN))
	v.add_child(_label("次はどうする？", 32))
	var note := _label("", 26, Color("b0584a"))
	var opts: Array = WARABI[warabi_step].duplicate()
	opts.shuffle()
	for o in opts:
		var b := _button(o, 26, 96)
		b.pressed.connect(_warabi_pick.bind(o, b, note))
		v.add_child(b)
	v.add_child(note)


func _warabi_pick(o: String, b: Button, note: Label) -> void:
	if o == WARABI[warabi_step][0]:
		warabi_step += 1
		if warabi_step >= WARABI.size():
			_warabi_done()
		else:
			_warabi_q()
	else:
		warabi_miss += 1
		b.disabled = true
		note.text = Tr.t("あれ？ うさぎさん、なんて言ってたっけ…")


func _warabi_done() -> void:
	var how := "ぷるぷるで透明な"
	if warabi_miss >= 3:
		how = "ちょっとかためだけど、おいしい"
	elif warabi_miss >= 1:
		how = "もちもちの"
	warabi = how
	_talk([["", Tr.f("%sわらび餅ができた！", how)], ["", "（お茶会に、おまけで出せる）"]], _advance)


# お茶会のときの名前（牧場のはちみつがあれば、はちみつがけ）
func warabi_name() -> String:
	return "はちみつがけのわらび餅" if ranch_done else "きなこのわらび餅"


# ---------------- 隠し師匠（カメのおじいさん） ----------------

const DAIFUKU := preload("res://scenes/daifuku.gd")


# 帰り道。道のすみの小さな人影をタップするとイベント。タップせずに帰ると何も起きない
func _way_home() -> void:
	kame_seen += 1
	_clear()
	Snd.bgm("evening")
	_hud()
	# 背景（お店を背にした、坂の下の景色）
	var bgr := TextureRect.new()
	bgr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bgr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bgr.texture = load("res://art/bg/way_home.jpg")
	bgr.position = Vector2(0, BG_Y)
	bgr.size = Vector2(720, 540)
	bgr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(bgr)
	var v := _vbox(125, 8)
	v.add_child(_label("帰り道", 40, BROWN))
	var msg := "どこからか、いいお茶の香りがする…\nだれかいるのかな？"
	if kame_seen > 1:
		msg = "また、あのお茶の香り…\n道のどこかに、だれかいる気がする"
	v.add_child(_label(msg, 28, Color("6a5040")))
	# 茶の木のあいだに、小さなカメのおじいさん（タップでイベント）。見かけるたびに場所が変わる
	var who := TextureButton.new()
	who.texture_normal = load("res://art/ch/kame.png")
	who.ignore_texture_size = true
	who.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	who.size = Vector2(66, 96)
	var spots := [Vector2(612, 650), Vector2(24, 700), Vector2(470, 610), Vector2(170, 720)]
	who.position = spots[(kame_seen - 1) % spots.size()]
	who.name = "kame"
	who.pressed.connect(_kame_event)
	screen.add_child(who)
	var home := _button("お家に帰る", 30)
	home.position = Vector2(60, 1060)
	home.pressed.connect(_advance)
	screen.add_child(home)


func _kame_event() -> void:
	Snd.sfx("secret")
	kame_met = true
	log_lines.append(Tr.f("%d日目%s 帰り道でカメの大師匠に出会った", [day, SLOT_NAMES[slot]]))
	story("kame", _play_daifuku)


func _play_daifuku() -> void:
	if is_instance_valid(screen):
		screen.queue_free()
	Snd.bgm("evening")
	Snd.sfx("pon")
	game = DAIFUKU.new()
	game.setup()
	game.finished.connect(_on_daifuku)
	add_child(game)


func _on_daifuku(r: Dictionary) -> void:
	if is_instance_valid(game):
		game.queue_free()
	Snd.sfx("star" if r.stars == 3 else "ok")
	var text := Tr.t("ひみつの大福\n\n") + lines_text(r.lines) + "\n\n" + "★".repeat(r.stars) + "☆".repeat(3 - r.stars)
	if mode == "test":
		_show_result(text, _test_menu)
		return
	mark_seen("daifuku")
	daifuku = ["", "ちょっといびつだけど、おいしい", "ふっくらおいしい", "まんまるできれいな"][r.stars]
	daifuku_stars = r.stars
	_talk([["", lines_text(r.lines)]], story.bind("daifuku_done", _advance))


# ---------------- 台本（story/story.txt） ----------------
# 書き方は前作と同じ: *ラベル / 名前「せりふ」/ 地の文 / - 「選択肢」 -> 行き先 / @if 旗 -> 行き先 / @goto / @end
# @bg @ch @pic はいまは読みとばす（絵ができたら使う）。旗は story_flags() でゲームの状態から作る

const STORY_PATH := "res://story/story.txt"
var st_ops: Array = []
var st_labels := {}


func _load_story() -> void:
	st_ops.clear()
	st_labels.clear()
	var f := FileAccess.open(STORY_PATH, FileAccess.READ)
	if f == null:
		push_error("台本が読めない: " + STORY_PATH)
		return
	var choice: Array = []
	for raw in f.get_as_text().split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("- ") and line.contains("->"):
			var cp := line.substr(2).split("->")
			choice.append([cp[0].strip_edges().trim_prefix("「").trim_suffix("」"), cp[1].strip_edges()])
			continue
		if choice.size() > 0:
			st_ops.append({"t": "choice", "items": choice})
			choice = []
		if line == "" or line.begins_with("#"):
			continue
		if line.begins_with("*"):
			st_labels[line.substr(1)] = st_ops.size()
		elif line.begins_with("@if "):
			var ip := line.substr(4).split("->")
			st_ops.append({"t": "if", "cond": ip[0].strip_edges(), "to": ip[1].strip_edges()})
		elif line.begins_with("@goto "):
			st_ops.append({"t": "goto", "to": line.substr(6).strip_edges()})
		elif line.begins_with("@end"):
			st_ops.append({"t": "end"})
		elif line.begins_with("@pic "):
			st_ops.append({"t": "pic", "name": line.substr(5).strip_edges()})
		elif line.begins_with("@bg "):
			st_ops.append({"t": "bg", "name": line.substr(4).strip_edges()})
		elif line.begins_with("@"):
			continue
		else:
			var who := ""
			var body := line
			var q := line.find("「")
			if q > 0 and q <= 16 and line.ends_with("」"):
				var head := line.substr(0, q)
				if not head.contains("。") and not head.contains("、"):
					who = head
					body = line.substr(q + 1, line.length() - q - 2)
			st_ops.append({"t": "say", "who": who, "text": body.replace("\\n", "\n")})
	if choice.size() > 0:
		st_ops.append({"t": "choice", "items": choice})


func story_flags() -> Dictionary:
	var m := masters()
	var brew_m := false
	if prog.has("brew"):
		brew_m = prog.brew.master
	return {
		"imo": imo_joined, "koma": ranch_done, "kame": kame_met, "warabi": warabi != "",
		"decor": decor.size() > 0, "decor_rare": decor.has("掛け軸"),
		"main_dango": party_main == "dango", "main_neri": party_main == "neri",
		"main_senbei": party_main == "senbei", "main_none": party_main == "",
		"brew_master": brew_m, "party_small": m <= 2, "party_lively": m >= 3 and m <= 4, "party_great": m >= 5,
		"last_day": day >= DAYS, "daifuku_great": daifuku_stars >= 3,
	}


# ラベルから読んで、せりふの列と（あれば）選択肢を返す。旗は読みはじめの状態で決まる
func story_lines(label: String) -> Dictionary:
	var lines: Array = []
	if not st_labels.has(label):
		push_warning("台本にラベルがない: " + label)
		return {"lines": lines, "choice": []}
	var fl := story_flags()
	var pc: int = st_labels[label]
	var bg_now := ""
	var pic_now := ""
	var guard := 0
	while pc < st_ops.size() and guard < 5000:
		guard += 1
		var op: Dictionary = st_ops[pc]
		match op.t:
			"say":
				lines.append([op.who, op.text, bg_now, pic_now])
				pc += 1
			"pic":
				pic_now = "" if op.name == "off" else op.name
				pc += 1
			"bg":
				bg_now = op.name
				pc += 1
			"if":
				var c: String = op.cond
				var neg := c.begins_with("!")
				if neg:
					c = c.substr(1)
				var ok: bool = bool(fl.get(c, false)) != neg
				pc = int(st_labels.get(op.to, pc + 1)) if ok else pc + 1
			"goto":
				pc = int(st_labels.get(op.to, st_ops.size()))
			"end":
				break
			"choice":
				return {"lines": lines, "choice": op.items}
	return {"lines": lines, "choice": []}


# 台本のラベルを会話画面で流して、おわったら cb
func story(label: String, cb: Callable) -> void:
	var r := story_lines(label)
	var choice: Array = r.choice
	var after: Callable = cb
	if choice.size() > 0:
		after = _story_choice.bind(choice, cb)
	var lines: Array = r.lines
	if lines.is_empty():
		after.call()
	else:
		_talk(lines, after)


# いくつかのラベルを順番に
func story_seq(labels: Array, cb: Callable) -> void:
	if labels.is_empty():
		cb.call()
		return
	story(labels[0], story_seq.bind(labels.slice(1), cb))


# 選択肢: 会話画面の上にボタンを出す
func _story_choice(items: Array, cb: Callable) -> void:
	for n in ["tap", "mark"]:
		var node := screen.get_node_or_null(n)
		if node:
			node.queue_free()
	var v := _vbox(560, 14)
	for it in items:
		var b := _button(it[0], 28, 96)
		b.pressed.connect(story.bind(it[1], cb))
		v.add_child(b)


# ---------------- お茶会のお菓子の一枚絵 ----------------

# 牧場の材料をもらっていたら、ごほうび版の絵（あれば）を使う
const PIC_RANCH := {"dango": "dango_honey", "senbei": "senbei_egg", "warabi": "warabi_honey"}
var shown_pic := ""


func pic_texture(name: String) -> Texture2D:
	var names: Array = [name]
	if ranch_done and PIC_RANCH.has(name):
		names.push_front(PIC_RANCH[name])
	for n in names:
		var path := "res://art/pic/%s.jpg" % n
		if not ch_cache.has(path):
			ch_cache[path] = load(path) if ResourceLoader.exists(path) else null
		if ch_cache[path] != null:
			return ch_cache[path]
	return null


# 背景の上に、枠つきの一枚絵をポンと出す（前作と同じ見せ方）。"" で消す
func _set_pic(name: String) -> void:
	if not is_instance_valid(screen):
		return
	var pl := screen.get_node_or_null("pic_layer")
	if pl == null:
		return
	if name == shown_pic and pl.get_child_count() > 0:
		return
	shown_pic = name
	for c in pl.get_children():
		c.queue_free()
	var tex: Texture2D = pic_texture(name) if name != "" else null
	if tex == null:
		return
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.size = Vector2(720, 540)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pl.add_child(shade)
	var sz := Vector2(560, 420)
	var frame := Panel.new()
	frame.size = sz + Vector2(24, 24)
	frame.position = Vector2(720, 540) / 2 - frame.size / 2
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := _sbox(Color("fffaf2"), ACCENT)
	st.set_border_width_all(6)
	st.shadow_color = Color(0, 0, 0, 0.35)
	st.shadow_size = 10
	frame.add_theme_stylebox_override("panel", st)
	pl.add_child(frame)
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.texture = tex
	t.position = Vector2(12, 12)
	t.size = sz
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(t)
	# ぽんっと出る
	frame.pivot_offset = frame.size / 2
	frame.scale = Vector2(0.85, 0.85)
	create_tween().tween_property(frame, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
