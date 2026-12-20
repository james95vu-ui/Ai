extends RefCounted

# Preserve stored IDs. The retired blue theme (0) maps to graphite.
const WHITE := 1
const GRAPHITE := 2
const NAMES := {GRAPHITE:"Чёрный графит", WHITE:"Белая"}

const GRAPHITE_ACCENT := Color("#a8ccdf")

var mode := GRAPHITE
var glyph_material: ShaderMaterial
var plate_shader: Shader
var arrow_icons: Dictionary = {}

static func saved_mode(value: int) -> int:
	return WHITE if value == WHITE else GRAPHITE

func icon_color() -> Color:
	return Color("#102f39") if mode == WHITE else GRAPHITE_ACCENT

func apply_panorama(image: TextureRect) -> void:
	image.set_meta("game_panorama",true)
	image.texture = preload("res://assets/tapper_backgrounds/winter_gorge.webp") if mode == WHITE else preload("res://assets/tapper_backgrounds/graphite_city_v1.webp")
	if image.material == null:
		var blur := ShaderMaterial.new()
		blur.shader = preload("res://ui/tapper_panorama_light.gdshader")
		image.material = blur
	image.material.set_shader_parameter("monochrome",mode == GRAPHITE)
	image.material.set_shader_parameter("soften",mode == GRAPHITE)
	image.material.set_shader_parameter("tone_gamma",0.84 if mode == GRAPHITE else 1.0)

static func backdrop(parent: Control) -> void:
	var veil := ColorRect.new()
	veil.name = "GameAppearanceVeil"
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.hide()
	parent.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func apply_tree(node: Node) -> void:
	apply_node(node)
	for child in node.get_children(true):
		apply_tree(child)

# Keep the authored style across switches, unless gameplay replaced it.
func source_style(node: Control, key: String) -> StyleBox:
	var current := node.get_theme_stylebox(key)
	var entry: Array = node.get_meta("appearance_original",{}).get("s:"+key,[])
	return entry[0] if not entry.is_empty() and current == entry[1] else current

func set_tapper_balance_color(field: Label, pending: bool, confirmed: Color) -> void:
	field.set_meta("tapper_balance_color",pending)
	field.set_meta("tapper_balance_confirmed",confirmed)
	apply_node(field)

