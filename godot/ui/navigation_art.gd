extends RefCounted

static var panels: Dictionary = {}

static func panel(theme_index: int) -> StyleBoxTexture:
	if panels.has(theme_index):
		return panels[theme_index]
	var palette: Array = [
		["#174638", "#071c18", "#f2d38a", "#7d582a", "#fff0bd"],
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
    <radialGradient id="well">
      <stop stop-color="%s" stop-opacity="0.9"/><stop offset="1" stop-color="#020a0a" stop-opacity="0.96"/>
    </radialGradient>
  </defs>
  <path d="M27 15 Q27 5 41 5 H249 Q267 5 276 14 Q286 25 302 25 Q318 25 328 14 Q337 5 355 5 H563 Q577 5 577 19 V91 Q577 106 562 106 H42 Q27 106 27 91 Z" fill="#020907" opacity="0.8"/>
  <path d="M24 12 Q24 3 39 3 H248 Q267 3 278 13 Q288 23 302 23 Q316 23 326 13 Q337 3 356 3 H565 Q580 3 580 18 V90 Q580 109 562 109 H42 Q24 109 24 90 Z" fill="url(#base)" stroke="url(#metal)" stroke-width="2.5"/>
  <path d="M31 17 Q31 9 44 9 H246 Q265 9 275 18 Q286 29 302 29 Q318 29 329 18 Q339 9 358 9 H560 Q573 9 573 21 V88 Q573 101 560 101 H44 Q31 101 31 88 Z" fill="none" stroke="%s" stroke-opacity="0.34" stroke-width="1"/>
  <path d="M38 10 H230 M374 10 H566" stroke="%s" stroke-opacity="0.36" stroke-width="1.2" stroke-linecap="round"/>
  <path d="M92 25 V87 M177 25 V87 M258 30 V87 M346 30 V87 M427 25 V87 M512 25 V87" stroke="%s" stroke-opacity="0.22" stroke-width="1"/>
  <g fill="%s" fill-opacity="0.6">
    <path d="M92 49 l3 4 -3 4 -3-4z M177 49 l3 4 -3 4 -3-4z M258 51 l3 4 -3 4 -3-4z M346 51 l3 4 -3 4 -3-4z M427 49 l3 4 -3 4 -3-4z M512 49 l3 4 -3 4 -3-4z"/>
  </g>
  <ellipse cx="302" cy="49" rx="45" ry="43" fill="url(#well)" stroke="url(#metal)" stroke-width="2.5"/>
  <ellipse cx="302" cy="49" rx="39" ry="37" fill="none" stroke="%s" stroke-opacity="0.55" stroke-width="1.2"/>
  <path d="M274 38 Q302 26 330 38" fill="none" stroke="%s" stroke-opacity="0.78" stroke-width="2" stroke-linecap="round"/>
  <g fill="none" stroke="%s" stroke-opacity="0.54" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
    <path d="M38 75 q9 -12 18 0 q9 12 18 0 M39 83 q9 -12 18 0 q9 12 18 0"/>
    <path d="M532 75 q9 -12 18 0 q9 12 18 0 M532 83 q9 -12 18 0 q9 12 18 0"/>
    <path d="M50 20 l5 -5 5 5 -5 5z M544 20 l5 -5 5 5 -5 5z"/>
  </g>
</svg>
	""" % [colors[0], colors[1], colors[2], colors[3], colors[4], colors[1], colors[4], colors[2], colors[3], colors[2], colors[2], colors[4], colors[2]]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		push_error("Could not generate navigation panel art")
		return StyleBoxTexture.new()
	var box := StyleBoxTexture.new()
	box.texture = ImageTexture.create_from_image(image)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, 30 if side in [SIDE_LEFT, SIDE_RIGHT] else 24)
		box.set_content_margin(side, 22 if side in [SIDE_LEFT, SIDE_RIGHT] else 10)
	panels[theme_index] = box
	return box
