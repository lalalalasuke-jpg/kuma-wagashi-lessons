extends SceneTree
# 会話画面の立ち絵の確認（はじまりの会話をめくって何枚か撮る）
#   godot --path . --resolution 720x1280 --script tools/shot_ch.gd

var m


func shot(name: String) -> void:
	for f in 3:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.save = ConfigFile.new()   # 本物のセーブはさわらない（毎回はじめてのプレイ）
	m.new_game()
	var got := {}
	while m.talk_i < m.talk_lines.size():
		var who: String = m.talk_lines[m.talk_i][0]
		if who in ["もみじ", "マスター", "ららすけ"] and not got.has(who):
			got[who] = true
			await shot("ch_" + {"もみじ": "momiji", "マスター": "hitsuji", "ららすけ": "kuma"}[who])
		if m.talk_i == m.talk_lines.size() - 1:
			break
		m.talk_next()
	print("撮った: ", got.keys())
	m._talk([["妹ぐま", "……あんこ、ある？"], ["コマ", "さあさあ、手伝っておくれ"]], func(): pass)
	await shot("ch_imouto")
	m.talk_next()
	await shot("ch_uma")
	quit()
