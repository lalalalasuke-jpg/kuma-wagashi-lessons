extends SceneTree
# お茶会の背景: 当たった飾りだけが出るかの確認（なし／のれん＋和傘／ぜんぶ）
#   godot --path . --resolution 720x1280 --script tools/shot_party_bg.gd
var m


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.save = ConfigFile.new()   # 本物のセーブはさわらない（毎回はじめてのプレイ）
	m.new_game()
	var sets := {"none": [], "two": ["のれん", "和傘"], "all": ["一輪挿し", "のれん", "風鈴", "ちょうちん", "和傘", "掛け軸"]}
	for k in sets:
		m.decor = sets[k].duplicate()
		m.story("party", func(): pass)
		for f in 3:
			await process_frame
		root.get_texture().get_image().save_png("res://build/shots/party_bg_%s.png" % k)
	quit()
