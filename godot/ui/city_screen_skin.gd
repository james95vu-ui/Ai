extends RefCounted
## Shared palette and typography for the City construction routes.
const DARK := Color("#102C36")
const DARK_CARD := Color("#193B47")
const PAGE := Color("#E3E9EE")
const INK := Color("#10252E")
const MUTED := Color("#415563")
const LINE := Color("#B7C7D0")
const LIGHT_INK := Color("#C6E0E6")
const WHITE := Color("#FFFFFF")
const AMBER := Color("#FFC45C")
const GREEN := Color("#427848")
const NOTE := Color("#71480C")
const CITY_ART := preload("res://ui/visual_refresh/art/city.webp")
const PLOT_ART := preload("res://ui/visual_refresh/art/house-foundation.webp")

static func frame(fill: Color, edge := Color.TRANSPARENT, border := 0, inset := 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_corner_radius_all(16)
	box.set_content_margin_all(inset)
	return box

static func button(item: Button, primary := false, dark := false) -> void:
	item.custom_minimum_size.y = maxf(76, item.custom_minimum_size.y)
	item.add_theme_font_size_override("font_size", 22)
	var ink := WHITE if dark and not primary else INK
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		item.add_theme_color_override(state, ink)
	item.add_theme_color_override("font_disabled_color", LIGHT_INK if dark else MUTED)
	item.add_theme_stylebox_override("normal", frame(AMBER if primary else (DARK_CARD if dark else WHITE), LINE if not dark else Color("#54717B"), 1, 8))
	item.add_theme_stylebox_override("hover", frame(AMBER.lightened(0.10) if primary else (Color("#28525F") if dark else Color("#F2F6F8")), LINE, 2, 8))
	item.add_theme_stylebox_override("pressed", frame(AMBER.darkened(0.08) if primary else (DARK if dark else PAGE), LINE, 2, 8))
	item.add_theme_stylebox_override("disabled", frame(DARK if dark else Color("#EDF1F3"), LINE, 1, 8))
	item.add_theme_stylebox_override("focus", frame(Color.TRANSPARENT, Color("#976409"), 3, 8))

static func field_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 22
	theme.set_color("font_color","LineEdit",INK)
	theme.set_color("font_placeholder_color","LineEdit",MUTED)
	theme.set_color("caret_color","LineEdit",INK)
	theme.set_color("selection_color","LineEdit",Color("#CCDDE5"))
	theme.set_color("font_selected_color","LineEdit",INK)
	theme.set_stylebox("normal","LineEdit",frame(WHITE,LINE,1,13))
	theme.set_stylebox("focus","LineEdit",frame(Color.TRANSPARENT,Color("#976409"),2,12))
	theme.set_stylebox("read_only","LineEdit",frame(PAGE,LINE,1,13))
	theme.set_stylebox("panel","PopupMenu",frame(WHITE,LINE,1,10))
	theme.set_stylebox("hover","PopupMenu",frame(PAGE,LINE,1,8))
	theme.set_color("font_color","PopupMenu",INK)
	theme.set_color("font_hover_color","PopupMenu",INK)
	theme.set_color("font_disabled_color","PopupMenu",MUTED)
	theme.set_constant("v_separation","PopupMenu",16)
	return theme

static func panel(parent: Node, fill: Color, edge := Color.TRANSPARENT, border := 0, inset := 12) -> VBoxContainer:
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel",frame(fill,edge,border,inset))
	parent.add_child(shell)
	if fill == DARK or fill == DARK_CARD:
		preload("res://ui/tap_reference.gd").add_live_reflection(shell,16,0.57)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",8)
	shell.add_child(content)
	return content

static func picture(parent: Node, art: Texture2D, width: int, height: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = art
	rect.custom_minimum_size = Vector2(width,height)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect

static func meter(bar: ProgressBar) -> void:
	bar.custom_minimum_size.y = 18
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background",frame(Color("#D7E0E4"),Color.TRANSPARENT,0,0))
	bar.add_theme_stylebox_override("fill",frame(GREEN,Color.TRANSPARENT,0,0))
