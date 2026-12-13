extends Node2D
# 修行「おせんべい」: 網の上のおせんべいが きつね色 になったらタップしてひっくり返す → 裏もきつね色でタップしてお皿へ。
# 全部焼けたら、はけでお醤油をぬる仕上げ（なぞる）。焼き加減 85％ ＋ お醤油 15％ で点。
# setup(level) → add_child → finished(result) が飛んでくる。

signal finished(result: Dictionary)

const W := 720
const H := 1280
const SR := 72.0                     # おせんべいの半径
const RAW := Color("f2e6c9")
const GOLD := Color("d9a04e")
const BURNT := Color("5a3a22")
const SHOYU := Color(0.45, 0.25, 0.1, 0.3)
# count: 枚数 / speed: 焼けるはやさ（1.0 で ちょうどいい）/ win: ちょうどいい幅 / gap: 網にのせる間かく(秒)
# stars: ★1,★2,★3 に要る％
const LEVELS := {
	"easy":   {"name": "やさしい", "count": 3, "speed": 0.15, "win": 0.22, "gap": 1.6, "brush": 10.0, "stars": [50, 72, 86]},
	"normal": {"name": "ふつう", "count": 4, "speed": 0.18, "win": 0.17, "gap": 1.3, "brush": 9.0, "stars": [50, 72, 86]},
	"hard":   {"name": "むずかしい", "count": 5, "speed": 0.21, "win": 0.14, "gap": 1.0, "brush": 8.0, "stars": [50, 72, 86]},
	"exam":   {"name": "皆伝試験", "count": 5, "speed": 0.22, "win": 0.13, "gap": 0.9, "brush": 7.0, "stars": [50, 72, 86],
		"pass": 80},
}
const BRUSH_R := 34.0

var FONT: Font = load("res://fonts/NotoSansJP-Subset.ttf")
const INK := Color("3a2a20")

var level := "normal"
var P: Dictionary
var state := "count"        # count / grill / shoyu / done
var count := 3.0
var clock := 0.0
const PUFF_LEAD := 0.15     # 合図の湯気を、ちょうどいいより何秒ぶん早く出すか
var cakes: Array = []       # {pos, side(0/1/2=お皿), b, t0, spd, cols:[a,b], pts:[a,b], paint:Array[bool]}
var fx: Array = []
var brush_left := 0.0
var brushing := false
var brush_pos := Vector2(-100, -100)
var rng := RandomNumberGenerator.new()


func setup(lv: String, seed_value := -1) -> void:
	level = lv
	P = LEVELS[lv]
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	var spots := _grill_spots(P.count)
	var order: Array = range(P.count)
	order.shuffle()
	for i in P.count:
		cakes.append({"pos": spots[i], "side": 0, "b": 0.0, "t0": order[i] * P.gap,
			"spd": P.speed * rng.randf_range(0.8, 1.25), "cols": [RAW, RAW], "pts": [0, 0],
			"paint": [], "shoyu_pos": Vector2.ZERO})


func _ready() -> void:
	if P.is_empty():
		setup(level)


func _grill_spots(n: int) -> Array:
	var rows: Array = {3: [3], 4: [2, 2], 5: [3, 2]}[n]
	var out: Array = []
	var y := 640.0 if rows.size() == 1 else 560.0
	for r in rows:
		for i in r:
			out.append(Vector2(W / 2.0 + (i - (r - 1) / 2.0) * 190.0, y))
		y += 190.0
	return out


func color_of(b: float) -> Color:
	if b <= 1.0:
		return RAW.lerp(GOLD, b)
	return GOLD.lerp(BURNT, clampf((b - 1.0) / 0.55, 0.0, 1.0))


func _process(delta: float) -> void:
	clock += delta
	match state:
		"count":
			count -= delta
			if count <= 0.0:
				state = "grill"
				clock = 0.0
		"grill":
			var all_done := true
			for c in cakes:
				if c.side >= 2:
					continue
				all_done = false
				if clock < c.t0:
					continue
				c.b += c.spd * delta
				# 隠れた合図: ちょうどいい焼き色の少し前（見てから押すまでの間を見込む）に湯気がぽっぽっ
				if not c.get("puffed", false) and c.b >= 1.0 - c.spd * PUFF_LEAD:
					c["puffed"] = true
					c["puff"] = clock
				if c.b >= 1.6:
					_say("こげちゃった…", c.pos + Vector2(-90, -SR - 20), Color("6a4a32"))
					_turn(c, 0)
			if all_done:
				_start_shoyu()
		"shoyu":
			brush_left -= delta
			if brush_left <= 0.0 or _shoyu_done():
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
			brushing = false
	elif e is InputEventMouseMotion and brushing:
		brush(e.position)


