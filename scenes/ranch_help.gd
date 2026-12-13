extends Node2D
# 牧場のお手伝い: 転がってくる卵を「小」「大」のかごへドラッグ。ひびの入った卵は「ひび」の箱へ。
# 全部わけたら、コマさんに聞かれた数を帳簿に書く（かごは見えたままなので数えればわかる）。
# 修行ではないので難易度はひとつ。setup() → add_child → finished(result)。

signal finished(result: Dictionary)

const W := 720
const H := 1280
const EGG_COUNT := 12
const CRACKED := 2
const TIME := 45.0
const HOME := Vector2(360, 560)        # 卵が止まる場所
const BIG := Vector2(50, 64)           # 卵の半径（横・たて）
const SMALL := Vector2(34, 44)
# かご: 左から 小・ひび・大
const BINS := [
	{"kind": "small", "name": "小", "rect": Rect2(30, 900, 210, 230)},
	{"kind": "crack", "name": "ひび", "rect": Rect2(265, 960, 190, 170)},
	{"kind": "big", "name": "大", "rect": Rect2(480, 900, 210, 230)},
]
const MAX_MISS := 2                    # 成功に許されるまちがい
const LEVELS := {"help": {"name": "お手伝い"}}

var FONT: Font = load("res://fonts/NotoSansJP-Subset.ttf")
const INK := Color("3a2a20")

var state := "count"       # count / sort / ledger / done
var count := 3.0
var t_left := TIME
var eggs: Array = []       # 残りの卵 {"kind": "big"/"small", "crack": bool}
var cur := {}              # いま出ている卵
var egg_pos := HOME
var roll_t := 0.0          # 転がってくるアニメ
var dragging := false
var grab_off := Vector2.ZERO
var bins := {"small": [], "crack": [], "big": []}   # 入れた卵
var miss := 0
var sorted_n := 0
var q := 0                 # 帳簿の質問 0=大 1=小
var choices: Array = []
var answers: Array = []    # 正解したか
var fx: Array = []
var rng := RandomNumberGenerator.new()


