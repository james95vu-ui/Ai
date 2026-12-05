extends RefCounted

const ICON_ATLAS = preload("res://assets/ui/tap_gold_icons.png")
const ATLAS_REGIONS = [
	Rect2(34, 42, 205, 211), Rect2(286, 57, 222, 196), Rect2(542, 47, 200, 205),
	Rect2(825, 31, 142, 222), Rect2(1041, 31, 216, 222), Rect2(1315, 42, 191, 211),
	Rect2(37, 311, 191, 196), Rect2(300, 295, 174, 214), Rect2(526, 308, 232, 192),
	Rect2(784, 304, 211, 198), Rect2(1049, 308, 201, 196), Rect2(1316, 317, 182, 175),
	Rect2(44, 552, 176, 196), Rect2(279, 556, 212, 196), Rect2(553, 552, 169, 200),
	Rect2(821, 552, 136, 200), Rect2(1042, 566, 214, 171), Rect2(1298, 564, 204, 171),
	Rect2(16, 789, 237, 207), Rect2(268, 825, 237, 161), Rect2(524, 830, 232, 156),
	Rect2(788, 805, 198, 199), Rect2(1034, 825, 235, 159), Rect2(1322, 816, 169, 164),
]

static var textures: Dictionary = {}

static func icon(cell: int) -> AtlasTexture:
	if not textures.has(cell):
		var cropped := AtlasTexture.new()
		cropped.atlas = ICON_ATLAS
		cropped.filter_clip = true
		cropped.region = ATLAS_REGIONS[cell]
		textures[cell] = cropped
	return textures[cell]

static func panel(tapper: bool = false) -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#171923") if tapper else Color("#111f32")
	frame.border_color = Color("#393b47") if tapper else Color("#37607c")
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(26)
	frame.set_content_margin_all(10.0)
	return frame

static func bottom_bar() -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#171717cc")
	frame.border_color = Color("#dedede55")
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(26)
	frame.set_content_margin_all(10.0)
	return frame

static func selection(tapper: bool = false) -> StyleBoxFlat:
	var ring := StyleBoxFlat.new()
	ring.bg_color = Color("#30251b") if tapper else Color("#13354c")
	ring.border_color = Color("#edbe48") if tapper else Color("#3edcf8")
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(24)
	ring.shadow_color = Color("#ffc84c65") if tapper else Color("#22d5fb50")
	ring.shadow_size = 12
	return ring
