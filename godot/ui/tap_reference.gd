extends Control

const ART = preload("res://assets/ui/tap_clean_background.webp")
const COSMETICS = preload("res://ui/cosmetics.gd")
const TAP_SPARKS = preload("res://ui/tap_sparks.gd")
const ART_SIZE = Vector2(604,1223)
static var medallion_texture: Texture2D

var game
var artwork: Control
var navigation: Array[Button] = []
var energy_button: Button
var dock: Control
var coin_label: Label
var taps_label: Label
var player_name: Label
var city_name: Label
var player_level: Label
var stage_number: Label
var stage_title: Label
var stage_meter: ProgressBar
var energy_value: Label
var tap_value: Label
var income_value: Label
var upgrade_level: Label
var upgrade_cost: Label
var upgrade_button: Button
var energy_level: Label
var dock_income: Label
var managers_value: Label
var build_title: Label
var build_status: Label
var build_meter: ProgressBar
var build_panel: Panel
var contribute_button: Button
var change_build_button: Button
var notice: Label

func configure(host: Control):
	game = host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	artwork = Control.new()
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(artwork)
	var image = TextureRect.new()
	image.texture = ART
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	place(image, Rect2(Vector2.ZERO, ART_SIZE))
	draw_static_ui()
	for tab in game.nav.get_children():
		if tab is Button:
			navigation.append(tab)
	resized.connect(resize_scene)
	resize_scene()

	var portrait_frame = Panel.new()
	var frame_style = StyleBoxFlat.new()
	frame_style.bg_color = Color("#10241e")
	frame_style.set_corner_radius_all(10)
	portrait_frame.add_theme_stylebox_override("panel",frame_style)
	place(portrait_frame,Rect2(12,0,105,79))
	place(game.cosmetic_portrait(79),Rect2(17,0,98,79))
	player_name = caption(Rect2(126,2,184,34),23,"#ffffff",HORIZONTAL_ALIGNMENT_LEFT)
	COSMETICS.style_name(player_name,game.equipped_cosmetics.name)
	city_name = caption(Rect2(127,38,186,27),20,"#eedaaa",HORIZONTAL_ALIGNMENT_LEFT)
	player_level = caption(Rect2(36,76,65,22),18,"#f5ce7a")
	hit(Rect2(9,0,308,100),"Профиль",game.open_profile.bind(3))
	coin_label = caption(Rect2(366,2,104,37),24,"#ffffff",HORIZONTAL_ALIGNMENT_RIGHT)
	var tap_icon = game.texture_view("res://ui/icons/tasks.svg",Vector2.ZERO)
	place(tap_icon,Rect2(326,49,30,30))
	taps_label = caption(Rect2(359,46,111,34),19,"#edf4e9",HORIZONTAL_ALIGNMENT_RIGHT)
	hit(Rect2(344,0,160,44),"Личный кошелёк",game.statistics_page.bind(true))
	hit(Rect2(323,45,180,44),"Статистика нажатий",game.statistics_page.bind(true))
	hit(Rect2(518,0,77,78),"Уведомления",game.notifications_page)

	stage_number = caption(Rect2(202,123,312,28),22,"#f3d384",HORIZONTAL_ALIGNMENT_LEFT)
	stage_title = caption(Rect2(202,151,319,31),25,"#fff7df",HORIZONTAL_ALIGNMENT_LEFT)
	stage_meter = progress(Rect2(202,193,320,28))
	stage_meter.show_percentage = true
	stage_meter.add_theme_font_size_override("font_size",18)

	for spec in [
		[Rect2(12,451,97,110),"Ежедневные задания",game.open_quests.bind(0)],
		[Rect2(14,565,99,101),"Достижения",game.open_quests.bind(2)],
		[Rect2(13,676,102,102),"События",game.events_page],
		[Rect2(496,563,101,102),"Улучшения",game.critical_page],
		[Rect2(496,676,101,103),"Менеджеры",game.manager_page],
	]:
		hit(spec[0],spec[1],spec[2])
	energy_button = hit(Rect2(464,450,135,106),"Запас энергии",game.energy_page)
	energy_value = caption(Rect2(502,486,91,29),15,"#fff7df")

	game.tap_btn = hit(Rect2(133,498,334,321),"Заработать личные монеты",game.tap)
	game.tap_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	game.tap_btn.gui_input.connect(game.remember_tap_position)
	var sparks = TAP_SPARKS.new()
	sparks.variant = game.equipped_cosmetics.tap
	game.tap_btn.add_child(sparks)
	sparks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.tap_sparks = sparks
	tap_value = caption(Rect2(209,677,186,70),62,"#ffe89e")
	tap_value.add_theme_constant_override("outline_size",6)

	hit(Rect2(148,818,310,53),"Доход в секунду",game.income_page)
	income_value = caption(Rect2(332,823,74,36),24,"#ffdb71")
	upgrade_button = hit(Rect2(42,880,521,97),"Улучшить нажатие",game.buy.bind("power"))
	upgrade_level = caption(Rect2(169,925,116,34),22,"#fff9de",HORIZONTAL_ALIGNMENT_LEFT)
	upgrade_cost = caption(Rect2(450,922,90,37),22,"#fff9de",HORIZONTAL_ALIGNMENT_RIGHT)
	dock = Control.new()
	place(dock,Rect2(28,990,548,103))
	for spec in [
		[Rect2(26,990,125,104),"Энергия",game.energy_page],
		[Rect2(169,990,126,104),"Доход",game.income_page],
		[Rect2(313,990,128,104),"Менеджеры",game.manager_page],
		[Rect2(457,990,120,104),"Бусты",game.boost_page],
	]:
		hit(spec[0],spec[1],spec[2])
	energy_level = caption(Rect2(42,1064,94,27),16,"#fff8dd")
	dock_income = caption(Rect2(186,1064,94,27),16,"#fff8dd")
	managers_value = caption(Rect2(330,1064,94,27),16,"#fff8dd")

	build_panel = Panel.new()
	place(build_panel,Rect2(66,247,472,115))
	build_panel.add_theme_stylebox_override("panel",game.reference_frame("green_panel"))
	build_title = caption(Rect2(85,251,431,32),22,"#fff7df",HORIZONTAL_ALIGNMENT_LEFT)
	build_status = caption(Rect2(85,283,291,28),16,"#f7d782",HORIZONTAL_ALIGNMENT_LEFT)
	build_meter = progress(Rect2(86,324,282,21))
	contribute_button = game.button("",game.fund_selected_building,46,19)
	place(contribute_button,Rect2(386,294,131,51))
	contribute_button.mouse_filter = Control.MOUSE_FILTER_STOP
	change_build_button = hit(Rect2(389,252,131,37),"Выбрать другую стройку",game.show_building_picker)
	change_build_button.text = "Сменить ›"
	change_build_button.add_theme_font_size_override("font_size",16)
	notice = caption(Rect2(63,1095,477,25),18,"#ffe9a2")
	update_values()

