extends Node2D
# 修行「お茶摘み」: 茶畑の茂みから、明るい黄緑の新芽（一芯二葉）だけをタップして摘む。
# 濃い緑の古い葉を摘むとミス。難易度は数字だけ変える（LEVELS）。
# setup(level) → add_child → finished(result) が飛んでくる。

signal finished(result: Dictionary)

const W := 720
const H := 1280
const ROWS := [470.0, 690.0, 910.0]          # 茂みの列（上のふち）
const BASKET := Vector2(600, 1150)
# time: 秒 / slots: 同時に出る数 / bud: 新芽の割合 / size: 新芽の大きさ / life: 新芽が出ている秒数
# olds: 出てくる古い葉の形（one 1枚 / two 2枚 / same 新芽と同じ形） / old: 古い葉の色 / bud_col: 新芽の色 / sway: 風でゆれる / stars: ★1,★2,★3 に要る数
const LEVELS := {
	"easy":   {"name": "やさしい", "time": 30.0, "slots": 6, "bud": 0.8, "size": 1.15, "life": 6.0,
		"old": Color("2f6b34"), "bud_col": Color("b5e06a"), "sway": 0.0, "stars": [6, 10, 14], "olds": ["one"]},
	"normal": {"name": "ふつう", "time": 30.0, "slots": 8, "bud": 0.6, "size": 1.0, "life": 5.0,
		"old": Color("3d7a3a"), "bud_col": Color("a9d862"), "sway": 0.0, "stars": [8, 13, 18], "olds": ["one", "two"]},
	"hard":   {"name": "むずかしい", "time": 30.0, "slots": 9, "bud": 0.5, "size": 0.85, "life": 4.0,
		"old": Color("5c9a46"), "bud_col": Color("9ccf58"), "sway": 10.0, "stars": [10, 15, 20], "olds": ["one", "two", "same"]},
	"exam":   {"name": "皆伝試験", "time": 30.0, "slots": 9, "bud": 0.5, "size": 0.85, "life": 3.6,
		"old": Color("5c9a46"), "bud_col": Color("9ccf58"), "sway": 12.0, "stars": [10, 15, 20],
		"pass": 18, "max_miss": 2, "olds": ["one", "two", "same"]},
}

var FONT: Font = load("res://fonts/NotoSansJP-Subset.ttf")
const INK := Color("3a2a20")

var level := "normal"
var P: Dictionary
var items: Array = []     # {pos, bud, t, life, phase, gone}
var fx: Array = []        # {pos, t, kind, to}
var picked := 0
var miss := 0
var t_left := 0.0
var count := 3.0           # はじまる前のカウントダウン
var state := "count"       # count / play / done
var spawn_cd := 0.0
var clock := 0.0
var rng := RandomNumberGenerator.new()


func setup(lv: String, seed_value := -1) -> void:
	level = lv
	P = LEVELS[lv]
	t_left = P.time
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()


func _ready() -> void:
	if P.is_empty():
		setup(level)


func _process(delta: float) -> void:
	clock += delta
	if state == "count":
		count -= delta
		if count <= 0.0:
			state = "play"
			for i in P.slots:
				_spawn(rng.randf_range(0.0, 1.5))
	elif state == "play":
		t_left -= delta
		for it in items:
			it.t += delta
		items = items.filter(func(it): return it.t < it.life and not it.gone)
		spawn_cd -= delta
		if items.size() < P.slots and spawn_cd <= 0.0:
			_spawn(0.0)
			spawn_cd = 0.25
		if t_left <= 0.0:
			t_left = 0.0
			_finish()
	for f in fx:
		f.t += delta
	fx = fx.filter(func(f): return f.t < 0.8)
	queue_redraw()


func _spawn(delay: float) -> void:
	var is_bud: bool = rng.randf() < P.bud
	for _try in 20:
		var row: float = ROWS[rng.randi() % ROWS.size()]
		var pos := Vector2(rng.randf_range(70, W - 70), row + rng.randf_range(-10, 120))
		var ok := true
		for it in items:
			if it.pos.distance_to(pos) < 80:
				ok = false
				break
		if ok:
			var life: float = P.life * rng.randf_range(0.85, 1.2)
			if not is_bud:
				life *= 1.3
			var shape: String = "" if is_bud else P.olds[rng.randi() % P.olds.size()]
			items.append({"pos": pos, "bud": is_bud, "shape": shape, "t": -delay, "life": life,
				"phase": rng.randf() * TAU, "gone": false})
			return


