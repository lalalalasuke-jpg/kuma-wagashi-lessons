extends Node2D
# 修行「お団子」: 生地を指でくるくるなぞって丸める → 左右に動くお団子を、串のまん中でタップして刺す。
# 3色（緑→白→ピンクの順に下から）で1本。難易度は数字だけ変える（LEVELS）。
# setup(level) → add_child → finished(result) が飛んでくる。

signal finished(result: Dictionary)

const W := 720
const H := 1280
const DOUGH := Vector2(360, 560)       # 丸めるときの生地の場所
const STICK_X := 360.0
const STICK_BOTTOM := 1180.0
const R := 62.0                        # お団子の半径
const COLORS := [Color("a9cf7f"), Color("fbf6ea"), Color("f4b6c2")]   # 下から 緑・白・ピンク
const COLOR_NAMES := ["緑", "白", "ピンク"]
# time: 秒 / turns: 丸めるのに要る回転数 / speed: 刺すときの横の速さ / tol: ぴったりの幅(px)
# stars: ★1,★2,★3 に要る点（1こ最高3点×3こ＝9点）
const LEVELS := {
	"easy":   {"name": "やさしい", "time": 45.0, "turns": 2.0, "speed": 220.0, "tol": 40.0, "stars": [3, 6, 8]},
	"normal": {"name": "ふつう", "time": 40.0, "turns": 3.0, "speed": 320.0, "tol": 28.0, "stars": [3, 6, 8]},
	"hard":   {"name": "むずかしい", "time": 35.0, "turns": 3.5, "speed": 420.0, "tol": 20.0, "stars": [3, 6, 8]},
	"exam":   {"name": "皆伝試験", "time": 35.0, "turns": 4.0, "speed": 480.0, "tol": 18.0, "stars": [3, 6, 8],
		"pass": 8},
}

var FONT: Font = load("res://fonts/NotoSansJP-Subset.ttf")
const INK := Color("3a2a20")

var level := "normal"
var P: Dictionary
var state := "count"       # count / roll / stick / drop / done
var count := 3.0
var t_left := 0.0
var clock := 0.0
var idx := 0               # 何こ目（0〜2）
var progress := 0.0        # 丸め具合 0〜1
var last_angle := 0.0
var dragging := false
var slide_x := 120.0
var slide_dir := 1.0
var drop_t := 0.0
var placed: Array = []     # {off, pts}
var lumps: Array = []      # 生地のでこぼこ
var fx: Array = []         # {text, pos, t, col}
var rng := RandomNumberGenerator.new()


func setup(lv: String, seed_value := -1) -> void:
	level = lv
	P = LEVELS[lv]
	t_left = P.time
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	_new_dough()


func _ready() -> void:
	if P.is_empty():
		setup(level)


func _new_dough() -> void:
	progress = 0.0
	lumps.clear()
	for i in 5:
		lumps.append({"k": rng.randi_range(2, 5), "a": rng.randf_range(0.06, 0.16), "ph": rng.randf() * TAU})


func _slot_y(i: int) -> float:
	return STICK_BOTTOM - 120 - i * (R * 2 - 8)


func _process(delta: float) -> void:
	clock += delta
	match state:
		"count":
			count -= delta
			if count <= 0.0:
				state = "roll"
		"roll", "stick", "drop":
			t_left -= delta
			if state == "stick":
				slide_x += slide_dir * P.speed * delta
				if slide_x > W - 90:
					slide_x = W - 90
					slide_dir = -1.0
				elif slide_x < 90:
					slide_x = 90
					slide_dir = 1.0
			elif state == "drop":
				drop_t += delta
				if drop_t >= 0.25:
					_after_drop()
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
			dragging = false
	elif e is InputEventMouseMotion and dragging:
		drag(e.position)


func press(p: Vector2) -> void:
	if state == "roll":
		dragging = true
		last_angle = (p - DOUGH).angle()
	elif state == "stick":
		_drop()


# 生地のまわりを指がまわった角度の分だけ丸くなる（どっち回りでもよい）
func drag(p: Vector2) -> void:
	if state != "roll":
		return
	var v := p - DOUGH
	if v.length() < 25:
		return
	var a := v.angle()
	var d := absf(wrapf(a - last_angle, -PI, PI))
	last_angle = a
	progress = minf(1.0, progress + d / (TAU * P.turns))
	if progress >= 1.0:
		dragging = false
		Snd.sfx("pon")
		fx.append({"text": "まんまる！", "pos": DOUGH + Vector2(-80, -110), "t": 0.0, "col": Color("a0522d")})
		state = "stick"
		slide_x = 90.0 if rng.randf() < 0.5 else W - 90.0
		slide_dir = 1.0 if slide_x < W / 2 else -1.0


func _drop() -> void:
	state = "drop"
	drop_t = 0.0
	var off := slide_x - STICK_X
	var a := absf(off)
	var pts := 0
	var word := "ずれちゃった"
	if a <= P.tol:
		pts = 3
		word = "ぴったり！"
	elif a <= P.tol * 2.0:
		pts = 2
		word = "いい感じ"
	elif a <= P.tol * 3.5:
		pts = 1
		word = "ちょっとずれた"
	placed.append({"off": clampf(off, -R * 0.9, R * 0.9), "pts": pts})
	Snd.grade(pts)
	fx.append({"text": word, "pos": Vector2(STICK_X + 90, _slot_y(idx)), "t": 0.0,
		"col": Color("a0522d") if pts >= 2 else Color("8a6a5a")})


func _after_drop() -> void:
	idx += 1
	if idx >= 3:
		_finish()
	else:
		_new_dough()
		state = "roll"


func points() -> int:
	var s := 0
	for p in placed:
		s += p.pts
	return s