func press(p: Vector2) -> void:
	if state == "grill":
		for c in cakes:
			if c.side < 2 and clock >= c.t0 and p.distance_to(c.pos) < SR + 10:
				flip(c)
				return
	elif state == "shoyu":
		brushing = true
		brush(p)


func flip(c: Dictionary) -> void:
	if c.b < 0.3:
		_say("まだ早いかな", c.pos + Vector2(-80, -SR - 20), Color("6a4a32"))
		return
	var d: float = absf(c.b - 1.0)
	var pts := 0
	var word := ""
	if d <= P.win * 0.5:
		pts = 3
		word = "ちょうどいい！"
	elif d <= P.win:
		pts = 2
		word = "いい色"
	elif d <= P.win * 2.0:
		pts = 1
		word = "ちょっと白い" if c.b < 1.0 else "ちょっと濃い"
	else:
		word = "生焼け…" if c.b < 1.0 else "こげ気味…"
	_say(word, c.pos + Vector2(-80, -SR - 20), Color("a0522d") if pts >= 2 else Color("6a4a32"))
	Snd.sfx("sizzle")
	Snd.grade(pts)
	_turn(c, pts)


func _turn(c: Dictionary, pts: int) -> void:
	c.cols[c.side] = color_of(c.b)
	c.pts[c.side] = pts
	c.side += 1
	c.b = 0.0
	c["puffed"] = false


func _start_shoyu() -> void:
	state = "shoyu"
	brush_left = P.brush
	var n := cakes.size()
	for i in n:
		var c: Dictionary = cakes[i]
		var row_n: int = mini(n, 3) if i < 3 else n - 3
		var col_i: int = i if i < 3 else i - 3
		c.shoyu_pos = Vector2(W / 2.0 + (col_i - (row_n - 1) / 2.0) * 200.0, 620.0 + (0 if i < 3 else 210))
		c.paint = []
		for k in 13:
			c.paint.append(false)


# お醤油をぬる場所（まん中1＋まわり12）を、はけが通ったら ぬれたことにする
func _paint_spots(c: Dictionary) -> Array:
	var out: Array = [c.shoyu_pos]
	for k in 12:
		var a := TAU * k / 12.0
		out.append(c.shoyu_pos + Vector2(cos(a), sin(a)) * SR * (0.45 if k % 2 == 0 else 0.75))
	return out


func brush(p: Vector2) -> void:
	brush_pos = p
	if state != "shoyu":
		return
	for c in cakes:
		var spots := _paint_spots(c)
		for k in spots.size():
			if not c.paint[k] and p.distance_to(spots[k]) < BRUSH_R:
				c.paint[k] = true


func coverage() -> float:
	if cakes.is_empty() or cakes[0].paint.is_empty():
		return 0.0
	var on := 0
	var all := 0
	for c in cakes:
		for v in c.paint:
			all += 1
			if v:
				on += 1
	return float(on) / all


func _shoyu_done() -> bool:
	return coverage() >= 0.999


func grill_pts() -> int:
	var s := 0
	for c in cakes:
		s += c.pts[0] + c.pts[1]
	return s


func percent() -> int:
	var g := float(grill_pts()) / (cakes.size() * 6)
	return int(round((g * 0.85 + coverage() * 0.15) * 100))


func stars() -> int:
	var s := 0
	for i in 3:
		if percent() >= P.stars[i]:
			s = i + 1
	return s


func result() -> Dictionary:
	var r := {"level": level, "percent": percent(), "grill": grill_pts(), "shoyu": int(round(coverage() * 100)), "stars": stars()}
	if level == "exam":
		r["pass"] = percent() >= P.pass
	r["lines"] = [Tr.f("焼き加減 %d / %d 点", [grill_pts(), cakes.size() * 6]), Tr.f("お醤油 %d ％", r.shoyu), Tr.f("できばえ %d ％", percent())]
	return r


func _finish() -> void:
	if state == "done":
		return
	state = "done"
	brushing = false
	_say("つやつや！" if coverage() > 0.8 else "できあがり", Vector2(W / 2.0 - 90, 480), Color("a0522d"))
	await get_tree().create_timer(0.9).timeout
	finished.emit(result())


func _say(s: String, p: Vector2, col: Color) -> void:
	fx.append({"text": s, "pos": p, "t": 0.0, "col": col})


# ---------------- 絵 ----------------

func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("f3ead2"))
	if state in ["shoyu", "done"]:
		_draw_shoyu_scene()
	else:
		_draw_grill_scene()
	for f in fx:
		var c: Color = f.col
		c.a = 1.0 - f.t
		_text(f.text, f.pos + Vector2(0, -30 * f.t), 32, c)
	_draw_hud()


