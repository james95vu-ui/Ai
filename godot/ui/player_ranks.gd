extends RefCounted

const ART = preload("res://assets/redesign/ui/rank-badges.webp")
const NAMES = [
	"Новичок", "Рабочий", "Строитель", "Мастер", "Инженер", "Архитектор",
	"Предприниматель", "Меценат", "Почётный гражданин", "Герой возрождения",
	"Легенда республики",
]
const THRESHOLDS = [
	0, 5000, 25000, 100000, 1000000, 2000000,
	10000000, 50000000, 100000000, 1000000000, 18000000000,
]
const COLORS = [
	Color("#bdc6d3"), Color("#efad83"), Color("#ffc059"), Color("#92e381"),
	Color("#5cecff"), Color("#77baff"), Color("#c59bff"), Color("#ff90cc"),
	Color("#a7dfff"), Color("#ff939d"), Color("#ffe475"),
]

static func index_for(total: int) -> int:
	for index in range(THRESHOLDS.size() - 1, 0, -1):
		if total >= THRESHOLDS[index]:
			return index
	return 0

static func texture(index: int) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = ART
	frame.region = Rect2((index % 4) * 192, floori(index / 4.0) * 192, 192, 192)
	frame.filter_clip = true
	return frame

static func badge(index: int, diameter: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture(index)
	icon.custom_minimum_size = Vector2(diameter, diameter)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon
