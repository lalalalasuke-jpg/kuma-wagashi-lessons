extends Node2D
# 修行「練り切り」: 見本を見て ①生地の色をえらぶ ②ヘラで花びらの切れ目を入れる（外から中へなぞる）
# ③まん中に花芯をのせる。色・切れ目のそろい方・花芯の位置で点（各3点×3＝9点）。
# setup(level) → add_child → finished(result) が飛んでくる。

signal finished(result: Dictionary)

const W := 720
const H := 1280
const C := Vector2(360, 700)        # 作る練り切りのまん中
const RAD := 170.0
const SAMPLE := Vector2(590, 250)   # 見本の場所
const SAMPLE_SC := 0.45
const SWATCH_Y := 1110.0
# 見本の種類: 名前・花びら・正しい色・まちがえやすい色
const KINDS := {
	"sakura": {"name": "桜", "petals": 5, "col": Color("f6c3cf"), "near": [Color("f2a7b8"), Color("f9dde2")], "far": Color("c9e0a5")},
	"ume":    {"name": "梅", "petals": 5, "col": Color("e98a9b"), "near": [Color("f0a3ae"), Color("d9707f")], "far": Color("f6e3a1")},
	"kikyo":  {"name": "桔梗", "petals": 5, "col": Color("b9a3d6"), "near": [Color("a58cc9"), Color("cdbde3")], "far": Color("f6c3cf")},
	"kiku":   {"name": "菊", "petals": 8, "col": Color("f3d77a"), "near": [Color("f0c95a"), Color("f7e4a6")], "far": Color("b9a3d6")},
	"tsubaki":{"name": "椿", "petals": 6, "col": Color("d9606f"), "near": [Color("e07a86"), Color("c94e5e")], "far": Color("fbf6ea")},
}
# loose: 切れ目・花芯の判定のゆるさ（大きいほどやさしい） / kinds: 出る見本 / near: まぎらわしい色の数（4つのうち）/ hide: 見本が隠れるまでの秒（0＝隠れない）
const LEVELS := {
	"easy":   {"name": "やさしい", "time": 45.0, "kinds": ["sakura", "ume"], "near": 1, "hide": 0.0, "loose": 1.5, "stars": [3, 6, 8]},
	"normal": {"name": "ふつう", "time": 40.0, "kinds": ["sakura", "ume", "kikyo", "tsubaki"], "near": 2, "hide": 0.0, "loose": 1.0, "stars": [3, 6, 8]},
	"hard":   {"name": "むずかしい", "time": 40.0, "kinds": ["kikyo", "tsubaki", "kiku"], "near": 2, "hide": 5.0, "loose": 1.0, "stars": [3, 6, 8]},
	"exam":   {"name": "皆伝試験", "time": 35.0, "kinds": ["tsubaki", "kiku"], "near": 2, "hide": 4.0, "loose": 0.9, "stars": [3, 6, 8],
		"pass": 8},
}

var FONT: Font = load("res://fonts/NotoSansJP-Subset.ttf")
const INK := Color("3a2a20")
const PLAIN := Color("f7f1e3")

var level := "normal"
var P: Dictionary
var K: Dictionary
var kind := ""
var state := "count"        # count / color / cut / center / done
var count := 3.0
var t_left := 0.0
var clock := 0.0
var shown := 0.0            # 見本を見ている時間
var swatches: Array = []    # Color（4つ）
var chosen := -1
var correct := -1
var cuts: Array = []        # 切れ目の角度
var center = null           # 花芯の位置（Vector2）
var drag_from = null
var drag_to := Vector2.ZERO
var sample_rot := 0.0
var score := {"color": 0, "cut": 0, "center": 0}
var fx: Array = []
var rng := RandomNumberGenerator.new()


