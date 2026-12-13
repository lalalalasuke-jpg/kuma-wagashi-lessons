extends SceneTree
# 隠し師匠（帰り道のカメのおじいさん → ひみつの大福）の確認
#   godot --path . --resolution 720x1280 --script tools/shot_kame.gd [-- miss]

var m


func shot(name: String) -> void:
	for f in 4:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


func finish_talk() -> void:
	while m.talk_i < m.talk_lines.size() - 1:
		m.talk_next()
	m.talk_next()
	await process_frame


func find_button(text_part: String) -> Button:
	for b in m.screen.find_children("*", "Button", true, false):
		if text_part in b.text and b.visible and not b.disabled:
			return b
	return null


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.save = ConfigFile.new()   # 本物のセーブはさわらない（毎回はじめてのプレイ）
	m.new_game()
	m.imo_slots = []
	m.imo_joined = true
	await finish_talk()
	m.prog.brew.master = true
	# ★2 では出ない
	m._on_finished({"level": "hard", "stars": 2, "lines": ["（テスト）"]}, "brew")
	await process_frame
	print("★2 → button: ", find_button("つぎへ") != null, " way_home? ", m.kame_seen)
	find_button("つぎへ").pressed.emit()
	await process_frame
	while m.screen.get_node_or_null("tap") != null:
		await finish_talk()
	# ★3 → 帰り道
	m._on_finished({"level": "hard", "stars": 3, "lines": ["（テスト）"]}, "brew")
	await process_frame
	find_button("つぎへ").pressed.emit()
	await process_frame
	while m.screen.get_node_or_null("tap") != null:
		await finish_talk()
	await shot("kame_way")
	print("kame_seen=", m.kame_seen)
	if OS.get_cmdline_user_args().has("miss"):
		find_button("お家に帰る").pressed.emit()
		await process_frame
		print("missed. day=", m.day, " slot=", m.slot, " met=", m.kame_met)
		quit()
		return
	m.screen.get_node("kame").pressed.emit()
	await process_frame
	await shot("kame_talk")
	m.talk_i = 7
	m._show_line()
	await shot("kame_momiji")
	await finish_talk()
	var g = m.game
	await create_timer(3.2).timeout
	# 端を順番にまん中へ（1こ目は1か所だけ少しずれる）
	for k in 3:
		for i in 6:
			g.press(g.flap_pos(i))
			var target: Vector2 = g.C + Vector2(10, 5)
			if k == 0 and i == 2:
				target = g.C + Vector2(70, 0)
			g.finger = g.flap_pos(i).lerp(target, 0.6)
			if k == 0 and i == 3:
				await shot("daifuku_drag")
			g.release(target)
			await create_timer(0.15).timeout
		if k == 0:
			await shot("daifuku_done1")
		await create_timer(0.9).timeout
	await process_frame
	print("talk: ", m.talk_lines)
	await finish_talk()
	print("met=", m.kame_met, " daifuku=", m.daifuku, " day=", m.day, " slot=", m.slot)
	m._party_talk("dango")
	for l in m.talk_lines:
		print(l)
	quit()
