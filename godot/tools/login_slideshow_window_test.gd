extends SceneTree

const GAME := preload("res://main.tscn")

class LoginClient extends Node:
	var user_id := ""
	var refresh_token := ""
	var starts := 0

	func has_google_callback() -> bool:
		return false

	func begin_google() -> Dictionary:
		starts += 1
		return {"ok": true}

func _initialize() -> void:
	call_deferred("_test")

func _require(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition

func _capture(filename: String) -> void:
	var folder := OS.get_environment("VOZ_QA_OUTPUT")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _require(frame != null and frame.save_png(folder.path_join(filename)) == OK,
			"Could not capture visible login slide"):
		return

func _test() -> void:
	var profile := "Voz-UI-QA-slides-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name", profile)
	if not _require(OS.get_user_data_dir().ends_with(profile), "Test profile must be isolated"):
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := LoginClient.new()
	game.add_child(client)
	game.online_client = client
	game.login_timer.stop()
	var slides := game.find_child("LoginSlideshow", true, false) as Control
	if not _require(slides != null and slides.is_visible_in_tree() and not game.game_unlocked,
			"Clean login must show the slideshow, not a guest profile"):
		return
	var idle_copy: Array[String] = []
	for entry in game.body.find_children("*", "Label", true, false):
		if entry.is_visible_in_tree() and not entry.text.is_empty():
			idle_copy.append(entry.text)
	if not _require(idle_copy == ["Возрождение ЧР", "Восстановим города вместе!"],
			"Idle login has only the title and slogan, without extra copy"):
		return
	var retry_button := game.body.find_child("LoginRetry", true, false) as Button
	var privacy := game.body.find_child("LoginPrivacy", true, false) as LinkButton
	if not _require(retry_button != null and not retry_button.is_visible_in_tree()
			and privacy != null and privacy.is_visible_in_tree(),
			"Privacy is visible, retry appears only when needed"):
		return
	var button := game.login_button as Button
	var button_bounds := button.get_global_rect()
	if not _require(root.get_visible_rect().encloses(button_bounds), "Google button is visible"):
		return
	var clock := slides.get_node("SlideTimer") as Timer
	await _capture("login-slide-1.png")
	if not _require(is_equal_approx(clock.wait_time, 5.0) and not clock.is_stopped(), "Login background changes every five seconds"):
		return
	await clock.timeout
	if not _require(int(slides.get("slide_index")) == 1 and game.login_button == button
			and button.get_global_rect().is_equal_approx(button_bounds),
			"The timer crossfades only the background, not the login button"):
		return
	clock.stop()
	await create_timer(0.86).timeout
	await _capture("login-slide-2.png")
	clock.timeout.emit()
	await create_timer(0.86).timeout
	if not _require(int(slides.get("slide_index")) == 2, "All three background plates are used"):
		return
	await _capture("login-slide-3.png")
	clock.timeout.emit()
	await create_timer(0.86).timeout
	if not _require(int(slides.get("slide_index")) == 0, "The slideshow cycles back to its first plate"):
		return
	var spinner := game.find_child("LoginSpinner",true,false) as Control
	clock.start()
	if not _require(spinner != null and not spinner.is_visible_in_tree() and not spinner.is_processing(),
			"Spinner is inactive on idle login"):
		return
	game.set_login_ui(true, "Подключаем аккаунт…")
	if not _require(spinner.is_visible_in_tree() and spinner.is_processing(),
			"Spinner is active only during the connection"):
		return
	var angle: float = spinner.phase
	await create_timer(0.15).timeout
	if not _require(not is_equal_approx(angle,spinner.phase),"Loading ring rotates"):
		return
	await _capture("login-connecting.png")
	if not _require(not clock.is_stopped() and button.disabled, "Authentication keeps slides running and disables login"):
		return
	await clock.timeout
	if not _require(int(slides.get("slide_index")) == 1 and spinner.is_processing(),
			"Background advances while the connection spinner is active"):
		return
	game.set_login_ui(false, "Нет связи с сервером.", true)
	if not _require(game.login_status.is_visible_in_tree() and retry_button.is_visible_in_tree() and not spinner.is_visible_in_tree() and not spinner.is_processing(),
			"A connection failure brings back error text and retry"):
		return
	await _capture("login-error.png")
	game.set_login_ui(false, "")
	if not _require(not game.login_status.is_visible_in_tree()
			and not retry_button.is_visible_in_tree(), "Clearing the error hides recovery copy"):
		return
	if not _require(not clock.is_stopped() and not button.disabled, "Retry restores the login button without stopping the slideshow"):
		return
	await process_frame
	await process_frame
	var retry_center := button.get_global_rect().get_center()
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = retry_center
		click.global_position = click.position
		click.pressed = down
		root.push_input(click, true)
	await process_frame
	if not _require(client.starts == 1 and not game.game_unlocked,
			"The same Google button still works with the artwork behind it"):
		return
	game.effects_enabled = false
	game.login_screen()
	var reduced := game.find_child("LoginSlideshow", true, false) as Control
	if not _require(reduced != null and reduced.get_node("SlideTimer").is_stopped(),
			"Disabled visual effects keep the first background still"):
		return
	game.clear()
	if not _require(game.find_child("LoginSlideshow", true, false) == null,
			"Leaving login removes its animation layers"):
		return
	print("PASS login art cycles, Google hit target stays fixed, slides advance during authentication, reduced motion stops them")
	quit(0)