func setup(lv: String, seed_value := -1) -> void:
	level = lv
	P = LEVELS[lv]
	t_left = P.time
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	kind = P.kinds[rng.randi() % P.kinds.size()]
	K = KINDS[kind]
	sample_rot = -PI / 2
	var cols: Array = [K.col]
	var near: Array = K.near.duplicate()
	for i in P.near:
		cols.append(near[i])
	if cols.size() < 4:
		cols.append(K.far)
	while cols.size() < 4:
		cols.append(Color("c9e0a5"))
	# まぜる
	for i in range(cols.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = cols[i]
		cols[i] = cols[j]
		cols[j] = tmp
	swatches = cols
	correct = swatches.find(K.col)


func _ready() -> void:
	if P.is_empty():
		setup(level)


func sample_visible() -> bool:
	return P.hide <= 0.0 or shown < P.hide or state == "done"


func _process(delta: float) -> void:
	clock += delta
	if state == "count":
		count -= delta
		if count <= 0.0:
			state = "color"
	elif state != "done":
		shown += delta
		t_left -= delta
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
	elif e is InputEventMouseMotion and drag_from != null:
		drag_to = e.position


func _swatch_pos(i: int) -> Vector2:
	return Vector2(135 + i * 150, SWATCH_Y)


func press(p: Vector2) -> void:
	match state:
		"color":
			for i in swatches.size():
				if p.distance_to(_swatch_pos(i)) < 60:
					pick_color(i)
					return
		"cut":
			if p.distance_to(C) > RAD * 0.55 and p.distance_to(C) < RAD * 1.5:
				drag_from = p
				drag_to = p
		"center":
			place_center(p)


func release(p: Vector2) -> void:
	if state == "cut" and drag_from != null:
		var from: Vector2 = drag_from
		drag_from = null
		# 外から中へ、ある程度なぞったら切れ目
		if from.distance_to(C) - p.distance_to(C) > 40:
			cut((from - C).angle())


func pick_color(i: int) -> void:
	chosen = i
	score.color = 3 if i == correct else 0
	Snd.grade(score.color)
	_say("いい色！" if i == correct else "ちょっと違う色かも…", C + Vector2(-100, -230))
	state = "cut"


func cut(a: float) -> void:
	cuts.append(wrapf(a, 0.0, TAU))
	if cuts.size() < K.petals:
		Snd.sfx("pick", 0.8 + 0.06 * cuts.size())
	else:
		score.cut = _cut_score()
		Snd.grade(score.cut)
		_say(["切れ目がばらばら…", "もう少し", "いい感じ", "きれいにそろった！"][score.cut], C + Vector2(-120, -230))
		state = "center"


# 切れ目の間かくが、どれだけ等しいか（回したぶんは気にしない）
func cut_error_deg() -> float:
	var s := cuts.duplicate()
	s.sort()
	var ideal: float = TAU / K.petals
	var err := 0.0
	for i in s.size():
		var gap: float = (s[(i + 1) % s.size()] - s[i]) if i < s.size() - 1 else (s[0] + TAU - s[i])
		err += absf(gap - ideal)
	return rad_to_deg(err / s.size())


func _cut_score() -> int:
	var e: float = cut_error_deg() / P.loose
	if e < 7.0:
		return 3
	if e < 13.0:
		return 2
	if e < 22.0:
		return 1
	return 0


func place_center(p: Vector2) -> void:
	if p.distance_to(C) > RAD * 1.2:
		return
	center = p
	var d: float = p.distance_to(C) / P.loose
	score.center = 3 if d < 14 else (2 if d < 28 else (1 if d < 48 else 0))
	Snd.grade(score.center)
	_finish()


func points() -> int:
	return score.color + score.cut + score.center


func stars() -> int:
	var s := 0
	for i in 3:
		if points() >= P.stars[i]:
			s = i + 1
	return s


func result() -> Dictionary:
	var r := {"level": level, "kind": kind, "points": points(), "stars": stars(), "score": score.duplicate()}
	if level == "exam":
		r["pass"] = points() >= P.pass
	r["lines"] = [Tr.f("%sの練り切り", K.name), Tr.f("色 %d・切れ目 %d・花芯 %d（%d / 9 点）", [score.color, score.cut, score.center, points()])]
	return r


func _finish() -> void:
	if state == "done":
		return
	state = "done"
	await get_tree().create_timer(0.8).timeout
	finished.emit(result())


func _say(s: String, p: Vector2) -> void:
	fx.append({"text": s, "pos": p, "t": 0.0})


# ---------------- 絵 ----------------

func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("f3ead2"))
	draw_rect(Rect2(0, 420, W, H - 420), Color("e2c79a"))
	# お皿（黒塗りの和皿）
	draw_circle(C + Vector2(0, 20), RAD + 60, Color("4a3a34"))
	draw_circle(C + Vector2(0, 14), RAD + 48, Color("5a4840"))
	# 作っている練り切り
	var col: Color = swatches[chosen] if chosen >= 0 else PLAIN
	_draw_sweet(C, 1.0, col, cuts, 0.0, center)
	# 切っている途中の線
	if drag_from != null:
		draw_line(drag_from, drag_to, Color("a0522d"), 5)
	# 見本
	draw_rect(Rect2(SAMPLE.x - 120, SAMPLE.y - 120, 240, 240), Color("fbf6ea"))
	draw_rect(Rect2(SAMPLE.x - 120, SAMPLE.y - 120, 240, 240), Color("b98d58"), false, 3)
	_text("見本", SAMPLE + Vector2(-110, -88), 24, Color("6a5040"))
	if sample_visible():
		var ideal: Array = []
		for i in K.petals:
			ideal.append(sample_rot + TAU * i / K.petals)
		_draw_sweet(SAMPLE + Vector2(0, 10), SAMPLE_SC, K.col, ideal, 0.0, SAMPLE + Vector2(0, 10))
	else:
		_text("？", SAMPLE + Vector2(-28, 30), 80, Color("b98d58"))
	# 色えらび
	if state == "color":
		for i in swatches.size():
			var sp := _swatch_pos(i)
			draw_circle(sp, 52, Color("fbf6ea"))
			draw_circle(sp, 44, swatches[i])
			draw_arc(sp, 44, 0, TAU, 32, Color("6a4a32"), 3)
	# 切れ目のガイド（まわりの点線の輪）
	if state == "cut":
		draw_arc(C, RAD + 34, 0, TAU, 64, Color(0.63, 0.32, 0.18, 0.25), 3)
	for f in fx:
		_text(f.text, f.pos + Vector2(0, -30 * f.t), 36, Color(0.63, 0.32, 0.18, 1.0 - f.t))
	_draw_hud()


