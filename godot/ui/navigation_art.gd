extends RefCounted

static var panels: Dictionary = {}

static func panel(theme_index: int) -> StyleBoxTexture:
	if panels.has(theme_index):
		return panels[theme_index]
	var palette: Array = [
		["#0c3625", "#041d15", "#f2d38a", "#82571e", "#fff0bd"],
		["#29466c", "#091a30", "#b8dcff", "#5476a6", "#e2f1ff"],
		["#563a30", "#211411", "#f1bd98", "#936141", "#ffe1c1"]
	]
	var colors: Array = palette[clampi(theme_index, 0, palette.size() - 1)]
	var svg = """
<svg xmlns="http://www.w3.org/2000/svg" width="604" height="112" viewBox="0 0 604 112">
  <defs>
    <linearGradient id="base" x1="0" y1="0" x2="0" y2="1">
      <stop stop-color="%s"/><stop offset="0.52" stop-color="%s"/><stop offset="1" stop-color="#030d0c"/>
    </linearGradient>
    <linearGradient id="metal" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="%s"/><stop offset="0.5" stop-color="%s"/><stop offset="1" stop-color="%s"/>
    </linearGradient>
  </defs>
  <rect x="2" y="2" width="600" height="108" rx="54" fill="url(#base)" stroke="url(#metal)" stroke-width="3"/>
</svg>
	""" % [colors[0], colors[1], colors[2], colors[3], colors[4]]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		push_error("Could not generate navigation panel art")
		return StyleBoxTexture.new()
	var box := StyleBoxTexture.new()
	box.texture = ImageTexture.create_from_image(image)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, 56 if side in [SIDE_LEFT, SIDE_RIGHT] else 55)
		box.set_content_margin(side, 22 if side in [SIDE_LEFT, SIDE_RIGHT] else 10)
	panels[theme_index] = box
	return box
