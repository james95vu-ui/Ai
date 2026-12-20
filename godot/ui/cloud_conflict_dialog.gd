extends CanvasLayer

signal selected(choice: String)

const ART := preload("res://assets/redesign/cloud-save-panel.jpg")
const BASE_SIZE := Vector2(560, 740)
var panel: Control
var resolved := false
var options: Dictionary = {}
var tracked_touch := -1
var tracked_choice := ""

func setup(local_save: Dictionary, remote_save: Dictionary):
	layer = 100
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(screen)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.02, 0.04, 0.78)
	shade.set_meta("appearance_modal_dim",shade.color)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.add_child(shade)
	panel = Control.new()
	panel.size = BASE_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.add_child(panel)
	var background := TextureRect.new()
	background.texture = ART
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	var clip_shader := Shader.new()
	clip_shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.493)) * vec2(1.0, 1.33);
	vec2 half_size = vec2(0.478, 0.620);
	float radius = 0.075;
	vec2 d = abs(p) - half_size + vec2(radius);
	float distance_to_edge = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - radius;
	COLOR = texture(TEXTURE, UV);
	COLOR.a *= 1.0 - smoothstep(-0.002, 0.002, distance_to_edge);
}
"""
	var clip_material := ShaderMaterial.new()
	clip_material.shader = clip_shader
	background.material = clip_material
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(background)
	add_text("Разные сохранения", Rect2(40, 104, 480, 48), 28, Color("#fff6df"))
	add_text("Выберите прогресс, с которым хотите продолжить игру.", Rect2(52, 157, 456, 58), 19, Color("#d9e3ea"))
	add_copy("На этом устройстве", local_save, 229)
	add_copy("В облаке", remote_save, 329)
	add_text("Копия устройства сохранена отдельно.\nВыбранная версия заменит другую.", Rect2(55, 424, 450, 49), 16, Color("#b9c9d4"))
	add_action("Загрузить из облака", "cloud", 520, true)
	add_action("Оставить это устройство", "local", 592, false)
	var cloud := options["cloud"] as Button
	var local := options["local"] as Button
	for button: Button in [cloud, local]:
		var other := local if button == cloud else cloud
		var other_path := button.get_path_to(other)
		button.focus_next = other_path
		button.focus_previous = other_path
		button.focus_neighbor_top = other_path
		button.focus_neighbor_bottom = other_path
		button.focus_neighbor_left = NodePath(".")
		button.focus_neighbor_right = NodePath(".")
	cloud.grab_focus()
	get_viewport().size_changed.connect(update_layout)
	update_layout()

func add_text(value: String, bounds: Rect2, font_size: int, color: Color):
	var text := Label.new()
	text.text = value
	text.position = bounds.position
	text.size = bounds.size
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.clip_text = true
	text.add_theme_font_size_override("font_size", font_size)
	text.add_theme_color_override("font_color", color)
	panel.add_child(text)

func add_copy(title: String, data: Dictionary, y: int):
	var box := Panel.new()
	box.position = Vector2(54, y)
	box.size = Vector2(452, 88)
	var box_style := StyleBoxFlat.new()
	box_style.bg_color = Color("#10242b")
	box_style.border_color = Color("#8e793d")
	box_style.set_border_width_all(1)
	box_style.set_corner_radius_all(13)
	box.add_theme_stylebox_override("panel", box_style)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	add_text(title, Rect2(70, y + 7, 420, 29), 19, Color("#f5d477"))
	var raw_coins: Variant = data.get("coins", 0)
	var coins := int(raw_coins) if raw_coins is int or raw_coins is float else 0
	var nickname := str(data.get("nickname", "Игрок"))
	if nickname.is_empty():
		nickname = "Игрок"
	add_text("%s  ·  Монеты: %s" % [nickname.left(12), format_amount(maxi(0, coins))], Rect2(70, y + 39, 420, 40), 17, Color("#edf3f5"))

func format_amount(value: int) -> String:
	var raw := str(value)
	var result := ""
	for i in range(raw.length()):
		if i > 0 and (raw.length() - i) % 3 == 0:
			result += " "
		result += raw.substr(i, 1)
	return result

func add_action(caption: String, value: String, y: int, primary: bool):
	var action := Button.new()
	action.text = caption
	action.position = Vector2(75, y)
	action.size = Vector2(410, 56)
	action.add_theme_font_size_override("font_size", 20)
	action.add_theme_color_override("font_color", Color("#211908") if primary else Color("#f5e7bc"))
	var button_style := StyleBoxFlat.new()
	button_style.bg_color = Color("#e9b944") if primary else Color("#142a30")
	button_style.border_color = Color("#f8d576") if primary else Color("#ad955b")
	button_style.set_border_width_all(1)
	button_style.set_corner_radius_all(14)
	for state in ["normal", "hover", "pressed"]:
		action.add_theme_stylebox_override(state, button_style)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("#a6e2ff")
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(14)
	focus.set_expand_margin_all(3.0)
	action.add_theme_stylebox_override("focus", focus)
	action.pressed.connect(choose.bind(value))
	panel.add_child(action)
	options[value] = action

func choice_at(point: Vector2) -> String:
	for value: String in options:
		var action := options[value] as Button
		if not is_instance_valid(action) or action.disabled or not action.is_visible_in_tree():
			continue
		var point_in_button := action.get_global_transform_with_canvas().affine_inverse() * point
		if Rect2(Vector2.ZERO, action.size).has_point(point_in_button):
			return value
	return ""

func _input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch:
		return
	# Work with native touches even if Android doesn't synthesize a mouse click.
	get_viewport().set_input_as_handled()
	if resolved:
		return
	if event.pressed:
		if tracked_touch == -1:
			tracked_touch = event.index
			tracked_choice = choice_at(event.position)
		return
	if event.index != tracked_touch:
		return
	var choice := tracked_choice
	tracked_touch = -1
	tracked_choice = ""
	if not event.canceled and not choice.is_empty() and choice_at(event.position) == choice:
		choose(choice)

func choose(value: String):
	if resolved or value not in ["cloud", "local"]:
		return
	resolved = true
	selected.emit(value)

func update_layout():
	if not is_instance_valid(panel):
		return
	var view := get_viewport().get_visible_rect().size
	var factor := minf(1.0, minf((view.x - 24.0) / BASE_SIZE.x, (view.y - 24.0) / BASE_SIZE.y))
	factor = maxf(0.1, factor)
	panel.scale = Vector2.ONE * factor
	panel.position = (view - BASE_SIZE * factor) / 2.0