func apply_node(node: Node) -> void:
	if node is Label and node.has_meta("tapper_balance_color"):
		var pending: bool = bool(node.get_meta("tapper_balance_color"))
		var ink: Color = node.get_meta("tapper_balance_confirmed")
		if mode == WHITE:
			ink = Color("#8b4307") if pending else Color("#172327")
		elif pending:
			ink = Color("#ffda72")
		node.add_theme_color_override("font_color",ink)
		return
	if node is Control and node.has_meta("wallet_light_layer"):
		node.visible = mode == WHITE
	elif node is Control and node.has_meta("wallet_dark_layer"):
		node.visible = mode != WHITE
	if node.name == &"GameAppearanceVeil":
		node.visible = true
		node.color = Color("#11283f32") if mode == WHITE else Color("#08080818")
		return
	if node is ColorRect and node.has_meta("appearance_scene_shade"):
		node.self_modulate.a = 0.42 if mode == GRAPHITE else 0.0
		return
	if node is ColorRect and node.has_meta("appearance_modal_dim"):
		var base: Color = node.get_meta("appearance_modal_dim")
		node.color = Color(base, minf(base.a,0.48)) if mode == GRAPHITE else Color("#12343d",minf(base.a,0.43))
		return
	if node is ColorRect and node.has_meta("appearance_modal_blur") and node.material is ShaderMaterial:
		var base_lod: float = node.get_meta("appearance_modal_blur")
		node.material.set_shader_parameter("blur_lod",minf(base_lod,1.8) if mode == GRAPHITE else minf(base_lod,2.1))
		return
	if node.name == &"LiveReflection" and node is ColorRect and node.material is ShaderMaterial:
		node.material.set_shader_parameter("appearance",mode)
		return
	if node is Window:
		apply_window(node)
		return
	if not node is Control or node.has_meta("keep_original_appearance"):
		return
	# Keep authored illustrations, currency art, progress fills and alert dots.
	if node is TextureRect:
		if node.has_meta("game_panorama"):
			apply_panorama(node)
		if node.has_meta("theme_ink") or node.name in [&"TabIcon",&"TapChestIcon",&"HudCityPin"]:
			apply_ink_material(node)
		if node.has_meta("appearance_plate"):
			apply_plate(node)
		return
	if node.name == &"GameAppearancePicker" and node is OptionButton:
		node.add_theme_icon_override("arrow",picker_arrow())
	var prior: Dictionary = node.get_meta("appearance_original",{})
	var tracked: Dictionary = {}
	for key in style_keys(node):
		if not node.has_theme_stylebox(key):
			continue
		var original := source_style(node,key)
		var face := "panel" if node.has_meta("appearance_glass_button") and key in ["normal","hover","pressed","focus"] else key
		var panel_cap := modal_opacity() if node.has_meta("appearance_modal_panel") else (0.90 if mode == WHITE else 0.46)
		# PopupMenu already provides the opaque background for its internal panel.
		if key == "panel" and node.is_inside_tree() and node.get_window() is PopupMenu:
			continue
		var next := recolor_box(original,face,panel_cap)
		if face == "panel" and node.has_meta("appearance_modal_panel") and next is StyleBoxFlat and next != original:
			next.bg_color.a = panel_cap
		if mode == WHITE and key == "disabled" and node.has_meta("appearance_glass_button"):
			next = node.get_theme_stylebox("normal")
		if mode == WHITE and node.name.begins_with("MapCityButton") and key in ["normal","hover","pressed"]:
			var plaque := StyleBoxFlat.new()
			plaque.bg_color = Color("#efe5d2f5") if key == "normal" else Color("#ebcd99")
			plaque.set_corner_radius_all(7)
			plaque.set_content_margin_all(0)
			next = plaque
		if mode == WHITE and node.name == &"NavSelection" and next is StyleBoxFlat:
			next.bg_color = Color("#d9b477f2")
			next.border_color = Color("#ac6a24")
		if next is StyleBoxFlat and next != original and node.get_meta("selected",false) and key in ["normal","hover","pressed"]:
			next.bg_color = Color("#ebcd99") if mode == WHITE else Color("#25292ed9")
			next.border_color = Color("#916a35") if mode == WHITE else icon_color()
			next.set_border_width_all(2)
		# Restore empty authored styles when leaving light-only plates.
		if next == original and prior.has("s:"+key) and node.get_theme_stylebox(key) != original:
			node.add_theme_stylebox_override(key,original)
		if next != original:
			node.add_theme_stylebox_override(key,next)
			tracked["s:"+key] = [original,next]

	for key in color_keys(node):
		if not node.has_theme_color(key):
			continue
		var current: Color = node.get_theme_color(key)
		var entry: Array = prior.get("c:"+key,[])
		var original: Color = entry[0] if not entry.is_empty() and current == entry[1] else current
		var next := text_color(original,key)
		if node is Button and (node.has_meta("theme_symbol") or node.text in ["×","✕","✖"]) and key != "font_outline_color":
			next = icon_color()
		if node is Button and key.begins_with("icon_"):
			next = icon_color() if node.has_meta("theme_ink") else Color.WHITE
		node.add_theme_color_override(key,next)
		tracked["c:"+key] = [original,next]
	if not tracked.is_empty():
		node.set_meta("appearance_original",tracked)

func apply_ink_material(node: TextureRect) -> void:
	if glyph_material == null:
		var shader := Shader.new()
		shader.code = "shader_type canvas_item; uniform vec4 ink : source_color; void fragment() { COLOR.rgb = ink.rgb; }"
		glyph_material = ShaderMaterial.new()
		glyph_material.shader = shader
	glyph_material.set_shader_parameter("ink",icon_color())
	node.material = glyph_material

func picker_arrow() -> Texture2D:
	if not arrow_icons.has(mode):
		var color := "#" + icon_color().to_html(false)
		var image := Image.new()
		image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="27" height="23" viewBox="0 0 27 23"><path d="m5 7 8.5 9L22 7" fill="none" stroke="%s" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/></svg>' % color)
		arrow_icons[mode] = ImageTexture.create_from_image(image)
	return arrow_icons[mode]

