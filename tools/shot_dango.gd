extends SceneTree
# お団子の画面写真を build/shots/ に撮る ＋ `-- sim` で自動プレイの目安
#   godot --path . --resolution 720x1280 --script tools/shot_dango.gd [-- sim]

var m


func shot(name: String) -> void:
	for f in 4:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


# 人のまね: turns_per_sec の速さでくるくる、刺すときはタイミングが sigma 秒ぶれる
func bot(g, turns_per_sec: float, sigma: float, rng: RandomNumberGenerator) -> void:
	var a := 0.0
	while is_instance_valid(g) and g.state != "done":
		await process_frame
		if not is_instance_valid(g):
			return
		if g.state == "roll":
			if not g.dragging:
				a = 0.0
				g.press(g.DOUGH + Vector2(120, 0))
				await create_timer(0.25).timeout   # 指をおくまで
				continue
			a += TAU * turns_per_sec * 0.016
			g.drag(g.DOUGH + Vector2(cos(a), sin(a)) * 120)
		elif g.state == "stick":
			await create_timer(0.3).timeout        # 見て、ねらう
			# まん中に来るまでの時間 ＋ ぶれ
			while is_instance_valid(g) and g.state == "stick":
				var to_center: float = (g.STICK_X - g.slide_x) / (g.slide_dir * g.P.speed)
				if to_center > 0.0 and to_center < 0.6:
					var err := rng.randfn(0.0, sigma)
					await create_timer(maxf(0.0, to_center + err)).timeout
					if is_instance_valid(g) and g.state == "stick":
						g.press(Vector2.ZERO)
					break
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
	m._start("dango", "normal")
	var g = m.game
	await create_timer(1.0).timeout
	await shot("dango_count")
	await create_timer(2.5).timeout
	g.press(g.DOUGH + Vector2(120, 0))
	g.drag(g.DOUGH + Vector2(0, 120))
	g.drag(g.DOUGH + Vector2(-120, 0))
	await shot("dango_roll")
	g.progress = 0.99
	g.drag(g.DOUGH + Vector2(0, -120))
	g.drag(g.DOUGH + Vector2(120, 0))
	await create_timer(0.4).timeout
	g.slide_x = g.STICK_X + 15
	g.press(Vector2.ZERO)
	await create_timer(0.4).timeout
	g.progress = 0.3
	await shot("dango_roll2")
	g.progress = 0.99
	g.drag(g.DOUGH + Vector2(0, -120))
	g.drag(g.DOUGH + Vector2(120, 0))
	await create_timer(0.3).timeout
	await shot("dango_stick")
	g.slide_x = g.STICK_X - 40
	g.press(Vector2.ZERO)
	await create_timer(0.4).timeout
	g.progress = 0.99
	g.drag(g.DOUGH + Vector2(0, -120))
	g.drag(g.DOUGH + Vector2(120, 0))
	await create_timer(0.3).timeout
	g.slide_x = g.STICK_X + 5
	g.press(Vector2.ZERO)
	await create_timer(0.6).timeout
	await shot("dango_result")
	quit()


func sim() -> void:
	Engine.time_scale = 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for lv in ["easy", "normal", "hard", "exam"]:
		for who in [["のんびりな人", 0.8, 0.09], ["ふつうの人", 1.2, 0.06], ["うまい人", 1.7, 0.04]]:
			for rep in 2:
				m._start("dango", lv)
				var g = m.game
				bot(g, who[1], who[2], rng)
				while g.state != "done":
					await process_frame
				print(lv, " ", who[0], " ", g.result())
				m._test_menu()