func setup(_lv := "help", seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	eggs.clear()
	var kinds: Array = []
	for i in EGG_COUNT - CRACKED:
		kinds.append("big" if i % 2 == 0 else "small")
	# 大と小は半々から少しゆらす（3こ以上ずつ）
	for i in 2:
		var j := rng.randi_range(0, kinds.size() - 1)
		kinds[j] = "big" if rng.randf() < 0.5 else "small"
	for k in kinds:
		eggs.append({"kind": k, "crack": false})
	_shuffle(eggs)
	# ひびの卵は最初の2こには出さない
	for i in CRACKED:
		var at := rng.randi_range(2, eggs.size())
		eggs.insert(at, {"kind": "big" if rng.randf() < 0.5 else "small", "crack": true})
	_next_egg()


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


func _ready() -> void:
	if eggs.is_empty() and cur.is_empty():
		setup()


func _next_egg() -> void:
	if eggs.is_empty():
		cur = {}
		return
	cur = eggs.pop_front()
	egg_pos = HOME
	roll_t = 0.0


func egg_kind(e: Dictionary) -> String:
	return "crack" if e.crack else e.kind


func _process(delta: float) -> void:
	match state:
		"count":
			count -= delta
			if count <= 0.0:
				state = "sort"
		"sort":
			t_left -= delta
			roll_t = minf(1.0, roll_t + delta * 3.0)
			if t_left <= 0.0:
				t_left = 0.0
				_to_ledger()
	for f in fx:
		f.t += delta
	fx = fx.filter(func(f): return f.t < 1.0)
	queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			press(e.position)
		else:
			release(e.position)
	elif e is InputEventMouseMotion and dragging:
		egg_pos = e.position + grab_off


func press(p: Vector2) -> void:
	if state == "sort" and not cur.is_empty() and roll_t >= 1.0:
		if p.distance_to(egg_pos) < 110:
			dragging = true
			grab_off = egg_pos - p
	elif state == "ledger":
		for i in choices.size():
			if _choice_rect(i).has_point(p):
				_answer(i)
				return


func release(p: Vector2) -> void:
	if not dragging:
		return
	dragging = false
	var at := p + grab_off
	for b in BINS:
		var r: Rect2 = b.rect
		if r.grow(30).has_point(at):
			drop_into(b.kind)
			return
	egg_pos = HOME   # かごの外ならもどる


# 卵をかごに入れる（テストからも呼ぶ）
func drop_into(kind: String) -> void:
	if cur.is_empty():
		return
	var ok := egg_kind(cur) == kind
	bins[kind].append(cur)
	sorted_n += 1
	var r: Rect2 = _bin(kind).rect
	Snd.sfx("pick" if ok else "miss")
	if ok:
		fx.append({"text": "よし！", "pos": r.position + Vector2(40, -20), "t": 0.0, "col": Color("5a8a3a")})
	else:
		miss += 1
		var why := "ひびが入ってた…" if cur.crack else "あれ、ちがうかも"
		fx.append({"text": why, "pos": r.position + Vector2(0, -20), "t": 0.0, "col": Color("b0584a")})
	_next_egg()
	if cur.is_empty():
		_to_ledger()


func _bin(kind: String) -> Dictionary:
	for b in BINS:
		if b.kind == kind:
			return b
	return BINS[0]


func _to_ledger() -> void:
	if state != "sort" and state != "count":
		return
	dragging = false
	cur = {}
	state = "ledger"
	q = 0
	_make_choices()


func correct_count() -> int:
	return bins["big" if q == 0 else "small"].size()


func _make_choices() -> void:
	var n := correct_count()
	var c := [n]
	for d in [1, -1, 2, -2, 3]:
		if c.size() >= 4:
			break
		if n + d >= 0:
			c.append(n + d)
	c.shuffle()
	choices = c


func _choice_rect(i: int) -> Rect2:
	return Rect2(70 + i * 150, 640, 130, 110)


func _answer(i: int) -> void:
	var ok: bool = choices[i] == correct_count()
	answers.append(ok)
	Snd.sfx("good" if ok else "miss")
	fx.append({"text": "合ってる！" if ok else "あれ…？", "pos": Vector2(270, 610), "t": 0.0,
		"col": Color("5a8a3a") if ok else Color("b0584a")})
	q += 1
	if q >= 2:
		_finish()
	else:
		_make_choices()


func success() -> bool:
	return answers.size() == 2 and not answers.has(false) and miss <= MAX_MISS \
		and sorted_n >= EGG_COUNT - 2


func result() -> Dictionary:
	var stars := 1
	if success():
		stars = 3 if miss == 0 and sorted_n == EGG_COUNT else 2
	var right := answers.count(true)
	return {"level": "help", "stars": stars, "success": success(),
		"lines": [Tr.f("わけた卵 %d / %d こ（まちがい %d）", [sorted_n, EGG_COUNT, miss]),
			Tr.f("帳簿 %d / 2 問 正解", right)]}


func _finish() -> void:
	if state == "done":
		return
	state = "done"
	await get_tree().create_timer(0.8).timeout
	finished.emit(result())


# ---------------- 絵 ----------------

func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("eaf2d8"))
	# 納屋の壁と作業台
	draw_rect(Rect2(0, 200, W, 600), Color("e9d3b0"))
	for x in range(0, W, 80):
		draw_line(Vector2(x, 200), Vector2(x, 800), Color("d6bb92"), 3)
	draw_rect(Rect2(0, 780, W, H - 780), Color("c9a574"))
	draw_rect(Rect2(0, 780, W, 20), Color("a8844f"))
	# かご
	for b in BINS:
		var r: Rect2 = b.rect
		var basket := Color("d9b27a") if b.kind != "crack" else Color("bfb3a3")
		draw_rect(r, basket)
		for y in range(int(r.position.y) + 20, int(r.end.y), 28):
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), basket.darkened(0.15), 2)
		draw_rect(r, Color("7a5a3a"), false, 4)
		_text(b.name, Vector2(r.position.x + r.size.x / 2 - 18 * b.name.length(), r.end.y + 50), 36, INK)
		# 中の卵（5こずつならべる）
		var list: Array = bins[b.kind]
		for i in list.size():
			var e: Dictionary = list[i]
			var c := r.position + Vector2(28 + (i % 5) * (r.size.x - 40) / 5.0, r.size.y - 36 - (i / 5) * 56)
			var sz := Vector2(12, 16) if e.kind == "small" else Vector2(16, 21)
			_egg(c, sz, e.crack)
	# いまの卵
	if state == "sort" and not cur.is_empty():
		var sz := BIG if cur.kind == "big" else SMALL
		var p := egg_pos
		if not dragging and roll_t < 1.0:
			p = HOME + Vector2(-420 * (1.0 - roll_t), 0)
		_egg(p, sz, cur.crack)
		# 大きさのめやす（点線の大小）
		if not dragging:
			_egg_outline(Vector2(140, 560), SMALL)
			_egg_outline(Vector2(580, 560), BIG)
			_text("小", Vector2(126, 660), 26, Color("8a6a5a"))
			_text("大", Vector2(566, 660), 26, Color("8a6a5a"))
	if state == "ledger":
		_draw_ledger()
	for f in fx:
		var c: Color = f.col
		c.a = 1.0 - f.t
		_text(f.text, f.pos + Vector2(0, -30 * f.t), 34, c)
	_draw_hud()


