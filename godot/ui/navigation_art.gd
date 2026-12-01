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

const TAB_ICONS = [9, 8, 7, 18, 1, 10, 11]
static var textures: Dictionary = {}

static func icon(cell: int) -> AtlasTexture:
	if not textures.has(cell):
		var cropped := AtlasTexture.new()
		cropped.atlas = ICON_ATLAS
		cropped.filter_clip = true
		cropped.region = ATLAS_REGIONS[cell]
		textures[cell] = cropped
	return textures[cell]

static func panel() -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#042d1fec")
	frame.border_color = Color("#dfb95d")
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(65)
	frame.content_margin_left = 11
	frame.content_margin_right = 11
	return frame

static func selection() -> StyleBoxFlat:
	var ring := StyleBoxFlat.new()
	ring.bg_color = Color("#073623ec")
	ring.border_color = Color("#dfb95d")
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(65)
	return ring