func _sway(it: Dictionary) -> Vector2:
	if P.sway <= 0.0:
		return Vector2.ZERO
	return Vector2(sin(clock * 1.6 + it.phase) * P.sway, 0)


func _unhandled_input(e: InputEvent) -> void:
	if state != "play":
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		tap(e.position)


func tap(p: Vector2) -> void:
	var best: Dictionary = {}
	var best_d := 9999.0
	for it in items:
		if it.t < 0.0:
			continue
		var d: float = (it.pos + _sway(it)).distance_to(p)
		var r: float = 44.0 * (1.0 if it.shape == "one" else P.size)
		if d < r and d < best_d:
			best = it
			best_d = d
	if best.is_empty():
		return
	best.gone = true
	var at: Vector2 = best.pos + _sway(best)
	if best.bud:
		picked += 1
		Snd.sfx("pick", randf_range(0.94, 1.08))
		fx.append({"pos": at, "t": 0.0, "kind": "bud"})
	else:
		miss += 1
		Snd.sfx("miss")
		fx.append({"pos": at, "t": 0.0, "kind": "miss", "shape": best.shape, "phase": best.phase})


func stars() -> int:
	var score := picked - miss
	var s := 0
	for i in 3:
		if score >= P.stars[i]:
			s = i + 1
	return s


func result() -> Dictionary:
	var r := {"level": level, "picked": picked, "miss": miss, "stars": stars()}
	if level == "exam":
		r["pass"] = picked >= P.pass and miss <= P.max_miss
	r["lines"] = [Tr.f("摘んだ新芽 %d こ", picked), Tr.f("ミス %d 回", miss)]
	return r


func _finish() -> void:
	state = "done"
	finished.emit(result())


# ---------------- 絵 ----------------

func _draw() -> void:
	# 空と遠くの山
	draw_rect(Rect2(0, 0, W, H), Color("f3ead2"))
	draw_rect(Rect2(0, 0, W, 360), Color("dfeef0"))
	draw_circle(Vector2(140, 420), 260, Color("cfe0bf"))
	draw_circle(Vector2(560, 440), 300, Color("c4d9b3"))
	draw_rect(Rect2(0, 380, W, H - 380), Color("e8dcb8"))
	# 茶畑の列（奥から）
	for row in ROWS:
		_draw_hedge(row)
	# 新芽・古い葉
	for it in items:
		if it.t < 0.0:
			continue
		var a := 1.0
		var grow: float = clamp(it.t / 0.25, 0.0, 1.0)
		var left: float = it.life - it.t
		if left < 0.5:
			a = left / 0.5
		var p: Vector2 = it.pos + _sway(it)
		if it.bud:
			_draw_bud(p, P.size * grow, a)
		else:
			_draw_old(p, grow, a, it.phase, it.shape)
	# かご
	_draw_basket()
	# エフェクト
	for f in fx:
		var k: float = f.t / 0.8
		if f.kind == "bud":
			var q: Vector2 = f.pos.lerp(BASKET + Vector2(0, -30), ease(k, 0.6))
			_draw_bud(q, P.size * (1.0 - k * 0.5), 1.0 - k * 0.3)
		else:
			var q2: Vector2 = f.pos + Vector2(sin(f.t * 40) * 6 * (1 - k), 0)
			_draw_old(q2, 1.0, 1.0 - k, f.phase, f.shape)
			_text("×", q2 + Vector2(-14, -30), 40, Color(0.8, 0.3, 0.25, 1.0 - k))
	_draw_hud()


func _draw_hedge(y: float) -> void:
	var dark := Color("3f7d3e")
	var mid := Color("4f9147")
	for i in 9:
		var x := -20 + i * 95.0
		draw_circle(Vector2(x, y + 70), 80, dark)
	draw_rect(Rect2(0, y + 70, W, 110), dark)
	for i in 10:
		var x2 := 20 + i * 80.0
		draw_circle(Vector2(x2, y + 50), 46, mid)
	draw_rect(Rect2(0, y + 175, W, 14), Color("c9b98e"))


