extends Node2D
# 修行「お茶をいれる」: ①お湯を湯のみに移して冷ます（1回で約10℃）→ ちょうどいい温度で きゅうすへ
# ②茶葉が開くのを見て、ちょうどいいところでタップ ③湯のみ3つを長押しして注ぐ（量をそろえる）。
# 温度・蒸らし・そろい方 各3点×3＝9点。難易度でお茶の種類が変わる。
# setup(level) → add_child → finished(result) が飛んでくる。

signal finished(result: Dictionary)

const W := 720
const H := 1280
const KYUSU := Vector2(250, 640)
const YUNOMI := Vector2(470, 860)
const THERMO := Rect2(610, 430, 40, 520)    # 40℃〜100℃
const POT_C := Vector2(360, 680)
const CUPS := [Vector2(150, 860), Vector2(360, 860), Vector2(570, 860)]
const POUR_RATE := 0.45                      # 長押し1秒で増える量（1.0 で八分目）
# tea: お茶の名前 / temp: ちょうどいい温度 / rate: 茶葉が開くはやさ / swatch: ちょうどいい色の見本を出す
# loose: 判定のゆるさ / cool: 自然に冷めるはやさ(℃/秒)
const LEVELS := {
	"easy":   {"name": "やさしい", "tea": "ほうじ茶", "temp": 95.0, "rate": 0.26, "swatch": true, "loose": 1.5,
		"time": 50.0, "liquor": Color("b97a45"), "stars": [3, 6, 8]},
	"normal": {"name": "ふつう", "tea": "煎茶", "temp": 80.0, "rate": 0.2, "swatch": true, "loose": 1.0,
		"time": 50.0, "liquor": Color("c8c95a"), "stars": [3, 6, 8]},
	"hard":   {"name": "むずかしい", "tea": "玉露", "temp": 60.0, "rate": 0.15, "swatch": false, "loose": 1.0,
		"time": 50.0, "liquor": Color("b5cf6a"), "stars": [3, 6, 8]},
	"exam":   {"name": "皆伝試験", "tea": "玉露", "temp": 60.0, "rate": 0.16, "swatch": false, "loose": 0.8,
		"time": 45.0, "liquor": Color("b5cf6a"), "stars": [3, 6, 8], "pass": 8},
}
const COOL := 0.5

var FONT: Font = load("res://fonts/NotoSansJP-Subset.ttf")
const INK := Color("3a2a20")

var level := "normal"
var P: Dictionary
var state := "count"        # count / cool / steep / pour / done
var count := 3.0
var clock := 0.0
var t_left := 0.0
var temp := 100.0
var moving := 0.0           # 湯のみに移している最中（秒）
var moves := 0
var steep := 0.0            # 茶葉の開き 0〜（1.0 でちょうど）
var steep_t := 0.0
var twirl_t := -1.0         # 隠れた合図: 茶葉が1枚くるんと回る（-1 はまだ）
const TWIRL_LEAD := 0.2     # ちょうどいいより何秒ぶん早く回りはじめるか
const TWIRL_TIME := 1.0
const TWIRL_LEAF := 3       # 回る葉っぱの番号
var cups := [0.0, 0.0, 0.0]
var pot := 3.0              # きゅうすに残っているお茶
var holding := -1
var score := {"temp": 0, "steep": 0, "pour": 0}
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


func _ready() -> void:
	if P.is_empty():
		setup(level)


func _process(delta: float) -> void:
	clock += delta
	match state:
		"count":
			count -= delta
			if count <= 0.0:
				state = "cool"
		"cool", "steep", "pour":
			t_left -= delta
			if state == "cool":
				temp = maxf(40.0, temp - COOL * delta)
				if moving > 0.0:
					moving -= delta
					if moving <= 0.0:
						temp = maxf(40.0, temp - rng.randf_range(8.0, 12.0))
			elif state == "steep":
				steep_t += delta
				steep += P.rate * delta
				if twirl_t < 0.0 and steep >= 1.0 - P.rate * TWIRL_LEAD:
					twirl_t = 0.0
				elif twirl_t >= 0.0:
					twirl_t += delta
				if steep >= 1.8:
					_steep_done()
			elif state == "pour":
				if holding >= 0 and pot > 0.0:
					var add := minf(POUR_RATE * delta, pot)
					cups[holding] += add
					pot -= add
				if pot <= 0.0001:
					_pour_done()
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
			holding = -1


