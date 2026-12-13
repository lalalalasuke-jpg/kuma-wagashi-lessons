extends SceneTree
# 台本のチェック: ゲームが使うラベルがそろっているか、お茶会の分岐で話す人がおかしくないか
#   godot --path . --resolution 720x1280 --script tools/check_story.gd

var m


func shot(name: String) -> void:
	for f in 4:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	var need := ["start", "unlock", "exam_ng", "imo_signal_1", "imo_signal_2", "cafe_imo", "cafe_1", "cafe_2", "cafe_3",
		"hint_senbei", "hint_dango", "ranch_first", "ranch_again", "ranch_ok", "ranch_ng", "ranch_after",
		"shop_first", "oripa_first", "shop_special", "shop_thinking", "kame", "daifuku_done", "party"]
	for id in m.ORDER:
		need.append("first_" + id)
		need.append("master_" + id)
	for d in range(2, 8):
		need.append("morning_%d" % d)
	var ng := 0
	for l in need:
		if not m.st_labels.has(l):
			print("NG ラベルがない: ", l)
			ng += 1
	print("ラベル %d こ確認、ない: %d" % [need.size(), ng])
	# だれのせりふか（名前の一覧）
	var whos := {}
	for op in m.st_ops:
		if op.t == "say":
			whos[op.who] = int(whos.get(op.who, 0)) + 1
	print("話す人: ", whos)
	# はじまり → 選択肢
	m.save = ConfigFile.new()   # 本物のセーブはさわらない（毎回はじめてのプレイ）
	m.new_game()
	await process_frame
	while m.talk_i < m.talk_lines.size() - 1:
		m.talk_next()
	await shot("story_start_last")
	m.talk_next()
	await process_frame
	await shot("story_choice")
	var b: Button = null
	for c in m.screen.find_children("*", "Button", true, false):
		if "わたくしに" in c.text:
			b = c
	print("選択肢ボタン: ", b != null)
	b.pressed.emit()
	await process_frame
	print("えらんだあと: ", m.talk_lines[0])
	# お茶会の分岐
	for case in [[0, "", false, false, false], [3, "neri", true, false, false], [5, "senbei", true, true, true], [5, "dango", false, true, false]]:
		var mcount: int = case[0]
		var i := 0
		for id in m.ORDER:
			m.prog[id].master = i < mcount
			i += 1
		m.party_main = case[1]
		m.ranch_done = case[2]
		m.kame_met = case[3]
		m.daifuku_stars = 3 if case[3] else 0
		m.imo_joined = case[4]
		m.decor = ["掛け軸"] if case[4] else []
		m.warabi = "x" if case[4] else ""
		var r: Dictionary = m.story_lines("party")
		print("---- 皆伝%d メイン%s 牧場%s カメ%s 妹など%s（%d行）" % [mcount, case[1], case[2], case[3], case[4], r.lines.size()])
		for l in r.lines:
			print("  ", l[0], "「", l[1].replace("\n", " "), "」" if l[0] != "" else "")
	quit()
