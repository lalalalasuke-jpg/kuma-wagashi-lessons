extends SceneTree
# カードショップ（わらび餅・応援オリパ）の確認
#   godot --path . --resolution 720x1280 --script tools/shot_shop.gd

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
	await finish_talk()
	m._on_finished({"level": "normal", "stars": 3, "lines": ["（テスト）"]}, "tea")
	m._advance()
	await process_frame
	m.shop()
	await shot("shop_first")
	print("first visit lines: ", m.talk_lines.size(), " last: ", m.talk_lines[-1])
	await finish_talk()
	await finish_talk()
	# わらび餅: 1回まちがえてから正しく
	for step in 5:
		await process_frame
		if step == 1:
			find_button(m.WARABI[1][1]).pressed.emit()
			await shot("shop_warabi")
		find_button(m.WARABI[step][0]).pressed.emit()
	await process_frame
	print("warabi=", m.warabi, " miss=", m.warabi_miss, " talk=", m.talk_lines)
	await finish_talk()
	print("day=", m.day, " slot=", m.slot)
	await finish_talk()   # 2日目の朝
	await shot("shop_morning_msg")
	print("morning msg: ", m.talk_lines[1])
	await finish_talk()   # メッセージ
	await shot("shop_morning")
	find_button("タップ").pressed.emit()
	await shot("shop_oripa_open")
	find_button("つぎへ").pressed.emit()
	await process_frame
	# 2回目の来店
	m.shop()
	await finish_talk()
	find_button("タップ").pressed.emit()
	await process_frame
	print("decor: ", m.decor, " best=", m.best_decor())
	m.decor.append("掛け軸")
	# 最終日にはじめて行ったら、オリパの話はしない
	m.new_game()
	m.day = 7
	m.slot = 0
	m.shop()
	print("day7 last line: ", m.talk_lines[-1], " oripa_day=", m.oripa_day)
	m._party_talk("dango")
	for l in m.talk_lines:
		print(l)
	quit()