func _draw_bud(p: Vector2, s: float, a: float, base := Color(0, 0, 0, 0)) -> void:
	if s <= 0.01:
		return
	var is_bud := base.a == 0.0
	var col: Color = P.bud_col if is_bud else base
	col.a = a
	var line := Color(0.25, 0.4, 0.15, a)
	# 茎
	draw_line(p + Vector2(0, 18) * s, p + Vector2(0, -10) * s, line, 4 * s)
	# 二葉
	_leaf(p + Vector2(-14, 6) * s, Vector2(-1, -0.4), 16 * s, 9 * s, col, line)
	_leaf(p + Vector2(14, 0) * s, Vector2(1, -0.5), 16 * s, 9 * s, col, line)
	# 一芯（先っぽ）
	_leaf(p + Vector2(0, -20) * s, Vector2(0, -1), 15 * s, 7 * s, col.lightened(0.15 if is_bud else 0.05), line)
	if not is_bud:
		return
	# きらっ
	draw_circle(p + Vector2(6, -30) * s, 3 * s, Color(1, 1, 0.9, 0.9 * a))


func _draw_old(p: Vector2, s: float, a: float, ph: float, shape: String) -> void:
	if s <= 0.01:
		return
	var col: Color = P.old
	col.a = a
	var line := Color(0.15, 0.3, 0.12, a)
	if shape == "same":   # 新芽と同じ形、色だけ濃い（育ちすぎた芽）
		_draw_bud(p, P.size * s, a, col)
		return
	if shape == "two":    # 2枚の葉
		draw_line(p + Vector2(0, 16) * s, p + Vector2(0, -4) * s, line, 3 * s)
		_leaf(p + Vector2(-15, -2) * s, Vector2(-1, -0.7), 20 * s, 11 * s, col, line)
		_leaf(p + Vector2(15, -6) * s, Vector2(1, -0.8), 20 * s, 11 * s, col, line)
		return
	var dir := Vector2(cos(ph), -0.6).normalized()
	_leaf(p, dir, 26 * s, 14 * s, col, line)


func _leaf(c: Vector2, dir: Vector2, length: float, width: float, col: Color, line: Color) -> void:
	dir = dir.normalized()
	var n := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array()
	for i in 13:
		var u := float(i) / 12.0 * 2.0 - 1.0          # -1..1（根元→先）
		var w := width * sqrt(max(0.0, 1.0 - u * u))
		pts.append(c + dir * u * length + n * w)
	for i in range(12, -1, -1):
		var u2 := float(i) / 12.0 * 2.0 - 1.0
		var w2 := width * sqrt(max(0.0, 1.0 - u2 * u2))
		pts.append(c + dir * u2 * length - n * w2)
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, line, 2.0, true)
	draw_line(c - dir * length * 0.9, c + dir * length * 0.8, line, 1.5)


func _draw_basket() -> void:
	var b := BASKET
	draw_arc(b + Vector2(0, -20), 70, PI, TAU, 24, Color("8a5a2b"), 8)
	var body := PackedVector2Array([b + Vector2(-80, -20), b + Vector2(80, -20), b + Vector2(62, 60), b + Vector2(-62, 60)])
	draw_colored_polygon(body, Color("c48a4a"))
	for i in 4:
		draw_line(b + Vector2(-75 + i * 2, -2 + i * 18), b + Vector2(75 - i * 2, -2 + i * 18), Color("8a5a2b"), 3)
	var shown := mini(picked, 12)
	for i in shown:
		var q := b + Vector2(-50 + (i % 6) * 20, -26 - (i / 6) * 10)
		draw_circle(q, 9, P.bud_col)


func _draw_hud() -> void:
	# 時間のバー
	var frac: float = t_left / P.time
	draw_rect(Rect2(40, 40, W - 80, 22), Color(1, 1, 1, 0.7))
	draw_rect(Rect2(40, 40, (W - 80) * frac, 22), Color("7fb35a") if frac > 0.25 else Color("e0985a"))
	draw_rect(Rect2(40, 40, W - 80, 22), INK, false, 2)
	_text(Tr.f("%s　摘んだ新芽 %d", [P.name, picked]), Vector2(40, 110), 34, INK)
	if miss > 0:
		_text(Tr.f("ミス %d", miss), Vector2(W - 170, 110), 34, Color("b0503a"))
	if level == "exam":
		_text(Tr.f("合格: %d こ以上・ミス %d 回まで", [P.pass, P.max_miss]), Vector2(40, 160), 26, Color("6a5040"))
	if state == "count":
		_text("明るい黄緑の新芽だけ摘んでね", Vector2(80, 260), 36, INK)
		_text("（濃い緑の古い葉はだめ）", Vector2(160, 310), 28, Color("6a5040"))
		_text(str(int(ceil(count))), Vector2(W / 2 - 20, 640), 110, Color("a0522d"))


func _text(s: String, p: Vector2, size: int, col: Color) -> void:
	draw_string(FONT, p, Tr.t(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