func press(p: Vector2) -> void:
	match state:
		"cool":
			if moving > 0.0:
				return
			if p.distance_to(YUNOMI) < 110:
				move_to_cup()
			elif p.distance_to(KYUSU) < 130:
				to_kyusu()
		"steep":
			if steep_t > 0.4:
				_steep_done()
		"pour":
			for i in CUPS.size():
				if p.distance_to(CUPS[i]) < 95:
					holding = i
					return


func move_to_cup() -> void:
	moving = 0.6
	moves += 1
	Snd.sfx("tap", 0.8)


func to_kyusu() -> void:
	var d: float = absf(temp - P.temp) / P.loose
	score.temp = 3 if d <= 4 else (2 if d <= 8 else (1 if d <= 13 else 0))
	var word: String = ["", "もう少し", "いい感じ", "ちょうどいい！"][score.temp]
	if score.temp == 0:
		word = "熱すぎたかも…" if temp > P.temp else "冷めすぎたかも…"
	_say("%d℃ " % int(round(temp)) + word, Vector2(120, 420))
	Snd.grade(score.temp)
	state = "steep"


func _steep_done() -> void:
	if state != "steep":
		return
	var d: float = absf(steep - 1.0) / P.loose
	score.steep = 3 if d <= 0.09 else (2 if d <= 0.18 else (1 if d <= 0.32 else 0))
	var word: String = ["", "", "いい香り", "ちょうどいい！"][score.steep]
	if score.steep <= 1:
		word = "まだ薄いかな…" if steep < 1.0 else "ちょっと苦いかも…"
	_say(word, Vector2(220, 420))
	Snd.grade(score.steep)
	state = "pour"


func _pour_done() -> void:
	if state != "pour":
		return
	holding = -1
	var spread: float = (cups.max() - cups.min()) / P.loose
	score.pour = 3 if spread <= 0.1 else (2 if spread <= 0.2 else (1 if spread <= 0.35 else 0))
	_say(["ばらばら…", "もう少し", "いい感じ", "ぴったりそろった！"][score.pour], Vector2(200, 700))
	Snd.grade(score.pour)
	_finish()


func points() -> int:
	return score.temp + score.steep + score.pour


func stars() -> int:
	var s := 0
	for i in 3:
		if points() >= P.stars[i]:
			s = i + 1
	return s


func result() -> Dictionary:
	var r := {"level": level, "points": points(), "stars": stars(), "score": score.duplicate(), "moves": moves}
	if level == "exam":
		r["pass"] = points() >= P.pass
	r["lines"] = ["%s" % P.tea, Tr.f("温度 %d・蒸らし %d・そろい方 %d（%d / 9 点）", [score.temp, score.steep, score.pour, points()])]
	return r


func _finish() -> void:
	if state == "done":
		return
	state = "done"
	holding = -1
	await get_tree().create_timer(1.0).timeout
	finished.emit(result())


func _say(s: String, p: Vector2) -> void:
	fx.append({"text": s, "pos": p, "t": 0.0})


func liquor_color(s: float) -> Color:
	var base: Color = P.liquor
	if s <= 1.0:
		return Color("f4eccd").lerp(base, s)
	return base.lerp(base.darkened(0.45), clampf((s - 1.0) / 0.7, 0.0, 1.0))


# ---------------- 絵 ----------------

func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("f3ead2"))
	draw_rect(Rect2(0, 380, W, H - 380), Color("d8bd8e"))
	draw_rect(Rect2(0, 1040, W, 240), Color("c7a676"))
	match state:
		"count", "cool":
			_draw_cool()
		"steep":
			_draw_steep()
		"pour", "done":
			_draw_pour()
	for f in fx:
		_text(f.text, f.pos + Vector2(0, -30 * f.t), 34, Color(0.63, 0.32, 0.18, 1.0 - f.t))
	_draw_hud()


