extends SceneTree
# 2回目のプレイ: はじまりのお話をとばす画面と、とばしたあと／練習メニューの確認
#   godot --path . --resolution 720x1280 --script tools/shot_skip.gd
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
	var keep: ConfigFile = m.save
	m.save = ConfigFile.new()   # 本物のセーブはさわらない（ファイルには書かない）
	m.save.set_value("seen", "intro", true)
	m.new_game()
	await shot("skip_ask")
	m.skip_intro = true
	m._slot_start()
	await shot("skip_after")
	m._test_menu()
	await shot("skip_practice")
	m.save.set_value("seen", "help", true)
	m.save.set_value("seen", "daifuku", true)
	m._test_menu()
	await shot("skip_practice_all")
	m.save = keep
	quit()
