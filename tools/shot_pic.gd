extends SceneTree
# お茶会のお菓子の一枚絵（ふつう版・牧場のごほうび版）
#   godot --path . --resolution 720x1280 --script tools/shot_pic.gd
var m


func shot(name: String) -> void:
	for f in 12:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


func show_until(pic: String) -> void:
	while m.talk_i < m.talk_lines.size():
		var l: Array = m.talk_lines[m.talk_i]
		if l.size() > 3 and l[3] == pic:
			return
		m.talk_next()
		await process_frame


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.save = ConfigFile.new()   # 本物のセーブはさわらない（毎回はじめてのプレイ）
	m.new_game()
	m.day = 8
	for case in [["dango", false], ["dango", true], ["senbei", true]]:
		m.ranch_done = case[1]
		m.kame_met = true
		m.daifuku_stars = 3
		m.warabi = "x"
		m.party_main = case[0]
		m.story("party", func(): pass)
		await process_frame
		await show_until(case[0])
		await shot("pic_%s_%s" % [case[0], "ranch" if case[1] else "plain"])
		await show_until("daifuku")
		await shot("pic_daifuku")
	quit()