func _draw_cool() -> void:
	_draw_kyusu(KYUSU, 1.0)
	_text("きゅうすへ", KYUSU + Vector2(-70, 150), 28, INK)
	# 湯のみ（冷まし用）
	var steam := temp > 70.0
	_draw_cup(YUNOMI, 0.75 if moving > 0.0 else 0.0, Color("e9eef0"), 1.0)
	_text("湯のみに移す", YUNOMI + Vector2(-85, 130), 28, INK)
	# やかんのお湯の湯気
	if steam:
		for k in 3:
			var u := fmod(clock * 0.7 + k * 0.33, 1.0)
			draw_circle(KYUSU + Vector2(-40 + k * 40 + sin(u * 5) * 8, -110 - u * 80), 10 + u * 12, Color(1, 1, 1, 0.5 * (1 - u)))
	_draw_thermo()


func _draw_thermo() -> void:
	var r := THERMO
	draw_rect(r, Color("fbf6ea"))
	var band_hi := _temp_y(P.temp + 4 * P.loose)
	var band_lo := _temp_y(P.temp - 4 * P.loose)
	draw_rect(Rect2(r.position.x, band_hi, r.size.x, band_lo - band_hi), Color(0.5, 0.75, 0.4, 0.5))
	var y := _temp_y(temp)
	draw_rect(Rect2(r.position.x + 10, y, r.size.x - 20, r.end.y - y), Color("e0645a"))
	draw_rect(r, INK, false, 3)
	draw_circle(Vector2(r.get_center().x, r.end.y + 26), 30, Color("e0645a"))
	for t in [100, 80, 60, 40]:
		_text("%d" % t, Vector2(r.position.x - 56, _temp_y(t) + 10), 22, Color("6a5040"))
	_text("%d℃" % int(round(temp)), Vector2(r.position.x - 40, r.position.y - 20), 30, INK)


func _temp_y(t: float) -> float:
	return THERMO.end.y - (t - 40.0) / 60.0 * THERMO.size.y


func _draw_steep() -> void:
	# きゅうすの中（上から）
	draw_circle(POT_C, 230, Color("6f5a4a"))
	draw_circle(POT_C, 200, liquor_color(steep))
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 7
	var open := clampf(steep, 0.0, 1.3)
	for i in 14:
		var a := rng2.randf() * TAU
		var d := rng2.randf_range(20, 160)
		var p := POT_C + Vector2(cos(a), sin(a)) * d + Vector2(sin(clock + i) * 3, 0)
		var ang := rng2.randf() * TAU
		if i == TWIRL_LEAF and twirl_t >= 0.0 and twirl_t < TWIRL_TIME:
			var k2 := twirl_t / TWIRL_TIME
			ang += TAU * (1.0 - pow(1.0 - k2, 2.0))   # くるんと1回転（はじめ速く、ゆっくり止まる）
		var dir := Vector2(cos(ang), sin(ang))
		var n := Vector2(-dir.y, dir.x)
		var length := 26.0
		var width := 3.0 + 11.0 * open
		var pts := PackedVector2Array()
		for k in 9:
			var u := k / 8.0 * 2.0 - 1.0
			pts.append(p + dir * u * length + n * width * sqrt(maxf(0.0, 1.0 - u * u)))
		for k in range(8, -1, -1):
			var u2 := k / 8.0 * 2.0 - 1.0
			pts.append(p + dir * u2 * length - n * width * sqrt(maxf(0.0, 1.0 - u2 * u2)) * 0.4)
		draw_colored_polygon(pts, Color("4f7a35").lerp(Color("6e9a45"), open * 0.6))
	if P.swatch:
		draw_circle(Vector2(560, 300), 30, P.liquor)
		draw_arc(Vector2(560, 300), 30, 0, TAU, 32, INK, 2)
		_text("ちょうどいい色", Vector2(450, 360), 24, INK)


func _draw_pour() -> void:
	# きゅうすの残り
	draw_rect(Rect2(160, 470, 400, 24), Color(1, 1, 1, 0.7))
	draw_rect(Rect2(160, 470, 400 * pot / 3.0, 24), P.liquor.darkened(0.1))
	draw_rect(Rect2(160, 470, 400, 24), INK, false, 2)
	_text("きゅうすのお茶", Vector2(250, 460), 26, INK)
	_draw_kyusu(Vector2(360, 620) if holding < 0 else CUPS[holding] + Vector2(70, -200), 0.6, holding >= 0)
	for i in CUPS.size():
		_draw_cup(CUPS[i], cups[i], liquor_color(1.0), 1.0, true)