func apply_plate(node: TextureRect) -> void:
	var chrome: bool = node.get_meta("appearance_plate") == "chrome"
	if mode == WHITE and not chrome:
		# Wallets draw a separate light surface; never threshold colors in their artwork.
		node.material = null
		return
	if plate_shader == null:
		plate_shader = Shader.new()
		plate_shader.code = """
			shader_type canvas_item;
			uniform int mode = 1;
			uniform bool exchange = false;
			uniform bool chrome = false;
			uniform bool opaque_patch = false;
			void fragment() {
				vec3 src = COLOR.rgb;
				float l = dot(src,vec3(0.2126,0.7152,0.0722));
				bool middle = UV.x > 0.034 && UV.x < 0.966 && UV.y > 0.234 && UV.y < (exchange ? 0.842 : 0.729);
				bool wallet = UV.x > 0.73 && UV.x < 0.965 && UV.y > 0.021 && UV.y < (exchange ? 0.091 : 0.064);
				bool gold = src.r > 0.39 && src.r > src.b*1.35 && src.g > src.b*1.22;
				bool purple = src.b > src.g*1.38 && src.r > src.g*1.23 && src.b > 0.25;
				if ((chrome || middle || wallet) && !gold && !purple) {
					if (mode == 1) {
						vec3 plate = mix(vec3(0.95,0.92,0.86),vec3(0.83,0.79,0.72),smoothstep(0.04,0.35,l));
						COLOR.rgb = mix(plate,vec3(0.06,0.18,0.22),smoothstep(0.32,0.71,l));
					} else {
						COLOR.rgb = mix(vec3(0.065,0.069,0.075),vec3(0.91,0.93,0.95),smoothstep(0.002,0.98,l));
					}
				}
				if (mode == 2 && !chrome && !opaque_patch && !gold && !purple) {
					float bright_ink = smoothstep(0.07,0.32,l);
					COLOR.a *= mix(0.72,1.0,bright_ink);
				}
			}"""
	var material := ShaderMaterial.new()
	material.shader = plate_shader
	material.set_shader_parameter("mode",mode)
	material.set_shader_parameter("exchange",node.get_meta("appearance_plate") == "exchange")
	material.set_shader_parameter("chrome",node.get_meta("appearance_plate") == "chrome")
	material.set_shader_parameter("opaque_patch",node.get_meta("appearance_opaque_plate",false))
	node.material = material

# The spring-light palette changes only the paper, never the currency artwork.
static func wallet_light_surface(parent: Control, region: Rect2, visible_now: bool, vertical_insets := Vector2.ZERO) -> Control:
	var surface := Control.new()
	surface.name = "WalletLightSurface"
	surface.set_meta("wallet_light_layer",true)
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.position = region.position
	surface.size = region.size
	surface.visible = visible_now
	parent.add_child(surface)
	var paper := Polygon2D.new()
	var w := region.size.x
	var h := region.size.y - vertical_insets.x - vertical_insets.y
	paper.position.y = vertical_insets.x
	paper.polygon = PackedVector2Array([Vector2(30,0),Vector2(w-30,0),Vector2(w,30),Vector2(w,h-30),Vector2(w-30,h),Vector2(30,h),Vector2(0,h-30),Vector2(0,30)])
	paper.vertex_colors = PackedColorArray([
		Color("#f5ecdc"),Color("#e9dbc3"),Color("#eee2cf"),Color("#e8dac0"),
		Color("#e8dac0"),Color("#f5ecd9"),Color("#f5ecd9"),Color("#f7f0e3")
	])
	surface.add_child(paper)
	return surface

static func wallet_light_caption(parent: Control, text_value: String, region: Rect2, font: Font, px: int) -> void:
	var field := Label.new()
	field.position = region.position
	field.size = region.size
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	field.set_meta("keep_original_appearance",true)
	field.add_theme_font_override("font",font)
	field.add_theme_font_size_override("font_size",px)
	field.add_theme_color_override("font_color",Color("#283137"))
	field.text = text_value
	parent.add_child(field)