# 花びらの形: 切れ目のところだけ、ふちが少しへこむ
func _draw_sweet(c: Vector2, sc: float, col: Color, cut_list: Array, _rot: float, ctr) -> void:
	var r0 := RAD * sc
	var pts := PackedVector2Array()
	var n := 96
	for i in n:
		var a := TAU * i / n
		var r := r0
		for ca in cut_list:
			var da := wrapf(a - ca, -PI, PI)
			r -= r0 * 0.13 * exp(-pow(da / 0.09, 2))
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, col.darkened(0.35), 3 * maxf(sc, 0.6), true)
	# 切れ目の線（ふちから中へ）
	for ca in cut_list:
		var dir := Vector2(cos(ca), sin(ca))
		draw_line(c + dir * r0 * 0.86, c + dir * r0 * 0.38, col.darkened(0.3), 3 * maxf(sc, 0.6))
	# ふんわりした光
	draw_circle(c + Vector2(-r0 * 0.35, -r0 * 0.4), r0 * 0.12, Color(1, 1, 1, 0.35))
	# 花芯
	if ctr != null:
		var q: Vector2 = ctr
		for i in 6:
			var a2 := TAU * i / 6
			draw_circle(q + Vector2(cos(a2), sin(a2)) * 9 * maxf(sc, 0.5), 7 * maxf(sc, 0.5), Color("f2c94c"))
		draw_circle(q, 8 * maxf(sc, 0.5), Color("e8b43a"))


func _draw_hud() -> void:
	var frac: float = t_left / P.time
	draw_rect(Rect2(40, 40, W - 80, 22), Color(1, 1, 1, 0.7))
	draw_rect(Rect2(40, 40, (W - 80) * frac, 22), Color("7fb35a") if frac > 0.25 else Color("e0985a"))
	draw_rect(Rect2(40, 40, W - 80, 22), INK, false, 2)
	_text(Tr.f("%s　%sの練り切り", [P.name, K.name]), Vector2(40, 110), 34, INK)
	if level == "exam":
		_text(Tr.f("合格: %d 点以上", P.pass), Vector2(40, 160), 26, Color("6a5040"))
	var msg := ""
	match state:
		"count":
			msg = "見本と同じ練り切りを作ってね"
			if P.hide > 0.0:
				msg += "\n（見本はとちゅうで隠れるよ）"
			_text(str(int(ceil(count))), Vector2(W / 2 - 20, 720), 110, Color("a0522d"))
		"color":
			msg = "1. 見本と同じ色の生地をえらんでね"
		"cut":
			msg = Tr.f("2. 外から中へなぞって切れ目を入れてね\n（%d / %d）", [cuts.size(), K.petals])
		"center":
			msg = "3. まん中をタップして花芯をのせてね"
	var y := 1010.0 if state != "count" else 990.0
	for line in msg.split("\n"):
		_text(line, Vector2(40, y), 28, INK)
		y += 40


func _text(s: String, p: Vector2, size: int, col: Color) -> void:
	draw_string(FONT, p, Tr.t(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
