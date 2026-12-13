extends SceneTree
# 投稿ページ用のスクショ（720x1280）を docs/store/images/N_名前_ja.png / _en.png に撮る
#   godot --path . --resolution 720x1280 --script tools/shot_store.gd
var m


func frames(n := 8) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await frames()
	await create_timer(0.4).timeout
	root.get_texture().get_image().save_png("res://docs/store/images/%s_%s.png" % [name, Tr.lang])


# 会話を、その文（日本語）が出るところまで進める
func talk_to(text: String) -> void:
	for i in 300:
		if m.talk_lines[m.talk_i][1] == text:
			return
		if m.talk_i >= m.talk_lines.size() - 1:
			return
		m.talk_next()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://docs/store/images")
	for lang in ["ja", "en"]:
		await run(lang)
	quit()


func run(lang: String) -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await frames(2)
	m.save = ConfigFile.new()   # 本物のセーブはさわらない
	Tr.lang = lang
	m._title()
	await shot("1_title")
	# はじまり: もみじと出会う
	m.new_game()
	await frames(2)
	talk_to("はじめまして。坂の上で和菓子屋さんをしている、もみじです")
	await shot("2_momiji")
	# 修行
	m.mode = "game"
	m._play("tea", "normal")
	await create_timer(5.5).timeout
	await shot("3_tea")
	m.game.queue_free()
	m._play("neri", "normal")
	await create_timer(4.0).timeout
	m.game.pick_color(m.game.correct)
	await shot("4_nerikiri")
	m.game.queue_free()
	m._play("senbei", "normal")
	await create_timer(7.0).timeout
	await shot("5_senbei")
	m.game.queue_free()
	# 応援オリパ（すごくレアの掛け軸）
	m.force_decor = m.DECOR[5]
	m._oripa("うさぎさんからメッセージ", "お茶会応援オリパ、記念の1回目です！", func(): pass)
	await frames(2)
	for c in m.screen.find_children("*", "Button", true, false):
		if c.custom_minimum_size.y >= 500:
			c.pressed.emit()
	await shot("6_oripa")
	m.force_decor = {}
	# 帰り道（どこかにカメのおじいさん）
	m._way_home()
	await shot("7_way_home")
	# お茶会（メインのお団子の一枚絵）
	m.day = 8
	m.decor = ["のれん", "ちょうちん", "和傘", "風鈴", "掛け軸", "一輪挿し"]
	for id in m.ORDER:
		m.prog[id].master = true
	m.ranch_done = true
	m.party_main = "dango"
	m.story("party", func(): pass)
	await frames(2)
	talk_to("お団子だ！　ぼく、お団子だいすき！　……まんまるだー！")
	await shot("8_party")
	m.queue_free()
	await frames(2)
