extends SceneTree
# 英語版チェック: いろいろな画面を英語で開いて、日本語が残っている文字・辞書にない文・はみ出しを探す
#   godot --path . --resolution 720x1280 --script tools/check_en.gd
# 画面写真は build/shots/en_*.png
var m
var bad := {}


func frames(n := 4) -> void:
	for i in n:
		await process_frame


func scan(where: String) -> void:
	await frames()
	_walk(m.ui, where)
	if is_instance_valid(m.game):
		pass
	root.get_texture().get_image().save_png("res://build/shots/en_%s.png" % where)


func _walk(n: Node, where: String) -> void:
	for c in n.get_children():
		if c is Label or c is Button:
			var tx: String = c.text
			if Tr.has_jp(tx):
				bad["%s: %s" % [where, tx.replace("\n", " / ")]] = true
			if c is Label and c.is_visible_in_tree():
				var r: Rect2 = c.get_global_rect()
				if r.end.y > 1280 or r.end.x > 721 or r.position.x < -1:
					bad["%s: はみ出し %s %s" % [where, str(r), tx.left(30)]] = true
		_walk(c, where)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await frames()
	m.save = ConfigFile.new()   # 本物のセーブはさわらない
	Tr.lang = "en"
	m._title()
	await scan("title")

	# ---- 台本の全部のせりふ: 会話の枠に入るか
	m._talk([["もみじ", "x"]], func(): pass)
	await frames()
	var lab: Label = m.talk_text
	var most := 0
	for op in m.st_ops:
		if op.t == "say":
			lab.text = Tr.t(op.text)
			Tr.t(op.who)
			await process_frame
			most = maxi(most, lab.get_line_count())
			if lab.get_line_count() > 6:
				bad["台本 %d行: %s" % [lab.get_line_count(), lab.text.left(50)]] = true
		elif op.t == "choice":
			for it in op.items:
				Tr.t(it[0])
	print("台本: いちばん長いのは %d 行" % most)

	# ---- 本編の画面
	m.new_game()
	await frames()
	m._slot_start()
	await scan("tea_level")
	m._select()
	await scan("select")
	for id in m.ORDER:
		m.seen_first[id] = true
		m._choose_level(id)
		await scan("level_" + id)
	# 修行（各むずかしさ）の最初の画面
	for id in m.ORDER:
		for lv in ["easy", "exam"]:
			m._play(id, lv)
			await frames(80)
			await scan("play_%s_%s" % [id, lv])
			var r: Dictionary = m.game.result()
			m.mode = "game"
			m._on_finished(r, id)
			await scan("result_%s_%s" % [id, lv])
	m._play_help()
	await frames(80)
	await scan("play_help")
	m._play_daifuku()
	await frames(80)
	await scan("play_daifuku")
	m.game.queue_free()
	# 寄り道
	m.story("shop_first", func(): pass)
	await scan("shop_talk")
	m._warabi_start()
	await scan("warabi_start")
	m._warabi_q()
	await scan("warabi_q")
	m._oripa("うさぎさんからメッセージ", "お茶会応援オリパ、記念の1回目です！", func(): pass)
	await scan("oripa")
	var card: Button = null
	for c in m.screen.find_children("*", "Button", true, false):
		if c.custom_minimum_size.y >= 500:
			card = c
	if card:
		card.pressed.emit()
		await scan("oripa_flip")
	m._way_home()
	await scan("way_home")
	m.story("oripa_first", func(): pass)
	await scan("message")
	# おしまい
	m.decor = ["のれん", "和傘"]
	m.warabi = "もちもちの"
	m.kame_met = true
	m.imo_joined = true
	m.ranch_done = true
	m._summary()
	await scan("summary")
	m._show_log()
	await scan("log")
	m._test_menu()
	await scan("practice")
	m._ask_skip()
	await scan("ask_skip")

	print("---- 日本語が残っている／はみ出し: %d" % bad.size())
	for k in bad:
		print("  ", k)
	print("---- 辞書にない文: %d" % Tr.missing.size())
	for k in Tr.missing:
		print("  ", k.replace("\n", " / "))
	quit()