func draw_static_ui():
	surface(Rect2(8,0,305,98),Color("#071a15"),19,2)
	surface(Rect2(317,2,194,41),Color("#061611"),20,2)
	surface(Rect2(317,46,194,41),Color("#061611"),20,2)
	surface(Rect2(518,1,79,79),Color("#071a15"),38,2)
	icon_at("coin",Rect2(325,8,28,28))
	icon_at("tasks",Rect2(326,51,27,27))
	icon_at("calendar",Rect2(536,15,42,42))

	framed_surface(Rect2(56,110,500,133),"header_frame")
	icon_at("city",Rect2(77,139,92,76))
	surface(Rect2(461,450,136,107),Color("#071a15"),18,2)
	icon_at("energy",Rect2(476,458,34,37))
	visual_label("Энергия",Rect2(510,458,78,27),15,"#fff2c8")
	surface(Rect2(529,517,51,34),Color("#08752e"),11,2)
	visual_label("+",Rect2(529,515,51,34),28,"#ffffff")

	for spec in [
		[Rect2(12,451,100,110),"gift","Задания"],
		[Rect2(14,565,100,101),"trophy","Достижения"],
		[Rect2(13,676,102,102),"calendar","События"],
		[Rect2(496,563,101,102),"energy","Улучшения"],
		[Rect2(496,676,101,103),"person","Менеджеры"]
	]:
		tile(spec[0],spec[1],spec[2])
	texture_at(medallion(),Rect2(126,488,352,337))
	surface(Rect2(148,818,310,53),Color("#061610"),26,2)
	icon_at("coin",Rect2(160,827,31,31))
	visual_label("Доход в сек:",Rect2(193,824,136,37),18,"#fff0c1",HORIZONTAL_ALIGNMENT_LEFT)
	framed_surface(Rect2(42,879,521,98),"green_panel")
	icon_at("tasks",Rect2(75,894,61,60))
	visual_label("Улучшить нажатие",Rect2(156,884,310,39),22,"#fff5d8",HORIZONTAL_ALIGNMENT_LEFT)
	surface(Rect2(22,989,135,105),Color("#071a15"),16,2)
	surface(Rect2(164,989,136,105),Color("#071a15"),16,2)
	surface(Rect2(306,989,140,105),Color("#071a15"),16,2)
	surface(Rect2(450,989,135,105),Color("#071a15"),16,2)
	icon_at("energy",Rect2(64,997,49,43))
	icon_at("coin",Rect2(205,997,52,43))
	icon_at("person",Rect2(347,997,54,43))
	icon_at("boost",Rect2(492,997,51,43))
	visual_label("Энергия",Rect2(28,1036,123,27),14,"#fff0c1")
	visual_label("Доход",Rect2(171,1036,123,27),14,"#fff0c1")
	visual_label("Менеджеры",Rect2(311,1036,130,27),14,"#fff0c1")
	visual_label("Бусты",Rect2(456,1036,123,27),14,"#fff0c1")