func stars() -> int:
	var s := 0
	for i in 3:
		if points() >= P.stars[i]:
			s = i + 1
	return s


func result() -> Dictionary:
	var r := {"level": level, "done": placed.size(), "points": points(), "stars": stars(),
		"time_left": snappedf(t_left, 0.1)}
	if level == "exam":
		r["pass"] = placed.size() == 3 and points() >= P.pass
	r["lines"] = [Tr.f("できたお団子 %d / 3 こ", placed.size()), Tr.f("まっすぐ度 %d / 9 点", points())]
	return r


func _finish() -> void:
	if state == "done":
		return
	state = "done"
	finished.emit(result())


# ---------------- 絵 ----------------

func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("f3ead2"))
	# 作業台（木のまな板）
	draw_rect(Rect2(0, 330, W, H - 330), Color("e2c79a"))
	draw_rect(Rect2(40, 380, W - 80, 380), Color("edd6ab"))
	draw_rect(Rect2(40, 380, W - 80, 380), Color("b98d58"), false, 4)
	# お皿と串
	draw_circle(Vector2(STICK_X, STICK_BOTTOM - 20), 150, Color("f8f4ec"))
	draw_arc(Vector2(STICK_X, STICK_BOTTOM - 20), 150, 0, TAU, 48, Color("c9b79a"), 3)
	draw_line(Vector2(STICK_X, STICK_BOTTOM + 30), Vector2(STICK_X, _slot_y(2) - R - 40), Color("c8a46a"), 10)
	# 刺したお団子
	for i in placed.size():
		_draw_ball(Vector2(STICK_X + placed[i].off, _slot_y(i)), COLORS[i], 1.0, 1.0)
	if state == "drop":
		var k := drop_t / 0.25
		_draw_ball(Vector2(slide_x, _slot_y(idx) - 40 * (1 - k)), COLORS[idx], 1.0, 1.0)
	# まだの段のめやす（点線の丸）
	if state in ["roll", "stick"]:
		draw_arc(Vector2(STICK_X, _slot_y(idx)), R, 0, TAU, 40, Color(0.6, 0.45, 0.3, 0.35), 3)
	# 丸め中の生地
	if state in ["roll", "count"] and idx < 3:
		_draw_ball(DOUGH, COLORS[idx], progress, 1.25)
		# 指でなぞる目印
		var ga := clock * 2.5
		var gp := DOUGH + Vector2(cos(ga), sin(ga)) * 120
		draw_arc(DOUGH, 120, 0, TAU, 48, Color(0.63, 0.32, 0.18, 0.25), 3)
		draw_circle(gp, 14, Color(0.63, 0.32, 0.18, 0.5))
		# 丸め具合のバー
		draw_rect(Rect2(160, 720, 400, 18), Color(1, 1, 1, 0.8))
		draw_rect(Rect2(160, 720, 400 * progress, 18), COLORS[idx].darkened(0.15))
		draw_rect(Rect2(160, 720, 400, 18), INK, false, 2)
	# 刺すときに左右に動くお団子
	if state == "stick":
		_draw_ball(Vector2(slide_x, _slot_y(idx) - 40), COLORS[idx], 1.0, 1.0)
		var ty := _slot_y(idx) - 40 - R - 18
		draw_colored_polygon(PackedVector2Array([Vector2(STICK_X - 18, ty - 26), Vector2(STICK_X + 18, ty - 26), Vector2(STICK_X, ty)]), Color("a0522d"))
	for f in fx:
		var c: Color = f.col
		c.a = 1.0 - f.t
		_text(f.text, f.pos + Vector2(0, -30 * f.t), 36, c)
	_draw_hud()


# round: 0＝でこぼこ 〜 1＝まんまる
func _draw_ball(c: Vector2, col: Color, round: float, sc: float) -> void:
	var pts := PackedVector2Array()
	var n := 48
	for i in n:
		var a := TAU * i / n
		var r := R * sc
		for l in lumps:
			r += R * sc * l.a * (1.0 - round) * sin(a * l.k + l.ph)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, Color("6a4a32"), 3, true)
	draw_circle(c + Vector2(-R * 0.35, -R * 0.4) * sc, R * 0.16 * sc, Color(1, 1, 1, 0.6))


func _draw_hud() -> void:
	var frac: float = t_left / P.time
	draw_rect(Rect2(40, 40, W - 80, 22), Color(1, 1, 1, 0.7))
	draw_rect(Rect2(40, 40, (W - 80) * frac, 22), Color("7fb35a") if frac > 0.25 else Color("e0985a"))
	draw_rect(Rect2(40, 40, W - 80, 22), INK, false, 2)
	_text(Tr.f("%s　お団子 %d / 3", [P.name, placed.size()]), Vector2(40, 110), 34, INK)
	if level == "exam":
		_text(Tr.f("合格: 3こ作って %d 点以上", P.pass), Vector2(40, 160), 26, Color("6a5040"))
	match state:
		"count":
			_text("生地をくるくるなぞって丸めてね", Vector2(90, 250), 36, INK)
			_text("丸めたら、串のまん中でタップ", Vector2(130, 300), 30, Color("6a5040"))
			_text(str(int(ceil(count))), Vector2(W / 2 - 20, 900), 110, Color("a0522d"))
		"roll":
			_text(Tr.f("%sの生地を、くるくる丸めて", COLOR_NAMES[idx]), Vector2(160, 250), 32, INK)
		"stick":
			_text("串のまん中に来たらタップ！", Vector2(170, 250), 32, INK)


func _text(s: String, p: Vector2, size: int, col: Color) -> void:
	draw_string(FONT, p, Tr.t(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