static func wallet_light_coin(parent: Control, atlas: Texture2D, crop: Rect2i, region: Rect2) -> void:
	var icon := TextureRect.new()
	icon.set_meta("keep_original_appearance",true)
	icon.texture = ImageTexture.create_from_image(atlas.get_image().get_region(crop))
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = region.position
	icon.size = region.size
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment() { COLOR.a *= 1.0-smoothstep(0.48,0.50,distance(UV,vec2(0.5))); }"
	var mask := ShaderMaterial.new()
	mask.shader = shader
	icon.material = mask
	parent.add_child(icon)

static func wallet_light_detail(parent: Control, region: Rect2, clock := false) -> void:
	var shape := '<circle cx="12" cy="12" r="9"/><path d="M12 6v6l4 2"/>' if clock else '<path d="M0 12h92m16 0h92m-100-8 8 8-8 8-8-8z"/>'
	var view := "0 0 24 24" if clock else "0 0 200 24"
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%s" preserveAspectRatio="none"><g fill="none" stroke="%s" stroke-width="%s">%s</g></svg>' % [int(region.size.x),int(region.size.y),view,"#283137" if clock else "#a17b48","2" if clock else "1.2",shape])
	var detail := TextureRect.new()
	detail.texture = ImageTexture.create_from_image(image)
	detail.position = region.position
	detail.size = region.size
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(detail)

static func wallet_light_field(parent: Control, region: Rect2) -> void:
	var frame := Panel.new()
	frame.position = region.position
	frame.size = region.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_meta("keep_original_appearance",true)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#fcf6e8")
	style.border_color = Color("#9e7949")
	style.set_border_width_all(3)
	style.set_corner_radius_all(17)
	frame.add_theme_stylebox_override("panel",style)
	parent.add_child(frame)

# These controls sit on artwork. An opaque face keeps them readable in both themes.
static func wallet_action(button: Button, caption: String, font: Font, px: int, primary := false) -> void:
	button.text = caption
	button.set_meta("keep_original_appearance",true)
	button.add_theme_font_override("font",font)
	button.add_theme_font_size_override("font_size",px)
	for state in ["normal","hover","pressed","disabled","focus"]:
		button.add_theme_stylebox_override(state,wallet_button_face(primary,state))
	var ink := Color("#281506") if primary else Color("#fff1d2")
	for color in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(color,ink)
	button.add_theme_color_override("font_disabled_color",Color("#ddddda"))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

static var wallet_faces: Dictionary = {}

static func wallet_button_face(primary: bool, state: String) -> StyleBoxTexture:
	var key := "%s:%s" % [primary,state]
	if wallet_faces.has(key):
		return wallet_faces[key]
	var colors: Array = ["#384047","#20262c","#12161b","#d8ba7c","#665037"]
	if primary:
		colors = ["#ffe396","#ffbf50","#a65d14","#fff2b7","#9c5415"]
	if state == "hover":
		colors[0] = "#ffefa9" if primary else "#51585e"
		colors[1] = "#ffd480" if primary else "#303940"
	elif state == "pressed":
		colors[0] = "#c17d27" if primary else "#252d33"
		colors[1] = "#eab356" if primary else "#181f25"
	elif state == "disabled":
		colors = ["#414345","#303234","#242527","#aaa095","#655b50"]
	var inside := '<path d="M17 3H163L177 17V75L163 89H17L3 75V17Z" fill="url(#face)" stroke="url(#rim)" stroke-width="4"/><path d="M20 9H160L171 20V72L160 83H20L9 72V20Z" fill="none" stroke="%s" stroke-opacity=".62" stroke-width="2"/>' % colors[3]
	if state == "focus":
		inside = '<path d="M18 7H162L173 18V74L162 85H18L7 74V18Z" fill="none" stroke="#fff4c2" stroke-width="3"/>'
	elif primary:
		inside += '<path d="m19 19 5 5-5 5-5-5zm142 0 5 5-5 5-5-5zM19 63l5 5-5 5-5-5zm142 0 5 5-5 5-5-5z" fill="#260f03" fill-opacity=".26" stroke="%s" stroke-width="1.6"/>' % colors[3]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="180" height="92" viewBox="0 0 180 92"><defs><linearGradient id="face" x2="0" y2="1"><stop stop-color="%s"/><stop offset=".46" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient><linearGradient id="rim" x2="0" y2="1"><stop stop-color="%s"/><stop offset=".55" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>%s</svg>' % [colors[0],colors[1],colors[2],colors[3],colors[4],colors[3],inside]
	var image := Image.new()
	image.load_svg_from_string(svg)
	var box := StyleBoxTexture.new()
	box.texture = ImageTexture.create_from_image(image)
	box.set_texture_margin(SIDE_LEFT,28)
	box.set_texture_margin(SIDE_RIGHT,28)
	box.set_texture_margin(SIDE_TOP,43)
	box.set_texture_margin(SIDE_BOTTOM,43)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		box.set_content_margin(side,0)
	wallet_faces[key] = box
	return box

