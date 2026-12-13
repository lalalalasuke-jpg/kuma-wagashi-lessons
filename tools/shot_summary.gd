extends SceneTree
# まとめ画面と、7日間の記録のポップアップ（ららすけの通しプレイと同じくらいの記録で）
#   godot --path . --resolution 720x1280 --script tools/shot_summary.gd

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
	m.save = ConfigFile.new()   # 本物のセーブはさわらない（毎回はじめてのプレイ）
	m.new_game()
	m.imo_joined = true
	m.ranch_done = true
	m.kame_met = true
	m.warabi = "x"
	m.decor = ["一輪挿し", "のれん", "風鈴", "和傘", "ちょうちん", "風鈴"]
	m.prog.dango.master = true
	m.prog.brew.master = true
	for i in 16:
		m.log_lines.append("%d日目%s おせんべい（皆伝試験）★3　合格" % [i / 2 + 1, m.SLOT_NAMES[i % 2]])
	m._summary()
	await shot("summary")
	for c in m.screen.find_children("*", "Button", true, false):
		if "記録" in c.text:
			c.pressed.emit()
	await shot("summary_log")
	quit()
