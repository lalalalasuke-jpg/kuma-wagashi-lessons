extends SceneTree
# タイトル画面の確認
#   godot --path . --resolution 720x1280 --script tools/shot_title.gd


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for f in 5:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/title.png")
	quit()
