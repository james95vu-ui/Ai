extends SceneTree

func _initialize():
	call_deferred("capture")

func capture():
	var width := int(OS.get_environment("VISUAL_WIDTH"))
	var height := int(OS.get_environment("VISUAL_HEIGHT"))
	root.size = Vector2i(width,height) if width > 0 and height > 0 else Vector2i(720,1280)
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
	var navigation_only = OS.get_environment("VISUAL_MODE") == "navigation"
	var tabs = [clampi(int(OS.get_environment("VISUAL_TAB")),0,8)] if fast else (game.NAV_TABS if navigation_only else range(9))
	for tab in tabs:
		if navigation_only:
			var nav_button: Button = game.nav.get_child(game.NAV_TABS.find(tab))
			nav_button.pressed.emit()
			await process_frame
			if game.current != tab or not game.nav_shell.visible:
				push_error("Navigation failed to open tab %d" % tab)
				quit(1)
				return
		else:
			game.show_screen(tab)
		await create_timer(0.7).timeout
		if navigation_only and DisplayServer.get_name() == "headless":
			continue
		await RenderingServer.frame_post_draw
		var im = root.get_texture().get_image()
		if im.save_png(output.path_join("tab_%d.png" % tab)) != OK:
			quit(1)
			return
	if fast or navigation_only:
		if navigation_only:
			game.scroll_view.scroll_vertical = 250
			await process_frame
			if not game.handle_back_action() or game.current != 3 or not is_instance_valid(game.tap_reference):
				push_error("Back from profile did not return to the tapper")
				quit(1)
				return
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
		if navigation_only and DisplayServer.get_name() == "headless":
			continue
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(output.path_join("map_%02d.png" % level)) != OK:
			quit(1)
			return
	game.queue_free()
	await process_frame
	await process_frame
	quit()
