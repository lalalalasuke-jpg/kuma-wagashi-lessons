extends SceneTree
# 応援オリパ: 一度出た飾りは出ない／7日目の朝にそろう／コンプリートのせりふ
#   godot --headless --path . --script tools/check_oripa.gd
var m


func press(part: String) -> bool:
	for b in m.screen.find_children("*", "Button", true, false):
		if part in b.text and b.visible:
			b.pressed.emit()
			return true
	return false


func finish_talk() -> void:
	while m.screen.get_node_or_null("tap") != null and m.talk_i < m.talk_lines.size():
		m.talk_next()
		await process_frame


func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	for trial in 5:
		m.save = ConfigFile.new()   # 本物のセーブはさわらない（毎回はじめてのプレイ）
		m.new_game()
		m.imo_slots = []
		m.day = 1
		m.slot = 1
		m.shop()                 # 1日目の午後にカードショップ
		var got: Array = []
		for d in range(2, 8):
			m.day = d
			m.slot = 0
			m._slot_start()
			await process_frame
			await finish_talk()
			await process_frame
			if press("タップしてめくる"):
				await process_frame
				got.append(m.decor[m.decor.size() - 1])
		# 8日目があったとしたら（コンプリート後の朝）
		var lines := ""
		if m.decor_complete():
			m.day = 7
			m.oripa_day = 6
			m.slot = 0
			m._slot_start()
			await process_frame
			lines = m.talk_lines[0][1] if m.talk_lines.size() > 0 else ""
		print("試行%d: %s  そろった=%s  かぶり=%s" % [trial, got, m.decor_complete(), got.size() != m.decor.size() or m.decor.size() != _uniq(m.decor)])
		if lines != "":
			print("  コンプの朝: ", lines)
	print("お店（コンプ後）: ", m.story_lines("shop_complete").lines)
	quit()


func _uniq(a: Array) -> int:
	var d := {}
	for x in a:
		d[x] = true
	return d.size()