func modal_opacity() -> float:
	return 0.985 if mode == WHITE else 0.95

func apply_window(window: Window) -> void:
	var previous: Array = window.get_meta("appearance_window",[])
	if not window is AcceptDialog and not window is PopupMenu:
		return
	var origin: Theme = previous[0] if not previous.is_empty() and window.theme == previous[1] else window.theme
	var look := origin.duplicate() as Theme if origin != null else Theme.new()
	if window is PopupMenu and window.get_parent() is OptionButton:
		var picker := window.get_parent() as OptionButton
		look.set_font("font","PopupMenu",picker.get_theme_font("font"))
		look.set_font_size("font_size","PopupMenu",picker.get_theme_font_size("font_size"))
		look.set_constant("v_separation","PopupMenu",24)
	for kind in ["AcceptDialog","Window","PopupMenu","Button"]:
		var keys: Array[String] = ["panel","embedded_border","embedded_unfocused_border","hover","normal","pressed","focus"]
		for key in keys:
			var source: StyleBox = origin.get_stylebox(key,kind) if origin != null and origin.has_stylebox(key,kind) else null
			if source != null:
				look.set_stylebox(key,kind,recolor_box(source,key,1.0 if kind == "PopupMenu" else modal_opacity()))
			elif (kind == "PopupMenu" and key in ["panel","hover"]) or (kind == "Button" and key in ["normal","hover","pressed"]):
				var frame := StyleBoxFlat.new()
				frame.bg_color = Color("#182b3d") if key != "hover" else Color("#31506b")
				frame.border_color = Color("#92a1ae")
				frame.set_border_width_all(1)
				frame.set_corner_radius_all(10)
				frame.set_content_margin_all(9)
				look.set_stylebox(key,kind,recolor_box(frame,key,1.0 if kind == "PopupMenu" else modal_opacity()))
		for key in ["font_color","font_hover_color","font_focus_color","font_pressed_color","title_color"]:
			look.set_color(key,kind,text_color(Color("#e8eef5"),key))
	window.theme = look
	window.set_meta("appearance_window",[origin,look])

func style_keys(node: Control) -> Array[String]:
	if node is Panel or node is PanelContainer:
		return ["panel"]
	if node is Button or node is LineEdit or node is TextEdit:
		return ["normal","hover","pressed","hover_pressed","disabled","focus","read_only"]
	if node is ProgressBar:
		return ["background"]
	if node is HSlider:
		return ["slider"]
	return []

func color_keys(node: Control) -> Array[String]:
	if node is Button:
		return ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_disabled_color","font_outline_color","icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]
	if node is LineEdit or node is TextEdit:
		return ["font_color","font_placeholder_color","font_uneditable_color","caret_color","font_outline_color"]
	if node is RichTextLabel:
		return ["default_color","font_outline_color"]
	if node is Label or node is ProgressBar:
		return ["font_color","font_outline_color","font_shadow_color"]
	return []

