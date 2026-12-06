extends Control

const PANEL = preload("res://assets/ui/settings/panel.webp")
const CONTROLS = preload("res://assets/ui/settings/controls.webp")
const GOLD := Color("#f6d174")
const IVORY := Color("#fff5db")
const DESIGN_SIZE := Vector2(910,1728)

var game: Control
var canvas: Control
var rules: Control
var regular: SystemFont
var bold: SystemFont
var toggles: Dictionary[String, Button] = {}
var sliders: Dictionary[String, HSlider] = {}
var percentages: Dictionary[String, Label] = {}
var info_layer: Control

func setup(owner_game: Control):
	game = owner_game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 110
	regular = SystemFont.new()
	regular.font_names = PackedStringArray(["Roboto","Noto Sans","Segoe UI","Arial"])
	bold = SystemFont.new()
	bold.font_names = regular.font_names
	bold.font_weight = 700
	var shade := ColorRect.new()
	shade.material = ShaderMaterial.new()
	shade.material.shader = preload("res://ui/shop_backdrop_blur.gdshader")
	shade.material.set_shader_parameter("blur_lod",3.0)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color("#07101b88")
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.size = DESIGN_SIZE
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	var frame := TextureRect.new()
	var frame_texture := AtlasTexture.new()
	frame_texture.atlas = PANEL
	frame_texture.region = Rect2(35,30,570,1140)
	frame.texture = frame_texture
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.position = Vector2(38,78)
	frame.size = Vector2(834,1568)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(frame)
	rules = Control.new()
	rules.size = DESIGN_SIZE
	rules.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rules.draw.connect(draw_lines)
	canvas.add_child(rules)
	icon(0,Rect2(213,112,106,106))
	text("Настройки",Rect2(331,114,420,102),65,IVORY,true)
	var close := plain_button("×",Rect2(786,101,64,70),game.close_settings,70)
	close.tooltip_text = "Закрыть настройки"
	section("Звук",250,192)
	volume_row("Музыка","music",1,304)
	volume_row("Звуки","sound",2,394)
	section("Игровой отклик",518,429)
	toggle_row("Вибрация","vibration",3,570,game.toggle_vibration)
	section("Уведомления",694,357)
	toggle_row("Ежедневные награды","daily_notifications_enabled",4,748,game.toggle_daily_notifications)
	toggle_row("Прогресс города","city_notifications_enabled",5,836,game.toggle_city_notifications)
	section("Чаты",955,201)
	toggle_row("Текстовый чат","text_chat_enabled",6,1007,game.toggle_text_chat)
	toggle_row("Голосовой чат","voice_chat_enabled",7,1094,game.toggle_voice_chat)
	toggle_row("Микрофон","microphone_enabled",8,1182,game.toggle_settings_mic)
	plain_button("Об игре",Rect2(177,1300,145,60),show_about,32)
	plain_button("Конфиденциальность",Rect2(392,1300,345,60),game.open_privacy,32)
	var version := str(ProjectSettings.get_setting("application/config/version","0.5.0"))
	if version.is_empty():
		version = "0.5.0"
	text("Версия " + version,Rect2(250,1380,410,50),26,Color("#c5c8c9"),false,HORIZONTAL_ALIGNMENT_CENTER)
	var done := plain_button("Готово",Rect2(177,1462,554,116),game.close_settings,48)
	for state in ["normal","hover","pressed","focus"]:
		var surface := StyleBoxTexture.new()
		surface.texture = control_texture(2)
		surface.texture_margin_left = 22
		surface.texture_margin_right = 22
		surface.texture_margin_top = 18
		surface.texture_margin_bottom = 18
		done.add_theme_stylebox_override(state,surface)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		done.add_theme_color_override(state,Color("#211600"))
	resized.connect(layout)
	layout()
	refresh_values()
	close.grab_focus()

func layout():
	var factor := minf((size.x - 12) / DESIGN_SIZE.x,(size.y - 12) / DESIGN_SIZE.y)
	canvas.scale = Vector2.ONE * maxf(0.1,factor)
	canvas.position = (size - DESIGN_SIZE * canvas.scale) * 0.5

