extends Node2D
# いまは「お茶摘み」の試作を遊ぶための仮の画面。
# 難易度をえらぶ → 遊ぶ → 結果 → もどる。あとで 午前/午後×7日 の本編に置きかえる。

const TeaPick := preload("res://scenes/tea_pick.gd")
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

	menu = _box(380)
	menu.add_child(_label("修行　お茶摘み（試作）", 44))
	menu.add_child(_label("もみじ「新芽だけを、やさしく摘んでくださいね。\n先っぽの芯と、葉っぱ2枚。『一芯二葉』っていうんですよ」", 28))
	for lv in ["easy", "normal", "hard", "exam"]:
		var b := _button(TeaPick.LEVELS[lv].name)
		b.pressed.connect(_start.bind(lv))
		menu.add_child(b)

	result_box = _box(420)
	result_label = _label("", 34)
	result_box.add_child(result_label)
	var again := _button("もどる")
	again.pressed.connect(_back)
	result_box.add_child(again)
	result_box.visible = false


func _box(y: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.position = Vector2(60, y)
	v.size = Vector2(600, 0)
	v.add_theme_constant_override("separation", 22)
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
	b.custom_minimum_size = Vector2(600, 96)
	b.add_theme_font_size_override("font_size", 38)
	return b


func _start(lv: String) -> void:
	menu.visible = false
	ui.get_node("bg").visible = false
	game = TeaPick.new()
	game.setup(lv)
	game.finished.connect(_on_finished)
	add_child(game)


func _on_finished(r: Dictionary) -> void:
	var s := "%s\n\n摘んだ新芽 %d こ\nミス %d 回\n\n%s" % [
		TeaPick.LEVELS[r.level].name, r.picked, r.miss, "★".repeat(r.stars) + "☆".repeat(3 - r.stars)]
	if r.has("pass"):
		s += "\n\n" + ("合格！ お茶摘みマスター" if r.pass else "おしい…不合格")
	elif r.stars == 3 and r.level != "easy":
		s += "\n\nマスター試験に挑戦できます"
	result_label.text = s
	ui.get_node("bg").visible = true
	result_box.visible = true
	await get_tree().create_timer(0.6).timeout


func _back() -> void:
	if is_instance_valid(game):
		game.queue_free()
	result_box.visible = false
	menu.visible = true
