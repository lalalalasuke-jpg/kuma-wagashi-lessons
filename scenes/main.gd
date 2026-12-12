extends Node2D
# いまは修行（ミニゲーム）の試作を遊ぶための仮の画面。
# 修行と難易度をえらぶ → 遊ぶ → 結果 → もどる。あとで 午前/午後×7日 の本編に置きかえる。

const GAMES := {
	"tea": {"name": "お茶摘み", "script": preload("res://scenes/tea_pick.gd"),
		"hint": "もみじ「新芽だけを、やさしく摘んでくださいね。先っぽの芯と、葉っぱ2枚。『一芯二葉』っていうんですよ」"},
	"dango": {"name": "お団子", "script": preload("res://scenes/dango.gd"),
		"hint": "もみじ「生地はくるくる、まんまるに。串はまっすぐ、まん中に刺してくださいね」"},
	"neri": {"name": "練り切り", "script": preload("res://scenes/nerikiri.gd"),
		"hint": "もみじ「見本をよーく見て。色と、花びらの切れ目と、まん中の花芯ですよ」"},
	"senbei": {"name": "おせんべい", "script": preload("res://scenes/senbei.gd"),
		"hint": "もみじ「きつね色になったら、くるっと。仕上げはお醤油をぬりぬり、ですよ」"},
	"brew": {"name": "お茶をいれる", "script": preload("res://scenes/tea_brew.gd"),
		"hint": "もみじ「お茶によって、ちょうどいいお湯の温度がちがうんですよ」"},
}
const LV_ORDER := ["easy", "normal", "hard", "exam"]
var FONT: Font = load("res://fonts/NotoSansJP-Subset.ttf")
const INK := Color("3a2a20")

var game: Node2D
var ui: CanvasLayer
var menu: VBoxContainer
var result_box: VBoxContainer
var result_label: Label


func _ready() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var bg := ColorRect.new()
	bg.color = Color("f3ead2")
	bg.size = Vector2(720, 1280)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.name = "bg"
	ui.add_child(bg)

	menu = _box(100)
	menu.add_child(_label("修行の試作", 48))
	for id in GAMES:
		var g: Dictionary = GAMES[id]
		menu.add_child(_label("―― %s ――" % g.name, 34))
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 12)
		for lv in LV_ORDER:
			var b := _button(g.script.LEVELS[lv].name.replace("マスター試験", "試験"))
			b.pressed.connect(_start.bind(id, lv))
			grid.add_child(b)
		menu.add_child(grid)

	result_box = _box(420)
	result_label = _label("", 34)
	result_box.add_child(result_label)
	var again := _button("もどる")
	again.custom_minimum_size = Vector2(600, 96)
	again.pressed.connect(_back)
	result_box.add_child(again)
	result_box.visible = false


func _box(y: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.position = Vector2(60, y)
	v.size = Vector2(600, 0)
	v.add_theme_constant_override("separation", 12)
	ui.add_child(v)
	return v


func _label(s: String, size: int) -> Label:
	var l := Label.new()
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(600, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	return l


func _button(s: String) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(138, 84)
	b.add_theme_font_size_override("font_size", 24)
	return b


func _start(id: String, lv: String) -> void:
	menu.visible = false
	ui.get_node("bg").visible = false
	game = GAMES[id].script.new()
	game.setup(lv)
	game.finished.connect(_on_finished.bind(id))
	add_child(game)


func _on_finished(r: Dictionary, id: String) -> void:
	var s := "%s（%s）\n\n" % [GAMES[id].name, GAMES[id].script.LEVELS[r.level].name]
	s += "\n".join(r.lines)
	s += "\n\n" + "★".repeat(r.stars) + "☆".repeat(3 - r.stars)
	if r.has("pass"):
		s += "\n\n" + ("合格！ %sマスター" % GAMES[id].name if r.pass else "おしい…不合格")
	elif r.stars == 3 and r.level != "easy":
		s += "\n\nマスター試験に挑戦できます"
	result_label.text = s
	ui.get_node("bg").visible = true
	result_box.visible = true


func _back() -> void:
	if is_instance_valid(game):
		game.queue_free()
	result_box.visible = false
	menu.visible = true
