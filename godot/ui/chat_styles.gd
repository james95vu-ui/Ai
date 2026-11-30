extends RefCounted

const Cosmetics = preload("res://ui/cosmetics.gd")
const Effect = preload("res://ui/chat_style_fx.gd")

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
	if animate:
		var effect = Effect.new()
		effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		message.add_child(effect)
		effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		effect.play(id,item.color)
