extends RefCounted

const Cosmetics = preload("res://ui/cosmetics.gd")
const Decoration = preload("res://ui/chat_text_decoration.gd")

static func apply_background(bubble: PanelContainer, id: String):
	if id == "chat_bg_plain" or not Cosmetics.ITEMS.has(id):
		return
	var item: Dictionary = Cosmetics.ITEMS[id]
	if item.group != "chat_bg" or not item.has("texture"):
		return
	var background = TextureRect.new()
	background.name = "ChatBubbleArtwork"
	background.texture = load(item.texture)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.modulate = Color(0.78,0.82,0.86,0.92)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bubble.add_child(background)
	bubble.move_child(background,0)
	bubble.set_meta("chat_background",id)

static func apply(bubble: PanelContainer, message: Label, id: String, animate: bool):
	if id == Cosmetics.DEFAULTS.chat or not Cosmetics.ITEMS.has(id):
		return
	var item: Dictionary = Cosmetics.ITEMS[id]
	if item.group != "chat":
		return
	var frame = StyleBoxFlat.new()
	frame.bg_color = item.surface
	frame.border_color = item.color.darkened(0.28)
	frame.set_border_width_all(1)
	frame.border_width_left = 4
	frame.set_corner_radius_all(10)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		frame.set_content_margin(side,15 if side in [SIDE_LEFT,SIDE_RIGHT] else 7)
	bubble.add_theme_stylebox_override("panel",frame)
	message.add_theme_color_override("font_color",item.ink)
	message.add_theme_color_override("font_shadow_color",item.color.darkened(0.62))
	message.add_theme_constant_override("shadow_offset_y",1)
	bubble.set_meta("chat_style",id)
	var effect := Decoration.new()
	effect.configure(id,animate)
	message.add_child(effect)
	effect.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	effect.offset_top = -32
	effect.offset_bottom = 4
