extends SceneTree

const ACCOUNT := "e7d5699a-3470-4bdf-bc4c-e0d67809bb89"

class AuthFixture extends Node:
	var user_id := ACCOUNT
	var refresh_token := ""
	var registrations: Array[Dictionary] = []
	var reject := true
	signal release_registration

	func has_google_callback() -> bool:
		return false

	func call_rpc(method: String, payload: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		if method == "city_leaderboard":
			return {"ok":true,"data":[{"city_name":"Грозный","member_count":218},{"city_name":"Урус-Мартан","member_count":124}]}
		if method == "game_finish_registration":
			registrations.append(payload)
			await release_registration
			if reject:
				return {"ok":false,"error":"Имя уже занято"}
			return {"ok":true,"data":"Урус-Мартан"}
		return {"ok":false}

class GameFixture extends "res://main.gd":
	var auth := AuthFixture.new()

	func make_online_client() -> Node:
		return auth

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func control(game: Node, id: String) -> Control:
	return game.find_child(id,true,false) as Control

func capture(filename: String) -> void:
	var dir := OS.get_environment("VOZ_QA_OUTPUT")
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not check(frame.save_png(dir.path_join(filename)) == OK,"Could not save " + filename):
		return

func run() -> void:
	var screens: Array[Rect2i] = [Rect2i(0,0,1920,1040),Rect2i(-1280,0,1280,984)]
	var previous := Rect2i(-1100,42,430,932)
	if not check(GameFixture.fit_desktop_rect(previous,screens) == previous,"Desktop layout preserves position and size on another monitor"):
		return
	var available: Array[Rect2i] = [screens[0]]
	if not check(available[0].encloses(GameFixture.fit_desktop_rect(previous,available)),"Removed display must not leave the window off-screen"):
		return
	var profile := "Voz-FastStart-QA-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	if not check(OS.get_user_data_dir().ends_with(profile),"Use isolated profile"):
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	root.size = Vector2i(430,932)
	var game := GameFixture.new()
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	if is_instance_valid(game.login_timer):
		game.login_timer.stop()
	game.game_unlocked = true
	game.nickname = ""
	game.city = ""
	game.onboard()
	var page := game.find_child("FastStart",true,false)
	if not check(page != null,"The new screen must replace the old wizard"):
		return
	var name_field := control(game,"FastStartName") as LineEdit
	var start := control(game,"FastStartBegin") as Button
	var city_button := control(game,"FastStartCity") as Button
	if not check(name_field.max_length == 8 and page.selected_city == "Грозный" and start.disabled and page.members_value.text == "218",
		"Default Grozny, current server stats, eight-character limit, and blank-name gate"):
		return
	name_field.text = "123456789"
	if not check(name_field.text.length() == 8,"Native field must clamp even pasted text"):
		return
	name_field.text = "Адам"
	name_field.text_changed.emit("Адам")
	await capture("Быстрый старт — Godot.png")
	start.pressed.emit()
	var confirm := control(game,"FastStartConfirm") as Button
	var back := control(game,"FastStartBack") as Button
	if not check(confirm != null and back != null and game.auth.registrations.is_empty(),
		"Opening confirmation cannot register a player"):
		return
	await capture("Подтверждение города — Godot.png")
	back.pressed.emit()
	if not check(page.modal == null and name_field.text == "Адам" and page.selected_city == "Грозный",
		"Back keeps name and city without registration"):
		return
	city_button.pressed.emit()
	var target: Button
	for row in page.picker.find_children("*","Button",true,false):
		if row.text == "Урус-Мартан":
			target = row
			break
	if not check(target != null,"Picker exposes other cities"):
		return
	target.pressed.emit()
	start.pressed.emit()
	confirm = page.confirm_button
	confirm.pressed.emit()
	confirm.pressed.emit()
	if not check(game.auth.registrations.size() == 1 and page.busy,
		"Do not submit registration twice"):
		return
	game.auth.release_registration.emit()
	await process_frame
	if not check(page.modal == null and page.status.visible and game.city.is_empty(),
		"Failure restores the form, shows the error, and does not change city"):
		return
	game.auth.reject = false
	start.pressed.emit()
	page.confirm_button.pressed.emit()
	game.auth.release_registration.emit()
	await process_frame
	if not check(game.auth.registrations[1].p_city_id == game.city_server_id("Урус-Мартан") and not game.wizard_active and game.city == "Урус-Мартан" and game.current == 3,
		"A successful result uses the chosen city and enters the tapper"):
		return
	print("PASS fast start: default, stats, eight characters, back, failure, double-click guard, registration")
	quit(0)
