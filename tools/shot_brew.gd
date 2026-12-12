extends SceneTree
# お茶をいれるの画面写真 ＋ `-- sim` で自動プレイの目安
#   godot --path . --resolution 720x1280 --script tools/shot_brew.gd [-- sim]

var m


func shot(name: String) -> void:
	for f in 4:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


# 人のまね: 温度は tsig℃、蒸らしは ssig 秒、注ぐ量は psig ぶれる
func bot(g, tsig: float, ssig: float, psig: float, rng: RandomNumberGenerator) -> void:
	while g.state == "count":
		await process_frame
	var aim: float = g.P.temp + rng.randfn(0.0, tsig)
	while g.state == "cool":
		await create_timer(0.4).timeout
		if g.moving > 0.0:
			continue
		if g.temp - 10.0 >= aim - 3.0:
			g.move_to_cup()
		else:
			g.to_kyusu()
	var when: float = 1.0 / g.P.rate + rng.randfn(0.0, ssig)
	while g.state == "steep":
		await process_frame
		if g.steep_t >= when:
			g.press(Vector2.ZERO)
	# 3つに少しずつ、2周（回し注ぎ）
	for round in 2:
		for i in 3:
			if g.state != "pour":
				return
			var target := (round + 1) * 0.5 + rng.randfn(0.0, psig)
			g.holding = i
			while g.state == "pour" and g.cups[i] < target and g.pot > 0.0:
				await process_frame
			g.holding = -1
			await create_timer(0.2).timeout
	while g.state == "pour":
		g.holding = g.cups.find(g.cups.min())
		await process_frame


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await shot("menu")
	if OS.get_cmdline_user_args().has("sim"):
		await sim()
		quit()
		return
	m._start("brew", "normal")
	var g = m.game
	await create_timer(1.0).timeout
	await shot("brew_count")
	await create_timer(2.5).timeout
	g.move_to_cup()
	await create_timer(0.3).timeout
	await shot("brew_cool")
	await create_timer(0.6).timeout
	g.temp = 81.0
	g.to_kyusu()
	g.steep = 0.95
	await create_timer(0.5).timeout
	await shot("brew_steep")
	g.press(Vector2.ZERO)
	g.cups = [0.8, 0.5, 0.3]
	g.pot = 1.4
	g.holding = 1
	await create_timer(0.3).timeout
	await shot("brew_pour")
	g.holding = -1
	m._test_menu()
	m._start("brew", "hard")
	g = m.game
	await create_timer(3.5).timeout
	g.to_kyusu()
	g.steep = 0.6
	await create_timer(0.3).timeout
	await shot("brew_steep_hard")
	quit()


func sim() -> void:
	Engine.time_scale = 3.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for lv in ["easy", "normal", "hard", "exam"]:
		for who in [["のんびりな人", 7.0, 0.9, 0.12], ["ふつうの人", 4.5, 0.6, 0.08], ["うまい人", 2.5, 0.35, 0.05]]:
			var pts := []
			for rep in 5:
				m._start("brew", lv)
				var g = m.game
				bot(g, who[1], who[2], who[3], rng)
				while g.state != "done":
					await process_frame
				pts.append(g.points())
				await create_timer(1.1).timeout
				m._test_menu()
			print(lv, " ", who[0], " 点数 ", pts)
