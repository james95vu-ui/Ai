extends SceneTree

func _initialize():
	call_deferred("capture")

func capture():
	root.size = Vector2i(720,1280)
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await create_timer(1.0).timeout
	if not game.game_unlocked:
		push_error("Preview did not unlock")
		quit(1)
		return
	var output = OS.get_environment("VISUAL_OUTPUT")
	DirAccess.make_dir_recursive_absolute(output)
	var fast = OS.get_environment("VISUAL_MODE") == "fast"
	var tabs = [clampi(int(OS.get_environment("VISUAL_TAB")),0,6)] if fast else range(7)
	for tab in tabs:
		game.show_screen(tab)
		await create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		var im = root.get_texture().get_image()
		if im.save_png(output.path_join("tab_%d.png" % tab)) != OK:
			quit(1)
			return
	if fast:
		game.queue_free()
		await process_frame
		quit()
		return
	game.show_screen(0)
	await create_timer(0.5).timeout
	var sliders = game.body.find_children("*","HSlider",true,false)
	if sliders.is_empty():
		push_error("Map preview slider missing")
		quit(1)
		return
	for level in range(1,21):
		sliders[0].value = level
		await create_timer(0.15).timeout
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(output.path_join("map_%02d.png" % level)) != OK:
			quit(1)
			return
	game.queue_free()
	await process_frame
	await process_frame
	quit()
