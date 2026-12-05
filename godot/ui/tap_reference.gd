extends Control

const NavigationArt = preload("res://ui/navigation_art.gd")
const ICON_CELLS = [0, 1, 2, 3, 3, 4, 5, 6, 7, 19, 9, 8, 7, 1, 10, 11, 6, 7, 12, 16, 17, 13, 14, 3]
const SPARKS = preload("res://ui/tap_sparks.gd")
const Cosmetics = preload("res://ui/cosmetics.gd")
const PlayerRanks = preload("res://ui/player_ranks.gd")
const Characters = preload("res://ui/character_avatars.gd")
const ART_SIZE = Vector2(853, 1188)
const TAP_RECT = Rect2(238,533,377,377)
const MEDALLION_SCALE := 1.1
const TAP_UPGRADE_RECT := Rect2(95,909,307,55)
const IVORY = Color("#f5f4fa")
const VIOLET = Color("#a178f5")
const MUTED = Color("#bfc1cc")
const UI_ICONS = "res://assets/redesign/icons/"
const GOLD = Color("#ffda72")

var game
var artwork: Control
var header_layer: Control
var profile_header_layer: Control
var background_image: TextureRect
var background_shade: ColorRect
var placing_header := false
var header_portrait: TextureRect
var header_avatar_holder: Control
var header_avatar_diameter := 92.0
var header_avatar_id := "uninitialized"
var header_frame_id := ""
static var panel_appearances: Dictionary = {}
var screen_font := SystemFont.new()
var headline_font := SystemFont.new()
var fields: Dictionary = {}
var rank_meter: ProgressBar
var rank_icon: TextureRect
var top_rank_icon: TextureRect
var top_rank_card_root: Control
var top_rank_title: Label
var top_rank_hit: Button
var rank_section: Control
var balance_icon: TextureRect
var medallion: TextureRect
var medallion_material: ShaderMaterial
var tilt_tween: Tween
var tilt_direction := Vector2.ZERO
var shown_rank := -1
var build_meter: ProgressBar
var task_meter: ProgressBar
var upgrade_button: Button
var contribute_button: Button
var voice_join: Button
var voice_mic: Button
var centre_section: Control
var balance_section: Control
var income_section: Control
var bottom_section: Control
var active_section: Control

func configure(host: Control):
	game = host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_font.font_names = PackedStringArray(["Segoe UI", "Roboto", "Noto Sans", "DejaVu Sans"])
	headline_font.font_names = screen_font.font_names
	headline_font.font_weight = 700
	background_image = TextureRect.new()
	var world_id: String = game.equipped_cosmetics.get("world","daylight")
	var world_item: Dictionary = Cosmetics.ITEMS.get(world_id,{})
	background_image.texture = Cosmetics.background_texture(world_id)
	background_image.modulate = world_item.get("tint",Color.WHITE)
	background_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(background_image)
	background_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background_shade = ColorRect.new()
	background_shade.color = world_item.get("shade",Color("#11111eeb"))
	background_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background_shade)
	background_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if world_item.has("glow"):
		var theme_glow := ColorRect.new()
		theme_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var glow_shader := Shader.new()
		glow_shader.code = """
		shader_type canvas_item;
		uniform vec4 glow_tint : source_color = vec4(0.1, 0.8, 1.0, 1.0);
		void fragment() {
			float left_glow = exp(-distance(UV, vec2(0.14, 0.67)) * 7.0) * 0.25;
			float center_glow = exp(-distance(UV, vec2(0.51, 0.73)) * 6.0) * 0.13;
			float right_glow = exp(-distance(UV, vec2(0.86, 0.64)) * 7.0) * 0.22;
			COLOR = vec4(glow_tint.rgb, clamp(left_glow + center_glow + right_glow, 0.0, 0.32));
		}
		"""
		var glow_material := ShaderMaterial.new()
		glow_material.shader = glow_shader
		glow_material.set_shader_parameter("glow_tint",world_item.glow)
		theme_glow.material = glow_material
		add_child(theme_glow)
		theme_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	artwork = Control.new()
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(artwork)
	header_layer = Control.new()
	header_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_layer.size = ART_SIZE
	artwork.add_child(header_layer)
	placing_header = true
	setup_tapper_header()
	placing_header = false
	profile_header_layer = Control.new()
	profile_header_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	profile_header_layer.size = ART_SIZE
	artwork.add_child(profile_header_layer)
	var tapper_header_layer := header_layer
	header_layer = profile_header_layer
	placing_header = true
	setup_profile_header()
	placing_header = false
	header_layer = tapper_header_layer
	profile_header_layer.hide()
	centre_section = Control.new()
	centre_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	artwork.add_child(centre_section)
	active_section = centre_section
	setup_medallion()
	bottom_section = Control.new()
	bottom_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	artwork.add_child(bottom_section)
	active_section = bottom_section
	setup_featured_task()
	active_section = null
	resized.connect(resize_scene)
	update_values()
	resize_scene()

