extends SceneTree
# 隠れた合図（おせんべいの湯気・お茶の葉っぱのくるん）の画面写真と、合図を見て押したときの点
#   godot --path . --resolution 720x1280 --script tools/shot_cues.gd

var m


func shot(name: String) -> void:
	for f in 2:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	# おせんべい: 湯気が出てから 0.25 秒後に押す（人の反応くらい）
	for lv in ["normal", "exam"]:
		m._start("senbei", lv)
		var g = m.game
		var shot_done := false
		var pressed := {}
		while g.state != "shoyu" and g.state != "done":
			await process_frame
			for c in g.cakes:
				if c.get("puffed", false) and c.side < 2 and not pressed.has(str(c.pos) + str(c.side)):
					if g.clock - float(c.puff) >= 0.25:
						if not shot_done and lv == "normal":
							shot_done = true
							await shot("cue_senbei")
						pressed[str(c.pos) + str(c.side)] = true
						g.flip(c)
		print("おせんべい %s: 焼き加減 %d / %d 点" % [lv, g.grill_pts(), g.cakes.size() * 6])
		g.queue_free()
		await process_frame
	# お茶: くるんが始まって 0.25 秒後に押す
	for lv in ["normal", "exam"]:
		m._start("brew", lv)
		var t = m.game
		while t.state == "count":
			await process_frame
		while t.state == "cool":
			await create_timer(0.3).timeout
			if t.moving > 0.0:
				continue
			if t.temp - 10.0 >= t.P.temp - 3.0:
				t.move_to_cup()
			else:
				t.to_kyusu()
		while t.state == "steep":
			await process_frame
			if t.twirl_t >= 0.25:
				if lv == "normal":
					await shot("cue_tea")
				t.press(Vector2.ZERO)
		print("お茶 %s: 蒸らし %d / 3 点" % [lv, t.score.steep])
		t.queue_free()
		await process_frame
	quit()
