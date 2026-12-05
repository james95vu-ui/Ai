extends RefCounted

const FRAME = preload("res://assets/ui/avatar_frame.webp")
const FRAME_SHADER = preload("res://ui/cosmetic_frame.gdshader")
const DEFAULTS = {"frame":"emerald","tap":"classic","name":"plain","chat":"chat_plain","chat_bg":"chat_bg_plain","world":"daylight"}
const GROUPS = {"frame":"Рамки","world":"Фоны","tap":"Медальоны","chat":"Эффекты текста","name":"Цвет текста"}
const EFFECT_GROUPS = {}
const ITEMS = {
	"emerald":{"group":"frame","title":"Изумрудная рамка","detail":"Листья, нефрит и золотые прожилки","price":0,"color":Color("#efd185"),"texture":"res://assets/ui/cosmetic_frames/emerald_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"ruby":{"group":"frame","title":"Рубиновая корона","detail":"Гранёные рубины в тёмной оправе","price":199,"color":Color("#ff919a"),"texture":"res://assets/ui/cosmetic_frames/ruby_crystal_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"lunar_crescent":{"group":"frame","title":"Ледяной кристалл","detail":"Сапфир, иней и холодное сияние","price":149,"color":Color("#bdccff"),"texture":"res://assets/ui/cosmetic_frames/ice_crystal_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"tower_keeper":{"group":"frame","title":"Золотой лавр","detail":"Церемониальная корона восстановления","price":99,"color":Color("#d3b98a"),"texture":"res://assets/ui/cosmetic_frames/gold_laurel_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"aurora":{"group":"frame","title":"Призма Авроры","detail":"Неоновые кристаллы и фиолетовые искры","price":399,"color":Color("#8be4ff"),"texture":"res://assets/ui/cosmetic_frames/neon_prism_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"fire_vortex":{"group":"frame","title":"Огненный вихрь","detail":"Пламя, рубины и жаркий свет","price":799,"color":Color("#ff974f"),"texture":"res://assets/ui/cosmetic_frames/fire_vortex_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"silver_crystal":{"group":"frame","title":"Серебряный кристалл","detail":"Ледяные грани и серебряное сияние","price":0,"color":Color("#d9f6ff"),"texture":"res://assets/ui/cosmetic_frames/silver_crystal_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"iron_chain":{"group":"frame","title":"Цепи крепости","detail":"Чёрное железо и изумрудная печать","price":79,"color":Color("#a6c8c0"),"texture":"res://assets/ui/cosmetic_frames/iron_chain_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"blossom":{"group":"frame","title":"Цветущая долина","detail":"Вишнёвый цвет и розовые искры","price":49,"color":Color("#ff9fcf"),"texture":"res://assets/ui/cosmetic_frames/blossom_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"dragon_crystal":{"group":"frame","title":"Драконий кристалл","detail":"Синие драконы и сапфиры","price":699,"color":Color("#83e3ff"),"texture":"res://assets/ui/cosmetic_frames/dragon_crystal_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"royal_jewel":{"group":"frame","title":"Королевский герб","detail":"Золото, лазурь и большой сапфир","price":999,"color":Color("#f5d875"),"texture":"res://assets/ui/cosmetic_frames/royal_jewel_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"amethyst":{"group":"frame","title":"Аметистовая корона","detail":"Фиолетовые кристаллы и золотая корона","price":249,"color":Color("#d69cff"),"texture":"res://assets/ui/cosmetic_frames/amethyst_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"flame":{"group":"frame","title":"Огненная грань","detail":"Пламя, рубины и жаркий свет","price":299,"color":Color("#ffad5c"),"texture":"res://assets/ui/cosmetic_frames/flame_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"lightning":{"group":"frame","title":"Громовая рамка","detail":"Электрические разряды сапфирового неба","price":349,"color":Color("#76eaff"),"texture":"res://assets/ui/cosmetic_frames/lightning_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"thorn":{"group":"frame","title":"Алый шип","detail":"Багряные ветви и рубиновые иглы","price":599,"color":Color("#ff7b76"),"texture":"res://assets/ui/cosmetic_frames/thorn_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"star_laurel":{"group":"frame","title":"Звёздный лавр","detail":"Золотые листья и сияние победы","price":499,"color":Color("#ffe18a"),"texture":"res://assets/ui/cosmetic_frames/star_laurel_generated_v2.png","portrait_rect":[0.18,0.18,0.64,0.64]},
	"classic":{"group":"tap","title":"Золотой волк","detail":"Золотой профиль волка и тёплое сияние ободка.","price":0,"color":Color("#ffd36a"),"texture":"res://assets/ui/medallions/gold_wolf_v3.webp","preview_texture":"res://assets/ui/medallions/gold_wolf_thumb_v3.webp"},
	"mountain_peak":{"group":"tap","title":"Снежные вершины","detail":"Белоснежные пики над зелёной горной долиной.","price":199,"color":Color("#9edbff"),"texture":"res://assets/ui/medallions/mountain_peak_v3.webp","preview_texture":"res://assets/ui/medallions/mountain_peak_thumb_v3.webp"},
	"tower_emerald":{"group":"tap","title":"Башня над долиной","detail":"Каменная башня на фоне Кавказских гор.","price":49,"color":Color("#e8c66c"),"texture":"res://assets/ui/medallions/stone_tower_v3.webp","preview_texture":"res://assets/ui/medallions/stone_tower_thumb_v3.webp"},
	"wolf_emerald":{"group":"tap","title":"Серебряный волк","detail":"Серебряный волк в кольце фиолетовых искр.","price":149,"color":Color("#c79aff"),"texture":"res://assets/ui/medallions/silver_wolf_v3.webp","preview_texture":"res://assets/ui/medallions/silver_wolf_thumb_v3.webp"},
	"city_awakening":{"group":"tap","title":"Ночной город","detail":"Неоновые башни и синие огни ночного города.","price":299,"color":Color("#74d6ff"),"texture":"res://assets/ui/medallions/neon_city_v3.webp","preview_texture":"res://assets/ui/medallions/neon_city_thumb_v3.webp"},
	"restoration_fireworks":{"group":"tap","title":"Клинки хранителя","detail":"Серебряные клинки на чеканном золотом щите.","price":249,"color":Color("#ffd36a"),"texture":"res://assets/ui/medallions/crossed_swords_v3.webp","preview_texture":"res://assets/ui/medallions/crossed_swords_thumb_v3.webp"},
	"eagle_guardian":{"group":"tap","title":"Горный орёл","detail":"Белый орёл с золотым клювом и острым взглядом.","price":299,"color":Color("#dbe9ff"),"texture":"res://assets/ui/medallions/silver_eagle_v3.webp","preview_texture":"res://assets/ui/medallions/silver_eagle_thumb_v3.webp"},
	"golden_crescent":{"group":"tap","title":"Золотой полумесяц","detail":"Золотой полумесяц среди звёзд ночного неба.","price":399,"color":Color("#ffe18a"),"texture":"res://assets/ui/medallions/golden_crescent_v3.webp","preview_texture":"res://assets/ui/medallions/golden_crescent_thumb_v3.webp"},
	"phoenix_gold":{"group":"tap","title":"Феникс восстановления","detail":"Огненная птица с золотыми крыльями и хвостом.","price":79,"color":Color("#ffbf43"),"texture":"res://assets/ui/medallions/phoenix_v3.webp","preview_texture":"res://assets/ui/medallions/phoenix_thumb_v3.webp"},
	"sunburst":{"group":"tap","title":"Золотой лев","detail":"Золотой лев с лучистой огненной гривой.","price":199,"color":Color("#ffa63d"),"texture":"res://assets/ui/medallions/lion_v3.webp","preview_texture":"res://assets/ui/medallions/lion_thumb_v3.webp"},
	"lightning_crystal":{"group":"tap","title":"Грозовая сфера","detail":"Синие молнии пересекают тёмную грозовую сферу.","price":149,"color":Color("#6ee7ff"),"texture":"res://assets/ui/medallions/lightning_v3.webp","preview_texture":"res://assets/ui/medallions/lightning_thumb_v3.webp"},
	"comet":{"group":"tap","title":"Синий вихрь","detail":"Светящиеся спирали холодного синего вихря.","price":99,"color":Color("#8acaff"),"texture":"res://assets/ui/medallions/tornado_v3.webp","preview_texture":"res://assets/ui/medallions/tornado_thumb_v3.webp"},
	"frost_star":{"group":"tap","title":"Снежная звезда","detail":"Шесть ледяных лучей в сияющем голубом кольце.","price":299,"color":Color("#a6efff"),"texture":"res://assets/ui/medallions/snowflake_v3.webp","preview_texture":"res://assets/ui/medallions/snowflake_thumb_v3.webp"},
	"laurel_wreath":{"group":"tap","title":"Изумрудный лавр","detail":"Венок свежих зелёных листьев с золотыми бликами.","price":299,"color":Color("#91e75a"),"texture":"res://assets/ui/medallions/laurel_v3.webp","preview_texture":"res://assets/ui/medallions/laurel_thumb_v3.webp"},
	"eternal_flame":{"group":"tap","title":"Вечное пламя","detail":"Яркое золотое пламя на тёмном фоне.","price":299,"color":Color("#ff9e38"),"texture":"res://assets/ui/medallions/flame_v3.webp","preview_texture":"res://assets/ui/medallions/flame_thumb_v3.webp"},
	"amethyst_cluster":{"group":"tap","title":"Аметистовая друза","detail":"Сапфировые и фиолетовые грани горных кристаллов.","price":399,"color":Color("#be94ff"),"texture":"res://assets/ui/medallions/crystals_v3.webp","preview_texture":"res://assets/ui/medallions/crystals_thumb_v3.webp"},
	"chechen_flag":{"group":"tap","title":"Родной край","detail":"Зелёный, белый и красный шёлк с золотым орнаментом.","price":199,"color":Color("#6fe592"),"texture":"res://assets/ui/medallions/flag_v3.webp","preview_texture":"res://assets/ui/medallions/flag_thumb_v3.webp"},
	"moon_mountain":{"group":"tap","title":"Лунный перевал","detail":"Серебряная луна над тихими снежными горами.","price":99,"color":Color("#9cc7ff"),"texture":"res://assets/ui/medallions/moon_mountains_v3.webp","preview_texture":"res://assets/ui/medallions/moon_mountains_thumb_v3.webp"},
	"sakura_branch":{"group":"tap","title":"Цветущая сакура","detail":"Розовые цветы и нежные лепестки на тёмной ветви.","price":499,"color":Color("#ff9bd0"),"texture":"res://assets/ui/medallions/sakura_v3.webp","preview_texture":"res://assets/ui/medallions/sakura_thumb_v3.webp"},
	"golden_compass":{"group":"tap","title":"Компас странника","detail":"Восемь золотых лучей старинной розы ветров.","price":699,"color":Color("#ffe2a3"),"texture":"res://assets/ui/medallions/compass_v3.webp","preview_texture":"res://assets/ui/medallions/compass_thumb_v3.webp"},
	"plain":{"group":"name","title":"Обычное имя","detail":"Стандартный цвет имени","price":0,"color":Color.WHITE},
	"gold_name":{"group":"name","title":"Золотое имя","detail":"Золотой цвет имени в профиле и на тапалке","price":39,"color":Color("#ffd46e")},
	"pearl_name":{"group":"name","title":"Лунное имя","detail":"Сиреневое свечение имени в профиле и на тапалке","price":39,"color":Color("#d8bdff")},
	"crimson_name":{"group":"name","title":"Алый текст","detail":"Насыщенный красный цвет имени","price":19,"color":Color("#ff6b76")},
	"coral_name":{"group":"name","title":"Коралловый текст","detail":"Тёплый коралловый оттенок имени","price":19,"color":Color("#ff9970")},
	"amber_name":{"group":"name","title":"Янтарный текст","detail":"Золотистый оттенок имени","price":19,"color":Color("#ffca62")},
	"mint_name":{"group":"name","title":"Мятный текст","detail":"Свежее зелёное свечение имени","price":19,"color":Color("#6df0ab")},
	"emerald_name":{"group":"name","title":"Изумрудный текст","detail":"Глубокий зелёный цвет имени","price":19,"color":Color("#74dc7b")},
	"teal_name":{"group":"name","title":"Бирюзовый текст","detail":"Бирюзовый акцент имени","price":29,"color":Color("#5fe0d3")},
	"cyan_name":{"group":"name","title":"Циановый текст","detail":"Яркий холодный цвет имени","price":29,"color":Color("#57d9ff")},
	"sky_name":{"group":"name","title":"Небесный текст","detail":"Мягкий голубой цвет имени","price":29,"color":Color("#83b9ff")},
	"blue_name":{"group":"name","title":"Сапфировый текст","detail":"Насыщенный синий цвет имени","price":29,"color":Color("#6d8dff")},
	"violet_name":{"group":"name","title":"Фиолетовый текст","detail":"Глубокий фиолетовый цвет имени","price":29,"color":Color("#a981ff")},
	"magenta_name":{"group":"name","title":"Маджентовый текст","detail":"Неоновый пурпурный цвет имени","price":29,"color":Color("#ee83ff")},
	"pink_name":{"group":"name","title":"Розовый текст","detail":"Мягкое розовое свечение имени","price":29,"color":Color("#ff8fc8")},
	"platinum_name":{"group":"name","title":"Платиновый текст","detail":"Серебристый цвет имени","price":49,"color":Color("#f0f3ff")},
	"chat_plain":{"group":"chat","title":"Изумруд","detail":"Обычный текст сообщения","price":0},
	"chat_gold":{"group":"chat","title":"Золотая молния","detail":"Золотые разряды и тонкий светящийся след.","price":49,"color":Color("#ffca50"),"ink":Color("#ffecc2"),"surface":Color("#092119"),"texture":"res://assets/ui/chat_effects/gold_lightning_v4.webp"},
	"chat_tower":{"group":"chat","title":"Аметистовая молния","detail":"Фиолетовые молнии и аметистовое сияние.","price":99,"color":Color("#cf8cff"),"ink":Color("#eed7ff"),"surface":Color("#092119"),"texture":"res://assets/ui/chat_effects/violet_lightning_v4.webp"},
	"chat_ice":{"group":"chat","title":"Северный лёд","detail":"Ледяные осколки и холодные голубые искры.","price":79,"color":Color("#8beaff"),"ink":Color("#d6f8ff"),"surface":Color("#092119"),"texture":"res://assets/ui/chat_effects/ice_shards_v4.webp"},
	"chat_leaves":{"group":"chat","title":"Зелёный лавр","detail":"Зелёные листья и мягкий свет лаврового венка.","price":99,"color":Color("#b5ef50"),"ink":Color("#e5f9c2"),"surface":Color("#092119"),"texture":"res://assets/ui/chat_effects/laurel_leaves_v4.webp"},
	"chat_fire":{"group":"chat","title":"Алая молния","detail":"Алые молнии и багряный след вокруг текста.","price":149,"color":Color("#ff6c70"),"ink":Color("#ffcccd"),"surface":Color("#092119"),"texture":"res://assets/ui/chat_effects/red_lightning_v4.webp"},
	"chat_stars":{"group":"chat","title":"Звёздная россыпь","detail":"Золотые звёзды и мерцающая россыпь искр.","price":149,"color":Color("#ffdc75"),"ink":Color("#fff3cf"),"surface":Color("#092119"),"texture":"res://assets/ui/chat_effects/gold_sparkles_v4.webp"},
	"chat_equalizer":{"group":"chat","title":"Ритм города","detail":"Радужные полосы музыкальной волны.","price":199,"color":Color("#ff92d6"),"ink":Color("#ffd9f1"),"surface":Color("#092119"),"texture":"res://assets/ui/chat_effects/equalizer_v4.webp"},
	"chat_hearts":{"group":"chat","title":"Розовые сердца","detail":"Розовые сердца и нежное сияние.","price":199,"color":Color("#ffa2d8"),"ink":Color("#ffdef1"),"surface":Color("#092119"),"texture":"res://assets/ui/chat_effects/hearts_v4.webp"},
	"chat_wings":{"group":"chat","title":"Золотые крылья","detail":"Золотые перья и маленькая корона.","price":249,"color":Color("#ffda78"),"ink":Color("#fff2d0"),"surface":Color("#092119"),"texture":"res://assets/ui/chat_effects/gold_wings_v4.webp"},
	"chat_crown":{"group":"chat","title":"Аметистовая корона","detail":"Фиолетовые перья и аметистовая корона.","price":299,"color":Color("#d1a0ff"),"ink":Color("#efdeff"),"surface":Color("#092119"),"texture":"res://assets/ui/chat_effects/violet_crown_v4.webp"},
	"chat_water":{"group":"chat","title":"Лунная волна","detail":"Голубые брызги и сияющая водяная дуга.","price":249,"color":Color("#82e5ff"),"ink":Color("#d3f6ff"),"surface":Color("#092119"),"texture":"res://assets/ui/chat_effects/water_swirl_v4.webp"},
	"chat_rose":{"group":"chat","title":"Алая роза","detail":"Красная роза и тонкая ветвь с лепестками.","price":349,"color":Color("#ff777e"),"ink":Color("#ffcfd2"),"surface":Color("#092119"),"texture":"res://assets/ui/chat_effects/red_rose_v4.webp"},
	"chat_bg_plain":{"group":"chat_bg","title":"Изумрудная беседа","detail":"Бесплатный спокойный фон","price":0,"color":Color("#6e9b7f")},
	"chat_bg_sunset":{"group":"chat_bg","title":"Башни на закате","detail":"Каменная кладка и горы в золотом свете","price":29,"texture":"res://assets/chat_backgrounds/sunset.webp","color":Color("#d89b65")},
	"chat_bg_iron":{"group":"chat_bg","title":"Железная крепость","detail":"Тёмный металл и суровые башни","price":39,"texture":"res://assets/chat_backgrounds/iron.webp","color":Color("#a8a9a8")},
	"chat_bg_moon":{"group":"chat_bg","title":"Лунный перевал","detail":"Ночная долина и сторожевая башня","price":49,"texture":"res://assets/chat_backgrounds/moon.webp","color":Color("#8fc9f4")},
	"chat_bg_citadel":{"group":"chat_bg","title":"Горная цитадель","detail":"Крепость над долиной в огнях заката","price":59,"texture":"res://assets/chat_backgrounds/citadel.webp","color":Color("#e6ad77")},
	"chat_bg_bridge":{"group":"chat_bg","title":"Каменный мост","detail":"Скалы и старинный арочный мост","price":69,"texture":"res://assets/chat_backgrounds/bridge.webp","color":Color("#a8c5d4")},
	"chat_bg_autumn":{"group":"chat_bg","title":"Осенняя стена","detail":"Золотая листва и башни в горах","price":79,"texture":"res://assets/chat_backgrounds/autumn.webp","color":Color("#d39c63")},
	"chat_bg_snow":{"group":"chat_bg","title":"Снежный дозор","detail":"Заснеженные вершины и тёплый маяк","price":89,"texture":"res://assets/chat_backgrounds/snow.webp","color":Color("#b8dcff")},
	"chat_bg_gate":{"group":"chat_bg","title":"Страж горных ворот","detail":"Тёмный замок у входа в ущелье","price":99,"texture":"res://assets/chat_backgrounds/gate.webp","color":Color("#a7b8c5")},
	"chat_bg_highlands":{"group":"chat_bg","title":"Зелёные высоты","detail":"Башенный город среди летних гор","price":119,"texture":"res://assets/chat_backgrounds/highlands.webp","color":Color("#96c681")},
	"chat_bg_firelight":{"group":"chat_bg","title":"Ночной костёр","detail":"Северное сияние и свет горного огня","price":149,"texture":"res://assets/chat_backgrounds/firelight.webp","color":Color("#8fd9d2")},
	"daylight":{"group":"world","title":"Классический город","detail":"Исходное оформление тапалки","price":0,"color":Color.WHITE},
	"night_grozny":{"group":"world","title":"Ночной Грозный","detail":"Небоскрёбы, огни набережной и отражения в реке. Вертикальный фон тапалки.","price":1000000,"currency":"coins","texture":"res://assets/tapper_backgrounds/city_v1.webp","preview_texture":"res://assets/tapper_backgrounds/city_thumb_v1.webp","shade":Color("#06112255")},
	"dawn_argun":{"group":"world","title":"Башня на закате","detail":"Каменная башня над долиной в золотом свете. Вертикальный фон тапалки.","price":850000,"currency":"coins","texture":"res://assets/tapper_backgrounds/tower_v1.webp","preview_texture":"res://assets/tapper_backgrounds/tower_thumb_v1.webp","shade":Color("#10182066")},
	"world_night_mosque":{"group":"world","title":"Мечеть под луной","detail":"Золотые минареты, звёздное небо и тихая вода. Вертикальный фон тапалки.","price":299,"texture":"res://assets/tapper_backgrounds/mosque_v1.webp","preview_texture":"res://assets/tapper_backgrounds/mosque_thumb_v1.webp","shade":Color("#06112255")},
	"world_alpine_valley":{"group":"world","title":"Изумрудная долина","detail":"Горная река, зелёные склоны и снежные вершины. Вертикальный фон тапалки.","price":700000,"currency":"coins","texture":"res://assets/tapper_backgrounds/valley_v1.webp","preview_texture":"res://assets/tapper_backgrounds/valley_thumb_v1.webp","shade":Color("#071b2266")},
	"world_waterfall":{"group":"world","title":"Лесной водопад","detail":"Бирюзовая вода и солнечные лучи в горном лесу. Вертикальный фон тапалки.","price":399,"texture":"res://assets/tapper_backgrounds/waterfall_v1.webp","preview_texture":"res://assets/tapper_backgrounds/waterfall_thumb_v1.webp","shade":Color("#071b2266")},
}

static func medallion_texture(id: String, thumbnail: bool = false) -> Texture2D:
	var item: Dictionary = ITEMS.get(id,ITEMS.classic)
	if item.get("group","") != "tap":
		item = ITEMS.classic
	return load(item.preview_texture if thumbnail else item.texture)

static func background_texture(id: String, thumbnail: bool = false) -> Texture2D:
	var fallback := "res://assets/redesign/ui/tapper-background.webp"
	var item: Dictionary = ITEMS.get(id,{})
	if item.get("group","") != "world":
		return load(fallback)
	var path: String = item.get("preview_texture",item.get("texture",fallback)) if thumbnail else item.get("texture",fallback)
	return load(path)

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