func setup_header():
	placing_header = true
	panel(Rect2(28, 34, 968, 112), reference_panel("header"))
	var avatar_frame := circle_style()
	avatar_frame.bg_color = Color(0, 0, 0, 0)
	avatar_frame.set_border_width_all(0)
	avatar_frame.set_corner_radius_all(12)
	var avatar_panel := panel(Rect2(56, 51, 82, 82), avatar_frame)
	header_avatar_diameter = 98.0
	header_avatar_holder = Control.new()
	header_avatar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_panel.add_child(header_avatar_holder)
	header_avatar_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header_avatar_holder.offset_left = -8
	header_avatar_holder.offset_top = -8
	header_avatar_holder.offset_right = 8
	header_avatar_holder.offset_bottom = 8
	update_header_portrait()
	field("player", Rect2(151, 42, 188, 32), 27, IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	field("city", Rect2(151, 76, 110, 28), 21, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	field("level", Rect2(260, 76, 83, 28), 21, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	hit(Rect2(48, 42, 292, 88), "Профиль", game.open_profile.bind(3))

	panel(Rect2(354, 52, 1, 80), divider_style())
	panel(Rect2(378, 52, 266, 80), reference_panel("header_hud"))
	texture_at(load(UI_ICONS+"coin.svg"), Rect2(397, 59, 31, 31))
	var shared_super_icon := texture_at(load(UI_ICONS+"coin.svg"), Rect2(397, 96, 31, 31))
	shared_super_icon.modulate = VIOLET
	text_at("Монеты", Rect2(440, 57, 86, 31), 19, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	text_at("Супермонеты", Rect2(440, 94, 86, 31), 19, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	field("coins", Rect2(526, 55, 105, 34), 28, Color("#ffda72"), HORIZONTAL_ALIGNMENT_RIGHT)
	field("super_coins", Rect2(526, 92, 105, 34), 26, VIOLET, HORIZONTAL_ALIGNMENT_RIGHT)
	var wallet_divider := panel(Rect2(392, 91, 238, 1), divider_style())
	wallet_divider.modulate.a = 0.6

	panel(Rect2(663, 52, 1, 80), divider_style())
	texture_at(load(UI_ICONS+"income.svg"), Rect2(683, 65, 43, 44))
	field("income", Rect2(731, 68, 92, 40), 27, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	panel(Rect2(832, 52, 1, 80), divider_style())
	texture_at(load(UI_ICONS+"text-chat.svg"), Rect2(855, 65, 49, 50))
	hit(Rect2(847, 52, 60, 80), "Чат города", game.online_page.bind("chat"))
	reference_icon(18, Rect2(921, 65, 48, 50))
	hit(Rect2(913, 52, 63, 80), "Уведомления", game.notifications_page)

	texture_at(load(UI_ICONS+"voice.svg"), Rect2(156, 100, 34, 33))
	texture_at(load(UI_ICONS+"voice.svg"), Rect2(203, 100, 31, 33))
	voice_join = hit(Rect2(150, 98, 43, 38), "Войти в голосовой чат", toggle_voice)
	voice_mic = hit(Rect2(198, 98, 42, 38), "Включить микрофон", game.voice_session.toggle_mic)
	placing_header = false

func update_header_portrait():
	var avatar_id: String = game.avatar_id
	var frame_id: String = game.equipped_cosmetics.frame
	if not is_instance_valid(header_avatar_holder) or (avatar_id == header_avatar_id and frame_id == header_frame_id):
		return
	for child in header_avatar_holder.get_children():
		child.queue_free()
	var portrait_holder: Control = game.cosmetic_portrait(header_avatar_diameter)
	header_avatar_holder.add_child(portrait_holder)
	portrait_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header_portrait = portrait_holder.get_child(0) as TextureRect
	header_avatar_id = avatar_id
	header_frame_id = frame_id

func setup_tapper_header():
	texture_at(load(UI_ICONS+"city-silhouette.svg"),Rect2(178,19,88,72)).modulate = GOLD
	text_at("Возрождение ЧР",Rect2(274,22,400,49),42,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
	text_at("Восстановим города вместе!",Rect2(274,67,365,28),22,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	texture_at(load(UI_ICONS+"text-chat.svg"),Rect2(675,35,37,39))
	hit(Rect2(662,20,53,70),"Чат города",game.online_page.bind("chat"))
	var settings_icon := texture_at(load(UI_ICONS+"settings.svg"),Rect2(720,35,37,39))
	settings_icon.modulate = GOLD
	hit(Rect2(715,20,48,70),"Настройки",game.show_screen.bind(5))
	text_at("⋮",Rect2(766,20,56,70),38)
	hit(Rect2(766,20,56,70),"Ещё",game.show_screen.bind(6))
	text_at("×",Rect2(20,20,63,70),53)
	hit(Rect2(20,20,63,70),"На главный экран или выход",game.handle_close_button)

	var avatar_base := circle_style()
	avatar_base.bg_color = Color(0, 0, 0, 0)
	avatar_base.set_border_width_all(0)
	avatar_base.set_corner_radius_all(12)
	var avatar_panel := panel(Rect2(28,114,92,92),avatar_base)
	header_avatar_diameter = 108.0
	header_avatar_holder = Control.new()
	header_avatar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_panel.add_child(header_avatar_holder)
	header_avatar_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header_avatar_holder.offset_left = -8
	header_avatar_holder.offset_top = -8
	header_avatar_holder.offset_right = 8
	header_avatar_holder.offset_bottom = 8
	field("player",Rect2(144,117,322,42),32,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
	field("city",Rect2(144,161,322,38),26,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	hit(Rect2(24,111,450,98),"Профиль",game.open_profile.bind(3))
	panel(Rect2(496,126,331,59),neutral_hud_panel(16))
	texture_at(load(UI_ICONS+"tap.svg"),Rect2(511,137,42,38)).modulate = GOLD
	text_at("Мини-игра",Rect2(563,127,207,57),23)
	texture_at(load(UI_ICONS+"boost.svg"),Rect2(773,136,35,39)).modulate = GOLD
	hit(Rect2(496,126,331,59),"Мини-игра",game.open_mini_games_page)

	var cards := [
		[Rect2(24,216,253,86),"Энергия","energy","Запас энергии",game.energy_page,3],
		[Rect2(291,216,270,86),"Доход в час","income","Доход в час",game.income_page,7],
		[Rect2(575,216,254,86),"Супермонеты","top_rank","Баланс супермонет",Callable(),7],
	]
	for entry in cards:
		var rect: Rect2 = entry[0]
		var is_rank_card: bool = entry[2] == "top_rank"
		if is_rank_card:
			top_rank_card_root = Control.new()
			top_rank_card_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_rank_card_root.size = ART_SIZE
			header_layer.add_child(top_rank_card_root)
			active_section = top_rank_card_root
		panel(rect,neutral_hud_panel(16))
		var icon_rect := Rect2(rect.position+Vector2(12,17),Vector2(48,52))
		var card_icon := texture_at(load(UI_ICONS+"coin.svg"),icon_rect) if entry[2] == "top_rank" else reference_icon(entry[5],icon_rect)
		if entry[2] == "top_rank":
			top_rank_icon = card_icon
			top_rank_icon.modulate = VIOLET
		var caption: Label = text_at(entry[1],Rect2(rect.position+Vector2(69,8),Vector2(rect.size.x-76,32)),21,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
		if is_rank_card:
			top_rank_title = caption
		field(entry[2],Rect2(rect.position+Vector2(69,41),Vector2(rect.size.x-76,36)),26,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
		if entry[2] == "top_rank":
			fields.top_rank.add_theme_color_override("font_color",VIOLET)
		if entry[2] != "income" and not is_rank_card:
			var card_hit := hit(rect,entry[3],entry[4])
		if is_rank_card:
			active_section = null

	rank_section = Control.new()
	rank_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rank_section.size = ART_SIZE
	header_layer.add_child(rank_section)
	active_section = rank_section
	rank_icon = texture_at(null,Rect2(46,318,77,76))
	field("rank",Rect2(134,314,430,39),29,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
	rank_meter = meter(Rect2(134,359,676,22))
	hit(Rect2(36,310,789,86),"Звания",game.open_tapper_ranks)
	field("notice",Rect2(132,393,681,31),21,GOLD)
	active_section = null

func setup_profile_header():
	var logo := texture_at(load(UI_ICONS+"city-silhouette.svg"),Rect2(178,19,88,72))
	logo.modulate = Color("#2bdaf3")
	text_at("Возрождение ЧР",Rect2(274,22,400,49),42,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
	text_at("Восстановим города вместе!",Rect2(274,67,365,28),22,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	text_at("×",Rect2(20,20,63,70),53,IVORY)
	hit(Rect2(20,20,63,70),"На главный экран или выход",game.handle_close_button)
	text_at("⋮",Rect2(766,20,56,70),38,IVORY)
	hit(Rect2(766,20,56,70),"Ещё",game.show_screen.bind(6))

func set_profile_mode(enabled: bool):
	if is_instance_valid(profile_header_layer):
		profile_header_layer.visible = enabled
	if is_instance_valid(header_layer):
		header_layer.visible = not enabled
	if is_instance_valid(background_image):
		background_image.visible = not enabled
	if is_instance_valid(background_shade):
		background_shade.visible = not enabled

func setup_medallion():
	balance_section = Control.new()
	balance_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre_section.add_child(balance_section)
	active_section = balance_section
	balance_icon = reference_icon(7,Rect2(227,416,90,90))
	field("coins",Rect2(316,414,544,93),76,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
	active_section = centre_section
	var tap_rect := scaled_medallion_rect(TAP_RECT)
	medallion = texture_at(Cosmetics.medallion_texture(game.equipped_cosmetics.tap),tap_rect)
	medallion_material = ShaderMaterial.new()
	medallion_material.shader = preload("res://ui/tap_medallion_tilt.gdshader")
	medallion_material.set_shader_parameter("half_size",tap_rect.size*0.5)
	medallion.material = medallion_material
	game.tap_btn = hit(tap_rect,"Заработать личные монеты",game.tap)
	game.tap_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	var sparks = SPARKS.new()
	sparks.variant = game.equipped_cosmetics.tap
	game.tap_btn.add_child(sparks)
	sparks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.tap_sparks = sparks

	income_section = Control.new()
	income_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre_section.add_child(income_section)
	active_section = income_section
	reference_icon(3,Rect2(104,912,42,53))
	field("power",Rect2(151,911,251,53),29,IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	panel(Rect2(425,918,1,39),divider_style())
	reference_icon(7,Rect2(507,912,43,51))
	field("hourly",Rect2(558,911,262,53),29,IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	upgrade_button = hit(TAP_UPGRADE_RECT,"Улучшить нажатие",game.buy.bind("power"))

func scaled_medallion_rect(rect: Rect2) -> Rect2:
	var scaled_size := rect.size * MEDALLION_SCALE
	return Rect2(rect.get_center() - scaled_size * 0.5, scaled_size)

func show_tap_feedback(viewport_position: Vector2, amount: int, critical: bool):
	var hit_position := centre_section.get_global_transform_with_canvas().affine_inverse()*viewport_position
	var half_size := medallion.size*0.5
	var direction := ((hit_position-medallion.position-half_size)/half_size).limit_length()
	if tilt_tween != null:
		tilt_tween.kill()
	tilt_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tilt_tween.tween_method(set_medallion_tilt,tilt_direction,direction,0.045)
	tilt_tween.tween_method(set_medallion_tilt,direction,Vector2.ZERO,0.18)

	var reward := Label.new()
	reward.name = "TapReward%d" % game.taps
	reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reward.add_theme_font_override("font",headline_font)
	reward.add_theme_font_size_override("font_size",52 if critical else 43)
	reward.add_theme_color_override("font_color",GOLD if critical else IVORY)
	reward.add_theme_color_override("font_outline_color",Color("#11101c"))
	reward.add_theme_constant_override("outline_size",7)
	reward.text = "+"+game.format_number(amount)
	reward.z_index = 4
	centre_section.add_child(reward)
	reward.size = Vector2(220,62)
	reward.position = hit_position-Vector2(110,44)
	var motion := reward.create_tween().set_parallel(true)
	motion.tween_property(reward,"position:y",reward.position.y-130.0,0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(reward,"modulate:a",0.0,0.26).set_delay(0.34)
	motion.chain().tween_callback(reward.queue_free)

func set_medallion_tilt(direction: Vector2):
	tilt_direction = direction
	medallion_material.set_shader_parameter("press_direction",direction)

func setup_featured_task():
	var card_rect := Rect2(25,1098,803,67)
	panel(card_rect,neutral_hud_panel(16))
	texture_at(load(UI_ICONS+"calendar.svg"),Rect2(48,1108,47,45)).modulate = GOLD
	text_at("Задание дня",Rect2(113,1102,321,29),23,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
	text_at("Сделайте 1 000 нажатий",Rect2(113,1130,321,25),20,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	task_meter = meter(Rect2(436,1125,214,13))
	task_meter.max_value = game.FEATURED_TASK_GOAL
	field("task_status",Rect2(660,1104,150,56),21,VIOLET,HORIZONTAL_ALIGNMENT_CENTER,true)
	hit(card_rect,"Задание дня",game.open_featured_task)

func setup_construction():
	panel(Rect2(25,1053,803,127))
	texture_at(preload("res://assets/redesign/restoration_layers/stage_07.webp"),Rect2(47,1066,160,103))
	text_at("Строительство:",Rect2(229,1061,400,38),31,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
	field("building",Rect2(229,1097,380,37),30,GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	build_meter = meter(Rect2(229,1140,447,17))
	field("build_progress",Rect2(689,1126,72,41),25)
	field("contribute",Rect2(618,1074,135,45),21,GOLD)
	contribute_button = hit(Rect2(612,1068,153,56),"Внести монеты",game.fund_selected_building)
	text_at("›",Rect2(759,1061,61,103),58)
	hit(Rect2(765,1054,62,124),"Выбрать другую стройку",game.show_building_picker)
	hit(Rect2(25,1053,584,127),"Строительство",game.show_building_picker)

func resize_scene():
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var available := maxf(1.0,size.y - game.nav_space.custom_minimum_size.y)
	var factor := minf(size.x / ART_SIZE.x, available / ART_SIZE.y)
	artwork.scale = Vector2.ONE * factor
	artwork.position.x = (size.x - ART_SIZE.x * factor) / 2.0
	var viewport_size := get_viewport_rect().size
	var hud_scale := minf(viewport_size.x / 853.0, viewport_size.y / 1672.0)
	header_layer.position.y = (float(game.root.offset_top) - 20.0 * hud_scale) / factor
	profile_header_layer.position.y = header_layer.position.y
	var extra := maxf(0.0,available / factor - ART_SIZE.y)
	centre_section.position.y = extra * 0.51
	balance_section.position.y = -extra * 0.28
	income_section.position.y = extra * 0.26
	var growth := minf(96.0,extra * 0.29)
	var expanded := scaled_medallion_rect(TAP_RECT.grow(growth*0.5))
	# Share the extra space with the balance and income rows on shorter screens.
	var row_shift := maxf(0.0,expanded.end.y + 4.0 - TAP_UPGRADE_RECT.position.y - income_section.position.y) * 0.5
	expanded.position.y -= row_shift
	income_section.position.y += row_shift
	var balance_bottom := balance_section.position.y + balance_icon.position.y + balance_icon.size.y
	balance_section.position.y -= maxf(0.0,balance_bottom + 4.0 - expanded.position.y)
	medallion.position = expanded.position
	medallion.size = expanded.size
	medallion_material.set_shader_parameter("half_size",expanded.size*0.5)
	game.tap_btn.position = expanded.position
	game.tap_btn.size = expanded.size
	bottom_section.position.y = extra

func place(control: Control, rect: Rect2):
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(active_section):
		active_section.add_child(control)
	elif placing_header:
		header_layer.add_child(control)
	else:
		artwork.add_child(control)
	control.position = rect.position
	control.size = rect.size

func panel(rect: Rect2, appearance: StyleBox = null) -> Panel:
	var node := Panel.new()
	node.add_theme_stylebox_override("panel", reference_panel() if appearance == null else appearance)
	place(node, rect)
	return node

func neutral_hud_panel(radius: int) -> StyleBoxFlat:
	var appearance := StyleBoxFlat.new()
	appearance.bg_color = Color("#171717cc")
	appearance.border_color = Color("#dedede55")
	appearance.set_border_width_all(1)
	appearance.set_corner_radius_all(radius)
	return appearance

func circle_style() -> StyleBoxFlat:
	var appearance := StyleBoxFlat.new()
	appearance.bg_color = Color("#20212c")
	appearance.border_color = Color("#efc04a")
	appearance.set_border_width_all(2)
	appearance.set_corner_radius_all(40)
	return appearance

func divider_style() -> StyleBoxFlat:
	var appearance := StyleBoxFlat.new()
	appearance.bg_color = Color("#454754")
	return appearance

func reference_panel(kind: String = "button") -> StyleBoxFlat:
	if panel_appearances.has(kind):
		return panel_appearances[kind]
	var appearance := StyleBoxFlat.new()
	appearance.bg_color = Color("#1c1e29f5")
	appearance.border_color = Color("#424552")
	appearance.set_border_width_all(2)
	appearance.set_corner_radius_all(23)
	if kind == "header":
		appearance.bg_color = Color("#141620")
		appearance.set_corner_radius_all(26)
	elif kind == "header_hud":
		appearance.bg_color = Color("#232532")
		appearance.set_corner_radius_all(16)
	elif kind == "stage":
		appearance.border_color = Color("#5a516b")
	elif kind == "chat":
		appearance.bg_color = Color("#1a1b26f5")
	panel_appearances[kind] = appearance
	return appearance

func reference_icon(index: int, rect: Rect2) -> TextureRect:
	var icons := {0:"calendar", 2:"tasks", 4:"upgrades", 5:"friends", 7:"coin", 8:"tap", 9:"build", 19:"text-chat", 20:"profile"}
	var asset: Texture2D = load(UI_ICONS+"%s.svg" % icons[index]) if icons.has(index) else NavigationArt.icon(ICON_CELLS[index])
	var icon := texture_at(asset, rect)
	if index in [3, 9]:
		icon.modulate = GOLD
	return icon

func texture_at(texture: Texture2D, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place(image, rect)
	return image

func text_at(value: String, rect: Rect2, font_size: int, color: Color = IVORY, alignment: int = HORIZONTAL_ALIGNMENT_CENTER, bold: bool = false) -> Label:
	var caption := make_caption(rect, font_size, color, alignment, bold)
	var width := caption.get_theme_font("font").get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if width > rect.size.x - 4:
		caption.add_theme_font_size_override("font_size", maxi(1, floori(font_size * (rect.size.x - 4) / width)))
	caption.text = value
	return caption

func field(key: String, rect: Rect2, font_size: int, color: Color = IVORY, alignment: int = HORIZONTAL_ALIGNMENT_CENTER, bold: bool = false):
	var caption := make_caption(rect, font_size, color, alignment, bold)
	caption.set_meta("preferred_font_size", font_size)
	if key in ["player", "coins", "super_coins", "taps", "income", "stage_name"]:
		caption.add_theme_font_override("font", headline_font)
	fields[key] = caption

func fitted_field(key: String, value: String):
	var caption: Label = fields[key]
	if caption.text == value:
		return
	var preferred_size: int = caption.get_meta("preferred_font_size")
	var font := caption.get_theme_font("font")
	var measured := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, preferred_size).x
	var fitted_size := preferred_size
	if measured > caption.size.x - 6:
		fitted_size = maxi(preferred_size - 8, floori(preferred_size * (caption.size.x - 6) / measured))
	caption.add_theme_font_size_override("font_size", fitted_size)
	caption.text = value

func make_caption(rect: Rect2, font_size: int, color: Color, alignment: int, bold: bool = false) -> Label:
	var caption: Label = game.label("", font_size, color)
	caption.add_theme_font_override("font", headline_font if bold else screen_font)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.clip_text = true
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.horizontal_alignment = alignment
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_constant_override("outline_size", 3)
	caption.add_theme_color_override("font_outline_color", Color("#10111a"))
	place(caption, rect)
	return caption

func hit(rect: Rect2, title: String, action: Callable) -> Button:
	var control: Button = game.button("", action, 1, 19)
	control.custom_minimum_size = Vector2.ZERO
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		control.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus_style := StyleBoxFlat.new()
	focus_style.draw_center = false
	focus_style.border_color = GOLD
	focus_style.set_border_width_all(2)
	focus_style.set_corner_radius_all(10)
	control.add_theme_stylebox_override("focus", focus_style)
	control.tooltip_text = title
	place(control, rect)
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	return control

func meter(rect: Rect2) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#181a25")
	track.border_color = Color("#59596a")
	track.set_border_width_all(1)
	track.set_corner_radius_all(14)
	bar.add_theme_stylebox_override("background", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = VIOLET
	fill.set_corner_radius_all(10)
	bar.add_theme_stylebox_override("fill", fill)
	place(bar, rect)
	return bar

func toggle_voice():
	if not game.voice_chat_enabled:
		game.notify("Голосовой чат выключен в настройках")
	elif not game.voice_session.available():
		game.notify("Голосовой чат недоступен на этом устройстве")
	elif game.voice_session.active():
		game.voice_session.leave()
	else:
		game.voice_session.join(game.city_server_id(game.city))

func update_values():
	update_header_portrait()
	fitted_field("player",game.nickname if not game.nickname.is_empty() and not VisualPreview.active() else "Игрок")
	fitted_field("city",game.city)
	fitted_field("coins",game.format_number(game.coins))
	center_balance_group()
	fitted_field("income","+"+game.format_number(game.total_income_per_hour()))
	fitted_field("hourly","+"+game.format_number(game.total_income_per_hour())+" / час")
	fitted_field("power","+"+game.format_number(game.tap_reward())+" за нажатие")
	fitted_field("energy","%s / %s" % [game.format_number(int(game.energy)),game.format_number(game.capacity)])
	var rank: int = game.earned_rank
	if rank != shown_rank:
		shown_rank = rank
		rank_icon.texture = PlayerRanks.texture(rank)
		top_rank_icon.texture = PlayerRanks.texture(rank)
		fields.rank.add_theme_color_override("font_color",PlayerRanks.COLORS[rank])
		fields.top_rank.add_theme_color_override("font_color",PlayerRanks.COLORS[rank])
	fitted_field("top_rank",PlayerRanks.NAMES[rank])
	fitted_field("rank",PlayerRanks.NAMES[rank]+" ›")
	set_coin_wallet_mode(game.uses_coin_wallet(),game.current == 7 and not game.rank_page_open)
	var progress: Array = game.rank_progress_values(rank)
	rank_meter.max_value = progress[1]
	rank_meter.value = progress[0]
	task_meter.value = mini(game.daily_taps,game.FEATURED_TASK_GOAL)
	if game.FEATURED_TASK_ID in game.claimed:
		fitted_field("task_status","Получено ✓")
	elif game.daily_taps >= game.FEATURED_TASK_GOAL:
		fitted_field("task_status","Забрать")
	else:
		fitted_field("task_status","%d / %d" % [game.daily_taps,game.FEATURED_TASK_GOAL])
	upgrade_button.disabled = not game.upgrade_available("power")
	upgrade_button.tooltip_text = "Улучшить нажатие · " + game.upgrade_price_text("power")
	update_construction()
	fitted_field("notice",game.toast.text if game.toast.visible else "")

func center_balance_group():
	var balance: Label = fields.coins
	var balance_width := balance.get_theme_font("font").get_string_size(
		balance.text,HORIZONTAL_ALIGNMENT_LEFT,-1,balance.get_theme_font_size("font_size")
	).x
	var group_width := balance_icon.size.x + 12.0 + balance_width
	var group_left := (ART_SIZE.x - group_width) * 0.5
	balance_icon.position.x = group_left
	balance_icon.position.y = balance.position.y + (balance.size.y - balance_icon.size.y) * 0.5 + 10.0
	balance.position.x = group_left + balance_icon.size.x + 12.0

func set_coin_wallet_mode(enabled: bool, hide_rank_details: bool = false):
	top_rank_card_root.show()
	rank_section.visible = not hide_rank_details
	if is_instance_valid(top_rank_hit):
		top_rank_hit.hide()
	if enabled:
		top_rank_title.text = "Баланс монет"
		top_rank_icon.texture = load(UI_ICONS+"coin.svg")
		top_rank_icon.modulate = GOLD
		fields.top_rank.add_theme_color_override("font_color",GOLD)
		fitted_field("top_rank",game.format_number(game.coins))
		return
	top_rank_title.text = "Супермонеты"
	top_rank_icon.texture = load(UI_ICONS+"coin.svg")
	top_rank_icon.modulate = VIOLET
	fields.top_rank.add_theme_color_override("font_color",VIOLET)
	fitted_field("top_rank","◆ "+game.format_number(game.super_coins))

func update_construction():
	if not fields.has("building") or not is_instance_valid(build_meter):
		return
	var key: String = game.selected_building
	if key.is_empty():
		fitted_field("building", "Выберите стройку")
		build_meter.value = 0
		fields.build_progress.text = "—"
		fields.contribute.text = "—"
		contribute_button.disabled = true
		return

	fitted_field("building", game.building_name(key))
	var completed: bool = game.building_level(key) >= 10
	var payment: int = game.next_building_payment(key)
	build_meter.value = game.building_completion(key)
	fields.build_progress.text = "%d%%" % roundi(game.building_completion(key))
	fitted_field("contribute","Готово" if completed else ("◆ Внести %s" % game.format_number(payment) if payment > 0 else "Нет супермонет"))
	contribute_button.disabled = payment <= 0 or completed
