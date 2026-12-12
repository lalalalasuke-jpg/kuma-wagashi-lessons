extends SceneTree
# お茶摘みの画面写真を build/shots/ に撮る ＋ 自動で遊んで数字の目安を出す
#   godot --path . --resolution 720x1280 --script tools/shot_tea.gd

var m


func shot(name: String) -> void:
	for f in 4:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


# 人のまね: gap 秒に1回、見つけた新芽を摘む。miss_p の確率で古い葉をまちがえる
func bot(g, gap: float, miss_p: float, rng: RandomNumberGenerator) -> void:
	while is_instance_valid(g) and g.state != "done":
		await create_timer(gap * rng.randf_range(0.7, 1.3)).timeout
		if not is_instance_valid(g) or g.state != "play":
			continue
		var want_bud := rng.randf() >= miss_p
		for it in g.items:
			if it.t >= 0.3 and not it.gone and it.bud == want_bud:
				g.tap(it.pos + g._sway(it))
				break


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await shot("tea_menu")
	if OS.get_cmdline_user_args().has("sim"):
		await sim()
		quit()
		return
	for lv in ["normal", "hard"]:
		m._start("tea", lv)
		await create_timer(1.0).timeout
		await shot("tea_count_" + lv)
		await create_timer(4.5).timeout
		m.game.tap(m.game.items.filter(func(i): return i.bud and i.t > 0)[0].pos)
		var old = m.game.items.filter(func(i): return not i.bud and i.t > 0)
		if old.size() > 0:
			m.game.tap(old[0].pos)
		await create_timer(0.2).timeout
		await shot("tea_play_" + lv)
		m.game.t_left = 0.05
		await create_timer(0.8).timeout
		await shot("tea_result_" + lv)
		m._test_menu()
	quit()


func sim() -> void:
	# 自動で遊んで数字の目安（速く進めるため時間を早送り）
	Engine.time_scale = 4.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for lv in ["easy", "normal", "hard", "exam"]:
		for who in [["のんびりな人", 1.6, 0.12], ["ふつうの人", 1.1, 0.08], ["うまい人", 0.75, 0.04]]:
			m._start("tea", lv)
			var g = m.game
			bot(g, who[1], who[2], rng)
			while g.state != "done":
				await process_frame
			print(lv, " ", who[0], " ", g.result())
			m._test_menu()
