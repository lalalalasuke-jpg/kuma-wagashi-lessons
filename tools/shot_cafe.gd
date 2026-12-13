extends SceneTree
# 喫茶店（妹ぐま）の確認。合図の回を 2日目午前・6日目午後 に固定して通す
#   godot --path . --resolution 720x1280 --script tools/shot_cafe.gd

var m


func shot(name: String) -> void:
	for f in 4:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


func fake(id: String, lv: String, stars: int) -> void:
	m._on_finished({"level": lv, "stars": stars, "lines": ["（テスト）"]}, id)
	await process_frame
	m._advance()
	await process_frame


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.save = ConfigFile.new()   # 本物のセーブはさわらない（毎回はじめてのプレイ）
	m.new_game()
	m.imo_slots = [2, 11]
	for i in 6:
		m.talk_next()
	await fake("tea", "normal", 3)
	await fake("tea", "normal", 3)   # → 2日目の朝
	m.talk_next()                    # 「2日目の朝」
	await shot("cafe_signal")
	print("signal line: ", m.talk_text.text)
	m.talk_next()
	await process_frame
	m.cafe()
	await shot("cafe_imo")
	for i in 4:
		m.talk_next()
	await process_frame
	print("joined=", m.imo_joined, " day=", m.day, " slot=", m.slot, " imo_here=", m.imo_here())
	# 6日目午後（11）でも、もう誘ったので合図は出ない
	m.day = 6
	m.slot = 1
	print("6日目午後 imo_here=", m.imo_here())
	m.cafe()
	print("cafe talk: ", m.talk_text.text)
	m._party_talk("dango")
	var said := ""
	for l in m.talk_lines:
		if l[0] == "妹ぐま":
			said = l[1]
	print("party 妹ぐま: ", said)
	m.imo_joined = false
	m._party_talk("dango")
	print("missed: ", m.talk_lines[m.talk_lines.size() - 2][1])
	quit()
