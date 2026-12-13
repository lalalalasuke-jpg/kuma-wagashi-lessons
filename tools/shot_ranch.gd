extends SceneTree
# 牧場のお手伝いの画面写真と、本編へのつながりの確認
#   godot --path . --resolution 720x1280 --script tools/shot_ranch.gd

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
	m.imo_slots = []
	for i in 6:
		m.talk_next()
	# お茶摘みのあと、午後におせんべい → ヒントが出るか
	m._on_finished({"level": "normal", "stars": 3, "lines": ["（テスト）"]}, "tea")
	m._advance()
	m._on_finished({"level": "easy", "stars": 2, "lines": ["（テスト）"]}, "senbei")
	await shot("ranch_hint")
	m._advance()
	m.talk_next()
	await process_frame
	m.ranch()
	await shot("ranch_intro")
	while m.talk_i < m.talk_lines.size() - 1:
		m.talk_next()
	m.talk_next()
	await process_frame
	var g = m.game
	await create_timer(3.3).timeout
	await create_timer(0.4).timeout
	# 1こだけまちがえて、あとは正しく
	var n := 0
	while not g.cur.is_empty():
		var k: String = g.egg_kind(g.cur)
		if n == 3:
			k = "big" if k == "small" else "small"
		if n == 5:
			g.egg_pos = Vector2(250, 760)
			g.dragging = true
			await shot("ranch_drag")
			g.dragging = false
		g.drop_into(k)
		n += 1
		await create_timer(0.35).timeout
		if n == 7:
			await shot("ranch_sort")
	await shot("ranch_ledger")
	for q in 2:
		var c: int = g.correct_count()
		g._answer(g.choices.find(c))
	print("help result: ", g.result())
	await create_timer(1.2).timeout
	await process_frame
	print("talk: ", m.talk_lines)
	while m.talk_i < m.talk_lines.size() - 1:
		m.talk_next()
	m.talk_next()
	print("ranch_done=", m.ranch_done, " day=", m.day, " slot=", m.slot)
	print("senbei name=", m.sweet_name("senbei"), " rating=", m.rating("senbei"), " dango rating=", m.rating("dango"))
	m._party_talk("senbei")
	for l in m.talk_lines:
		print(l)
	quit()
