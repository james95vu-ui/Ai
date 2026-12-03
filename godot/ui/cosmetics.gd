extends RefCounted

const FRAME = preload("res://assets/ui/avatar_frame.webp")
const FRAME_SHADER = preload("res://ui/cosmetic_frame.gdshader")
const DEFAULTS = {"frame":"emerald","tap":"classic","name":"plain","chat":"chat_plain","chat_bg":"chat_bg_plain","world":"daylight"}
const GROUPS = {"frame":"Рамки","tap":"Эффекты","name":"Имя","world":"Город"}
const EFFECT_GROUPS = {"tap":"Нажатие","chat":"Текст чата","chat_bg":"Фон чата"}
const ITEMS = {
	"emerald":{"group":"frame","title":"Изумрудная рамка","detail":"Золото и изумрудная эмаль","price":0,"color":Color("#efd185")},
	"ruby":{"group":"frame","title":"Рубиновая корона","detail":"Рубины в резной золотой оправе","price":2500,"color":Color("#ff919a"),"texture":"res://assets/ui/cosmetic_frames/ruby_crown.webp","portrait_rect":[0.211,0.314,0.578,0.578]},
	"lunar_crescent":{"group":"frame","title":"Лунный серп","detail":"Серебро, полумесяц и холодное сияние","price":4500,"color":Color("#bdccff"),"texture":"res://assets/ui/cosmetic_frames/lunar_crescent.webp","portrait_rect":[0.174,0.225,0.643,0.643]},
	"tower_keeper":{"group":"frame","title":"Страж башен","detail":"Каменные башни и золотой орнамент","price":6500,"color":Color("#d3b98a"),"texture":"res://assets/ui/cosmetic_frames/tower_keeper.webp","portrait_rect":[0.178,0.178,0.645,0.645]},
	"aurora":{"group":"frame","title":"Кристаллы Авроры","detail":"Сияющие кристаллы в серебряной оправе","price":7500,"color":Color("#8be4ff"),"texture":"res://assets/ui/cosmetic_frames/aurora_crystal.webp","portrait_rect":[0.211,0.215,0.576,0.576]},
	"fire_vortex":{"group":"frame","title":"Огненный вихрь","detail":"Пылающее золото и рубиновые искры","price":9500,"color":Color("#ff974f"),"texture":"res://assets/ui/cosmetic_frames/fire_vortex.webp","portrait_rect":[0.213,0.215,0.553,0.553]},
	"classic":{"group":"tap","title":"Обычные искры","detail":"Золотые искры при нажатии","price":0,"color":Color("#ffd46e")},
	"city_awakening":{"group":"tap","title":"Город оживает","detail":"Башни света поднимаются при каждом касании","price":12000,"color":Color("#52eaff")},
	"restoration_fireworks":{"group":"tap","title":"Салют восстановления","detail":"Праздничный залп при критическом нажатии","price":10000,"color":Color("#ffd36a")},
	"comet":{"group":"tap","title":"Хвост кометы","detail":"Бирюзовое кольцо и расходящиеся искры","price":4000,"color":Color("#67f2ff")},
	"sunburst":{"group":"tap","title":"Золотой фейерверк","detail":"Яркие звёзды и тёплое кольцо","price":9500,"color":Color("#ffae5a")},
	"plain":{"group":"name","title":"Обычное имя","detail":"Стандартный цвет имени","price":0,"color":Color.WHITE},
	"gold_name":{"group":"name","title":"Золотое имя","detail":"Золотой цвет имени в профиле и на тапалке","price":3500,"color":Color("#ffd46e")},
	"pearl_name":{"group":"name","title":"Лунное имя","detail":"Сиреневое свечение имени в профиле и на тапалке","price":7000,"color":Color("#d8bdff")},
	"chat_plain":{"group":"chat","title":"Изумруд","detail":"Обычный текст сообщения","price":0},
	"chat_gold":{"group":"chat","title":"Золотая нить","detail":"Золотой текст и бегущий блик","price":2500,"color":Color("#f0be60"),"ink":Color("#ffe2a5"),"surface":Color("#263122")},
	"chat_ice":{"group":"chat","title":"Северный лёд","detail":"Голубой текст и мерцающая волна","price":4500,"color":Color("#66e1f0"),"ink":Color("#d3f9ff"),"surface":Color("#133441")},
	"chat_tower":{"group":"chat","title":"Каменная печать","detail":"Светлый текст на графите и золотая метка","price":6500,"color":Color("#c5956c"),"ink":Color("#f5e5d4"),"surface":Color("#333133")},
	"chat_fire":{"group":"chat","title":"Огненный след","detail":"Янтарный текст и искры по краю","price":9000,"color":Color("#ff974f"),"ink":Color("#ffcea7"),"surface":Color("#3b251c")},
	"chat_bg_plain":{"group":"chat_bg","title":"Изумрудная беседа","detail":"Бесплатный спокойный фон","price":0,"color":Color("#6e9b7f")},
	"chat_bg_sunset":{"group":"chat_bg","title":"Башни на закате","detail":"Каменная кладка и горы в золотом свете","price":2500,"texture":"res://assets/chat_backgrounds/sunset.webp","color":Color("#d89b65")},
	"chat_bg_iron":{"group":"chat_bg","title":"Железная крепость","detail":"Тёмный металл и суровые башни","price":3500,"texture":"res://assets/chat_backgrounds/iron.webp","color":Color("#a8a9a8")},
	"chat_bg_moon":{"group":"chat_bg","title":"Лунный перевал","detail":"Ночная долина и сторожевая башня","price":4500,"texture":"res://assets/chat_backgrounds/moon.webp","color":Color("#8fc9f4")},
	"chat_bg_citadel":{"group":"chat_bg","title":"Горная цитадель","detail":"Крепость над долиной в огнях заката","price":5500,"texture":"res://assets/chat_backgrounds/citadel.webp","color":Color("#e6ad77")},
	"chat_bg_bridge":{"group":"chat_bg","title":"Каменный мост","detail":"Скалы и старинный арочный мост","price":6500,"texture":"res://assets/chat_backgrounds/bridge.webp","color":Color("#a8c5d4")},
	"chat_bg_autumn":{"group":"chat_bg","title":"Осенняя стена","detail":"Золотая листва и башни в горах","price":7500,"texture":"res://assets/chat_backgrounds/autumn.webp","color":Color("#d39c63")},
	"chat_bg_snow":{"group":"chat_bg","title":"Снежный дозор","detail":"Заснеженные вершины и тёплый маяк","price":8500,"texture":"res://assets/chat_backgrounds/snow.webp","color":Color("#b8dcff")},
	"chat_bg_gate":{"group":"chat_bg","title":"Страж горных ворот","detail":"Тёмный замок у входа в ущелье","price":9500,"texture":"res://assets/chat_backgrounds/gate.webp","color":Color("#a7b8c5")},
	"chat_bg_highlands":{"group":"chat_bg","title":"Зелёные высоты","detail":"Башенный город среди летних гор","price":10500,"texture":"res://assets/chat_backgrounds/highlands.webp","color":Color("#96c681")},
	"chat_bg_firelight":{"group":"chat_bg","title":"Ночной костёр","detail":"Северное сияние и свет горного огня","price":12000,"texture":"res://assets/chat_backgrounds/firelight.webp","color":Color("#8fd9d2")},
	"daylight":{"group":"world","title":"Классический город","detail":"Исходное оформление тапалки","price":0,"color":Color.WHITE},
	"night_grozny":{"group":"world","title":"Ночной Грозный","detail":"Городские огни в холодном бирюзовом сиянии","price":8500,"texture":"res://assets/redesign/city_panoramas/grozny.webp","tint":Color("#91b6da"),"shade":Color("#071426b5"),"glow":Color("#29dfff")},
	"dawn_argun":{"group":"world","title":"Рассвет над Аргуном","detail":"Тёплый свет над городом и горами","price":9500,"texture":"res://assets/redesign/city_panoramas/argun.webp","tint":Color("#ffd2a1"),"shade":Color("#281a347c"),"glow":Color("#ffbf7a")},
}

static func portrait(picture: TextureRect, diameter: float, frame_id: String, animate: bool) -> Control:
	var holder = Control.new()
	holder.custom_minimum_size = Vector2(diameter,diameter)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(picture)
	picture.custom_minimum_size = Vector2.ZERO
	var frame_item: Dictionary = ITEMS.get(frame_id,{})
	var portrait_rect: Array = frame_item.get("portrait_rect",[0.16,0.143,0.68,0.68])
	picture.anchor_left = portrait_rect[0]
	picture.anchor_top = portrait_rect[1]
	picture.anchor_right = portrait_rect[0]+portrait_rect[2]
	picture.anchor_bottom = portrait_rect[1]+portrait_rect[3]
	picture.offset_left = 0
	picture.offset_top = 0
	picture.offset_right = 0
	picture.offset_bottom = 0
	var frame = TextureRect.new()
	frame.texture = load(frame_item.texture) if frame_item.has("texture") else FRAME
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame_inset := diameter * 0.035
	frame.offset_left = frame_inset
	frame.offset_top = frame_inset
	frame.offset_right = -frame_inset
	frame.offset_bottom = -frame_inset
	if frame_id != DEFAULTS.frame and not frame_item.has("texture"):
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
