extends SceneTree
# 本編の骨組みの画面写真。修行の結果は作り話で入れて、7日間を最後まで通す
#   godot --path . --resolution 720x1280 --script tools/shot_main.gd

var m


func shot(name: String) -> void:
	for f in 4:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


func fake(id: String, lv: String, stars: int, pas := false) -> void:
	var r := {"level": lv, "stars": stars, "lines": ["（テスト）"]}
	if lv == "exam":
		r["pass"] = pas
	m._on_finished(r, id)
	await process_frame
	m._advance()
	await process_frame


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await shot("main_title")
	m.save = ConfigFile.new()   # 本物のセーブはさわらない（毎回はじめてのプレイ）
	m.new_game()
	m.imo_slots = []
	await shot("main_talk")
	for i in 6:
		m.talk_next()
	await shot("main_day1")
	# 1日目: お茶摘み ふつう★3 → 午後 試験合格
	await fake("tea", "normal", 3)
	await shot("main_select")
	await fake("tea", "exam", 3, true)
	m.talk_next()
	await fake("dango", "normal", 2)
	await fake("dango", "normal", 3)
	m.talk_next()
	await fake("dango", "exam", 2, false)
	await fake("senbei", "easy", 3)
	m.talk_next()
	await fake("senbei", "normal", 3)
	await fake("senbei", "exam", 3, true)
	m.talk_next()
	await fake("neri", "normal", 3)
	await shot("main_select2")
	await fake("neri", "exam", 3, true)
	m.talk_next()
	await fake("brew", "normal", 3)
	await fake("dango", "exam", 3, true)
	m.talk_next()
	m._detour()
	await shot("main_detour")
	m.talk_next()
	await process_frame
	await fake("brew", "exam", 2, false)
	print("day=", m.day, " masters=", m.masters())
	await shot("main_party_pick")
	for id in ["dango", "neri", "senbei"]:
		print(id, " rating=", m.rating(id))
	m._party_talk("senbei")
	await shot("main_party")
	for i in 20:
		if m.talk_lines.size() > 0 and m.talk_i < m.talk_lines.size():
			m.talk_next()
			await process_frame
	await shot("main_summary")
	quit()
