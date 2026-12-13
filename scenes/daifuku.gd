extends Node2D
# ひみつの大福（隠し師匠に教わる）: のばしたおもちの端（6か所）を、まん中のあんこへ引っぱって包む。
# まん中の近くで離すほど、きれいに包める。遠すぎるともどる。3こ作ったらおしまい。
# 修行ではないので難易度はひとつ。setup() → add_child → finished(result)。

signal finished(result: Dictionary)

const W := 720
const H := 1280
const C := Vector2(360, 640)    # 大福のまん中
const MOCHI_R := 170.0
const ANKO_R := 72.0
const FLAPS := 6
const COUNT := 3
const TIME := 40.0
const GOOD := 40.0              # まん中からこの距離以内で「きれい」
const OK := 95.0                # これ以内なら包める（それより遠いともどる）
const LEVELS := {"secret": {"name": "ひみつの大福"}}

var FONT: Font = load("res://fonts/NotoSansJP-Subset.ttf")
const INK := Color("3a2a20")

var state := "count"            # count / wrap / done_one / done
var count := 3.0
var t_left := TIME
var idx := 0                    # 何こ目
var folded: Array = []          # 包んだ端 {"i": 端の番号, "pts": 点}
var grab := -1                  # 引っぱっている端
var finger := Vector2.ZERO
var pause_t := 0.0
var made: Array = []            # できた大福の点（1こ最高 FLAPS*2）
var fx: Array = []
var rot := 0.0                  # 端の位置を1こごとに少し回す


func setup(_lv := "secret", _seed := -1) -> void:
	pass


func flap_pos(i: int) -> Vector2:
	var a := rot + TAU * i / FLAPS - PI / 2
	return C + Vector2(cos(a), sin(a)) * (MOCHI_R - 22)


func is_folded(i: int) -> bool:
	for f in folded:
		if f.i == i:
			return true
	return false


func _process(delta: float) -> void:
	match state:
		"count":
			count -= delta
			if count <= 0.0:
				state = "wrap"
		"wrap", "done_one":
			t_left -= delta
			if state == "done_one":
				pause_t -= delta
				if pause_t <= 0.0:
					_next_one()
			if t_left <= 0.0:
				t_left = 0.0
				_finish()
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
	elif e is InputEventMouseMotion and grab >= 0:
		finger = e.position


func press(p: Vector2) -> void:
	if state != "wrap":
		return
	var best := -1
	var bd := 80.0
	for i in FLAPS:
		if is_folded(i):
			continue
		var d := p.distance_to(flap_pos(i))
		if d < bd:
			bd = d
			best = i
	if best >= 0:
		grab = best
		finger = p


# 端を離す（テストからも呼ぶ）
func release(p: Vector2) -> void:
	if grab < 0:
		return
	var i := grab
	grab = -1
	var d := p.distance_to(C)
	if d > OK:
		fx.append({"text": "もうちょっとまん中へ", "pos": p + Vector2(-120, -40), "t": 0.0, "col": Color("8a6a5a")})
		return
	var pts := 2 if d <= GOOD else 1
	folded.append({"i": i, "pts": pts, "end": p})
	Snd.sfx("pick", 0.85 + 0.05 * folded.size() if pts == 2 else 0.75)
	if folded.size() >= FLAPS:
		_done_one()


func _done_one() -> void:
	var s := 0
	for f in folded:
		s += f.pts
	made.append(s)
	var word := "まんまる、きれい！" if s >= FLAPS * 2 - 1 else ("いい感じ！" if s >= FLAPS + 2 else "ちょっといびつ…")
	fx.append({"text": word, "pos": C + Vector2(-110, -220), "t": 0.0, "col": Color("a0522d")})
	Snd.grade(3 if s >= FLAPS * 2 - 1 else (2 if s >= FLAPS + 2 else 1))
	state = "done_one"
	pause_t = 0.7


func _next_one() -> void:
	idx += 1
	if idx >= COUNT:
		_finish()
		return
	folded.clear()
	rot += 0.4
	state = "wrap"


func points() -> int:
	var s := 0
	for m in made:
		s += m
	return s


func result() -> Dictionary:
	var full := COUNT * FLAPS * 2
	var frac := float(points()) / full
	var stars := 1
	if made.size() == COUNT and frac >= 0.85:
		stars = 3
	elif made.size() >= 2 and frac >= 0.5:
		stars = 2
	return {"level": "secret", "stars": stars, "done": made.size(),
		"lines": [Tr.f("できた大福 %d / %d こ", [made.size(), COUNT]), Tr.f("きれいさ %d / %d 点", [points(), full])]}


func _finish() -> void:
	if state == "done":
		return
	state = "done"
	grab = -1
	finished.emit(result())


# ---------------- 絵 ----------------