func text(value: String, rect: Rect2, font_size: int, color: Color, heavy := true, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var caption := Label.new()
	caption.text = value
	caption.position = rect.position
	caption.size = rect.size
	caption.horizontal_alignment = alignment
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.add_theme_font_override("font",bold if heavy else regular)
	caption.add_theme_font_size_override("font_size",font_size)
	caption.add_theme_color_override("font_color",color)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(caption)
	return caption

func icon(index: int, rect: Rect2):
	var art := TextureRect.new()
	var tile := AtlasTexture.new()
	tile.atlas = CONTROLS
	tile.region = Rect2((index % 3) * 256 + 30,floori(index / 3.0) * 256 + 38,196,196)
	tile.filter_clip = true
	art.texture = tile
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = rect.position
	art.size = rect.size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(art)

func control_texture(column: int) -> AtlasTexture:
	var tile := AtlasTexture.new()
	tile.atlas = CONTROLS
	tile.region = Rect2(column * 256 + 14,842,230,112)
	tile.filter_clip = true
	return tile

func plain_button(value: String, rect: Rect2, action: Callable, font_size: int) -> Button:
	var button := Button.new()
	button.text = value
	button.position = rect.position
	button.size = rect.size
	button.add_theme_font_override("font",bold if value == "Готово" else regular)
	button.add_theme_font_size_override("font_size",font_size)
	for state in ["normal","hover","pressed","focus"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,GOLD)
	button.pressed.connect(action,CONNECT_DEFERRED)
	canvas.add_child(button)
	return button

func section(title: String, y: float, line_x: float):
	text(title,Rect2(84,y - 14,line_x - 84,52),37,GOLD)
	var line := ColorRect.new()
	line.position = Vector2(line_x,y + 25)
	line.size = Vector2(827 - line_x,1.5)
	line.color = GOLD
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(line)

func volume_row(title: String, key: String, icon_index: int, y: float):
	icon(icon_index,Rect2(81,y + 4,75,75))
	text(title,Rect2(182,y,206,84),38,IVORY)
	var percentage := text("",Rect2(752,y,90,84),36,IVORY,false,HORIZONTAL_ALIGNMENT_RIGHT)
	percentages[key] = percentage
	var slider := HSlider.new()
	slider.name = "SettingsVolume_" + key
	slider.position = Vector2(394,y + 12)
	slider.size = Vector2(338,62)
	slider.max_value = 100
	slider.step = 1
	slider.add_theme_constant_override("grabber_offset",0)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#27394a")
	track.border_color = Color("#6a8193")
	track.set_border_width_all(1)
	track.set_corner_radius_all(7)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var shine := Gradient.new()
	shine.colors = PackedColorArray([Color("#fff6bc"),Color("#f4d57d"),Color("#c39235")])
	shine.offsets = PackedFloat32Array([0.0,0.5,1.0])
	var fill_texture := GradientTexture2D.new()
	fill_texture.gradient = shine
	fill_texture.width = 2
	fill_texture.height = 12
	fill_texture.fill_from = Vector2.ZERO
	fill_texture.fill_to = Vector2(0,1)
	var fill := StyleBoxTexture.new()
	fill.texture = fill_texture
	slider.add_theme_stylebox_override("slider",track)
	slider.add_theme_stylebox_override("grabber_area",fill)
	slider.add_theme_stylebox_override("grabber_area_highlight",fill)
	var thumb := preload("res://assets/ui/settings/slider_thumb.webp")
	slider.add_theme_icon_override("grabber",thumb)
	slider.add_theme_icon_override("grabber_highlight",thumb)
	slider.add_theme_icon_override("grabber_disabled",thumb)
	slider.tooltip_text = title + " · 0% выключает звук"
	slider.value_changed.connect(change_volume.bind(key))
	canvas.add_child(slider)
	sliders[key] = slider

func toggle_row(title: String, key: String, icon_index: int, y: float, action: Callable):
	icon(icon_index,Rect2(81,y + 4,76,76))
	text(title,Rect2(182,y,496,84),35 if key == "daily_notifications_enabled" else 38,IVORY)
	var button := plain_button("",Rect2(692,y + 10,135,64),action,20)
	button.name = "SettingsToggle_" + key
	button.toggle_mode = true
	button.tooltip_text = title
	toggles[key] = button

func refresh_values():
	for key in toggles:
		var enabled := bool(game.get(key))
		var button := toggles[key]
		button.set_pressed_no_signal(enabled)
		button.tooltip_text = ("Выключить " if enabled else "Включить ") + button.tooltip_text.trim_prefix("Выключить ").trim_prefix("Включить ")
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			var surface := StyleBoxTexture.new()
			surface.texture = control_texture(0 if enabled else 1)
			button.add_theme_stylebox_override(state,surface)
	var music_volume: int = game.volume if game.music_on else 0
	var sound_volume: int = game.effects_volume if game.sound_on else 0
	sliders.music.set_value_no_signal(music_volume)
	sliders.sound.set_value_no_signal(sound_volume)
	percentages.music.text = "%d%%" % music_volume
	percentages.sound.text = "%d%%" % sound_volume

func change_volume(value: float, key: String):
	if key == "music":
		game.music_on = value > 0
		game.change_volume(value)
		game.sync_music()
	else:
		game.sound_on = value > 0
		game.change_effects_volume(value,null)
		game.save_game()
	percentages[key].text = "%d%%" % int(value)

func draw_lines():
	for y in [392,482,660,834,922,1098,1176,1265]:
		rules.draw_line(Vector2(84,y),Vector2(827,y),Color("#71879755"),1,true)
	rules.draw_line(Vector2(226,218),Vector2(690,218),Color("#edc66288"),1,true)
	for span in [Vector3(181,315,1350),Vector3(397,728,1350)]:
		rules.draw_line(Vector2(span.x,span.z),Vector2(span.y,span.z),GOLD,1,true)

func show_about():
	if is_instance_valid(info_layer):
		return
	info_layer = PanelContainer.new()
	info_layer.position = Vector2(110,620)
	info_layer.size = Vector2(690,450)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#071522")
	surface.border_color = GOLD
	surface.set_border_width_all(2)
	surface.set_corner_radius_all(24)
	surface.set_content_margin_all(30)
	info_layer.add_theme_stylebox_override("panel",surface)
	canvas.add_child(info_layer)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",24)
	info_layer.add_child(column)
	var caption := Label.new()
	caption.text = "Возрождение ЧР\n\nРазвивай свой город вместе с жителями.\n\nРанняя версия. Локальный прогресс и онлайн-рейтинг пока не синхронизированы."
	caption.add_theme_font_override("font",regular)
	caption.add_theme_font_size_override("font_size",30)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(caption)
	var close := Button.new()
	close.text = "Закрыть"
	close.custom_minimum_size.y = 64
	close.add_theme_font_size_override("font_size",30)
	close.pressed.connect(func(): info_layer.queue_free(); info_layer = null)
	column.add_child(close)
