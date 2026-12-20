extends SceneTree

const GAME := preload("res://main.tscn")

func _init() -> void:
	call_deferred("_test")

func _test() -> void:
	if not VisualPreview.active():
		_fail("Run in visual preview")
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	game.game_unlocked = true
	game.wizard_active = false
	game.effects_enabled = true
	game.snow_enabled = true
	game.settings_page()
	await process_frame
	var settings: Control = game.settings_overlay
	game.panel_snow._scan_surfaces()
	for switch: Button in settings.toggles.values():
		if switch.get_node_or_null("SnowLedge") != null or game.panel_snow.eligible_style(switch) != null:
			_fail("Snow treated the transparent padding around " + str(switch.name) + " as a ledge")
			return
	var frame := settings.find_child("SettingsModalPanel", true, false)
	if frame == null or frame.get_node_or_null("SnowLedge") == null:
		_fail("Snow no longer settles on the real settings panel")
		return
	var icon := settings.find_child("SettingsDailyRewardIcon", true, false) as TextureRect
	if icon == null:
		_fail("Daily Reward doesn't have a recognizable calendar glyph")
		return
	var image := icon.texture.get_image()
	if image == null or image.get_pixel(24, 25).a > 0.1 or image.get_pixel(6, 27).a < 0.8:
		_fail("The calendar must have transparent interior and a visible stroke")
		return
	for mode: int in [1, 2]:
		game.appearance.mode = mode
		game.appearance.apply_tree(settings)
		var ink: Color = icon.material.get_shader_parameter("ink")
		if not ink.is_equal_approx(game.appearance.icon_color()):
			_fail("Calendar does not follow contrasting theme ink")
			return
	game.queue_free()
	await process_frame
	print("PASS settings: no snow on padded switches, snow on panel, calendar cutout contrast")
	quit(0)

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