func _draw_kyusu(c: Vector2, sc: float, tilt := false) -> void:
	var body := Color("8a5a3c")
	var rot := -0.5 if tilt else 0.0
	var xf := Transform2D(rot, Vector2(sc, sc), 0.0, c)
	draw_set_transform_matrix(xf)
	draw_circle(Vector2(0, 0), 95, body)
	draw_rect(Rect2(-60, -100, 120, 30), body.darkened(0.15))
	draw_circle(Vector2(0, -108), 16, body.darkened(0.25))
	draw_colored_polygon(PackedVector2Array([Vector2(-90, -10), Vector2(-160, -60), Vector2(-150, -40), Vector2(-85, 20)]), body)
	draw_rect(Rect2(80, -20, 90, 22), Color("5a3a28"))   # 横手
	draw_circle(Vector2(-25, -30), 14, Color(1, 1, 1, 0.25))
	if tilt:
		draw_line(Vector2(-158, -52), Vector2(-160, 120), liquor_color(1.0), 10)
	draw_set_transform_matrix(Transform2D.IDENTITY)


# fill: 0〜1.2（1.0 で八分目）
func _draw_cup(c: Vector2, fill: float, col: Color, sc: float, line := false) -> void:
	var w := 90.0 * sc
	var h := 110.0 * sc
	var top := c.y - h / 2
	var pts := PackedVector2Array([Vector2(c.x - w, top), Vector2(c.x + w, top), Vector2(c.x + w * 0.8, top + h), Vector2(c.x - w * 0.8, top + h)])
	draw_colored_polygon(pts, Color("f7f3ea"))
	if fill > 0.0:
		var f := clampf(fill / 1.25, 0.0, 1.0)
		var ly := top + h - h * f
		var k := 1.0 - (ly - top) / h * 0.2
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - w * k, ly), Vector2(c.x + w * k, ly), Vector2(c.x + w * 0.8, top + h), Vector2(c.x - w * 0.8, top + h)]), col)
	pts.append(pts[0])
	draw_polyline(pts, Color("6a5a4a"), 3)
	if line:   # 八分目の線
		var y8 := top + h - h * (1.0 / 1.25)
		draw_dashed_line(Vector2(c.x - w * 0.95, y8), Vector2(c.x + w * 0.95, y8), Color(0.4, 0.3, 0.2, 0.5), 2, 6)


func _draw_hud() -> void:
	var frac: float = t_left / P.time
	draw_rect(Rect2(40, 40, W - 80, 22), Color(1, 1, 1, 0.7))
	draw_rect(Rect2(40, 40, (W - 80) * frac, 22), Color("7fb35a") if frac > 0.25 else Color("e0985a"))
	draw_rect(Rect2(40, 40, W - 80, 22), INK, false, 2)
	_text(Tr.f("%s　%s", [P.name, P.tea]), Vector2(40, 110), 34, INK)
	if level == "exam":
		_text(Tr.f("合格: %d 点以上", P.pass), Vector2(40, 160), 26, Color("6a5040"))
	var msg := ""
	match state:
		"count":
			msg = Tr.f("%sは %d℃ くらいのお湯で\n湯のみに移すと、お湯が冷めるよ", [P.tea, int(P.temp)])
			_text(str(int(ceil(count))), Vector2(W / 2.0 - 20, 1180), 90, Color("a0522d"))
		"cool":
			msg = Tr.f("1. %d℃ くらいになったら、きゅうすへ", int(P.temp))
		"steep":
			msg = "2. 茶葉が開いたら、タップ"
		"pour":
			msg = "3. 湯のみを長押しして注いでね\n（3つの量をそろえよう）"
	var y := 230.0
	for line in msg.split("\n"):
		_text(line, Vector2(40, y), 30, INK)
		y += 42


func _text(s: String, p: Vector2, size: int, col: Color) -> void:
	draw_string(FONT, p, Tr.t(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
