extends SceneTree
# 練り切りの画面写真 ＋ `-- sim` で自動プレイの目安
#   godot --path . --resolution 720x1280 --script tools/shot_neri.gd [-- sim]

var m


func shot(name: String) -> void:
	for f in 4:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


# 人のまね: 色を ok_color の確率で当てる、切れ目の角度は sigma 度ぶれる、花芯は csig px ぶれる
func bot(g, ok_color: float, sigma: float, csig: float, rng: RandomNumberGenerator) -> void:
	while g.state == "count":
		await process_frame
	await create_timer(2.0).timeout
	if g.state != "color":
		return
	var pick: int = g.correct if rng.randf() < ok_color else (g.correct + 1) % 4
	g.press(g._swatch_pos(pick))
	var base := rng.randf() * TAU
	for i in g.K.petals:
		await create_timer(1.2).timeout
		if g.state != "cut":
			return
		var a: float = base + TAU * i / g.K.petals + deg_to_rad(rng.randfn(0.0, sigma))
		var d := Vector2(cos(a), sin(a))
		g.press(g.C + d * g.RAD * 1.1)
		g.release(g.C + d * g.RAD * 0.5)
	await create_timer(1.0).timeout
	if g.state == "center":
		g.press(g.C + Vector2(rng.randfn(0.0, csig), rng.randfn(0.0, csig)))


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await shot("menu")
	if OS.get_cmdline_user_args().has("sim"):
		await sim()
		quit()
		return
	m._start("neri", "normal")
	var g = m.game
	await create_timer(3.3).timeout
	await shot("neri_color")
	g.press(g._swatch_pos(g.correct))
	for i in 3:
		var a: float = -PI / 2 + TAU * i / g.K.petals + 0.08
		g.press(g.C + Vector2(cos(a), sin(a)) * 190)
		g.release(g.C + Vector2(cos(a), sin(a)) * 80)
	g.drag_from = g.C + Vector2(0, 190)
	g.drag_to = g.C + Vector2(0, 120)
	await shot("neri_cut")
	g.drag_from = null
	for i in range(3, g.K.petals):
		var a: float = -PI / 2 + TAU * i / g.K.petals
		g.press(g.C + Vector2(cos(a), sin(a)) * 190)
		g.release(g.C + Vector2(cos(a), sin(a)) * 80)
	g.press(g.C + Vector2(6, -4))
	await create_timer(0.3).timeout
	await shot("neri_done")
	await create_timer(1.0).timeout
	await shot("neri_result")
	m._test_menu()
	m._start("neri", "hard")
	await create_timer(9.5).timeout
	await shot("neri_hidden")
	quit()


func sim() -> void:
	Engine.time_scale = 3.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for lv in ["easy", "normal", "hard", "exam"]:
		for who in [["のんびりな人", 0.75, 14.0, 30.0], ["ふつうの人", 0.9, 9.0, 18.0], ["うまい人", 0.97, 5.0, 10.0]]:
			var pts := []
			for rep in 6:
				m._start("neri", lv)
				var g = m.game
				bot(g, who[1], who[2], who[3], rng)
				while g.state != "done":
					await process_frame
				pts.append(g.points())
				await create_timer(0.9).timeout
				m._test_menu()
			print(lv, " ", who[0], " 点数 ", pts)