func surface(rect: Rect2, color: Color, radius: int = 15, border: int = 2) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",game.style(color,radius,border))
	place(panel,rect)
	return panel

func framed_surface(rect: Rect2, asset: String) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",game.reference_frame(asset))
	place(panel,rect)
	return panel

func texture_at(texture: Texture2D, rect: Rect2) -> TextureRect:
	var view := TextureRect.new()
	view.texture = texture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place(view,rect)
	return view

func icon_at(icon_name: String, rect: Rect2):
	var view: TextureRect = game.texture_view("res://ui/icons/%s.svg" % icon_name,Vector2.ZERO)
	place(view,rect)
	return view

func visual_label(value: String, rect: Rect2, font_size: int, color: String, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var text: Label = game.label(value,font_size,Color(color))
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.clip_text = true
	text.horizontal_alignment = align
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place(text,rect)
	return text

func tile(rect: Rect2, icon_name: String, title: String):
	surface(rect,Color("#071a15"),17,2)
	icon_at(icon_name,Rect2(rect.position.x+25,rect.position.y+10,rect.size.x-50,53))
	visual_label(title,Rect2(rect.position.x+4,rect.position.y+65,rect.size.x-8,30),13,"#fff0c1")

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
	artwork.scale = size / ART_SIZE

func place(control: Control, rect: Rect2):
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	artwork.add_child(control)
	control.position = rect.position
	control.size = rect.size

func caption(rect: Rect2, font_size: int, color: String, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var text = game.label("",font_size,Color(color))
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.clip_text = true
	text.horizontal_alignment = align
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_constant_override("outline_size",3)
	text.add_theme_color_override("font_outline_color",Color("#2b2011"))
	place(text,rect)
	return text

func hit(rect: Rect2, title: String, action: Callable) -> Button:
	var control = game.button("",action,1,19)
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		control.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	control.tooltip_text = title
	place(control,rect)
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	return control

func progress(rect: Rect2) -> ProgressBar:
	var control = ProgressBar.new()
	control.show_percentage = false
	control.add_theme_stylebox_override("background",game.style(Color("#071911"),10,1))
	control.add_theme_stylebox_override("fill",game.style(Color("#32bd51"),10,0))
	place(control,rect)
	return control

func update_values():
	player_name.text = game.nickname if not game.nickname.is_empty() else "Игрок"
	city_name.text = game.city
	player_level.text = "Ур. %d" % game.player_level()
	coin_label.text = game.format_number(game.coins)
	taps_label.text = "%s тап." % game.format_number(game.taps)
	stage_number.text = "Этап %d из 20" % game.stage
	stage_title.text = game.STAGES[game.stage-1]
	stage_meter.value = game.stage_progress()
	energy_value.text = "%s / %s" % [game.format_number(int(game.energy)),game.format_number(game.capacity)]
	tap_value.text = "+"+game.format_number(game.tap_reward())
	var income: int = game.passive_income()
	income_value.text = "+"+game.format_number(income)
	upgrade_level.text = "Ур. %d" % game.power
	upgrade_cost.text = game.format_number(game.power*100)
	upgrade_button.disabled = game.coins < game.power*100
	energy_level.text = "Ур. %d" % (1+floori(float(game.capacity-400)/50))
	dock_income.text = "+%s / с" % game.format_number(income)
	managers_value.text = str(game.managers)
	var key: String = game.selected_building
	for control in [build_panel,build_title,build_status,build_meter,contribute_button,change_build_button]:
		control.visible = not key.is_empty()
	if not key.is_empty():
		var level: int = game.building_level(key)
		var amount: int = game.next_building_payment(key)
		var percent: float = game.building_completion(key)
		build_title.text = game.building_name(key)
		build_status.text = "%.1f%% • завершено" % percent if level >= 10 else "%.1f%% • %s / %s монет на этап" % [
			percent,game.format_number(game.funded_building(key)),game.format_number(game.building_stage_cost(key))]
		build_meter.value = percent
		contribute_button.text = "Готово" if level >= 10 else ("Внести %s" % game.format_number(amount) if amount > 0 else "Нет монет")
		contribute_button.disabled = amount <= 0
	notice.text = game.toast.text if game.toast.visible else ""
