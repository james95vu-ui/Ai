extends Control

const ART = preload("res://assets/ui/tap_clean_background.webp")
const COSMETICS = preload("res://ui/cosmetics.gd")
const TAP_SPARKS = preload("res://ui/tap_sparks.gd")
const DESIGN_WIDTH := 604.0
const MIN_CONTENT_HEIGHT := 855.0
const PLAY_HEIGHT := 516.0
const NAV_CLEARANCE := 150.0
const TEXT := Color("#fff7e6")
const MUTED := Color("#c2d4c9")
const GOLD := Color("#f3cc82")
const INK := Color(0.026,0.09,0.069,0.95)
const EDGE := Color(0.83,0.68,0.40,0.55)

static var medallion_texture: Texture2D

var game
var layout: Control
var play: Control
var player_name: Label
var player_detail: Label
var coin_label: Label
var stage_number: Label
var stage_title: Label
var stage_percent: Label
var stage_meter: ProgressBar
var energy_value: Label
var income_value: Label
var tap_value: Label
var upgrade_surface: Panel
var upgrade_cost: Label
var upgrade_level: Label
var upgrade_button: Button
var build_section: Control
var build_title: Label
var build_status: Label
var build_meter: ProgressBar
var contribute_button: Button
var notice_box: Panel
var notice: Label

func configure(host: Control):
	game = host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_background()
	layout = Control.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout)
	build_header()
	build_project()
	build_play_area()
	resized.connect(resize_scene)
	resize_scene()
	update_values()

