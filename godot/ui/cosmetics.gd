extends RefCounted

const FRAME = preload("res://assets/ui/avatar_frame.webp")
const FRAME_SHADER = preload("res://ui/cosmetic_frame.gdshader")
const DEFAULTS = {"frame":"emerald","tap":"classic","name":"plain"}
const GROUPS = {"frame":"Рамки","tap":"Эффекты","name":"Имя"}
const ITEMS = {
	"emerald":{"group":"frame","title":"Изумрудная рамка","detail":"Золото и изумрудная эмаль","price":0,"color":Color("#efd185")},
	"ruby":{"group":"frame","title":"Рубиновое сияние","detail":"Тёплый свет и бегущий блик","price":2500,"color":Color("#ff919a")},
	"aurora":{"group":"frame","title":"Северное сияние","detail":"Холодное мерцание и световой перелив","price":7500,"color":Color("#8be4ff")},
	"classic":{"group":"tap","title":"Обычные искры","detail":"Золотые искры при нажатии","price":0,"color":Color("#ffd46e")},
	"comet":{"group":"tap","title":"Хвост кометы","detail":"Бирюзовое кольцо и расходящиеся искры","price":4000,"color":Color("#67f2ff")},
	"sunburst":{"group":"tap","title":"Золотой фейерверк","detail":"Яркие звёзды и тёплое кольцо","price":9500,"color":Color("#ffae5a")},
	"plain":{"group":"name","title":"Обычное имя","detail":"Стандартный цвет имени","price":0,"color":Color.WHITE},
	"gold_name":{"group":"name","title":"Золотое имя","detail":"Золотой цвет имени в профиле и на тапалке","price":3500,"color":Color("#ffd46e")},
	"pearl_name":{"group":"name","title":"Лунное имя","detail":"Сиреневое свечение имени в профиле и на тапалке","price":7000,"color":Color("#d8bdff")},
}

static func portrait(picture: TextureRect, diameter: float, frame_id: String, animate: bool) -> Control:
	var holder = Control.new()
	holder.custom_minimum_size = Vector2(diameter,diameter)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(picture)
	picture.custom_minimum_size = Vector2.ZERO
	picture.anchor_left = 0.16
	picture.anchor_top = 0.143
	picture.anchor_right = 0.84
	picture.anchor_bottom = 0.823
	picture.offset_left = 0
	picture.offset_top = 0
	picture.offset_right = 0
	picture.offset_bottom = 0
	var frame = TextureRect.new()
	frame.texture = FRAME
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if frame_id != DEFAULTS.frame:
		var material = ShaderMaterial.new()
		material.shader = FRAME_SHADER
		material.set_shader_parameter("tint",ITEMS[frame_id].color)
		material.set_shader_parameter("tint_strength",0.84)
		material.set_shader_parameter("animated",animate)
		frame.material = material
	return holder

static func style_name(control: Label, id: String):
	if id != DEFAULTS.name:
		control.add_theme_color_override("font_color",ITEMS[id].color)
		control.add_theme_color_override("font_shadow_color",ITEMS[id].color.darkened(0.6))
		control.add_theme_constant_override("shadow_offset_y",2)
	else:
		control.remove_theme_color_override("font_color")
		control.remove_theme_color_override("font_shadow_color")
		control.remove_theme_constant_override("shadow_offset_y")
