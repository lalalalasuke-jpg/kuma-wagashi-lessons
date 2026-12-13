extends SceneTree
# お茶会でららすけが和服になっているかの確認
#   godot --path . --resolution 720x1280 --script tools/shot_wafuku.gd
var m


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.save = ConfigFile.new()   # 本物のセーブはさわらない（毎回はじめてのプレイ）
	m.new_game()
	m.decor = ["のれん", "ちょうちん"]
	m.story("party", func(): pass)
	await process_frame
	while m.talk_i < m.talk_lines.size() - 1 and m.talk_lines[m.talk_i][0] != "ららすけ":
		m.talk_next()
	for f in 4:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/party_wafuku.png")
	quit()