func add_background():
	var image := TextureRect.new()
	image.texture = ART
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0,0.48,0.77,1.0])
	gradient.colors = PackedColorArray([Color(0.01,0.05,0.04,0.24),Color(0.01,0.04,0.03,0.0),Color(0.01,0.04,0.03,0.28),Color("#061712")])
	var shade := GradientTexture2D.new()
	shade.gradient = gradient
	shade.width = 4
	shade.height = 256
	shade.fill_from = Vector2(0.0,0.0)
	shade.fill_to = Vector2(0.0,1.0)
	var scrim := TextureRect.new()
	scrim.texture = shade
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func build_header():
	panel_at(layout,Rect2(18,16,568,80))
	var portrait: Control = game.cosmetic_portrait(58)
	place(layout,portrait,Rect2(28,27,58,58))
	player_name = caption(layout,Rect2(96,25,224,31),"",23,TEXT,HORIZONTAL_ALIGNMENT_LEFT)
	COSMETICS.style_name(player_name,game.equipped_cosmetics.name)
	player_detail = caption(layout,Rect2(96,58,224,25),"",16,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	hit(layout,Rect2(22,19,306,74),"Профиль",game.open_profile.bind(3))

	icon_at(layout,"coin",Rect2(340,42,27,27))
	coin_label = caption(layout,Rect2(374,34,136,42),"",24,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	hit(layout,Rect2(330,19,185,74),"Кошелёк и статистика",game.statistics_page.bind(true))
	icon_at(layout,"calendar",Rect2(532,39,33,33))
	hit(layout,Rect2(520,25,61,62),"Уведомления и события",game.notifications_page)

	panel_at(layout,Rect2(18,108,568,74))
	icon_at(layout,"city",Rect2(33,124,39,39))
	stage_number = caption(layout,Rect2(86,114,390,19),"",14,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	stage_title = caption(layout,Rect2(86,134,390,26),"",21,TEXT,HORIZONTAL_ALIGNMENT_LEFT)
	stage_percent = caption(layout,Rect2(474,127,94,34),"",18,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	stage_meter = progress(layout,Rect2(86,163,482,8))
	hit(layout,Rect2(18,108,568,74),"Открыть город",game.show_screen.bind(1))

func build_project():
	build_section = Control.new()
	place(layout,build_section,Rect2(18,194,568,93))
	panel_at(build_section,Rect2(0,0,568,93))
	build_title = caption(build_section,Rect2(16,8,388,27),"",20,TEXT,HORIZONTAL_ALIGNMENT_LEFT)
	build_status = caption(build_section,Rect2(16,36,380,22),"",16,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	build_meter = progress(build_section,Rect2(16,66,270,8))
	caption(build_section,Rect2(300,54,96,29),"Сменить",15,GOLD)
	hit(build_section,Rect2(286,45,115,42),"Выбрать другую стройку",game.show_building_picker)

	contribute_button = game.button("",game.fund_selected_building,1,17)
	contribute_button.clip_text = true
	for state in ["normal","hover","pressed","disabled","hover_pressed"]:
		var fill := Color("#1c583d") if state != "disabled" else Color("#163027")
		contribute_button.add_theme_stylebox_override(state,box_style(fill,EDGE,10))
	place(build_section,contribute_button,Rect2(406,22,146,49))
	contribute_button.mouse_filter = Control.MOUSE_FILTER_STOP

func build_play_area():
	play = Control.new()
	place(layout,play,Rect2(0,0,DESIGN_WIDTH,PLAY_HEIGHT))
	const MEDAL := Rect2(149,0,306,306)
	texture_at(play,medallion(),MEDAL)
	var tap_button := hit(play,MEDAL,"Заработать личные монеты",game.tap)
	game.tap_btn = tap_button
	tap_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	tap_button.gui_input.connect(game.remember_tap_position)
	var sparks := TAP_SPARKS.new()
	sparks.variant = game.equipped_cosmetics.tap
	tap_button.add_child(sparks)
	sparks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.tap_sparks = sparks
	tap_value = caption(play,Rect2(183,194,238,64),"",60,GOLD)
	tap_value.add_theme_constant_override("outline_size",5)

	energy_value = meter_tile(Rect2(18,315,278,54),"energy","Энергия",game.energy_page)
	income_value = meter_tile(Rect2(308,315,278,54),"coin","Доход в сек.",game.income_page)

	var upgrade_rect := Rect2(18,380,568,67)
	upgrade_surface = panel_at(play,upgrade_rect,Color("#174b32"),GOLD,16)
	icon_at(play,"energy",Rect2(35,398,32,31))
	caption(play,Rect2(80,385,285,32),"Улучшить нажатие",23,TEXT,HORIZONTAL_ALIGNMENT_LEFT)
	upgrade_level = caption(play,Rect2(81,416,147,24),"",16,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	icon_at(play,"coin",Rect2(424,400,27,27))
	upgrade_cost = caption(play,Rect2(458,390,108,45),"",22,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	upgrade_button = hit(play,upgrade_rect,"Улучшить нажатие",game.buy.bind("power"))

	shortcut(Rect2(18,458,184,58),"person","Менеджеры",game.manager_page)
	shortcut(Rect2(210,458,184,58),"boost","Бусты",game.boost_page)
	shortcut(Rect2(402,458,184,58),"trophy","Крит. удар",game.critical_page)

	notice_box = panel_at(play,Rect2(62,-39,480,34))
	notice = caption(play,Rect2(70,-38,464,32),"",17,TEXT)

func meter_tile(rect: Rect2, symbol: String, title: String, callback: Callable) -> Label:
	panel_at(play,rect)
	icon_at(play,symbol,Rect2(rect.position+Vector2(12,13),Vector2(26,26)))
	caption(play,Rect2(rect.position+Vector2(46,8),Vector2(99,38)),title,15,MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	var value := caption(play,Rect2(rect.position+Vector2(147,8),Vector2(117,38)),"",18,TEXT,HORIZONTAL_ALIGNMENT_RIGHT)
	hit(play,rect,title,callback)
	return value

func shortcut(rect: Rect2, symbol: String, title: String, callback: Callable):
	panel_at(play,rect)
	icon_at(play,symbol,Rect2(rect.position+Vector2(13,15),Vector2(28,28)))
	caption(play,Rect2(rect.position+Vector2(49,8),Vector2(126,42)),title,17,TEXT,HORIZONTAL_ALIGNMENT_LEFT)
	hit(play,rect,title,callback)

func medallion() -> Texture2D:
	if medallion_texture != null:
		return medallion_texture
	var source := load("res://assets/ui/tap_medallion_glow.png") as Texture2D
	var image := source.get_image()
	image.convert(Image.FORMAT_RGBA8)
	var center := Vector2(image.get_width(),image.get_height())*0.5
	var radius := minf(center.x,center.y)*0.995
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var pixel := image.get_pixel(x,y)
			pixel.a *= clampf((radius-Vector2(x,y).distance_to(center))/2.0,0.0,1.0)
			image.set_pixel(x,y,pixel)
	medallion_texture = ImageTexture.create_from_image(image)
	return medallion_texture

func resize_scene():
	var available := maxf(1.0,size.y-NAV_CLEARANCE)
	var scale_factor := maxf(0.001,minf(size.x/DESIGN_WIDTH,available/MIN_CONTENT_HEIGHT))
	layout.scale = Vector2.ONE * scale_factor
	layout.position.x = (size.x-DESIGN_WIDTH*scale_factor)*0.5
	play.position.y = available/scale_factor-PLAY_HEIGHT

func place(parent: Control, control: Control, rect: Rect2):
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(control)
	control.position = rect.position
	control.size = rect.size

func box_style(fill: Color, rim: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style

func panel_at(parent: Control, rect: Rect2, fill: Color = INK, rim: Color = EDGE, radius: int = 14) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",box_style(fill,rim,radius))
	place(parent,panel,rect)
	return panel

func texture_at(parent: Control, texture: Texture2D, rect: Rect2):
	var view := TextureRect.new()
	view.texture = texture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place(parent,view,rect)

func icon_at(parent: Control, symbol: String, rect: Rect2):
	texture_at(parent,load("res://ui/icons/%s.svg" % symbol),rect)

func caption(parent: Control, rect: Rect2, value: String, font_size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var text: Label = game.label(value,font_size,color)
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.clip_text = true
	text.horizontal_alignment = align
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place(parent,text,rect)
	return text

func hit(parent: Control, rect: Rect2, title: String, callback: Callable) -> Button:
	var control: Button = game.button("",callback,1,19)
	control.tooltip_text = title
	place(parent,control,rect)
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	return control

func progress(parent: Control, rect: Rect2) -> ProgressBar:
	var control := ProgressBar.new()
	control.show_percentage = false
	control.add_theme_stylebox_override("background",box_style(Color("#123127"),Color("#48604f"),4))
	control.add_theme_stylebox_override("fill",box_style(Color("#64c893"),Color("#64c893"),4))
	place(parent,control,rect)
	return control

func update_values():
	player_name.text = game.nickname if not game.nickname.is_empty() else "Игрок"
	player_detail.text = "%s · Ур. %d" % [game.city,game.player_level()]
	coin_label.text = game.format_number(game.coins)

	var city_progress: float = game.stage_progress()
	stage_number.text = "Этап %d из 20" % game.stage
	stage_title.text = game.STAGES[game.stage-1]
	stage_percent.text = "%d%%" % int(city_progress)
	stage_meter.value = city_progress
	energy_value.text = "%s / %s" % [game.format_number(int(game.energy)),game.format_number(game.capacity)]
	income_value.text = "+"+game.format_number(game.passive_income())
	tap_value.text = "+"+game.format_number(game.tap_reward())
	upgrade_level.text = "Уровень %d" % game.power
	upgrade_cost.text = game.format_number(game.power*100)
	upgrade_button.disabled = game.coins < game.power*100
	upgrade_surface.modulate.a = 0.8 if upgrade_button.disabled else 1.0

	var key: String = game.selected_building
	build_section.visible = game.valid_building(key)
	if build_section.visible:
		var level: int = game.building_level(key)
		var amount: int = game.next_building_payment(key)
		var percent: float = game.building_completion(key)
		build_title.text = game.building_name(key)
		build_status.text = "Готово · 100%" if level >= 10 else "Готовность %.1f%% · %s / %s монет" % [
			percent,game.format_number(game.funded_building(key)),game.format_number(game.building_stage_cost(key))]
		build_meter.value = percent
		contribute_button.text = "Готово" if level >= 10 else ("Внести %s" % game.format_number(amount) if amount > 0 else "Нет монет")
		contribute_button.disabled = amount <= 0

	notice.text = game.toast.text if game.toast.visible else ""
	notice.visible = not notice.text.is_empty()
	notice_box.visible = notice.visible
