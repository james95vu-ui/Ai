class_name VisualPreview
extends Node

var snapshot_callback: JavaScriptObject

static func web() -> bool:
	return OS.has_feature("web") and OS.has_feature("visual_preview")

static func active() -> bool:
	return web() or OS.has_feature("editor") or (
		OS.is_debug_build() and "--visual-preview" in OS.get_cmdline_user_args()
	)

func _ready() -> void:
	snapshot_callback = JavaScriptBridge.create_callback(snapshot)
	JavaScriptBridge.get_interface("window").vozReadPreview = snapshot_callback

func snapshot(_args: Array) -> void:
	var game = get_parent()
	var navigation: Array = []
	for child in game.nav.get_children():
		var button := child as Button
		var rect := bounds(button)
		var font := button.get_theme_font("font")
		var size := button.get_theme_font_size("font_size")
		var padding := button.get_theme_stylebox("normal").get_minimum_size().x
		rect.textFits = button.text.is_empty() or font.get_string_size(
			button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size
		).x + padding <= button.size.x
		navigation.append(rect)
	var energy_button: Button
	var capacity_button: Button
	for button in game.body.find_children("*", "Button", true, false):
		if button.name == &"TapEnergy":
			energy_button = button
		elif button.text.begins_with("Ёмкость +50"):
			capacity_button = button
	JavaScriptBridge.get_interface("window").vozPreviewState = JSON.stringify({
		"tab": game.current,
		"taps": game.taps,
		"coins": game.coins,
		"capacity": game.capacity,
		"chatButton": bounds(game.chat_shortcut),
		"chatOpen": game.dedicated_voice_page and not game.body.find_children("*", "LineEdit", true, false).is_empty(),
		"navigation": navigation,
		"tap": bounds(game.tap_btn),
		"dock": bounds(game.body.get_node_or_null("TapDock")),
		"energyButton": bounds(energy_button),
		"capacityButton": bounds(capacity_button),
	})

func bounds(control: Control) -> Dictionary:
	if not is_instance_valid(control) or not control.is_visible_in_tree() or control.is_queued_for_deletion():
		return {}
	var rect := control.get_global_rect()
	var viewport_size := get_viewport().get_visible_rect().size
	return {
		"x": rect.position.x / viewport_size.x,
		"y": rect.position.y / viewport_size.y,
		"width": rect.size.x / viewport_size.x,
		"height": rect.size.y / viewport_size.y,
	}