func _draw_grill_scene() -> void:
	# 七輪っぽい台と炭
	draw_rect(Rect2(40, 400, W - 80, 760), Color("8a6a52"))
	draw_rect(Rect2(60, 420, W - 120, 720), Color("3a2a24"))
	for i in 14:
		var q := Vector2(100 + (i * 97) % 520, 460 + (i * 151) % 640)
		draw_circle(q, 34, Color(0.9, 0.35, 0.1, 0.18 + 0.08 * sin(clock * 3 + i)))
	# 網
	for i in 13:
		draw_line(Vector2(60, 440 + i * 56), Vector2(W - 60, 440 + i * 56), Color("9a9a9a"), 3)
	for i in 11:
		draw_line(Vector2(80 + i * 56, 420), Vector2(80 + i * 56, 1140), Color("8a8a8a"), 3)
	# おせんべい
	for c in cakes:
		if c.side >= 2 or clock < c.t0:
			continue
		_draw_cake(c.pos, color_of(c.b), c.side == 1)
		# 合図の湯気（白くて小さい、2回）
		if c.get("puffed", false) and clock - float(c.puff) < 0.9:
			for k in 2:
				var u: float = (clock - float(c.puff) - k * 0.28) / 0.6
				if u >= 0.0 and u <= 1.0:
					draw_circle(c.pos + Vector2(-18 + k * 36, -SR * 0.4 - u * 80), 11 + u * 12, Color(1, 1, 1, 0.9 * (1.0 - u)))
		if c.b > 1.25:   # こげはじめの煙（グレー）
			for k in 3:
				var u := fmod(clock * 0.8 + k * 0.33, 1.0)
				draw_circle(c.pos + Vector2(sin(u * 6 + k) * 16, -SR - u * 90), 10 + u * 14, Color(0.5, 0.5, 0.5, 0.35 * (1 - u)))
	# お皿にのったぶん（上のすみ）
	var done := cakes.filter(func(c): return c.side >= 2)
	for i in done.size():
		_draw_cake(Vector2(80 + i * 60, 330), done[i].cols[1], true, 0.4)


func _draw_shoyu_scene() -> void:
	draw_rect(Rect2(0, 420, W, H - 420), Color("e2c79a"))
	for c in cakes:
		var p: Vector2 = c.shoyu_pos
		draw_circle(p + Vector2(0, 8), SR + 22, Color("f8f4ec"))
		_draw_cake(p, c.cols[1], true)
		var spots := _paint_spots(c)
		for k in spots.size():
			if c.paint[k]:
				draw_circle(spots[k], 30, SHOYU)
		if c.paint.count(true) == c.paint.size():
			draw_circle(p + Vector2(-SR * 0.35, -SR * 0.35), 10, Color(1, 1, 1, 0.55))
	# はけ
	if state == "shoyu":
		var b := brush_pos
		draw_rect(Rect2(b.x - 6, b.y - 110, 12, 80), Color("b98d58"))
		draw_rect(Rect2(b.x - 18, b.y - 34, 36, 40), Color("6a4a32"))


func _draw_cake(p: Vector2, col: Color, flipped: bool, sc := 1.0) -> void:
	draw_circle(p, SR * sc, col)
	draw_arc(p, SR * sc, 0, TAU, 40, col.darkened(0.3), 3 * sc)
	# ぷつぷつ
	for k in 7:
		var a := k * 2.4 + (1.3 if flipped else 0.0)
		draw_circle(p + Vector2(cos(a), sin(a)) * SR * sc * (0.25 + 0.08 * k), 4 * sc, col.darkened(0.12))


func _draw_hud() -> void:
	var done := cakes.filter(func(c): return c.side >= 2).size()
	_text(Tr.f("%s　焼けた %d / %d 枚", [P.name, done, cakes.size()]), Vector2(40, 110), 34, INK)
	if level == "exam":
		_text(Tr.f("合格: できばえ %d ％以上", P.pass), Vector2(40, 160), 26, Color("6a5040"))
	match state:
		"count":
			_text("きつね色になったらタップしてひっくり返してね", Vector2(40, 250), 28, INK)
			_text("裏もきつね色になったら、もう一回タップ", Vector2(70, 295), 28, Color("6a5040"))
			_text(str(int(ceil(count))), Vector2(W / 2.0 - 20, 760), 110, Color("e8b43a"))
		"grill":
			_text("ちょうどいい色", Vector2(470, 250), 26, INK)
			draw_circle(Vector2(430, 240), 22, GOLD)
		"shoyu":
			var frac: float = brush_left / P.brush
			draw_rect(Rect2(40, 40, W - 80, 22), Color(1, 1, 1, 0.7))
			draw_rect(Rect2(40, 40, (W - 80) * frac, 22), Color("b07a4a"))
			draw_rect(Rect2(40, 40, W - 80, 22), INK, false, 2)
			_text("仕上げ: はけでお醤油をぬってね（なぞる）", Vector2(40, 250), 30, INK)


func _text(s: String, p: Vector2, size: int, col: Color) -> void:
	draw_string(FONT, p, Tr.t(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
