extends SceneTree
# おせんべいの画面写真 ＋ `-- sim` で自動プレイの目安
#   godot --path . --resolution 720x1280 --script tools/shot_senbei.gd [-- sim]

var m


func shot(name: String) -> void:
	for f in 4:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


# 人のまね: ちょうどいい色の sigma 秒前後でタップ。ほかを見ていて気づくのが遅れることもある
func bot(g, sigma: float, rng: RandomNumberGenerator) -> void:
	var aim := {}
	while g.state in ["count", "grill"]:
		await process_frame
		if g.state != "grill":
			continue
		for c in g.cakes:
			if c.side >= 2 or g.clock < c.t0:
				continue
			var key = [g.cakes.find(c), c.side]
			if not aim.has(key):
				aim[key] = 1.0 + rng.randfn(0.0, sigma) * c.spd
			if c.b >= aim[key]:
				g.flip(c)
				break
	# お醤油: まん中とまわりを なぞる
	while g.state == "shoyu":
		for c in g.cakes:
			for p in g._paint_spots(c):
				if g.state != "shoyu":
					return
				g.brushing = true
				g.brush(p + Vector2(rng.randfn(0, 8), rng.randfn(0, 8)))
				await create_timer(0.12).timeout


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await shot("menu")
	if OS.get_cmdline_user_args().has("sim"):
		await sim()
		quit()
		return
	m._start("senbei", "normal")
	var g = m.game
	await create_timer(1.0).timeout
	await shot("senbei_count")
	await create_timer(2.2).timeout
	g.clock = 3.5
	g.cakes[0].b = 0.95
	g.cakes[1].b = 0.5
	g.cakes[2].b = 1.3
	g.cakes[3].b = 0.15
	g.flip(g.cakes[0])
	await create_timer(0.3).timeout
	await shot("senbei_grill")
	for c in g.cakes:
		c.side = 2
		c.cols = [g.GOLD, g.GOLD.darkened(0.05)]
		c.pts = [3, 2]
	await create_timer(0.2).timeout
	for i in 2:
		for p in g._paint_spots(g.cakes[i]):
			g.brush(p)
	g.brush_pos = g.cakes[2].shoyu_pos + Vector2(20, 0)
	await shot("senbei_shoyu")
	quit()


func sim() -> void:
	Engine.time_scale = 3.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for lv in ["easy", "normal", "hard", "exam"]:
		for who in [["のんびりな人", 0.9], ["ふつうの人", 0.6], ["うまい人", 0.35]]:
			var pc := []
			for rep in 4:
				m._start("senbei", lv)
				var g = m.game
				bot(g, who[1], rng)
				while g.state != "done":
					await process_frame
				pc.append(g.percent())
				await create_timer(1.0).timeout
				m._test_menu()
			print(lv, " ", who[0], " ％ ", pc)
