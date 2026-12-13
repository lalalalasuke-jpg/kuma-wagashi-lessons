extends SceneTree
# オリパをめくったときの飾りの絵（全種類）
#   godot --path . --resolution 720x1280 --script tools/shot_decor.gd
var m


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.save = ConfigFile.new()   # 本物のセーブはさわらない（毎回はじめてのプレイ）
	m.new_game()
	for i in m.DECOR.size():
		var only: Dictionary = m.DECOR[i]
		var keep: Array = m.DECOR
		m._oripa("うさぎさんからメッセージ", "テスト", func(): pass)
		await process_frame
		var card: Button = null
		var next: Button = null
		for b in m.screen.find_children("*", "Button", true, false):
			if "タップ" in b.text:
				card = b
			if b.text == "つぎへ":
				next = b
		m.decor = ["風鈴"] if i == 2 else []
		m.force_decor = only
		m._flip(card, next)
		for f in 15:
			await process_frame
		root.get_texture().get_image().save_png("res://build/shots/decor_%d.png" % i)
	quit()