func text_color(source: Color, key: String = "font_color") -> Color:
	if source.a < 0.01:
		return source
	if key.contains("shadow") or key.contains("outline"):
		return Color(0.98,0.96,0.92,source.a*0.20) if mode == WHITE else source
	if key.contains("disabled") or key.contains("placeholder"):
		return Color("#0b1118") if mode == WHITE else Color("#afb4bb")
	var hue := source.h
	if source.s > 0.27:
		if hue < 0.045 or hue > 0.91:
			return Color("#35030a") if mode == WHITE else Color("#ff8b91")
		if hue < 0.16:
			return Color("#1b0b00") if mode == WHITE else Color("#e8eaed")
		if hue > 0.23 and hue < 0.49 and source.s > 0.42:
			return Color("#001910") if mode == WHITE else Color("#80d8ba")
	if mode == WHITE:
		return Color.BLACK
	if source.b > source.r*1.12 and source.s > 0.19:
		return Color("#dde2e6")
	return Color("#f0f2f4") if source.get_luminance() > 0.36 else Color("#ced3d7")

func recolor_box(source: StyleBox, key: String, panel_cap: float = 0.46) -> StyleBox:
	if source is StyleBoxFlat:
		if source.bg_color.a < 0.015 and source.border_color.a < 0.015:
			return source
		var box := source.duplicate() as StyleBoxFlat
		box.bg_color = surface_color(source.bg_color,key,panel_cap)
		var rim := Color("#a39986") if mode == WHITE else Color("#93969d")
		if source.border_color.s > 0.23 and source.border_color.h < 0.16:
			rim = Color("#a16b2d") if mode == WHITE else Color("#8d949a")
		rim.a = source.border_color.a
		box.border_color = rim
		box.shadow_color = Color(0.04,0.20,0.24,source.shadow_color.a*0.34) if mode == WHITE else Color(0.02,0.025,0.04,source.shadow_color.a*0.7)
		return box
	if source is StyleBoxTexture and source.texture != null and not source.texture is AtlasTexture:
		# Skin chrome/nine-slice frames, not atlas-backed art or equipment.
		var path: String = source.texture.resource_path.to_lower()
		if path.is_empty() or path.contains("button") or path.contains("frame_") or path.contains("reference_") or path.contains("plaque") or path.contains("shop_tab") or path.contains("text_effect_"):
			var box := StyleBoxFlat.new()
			box.bg_color = surface_color(Color("#18283d"),key,panel_cap)
			box.border_color = Color("#9d8e77") if mode == WHITE else Color("#777d86")
			if path.contains("selected"):
				box.border_color = Color("#ac8450") if mode == WHITE else GRAPHITE_ACCENT
			box.set_border_width_all(1)
			box.set_corner_radius_all(13)
			for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
				box.set_content_margin(side,source.get_margin(side))
			return box
	return source

func surface_color(source: Color, key: String, panel_cap: float = 0.46) -> Color:
	if source.a < 0.05:
		return source
	var amount := clampf(source.get_luminance()*1.7,0.0,1.0)
	if key in ["hover","hover_pressed"]:
		amount = maxf(amount,0.55)
	elif key == "pressed":
		amount = maxf(amount,0.85)
	if mode == WHITE:
		if key == "panel":
			var glass := Color("#f2e9d8").lerp(Color("#e6dfd1"),amount)
			glass.a = source.a if source.a <= 0.28 else minf(maxf(source.a,0.82),panel_cap)
			return glass
		if key in ["background","slider","disabled"]:
			return Color("#c5bcae",source.a)
		if key in ["embedded_border","embedded_unfocused_border"]:
			return Color("#6393ad",minf(source.a,0.38))
		var button := Color("#f6efdf").lerp(Color("#d5ba95"),amount)
		button.a = maxf(source.a,0.94) if source.a > 0.28 else source.a
		return button
	var tone := Color("#101113").lerp(Color("#292c2f"),amount)
	tone.a = maxf(source.a,0.91) if source.a > 0.28 else source.a
	if source.a > 0.28:
		if key == "panel":
			tone.a = minf(source.a,panel_cap)
		elif key in ["embedded_border","embedded_unfocused_border"]:
			# The dialog panel draws on top of the window trim; avoid two opaque fills.
			tone.a = minf(source.a,0.38)
	return tone
