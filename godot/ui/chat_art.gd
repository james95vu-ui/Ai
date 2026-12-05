extends RefCounted

const IconArt = preload("res://ui/icon_art.gd")

# Cropped scenery from the developer's supplied chat reference.
# No example profile, currency, or message text is included.
const PANORAMA = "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"
static var cached_panorama: ImageTexture
static var styles: Dictionary = {}

static func panorama() -> Texture2D:
	if cached_panorama == null:
		var image = Image.new()
		if image.load_jpg_from_buffer(Marshalls.base64_to_raw(PANORAMA)) == OK:
			cached_panorama = ImageTexture.create_from_image(image)
	return cached_panorama

static func surface(kind: String) -> StyleBoxTexture:
	if styles.has(kind):
		return styles[kind]
	var palette = {
		"gold":["#487b50","#0a422b","#031a13","#f7df8b","#9b692a"],
		"dark":["#23302e","#101c1d","#060e12","#d7b56c","#745125"],
		"red":["#503b31","#2b2422","#141917","#e5ac65","#794639"],
		"frame":["#192c2c","#0b191c","#050e12","#f2d18a","#85612f"],
		"bubble":["#1b3932","#112e29","#0b251f","#668c79","#2f5145"],
		"own":["#255640","#123c2a","#0b281d","#82a98a","#42654b"],
		"disabled":["#1b302c","#132622","#0e1e1b","#56645d","#35443e"]
	}
	var p: Array = palette.get(kind,palette["dark"])
	var svg = '<svg xmlns="http://www.w3.org/2000/svg" width="160" height="96" viewBox="0 0 160 96"><defs><linearGradient id="a" x1="0" y1="0" x2="0" y2="1"><stop stop-color="%s"/><stop offset=".44" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient><linearGradient id="b" x1="0" y1="0" x2=".8" y2="1"><stop stop-color="%s"/><stop offset=".52" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs><rect x="3" y="6" width="154" height="88" rx="12" fill="#020c09" opacity=".8"/><rect x="3" y="2" width="154" height="88" rx="19" fill="url(#a)" stroke="url(#b)" stroke-width="2.5"/><rect x="7" y="6" width="146" height="80" rx="9" fill="none" stroke="%s" opacity=".23"/><path d="M22 8H138" stroke="#fff1ba" opacity=".24" stroke-linecap="round"/><path d="M23 85H137" stroke="%s" opacity=".5" stroke-linecap="round"/></svg>' % [p[0],p[1],p[2],p[3],p[4],p[3],p[3],p[4]]
	var image = Image.new()
	image.load_svg_from_string(svg)
	var box = StyleBoxTexture.new()
	box.texture = ImageTexture.create_from_image(image)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		box.set_texture_margin(side,24)
		box.set_content_margin(side,10 if side == SIDE_LEFT or side == SIDE_RIGHT else 7)
	styles[kind] = box
	return box

static func decorate(button: Button, kind: String = "dark"):
	# Keep button labels and icons directly over the game UI without text backplates.
	for state in ["normal","hover","pressed","disabled","focus"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	button.add_theme_color_override("font_color",Color("#fff5dd"))
	button.add_theme_color_override("font_hover_color",Color("#fff8e4"))
	button.add_theme_color_override("font_pressed_color",Color("#eac477"))
	button.add_theme_color_override("font_disabled_color",Color("#a0aaa3"))
	button.add_theme_constant_override("outline_size",2)
	button.add_theme_color_override("font_outline_color",Color("#071b15"))

static var icons: Dictionary = {}

static func icon(kind: String) -> Texture2D:
	if icons.has(kind):
		return icons[kind]
	var shapes = {
		"mic":'<rect x="17" y="5" width="14" height="25" rx="7"/><path d="M10 22v2a14 14 0 0 0 28 0v-2M24 38v6M15 44h18"/>',
		"mic_off":'<rect x="17" y="5" width="14" height="25" rx="7"/><path d="M10 22v2a14 14 0 0 0 28 0v-2M24 38v6M15 44h18"/><path stroke="#f08e82" stroke-width="5" d="M5 5l38 38"/>',
		"volume":'<path d="M5 17h9L26 7v34L14 31H5Z M32 16q10 8 0 16M38 9q18 15 0 30"/>',
		"volume_off":'<path d="M5 17h9L26 7v34L14 31H5Z"/><path stroke="#f08e82" d="M33 18l11 12m0-12L33 30"/>',
		"chat":'<path d="M5 7h38v27H19L8 43v-9H5Z M13 16h22M13 24h15"/>',
		"headphones":'<path d="M7 25V17a17 17 0 0 1 34 0v8M7 23h7v17H8c-3 0-5-3-5-6v-5c0-3 1-6 4-6ZM41 23h-7v17h6c3 0 5-3 5-6v-5c0-3-1-6-4-6Z"/>',
		"leave":'<path d="M26 7H8v34h18M18 24h25M33 14l10 10-10 10"/>',
		"send":'<path fill="#f3d37e" stroke="none" d="M3 19 45 4 35 44 22 31 16 40 14 26Z"/><path d="m14 26 31-22-23 27" stroke="#89622f" stroke-width="2"/>',
		"people":'<circle cx="18" cy="15" r="7"/><path d="M4 39v-7c0-6 6-10 14-10s14 4 14 10v7Z"/><path d="M33 9c9 0 9 13 0 13M34 25c7 0 11 5 11 10v4h-8"/>',
		"rooms":'<path d="M5 10h38v10H5zM5 28h38v10H5zM11 15h1m-1 18h1"/>',
		"crown":'<path d="m5 15 9 8 10-15 10 15 9-8-5 25H10Z M13 35h22"/>',
		"sparkles":'<path d="m24 4 3.5 12.5L40 20l-12.5 3.5L24 36l-3.5-12.5L8 20l12.5-3.5Z M39 32l1.5 5L45 38.5 40.5 40 39 45l-1.5-5-4.5-1.5 4.5-1.5Z"/>',
		"idcard":'<rect x="5" y="9" width="38" height="30" rx="4"/><circle cx="16" cy="20" r="5"/><path d="M8 33c1-5 4-7 8-7s7 2 8 7M28 18h10M28 24h10M28 30h7"/>'
	}
	var shape = str(shapes.get(kind,shapes["rooms"]))
	var svg = '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><g fill="none" stroke="#e9c66e" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round">'+shape+'</g></svg>'
	var image = Image.new()
	image.load_svg_from_string(svg)
	var texture = ImageTexture.create_from_image(image)
	icons[kind] = texture
	return texture

static func button_icon(button: Button, texture: Texture2D, width: int = 32):
	button.icon = IconArt.badge(texture)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width",width)
	button.add_theme_constant_override("h_separation",7)
