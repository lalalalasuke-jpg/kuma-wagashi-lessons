extends SceneTree
# 背景の確認: 台本のラベルを流して1枚撮る
#   godot --path . --resolution 720x1280 --script tools/shot_bg.gd -- first_tea
var m


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.save = ConfigFile.new()   # 本物のセーブはさわらない（毎回はじめてのプレイ）
	m.new_game()
	for label in OS.get_cmdline_user_args():
		m.story(label, func(): pass)
		for f in 3:
			await process_frame
		root.get_texture().get_image().save_png("res://build/shots/bg_%s.png" % label)
	quit()