func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("f3ead2"))
	draw_rect(Rect2(0, 330, W, H - 330), Color("e2c79a"))
	# 片栗粉をふったまな板
	draw_rect(Rect2(60, 380, W - 120, 540), Color("f1e3c4"))
	draw_rect(Rect2(60, 380, W - 120, 540), Color("b98d58"), false, 4)
	# できた大福（お皿）
	draw_circle(Vector2(360, 1110), 130, Color("f8f4ec"))
	draw_arc(Vector2(360, 1110), 130, 0, TAU, 48, Color("c9b79a"), 3)
	for i in made.size():
		var p := Vector2(360 + (i - 1) * 78, 1110)
		draw_circle(p, 36, Color("fbf8f2"))
		draw_arc(p, 36, 0, TAU, 32, Color("8a7a6a"), 3)
		draw_circle(p + Vector2(-10, -12), 6, Color(1, 1, 1, 0.9))
	if state in ["wrap", "count", "done_one"] and idx < COUNT:
		_draw_mochi()
	for f in fx:
		var c: Color = f.col
		c.a = 1.0 - f.t
		_text(f.text, f.pos + Vector2(0, -30 * f.t), 36, c)
	_draw_hud()


func _draw_mochi() -> void:
	var white := Color("fbf8f2")
	var line := Color("8a7a6a")
	var all_done := folded.size() >= FLAPS
	if all_done:
		# 包みおわり: まるい大福
		draw_circle(C, ANKO_R + 40, white)
		draw_arc(C, ANKO_R + 40, 0, TAU, 48, line, 4)
		draw_circle(C + Vector2(-35, -40), 16, Color(1, 1, 1, 0.9))
		return
	# のばしたおもち（まだの端は花びらのようにふくらむ）
	draw_circle(C, MOCHI_R - 40, white)
	for i in FLAPS:
		if not is_folded(i) and i != grab:
			draw_circle(flap_pos(i), 52, white)
			draw_arc(flap_pos(i), 52, 0, TAU, 32, line, 3)
	draw_circle(C, MOCHI_R - 40, white)
	# あんこ
	draw_circle(C, ANKO_R, Color("5a2e2a"))
	draw_circle(C + Vector2(-20, -24), 10, Color(0.55, 0.3, 0.28))
	# 包んだ端（ふちからまん中へ、ひだになって集まる）
	for f in folded:
		_pleat(f.i, f.end, white)
	# 引っぱり中
	if grab >= 0:
		_pleat(grab, finger, white)
	# まだの端に目印
	if state == "wrap":
		for i in FLAPS:
			if not is_folded(i) and i != grab:
				draw_arc(flap_pos(i), 30, 0, TAU, 24, Color(0.63, 0.32, 0.18, 0.5), 3)
		draw_arc(C, GOOD, 0, TAU, 32, Color(0.63, 0.32, 0.18, 0.35), 2)


# 端 i をふちから tip まで引っぱったひだ（三角形＋先が丸い）
func _pleat(i: int, tip: Vector2, fill: Color) -> void:
	var a := rot + TAU * i / FLAPS - PI / 2
	var half := TAU / FLAPS * 0.5
	var r := MOCHI_R - 40
	var p1 := C + Vector2(cos(a - half), sin(a - half)) * r
	var p2 := C + Vector2(cos(a + half), sin(a + half)) * r
	var outer := C + Vector2(cos(a), sin(a)) * (r + 8)
	draw_colored_polygon(PackedVector2Array([p1, outer, p2, tip]), fill)
	draw_circle(tip, 16, fill)
	var soft := Color(0.54, 0.48, 0.42, 0.55)
	draw_line(p1, tip, soft, 2, true)
	draw_line(p2, tip, soft, 2, true)


func _draw_hud() -> void:
	var frac: float = t_left / TIME
	draw_rect(Rect2(40, 40, W - 80, 22), Color(1, 1, 1, 0.7))
	draw_rect(Rect2(40, 40, (W - 80) * frac, 22), Color("7fb35a") if frac > 0.25 else Color("e0985a"))
	draw_rect(Rect2(40, 40, W - 80, 22), INK, false, 2)
	_text(Tr.f("ひみつの大福　%d / %d こ", [made.size(), COUNT]), Vector2(40, 110), 34, INK)
	match state:
		"count":
			_text("おもちの端を、まん中のあんこへ", Vector2(110, 210), 34, INK)
			_text("引っぱって包んでね（6か所）", Vector2(150, 260), 30, Color("6a5040"))
			_text(str(int(ceil(count))), Vector2(W / 2 - 20, 1000), 110, Color("a0522d"))
		"wrap":
			_text("端を、まん中の丸へ引っぱって", Vector2(140, 230), 32, INK)


func _text(s: String, p: Vector2, size: int, col: Color) -> void:
	draw_string(FONT, p, Tr.t(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
