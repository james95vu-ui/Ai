extends SceneTree

const GAME := preload("res://main.tscn")
const CLIENT := preload("res://online/client.gd")
const ACCOUNT := "10000000-0000-4000-8000-000000000075"

class OfflineClient extends "res://online/client.gd":
	func call_api(_path: String, _payload: Dictionary, _use_session := false, _show_activity := true) -> Dictionary:
		return {"ok": false, "error": "Network disabled for logout test"}

	func has_google_callback() -> bool:
		return false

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
			"Could not capture settings"):
		return

func _click(button: Button) -> void:
	var hit := button.get_global_rect().get_center()
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = hit
		click.global_position = hit
		click.pressed = down
		root.push_input(click, true)
	await process_frame
	await process_frame

func _test() -> void:
	var profile := "Voz-UI-QA-Logout-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name", profile)
	if not _require(OS.get_user_data_dir().ends_with(profile), "Test profile must be isolated"):
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	var game := GAME.instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	game.login_timer.stop()
	var previous_client: Node = game.online_client
	var client := OfflineClient.new()
	game.add_child(client)
	game.online_client = client
	game.construction_presence.client = client
	previous_client.queue_free()
	client.user_id = ACCOUNT
	client.access = "fixture-access"
	client.refresh_token = "fixture-refresh"
	var session := FileAccess.open(CLIENT.SESSION_GOOGLE, FileAccess.WRITE)
	if not _require(session != null, "Could not write isolated session fixture"):
		return
	session.store_string(JSON.stringify({"user_id":ACCOUNT,"refresh_token":"fixture-refresh"}))
	session.close()
	var pending := FileAccess.open(CLIENT.PENDING, FileAccess.WRITE)
	if not _require(pending != null, "Could not write isolated pending login fixture"):
		return
	pending.store_string("{}")
	pending.close()
	game.game_unlocked = true
	game.set_account_save_paths(ACCOUNT)
	game.city = game.CITIES[0]
	game.nickname = "QA"
	game.coins = 12450
	for old in [0,1,2,99]:
		var settings := FileAccess.open(game.GAMEPLAY_SETTINGS,FileAccess.WRITE)
		settings.store_string(JSON.stringify({"appearance_mode":old}))
		settings.close()
		game.load_gameplay_settings()
		if not _require(game.appearance_mode == (1 if old == 1 else 2),"Legacy theme migration"):
			return
	game.effects_enabled = false
	for mode in [1,2]:
		game.change_game_appearance(mode)
		var suffix := "white" if mode == 1 else "graphite"
		for screen in [7,2,8,0]:
			if screen == 8:
				game.open_profile(3)
			else:
				game.show_screen(screen)
			for frame in range(5):
				await process_frame
			await _capture({0:"cities-",7:"upgrades-",2:"tasks-",8:"profile-"}[screen]+suffix+".png")
		game.open_bottom_shop()
		for frame in range(5):
			await process_frame
		if not _require(game.find_child("CosmeticGroup_world",true,false) == null and game.shop_item_ids("world").is_empty(),"No panorama store"):
			return
		var first_card: Node = game.body.get_child(0)
		var shop_name := str(game.cosmetics_current_group)
		game.open_bottom_shop()
		if not _require(game.body.get_child(0) == first_card and str(game.cosmetics_current_group) == shop_name,
				"Re-clicking Shop preserves its controls and category"):
			return
		await _capture("shop-"+suffix+".png")
	game.show_screen(3)
	game.settings_page()
	await process_frame
	var gift_toggle := game.settings_overlay.find_child("SettingsToggle_gift_notifications_enabled",true,false) as Button
	var version_stamp := game.settings_overlay.find_child("SettingsBuildVersion",true,false) as Label
	var modal := game.settings_overlay.find_child("SettingsModalPanel",true,false) as Panel
	if not _require(gift_toggle != null and gift_toggle.button_pressed and version_stamp != null
			and version_stamp.text.ends_with(game.display_build_version()),"Transfer notification control and version"):
		return
	if not _require(game.appearance.modal_opacity() >= 0.95 and modal.get_theme_stylebox("panel").bg_color.a >= 0.94,"Modal is almost opaque"):
		return
	await _click(gift_toggle)
	if not _require(not game.gift_notifications_enabled and not gift_toggle.button_pressed,"Transfer notifications can be disabled"):
		return
	game.load_gameplay_settings()
	if not _require(not game.gift_notifications_enabled and game.compact_stat(125000000) == "125M"
			and game.compact_stat(1250) == "1 250","Transfer setting persists and long number display only"):
		return
	await _click(gift_toggle)
	var action := game.settings_overlay.find_child("SettingsSignOut", true, false) as Button
	if not _require(action != null and root.get_visible_rect().encloses(action.get_global_rect()),
			"Settings must offer a visible sign-out button"):
		return
	var account_row := game.settings_overlay.find_child("SettingsAccountLabel", true, false) as Label
	if not _require(account_row != null and action.text == "Выйти", "Compact Google account row replaces the banner"):
		return
	var chooser := game.settings_overlay.find_child("GameAppearancePicker",true,false) as OptionButton
	if not _require(chooser != null and chooser.item_count == 2 and chooser.selected == 0
			and root.get_visible_rect().encloses(chooser.get_global_rect()),
			"Settings default to graphite with two options"):
		return
	var snow_toggle := game.settings_overlay.find_child("SettingsToggle_snow_enabled",true,false) as Button
	if not _require(snow_toggle != null and snow_toggle.button_pressed
			and root.get_visible_rect().encloses(snow_toggle.get_global_rect())
			and not snow_toggle.get_global_rect().intersects(chooser.get_global_rect())
			and not snow_toggle.get_global_rect().intersects(action.get_global_rect()),
			"Snow control is visible, enabled by default and has its own row"):
		return
	var snow: Node2D = game.panel_snow
	game.effects_enabled = true
	snow.set("snowfall_time",300.0)
	snow.call("_refresh_panels")
	snow.call("_process",0.12)
	var snow_ledge := game.nav_shell.get_node_or_null("SnowLedge") as Node2D
	if not _require(snow.visible and snow_ledge != null and snow_ledge.visible,
			"Snow and accumulated snow are present before toggling"):
		return
	await _click(snow_toggle)
	if not _require(not game.get("snow_enabled") and not snow_toggle.button_pressed
			and game.effects_enabled and not snow.visible and not snow_ledge.visible,
			"Turning snow off removes both layers without disabling other effects"):
		return
	await _capture("settings-snow-off.png")
	game.set("snow_enabled",true)
	game.load_gameplay_settings()
	if not _require(not game.get("snow_enabled"),"The snow-off preference survives a settings reload"):
		return
	await _click(snow_toggle)
	if not _require(game.get("snow_enabled") and snow_toggle.button_pressed and snow.visible
			and float(snow.get("snowfall_time")) < 2.0,"Re-enabling snow starts a new accumulation"):
		return
	game.effects_enabled = false
	var metric := game.tap_reference.header_layer.get_node("HudMetric_personal_summary") as Panel
	var original := (metric.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	chooser.select(1)
	chooser.item_selected.emit(1)
	await process_frame
	var ink: Color = game.tap_reference.fields.personal_summary.get_theme_color("font_color")
	for panel in [metric,game.nav_shell]:
		var surface: Color = panel.get_theme_stylebox("panel").bg_color
		var contrast := (surface.srgb_to_linear().get_luminance() + 0.05) / (ink.srgb_to_linear().get_luminance() + 0.05)
		if not _require(game.appearance_mode == 1 and surface.r > surface.b and surface.get_luminance() > 0.85 and contrast >= 7.0,
				"Milk glass HUD and navigation keep dark captions legible"):
			return
	game.appearance_mode = 2
	game.load_gameplay_settings()
	if not _require(game.appearance_mode == 1,"White survives reload"):
		return
	if not _require(game.tap_reference.background_image.texture == preload("res://assets/tapper_backgrounds/winter_gorge.webp") and game.city_art.texture == game.tap_reference.background_image.texture,"White switches both panoramas immediately"):
		return
	if not _require(game.tap_reference.background_image.material.get_shader_parameter("soften") == false
			and game.city_art.material.get_shader_parameter("soften") == false,
			"White keeps the panoramas sharp on the tapper and on other pages"):
		return
	var white_tapper_veil := game.tap_reference.get_node("GameAppearanceVeil") as ColorRect
	var white_page_veil := game.get_node("GameAppearanceVeil") as ColorRect
	if not _require(white_tapper_veil.color == Color("#11283f32") and white_page_veil.color == white_tapper_veil.color,
			"White subdues highlights uniformly without hiding the winter gorge"):
		return
	await _capture("settings-white.png")
	chooser.show_popup()
	await process_frame
	await _capture("picker-white.png")
	chooser.get_popup().hide()
	var dock = game.tap_reference.bottom_section.get_node("HomeChat")
	dock.show_messages([
		{"author":"4","author_name":"Муса","body":"Почти готово."},
		{"author":"3","author_name":"Иса","body":"Как стройка?"},
		{"author":"2","author_name":"Али","body":"Всем привет!"},
		{"author":"1","author_name":"Амир","body":"Добрый вечер!"}])
	game.settings_overlay.hide()
	await _capture("game-white.png")
	game.settings_overlay.show()
	chooser.select(0)
	chooser.item_selected.emit(0)
	await process_frame
	var black: Color = metric.get_theme_stylebox("panel").bg_color
	if not _require(black.r >= 0.06 and black.b < 0.22 and absf(black.b-black.r) < 0.055,"Graphite uses neutral black glass"):
		return
	var nav_fill: Color = game.nav_shell.get_theme_stylebox("panel").bg_color
	var chat_fill: Color = dock.get_theme_stylebox("panel").bg_color
	var balance_text: Label = game.tap_reference.fields.personal_summary
	if not _require(black.a > 0.42 and black.a < 0.49 and nav_fill.a > 0.42 and nav_fill.a < 0.49
			and chat_fill.a > 0.42 and chat_fill.a < 0.49 and balance_text.get_theme_color("font_color").a >= 0.99,
			"Graphite lets the scene show through the panels without fading the text"):
		return
	var panorama_veil := game.tap_reference.get_node("GameAppearanceVeil") as ColorRect
	var page_veil := game.get_node("GameAppearanceVeil") as ColorRect
	if not _require(panorama_veil.visible and page_veil.visible and panorama_veil.color == Color("#08080818")
			and page_veil.color == panorama_veil.color,"Graphite darkens both panoramas without hiding them"):
		return
	var settings_dim := game.settings_overlay.get_node("SettingsBackdropDim") as ColorRect
	var settings_blur := game.settings_overlay.get_node("SettingsBackdropBlur") as ColorRect
	var settings_panel := game.settings_overlay.find_child("SettingsModalPanel",true,false) as Panel
	var modal_fill: Color = settings_panel.get_theme_stylebox("panel").bg_color
	if not _require(modal_fill.a >= 0.94 and modal_fill.a <= 0.97 and settings_dim.color.a >= 0.45 and settings_dim.color.a <= 0.50
			and float(settings_blur.material.get_shader_parameter("blur_lod")) < 2.0,
			"Graphite modal panels stay denser than dashboard cards without hiding the backdrop"):
		return
	if not _require(game.tap_reference.background_image.texture == preload("res://assets/tapper_backgrounds/graphite_city_v1.webp") and game.city_art.texture == game.tap_reference.background_image.texture,"Graphite switches both panoramas immediately"):
		return
	if not _require(is_equal_approx(float(game.tap_reference.background_image.material.get_shader_parameter("tone_gamma")),0.84)
			and bool(game.tap_reference.background_image.material.get_shader_parameter("monochrome"))
			and bool(game.city_art.material.get_shader_parameter("monochrome"))
			and game.tap_reference.background_image.material.get_shader_parameter("soften") == true
			and game.city_art.material.get_shader_parameter("soften") == true,"Graphite keeps the same softly blurred neutral panorama on both layers"):
		return
	await _capture("settings-graphite.png")
	chooser.show_popup()
	await process_frame
	await _capture("picker-graphite.png")
	chooser.get_popup().hide()
	game.settings_overlay.hide()
	await _capture("game-graphite.png")
	game.settings_overlay.show()
	game.appearance_mode = 0
	game.load_gameplay_settings()
	if not _require(game.appearance_mode == 2,"Theme preference survives local reload"):
		return
	if not _require(black == original,"Switching back restores graphite"):
		return
	await _capture("settings-sign-out.png")
	await _click(action)
	var confirm := game.settings_overlay.find_child("SignOutConfirmation", true, false) as ConfirmationDialog
	if not _require(confirm != null and confirm.visible, "Signing out requires an explicit confirmation"):
		return
	confirm.get_cancel_button().pressed.emit()
	await process_frame
	if not _require(FileAccess.file_exists(CLIENT.SESSION_GOOGLE) and game.game_unlocked,
			"Cancel must not change the account"):
		return
	game.confirmed_tap_draining = true
	game.sign_out_current_account()
	if not _require(FileAccess.file_exists(CLIENT.SESSION_GOOGLE) and game.game_unlocked,
			"Do not abandon a pending tap while signing out"):
		return
	game.confirmed_tap_draining = false
	await _click(action)
	confirm = game.settings_overlay.find_child("SignOutConfirmation", true, false) as ConfirmationDialog
	if not _require(confirm != null and confirm.visible, "Confirmation can be reopened after cancel"):
		return
	await _capture("settings-sign-out-confirm.png")
	var prior_scene_id := game.get_instance_id()
	confirm.confirmed.emit()
	for frame in range(8):
		await process_frame
	var login := current_scene
	if not _require(login != null and login.get_instance_id() != prior_scene_id and not login.get("game_unlocked")
			and is_instance_valid(login.get("login_button")), "Sign-out reloads only the Google login gate"):
		return
	if not _require(not FileAccess.file_exists(CLIENT.SESSION_GOOGLE)
			and not FileAccess.file_exists(CLIENT.PENDING)
			and str(login.get("online_client").user_id).is_empty(),
			"Signed-out account tokens do not survive restart"):
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://player_" + ACCOUNT + ".json"))
	if not _require(saved is Dictionary and int(saved.get("coins",0)) == 12450,
			"Player progress survives sign-out unchanged"):
		return
	await _capture("login-after-sign-out.png")
	print("PASS settings sign-out, cancel, busy guard, clean Google gate and preserved player save")
	quit(0)