func _egg(c: Vector2, r: Vector2, crack: bool) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		var ry := r.y * (0.9 if sin(a) > 0 else 1.0)   # 下がふっくら
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * ry))
	draw_colored_polygon(pts, Color("fbf3e4"))
	pts.append(pts[0])
	draw_polyline(pts, Color("8a6a4a"), 3, true)
	draw_circle(c + Vector2(-r.x * 0.35, -r.y * 0.4), r.x * 0.18, Color(1, 1, 1, 0.8))
	if crack:
		var z := PackedVector2Array([c + Vector2(-r.x * 0.7, -r.y * 0.1), c + Vector2(-r.x * 0.3, r.y * 0.15),
			c + Vector2(0, -r.y * 0.15), c + Vector2(r.x * 0.3, r.y * 0.15), c + Vector2(r.x * 0.7, -r.y * 0.05)])
		draw_polyline(z, Color("6a4a32"), 3)


func _egg_outline(c: Vector2, r: Vector2) -> void:
	for i in 16:
		var a0 := TAU * i / 16.0
		var a1 := a0 + TAU / 32.0
		draw_line(c + Vector2(cos(a0) * r.x, sin(a0) * r.y), c + Vector2(cos(a1) * r.x, sin(a1) * r.y),
			Color(0.55, 0.42, 0.3, 0.5), 2)


func _draw_ledger() -> void:
	var r := Rect2(50, 260, 620, 520)
	draw_rect(r, Color("fffaf0"))
	for y in range(330, 780, 46):
		draw_line(Vector2(70, y), Vector2(650, y), Color("d8cdb8"), 2)
	draw_rect(r, Color("7a5a3a"), false, 4)
	_text("帳簿", Vector2(310, 310), 40, INK)
	var which := "大きい" if q == 0 else "小さい"
	if q < 2:
		_text(Tr.f("コマさん「%s卵は、何こだった？」", which), Vector2(80, 420), 32, INK)
		_text("（かごを見て数えてね）", Vector2(200, 480), 26, Color("8a6a5a"))
		for i in choices.size():
			var cr := _choice_rect(i)
			draw_rect(cr, Color("fff3dc"))
			draw_rect(cr, Color("a0522d"), false, 3)
			var s := str(choices[i])
			_text(s, cr.position + Vector2(65 - 16 * s.length(), 75), 52, INK)
	if answers.size() >= 1:
		_text(Tr.f("大 … %s", ("○" if answers[0] else "×")), Vector2(90, 560 if q < 2 else 420), 30, Color("6a5040"))
	if answers.size() >= 2:
		_text(Tr.f("小 … %s", ("○" if answers[1] else "×")), Vector2(90, 470), 30, Color("6a5040"))


func _draw_hud() -> void:
	var frac: float = t_left / TIME
	draw_rect(Rect2(40, 40, W - 80, 22), Color(1, 1, 1, 0.7))
	draw_rect(Rect2(40, 40, (W - 80) * frac, 22), Color("7fb35a") if frac > 0.25 else Color("e0985a"))
	draw_rect(Rect2(40, 40, W - 80, 22), INK, false, 2)
	_text(Tr.f("お手伝い　卵 %d / %d", [sorted_n, EGG_COUNT]), Vector2(40, 110), 34, INK)
	match state:
		"count":
			_text("卵を大きさでわけて、かごへ入れてね", Vector2(60, 180), 32, INK)
			_text("ひびの入った卵は、まん中の箱へ", Vector2(110, 230), 30, Color("6a5040"))
			_text(str(int(ceil(count))), Vector2(W / 2 - 20, 600), 110, Color("a0522d"))
		"sort":
			_text("卵を引っぱって、かごへ", Vector2(200, 180), 32, INK)


func _text(s: String, p: Vector2, size: int, col: Color) -> void:
	draw_string(FONT, p, Tr.t(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
