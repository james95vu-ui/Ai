extends Control

const CONTROLS = preload("res://assets/ui/settings/controls.webp")
const GOLD := Color("#d9c9a7")
const IVORY := Color("#f5f3eb")
const DESIGN_SIZE := Vector2(910,1873)
const GameAppearance = preload("res://ui/game_appearance.gd")

var game: Control
var canvas: Control
var rules: Control
var regular: Font = preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")
var bold: Font = preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")
var toggles: Dictionary[String, Button] = {}
var sliders: Dictionary[String, HSlider] = {}
var percentages: Dictionary[String, Label] = {}
var info_layer: Control
var sign_out_status: Label
var sign_out_confirm: ConfirmationDialog
var sign_out_dimmer: ColorRect

func setup(owner_game: Control):
	game = owner_game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 110
	var shade := ColorRect.new()
	shade.material = ShaderMaterial.new()
	shade.material.shader = preload("res://ui/shop_backdrop_blur.gdshader")
	shade.material.set_shader_parameter("blur_lod",3.0)
	shade.name = "SettingsBackdropBlur"
	shade.set_meta("appearance_modal_blur",3.0)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color("#07101b88")
	dim.name = "SettingsBackdropDim"
	dim.set_meta("appearance_modal_dim",dim.color)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.size = DESIGN_SIZE
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	var frame := Panel.new()
	frame.name = "SettingsModalPanel"
	frame.set_meta("appearance_modal_panel",true)
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color("#202b25f7")
	frame_style.border_color = Color("#8d907b")
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(28)
	frame_style.shadow_color = Color("#0d1612ad")
	frame_style.shadow_size = 12
	frame.add_theme_stylebox_override("panel",frame_style)
	frame.position = Vector2(38,78)
	frame.size = Vector2(834,1745)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(frame)
	preload("res://ui/tap_reference.gd").add_live_reflection(frame,frame_style.corner_radius_top_left,0.48)
	rules = Control.new()
	rules.size = DESIGN_SIZE
	rules.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rules.draw.connect(draw_lines)
	canvas.add_child(rules)
	icon(0,Rect2(213,112,106,106))
	text("Настройки",Rect2(331,114,420,102),65,IVORY,true)
	var close := plain_button("×",Rect2(786,101,64,70),game.close_settings,70)
	close.set_meta("theme_symbol",true)
	close.accessibility_name = "Закрыть настройки"
	section("Звук",250,192)
	volume_row("Музыка","music",1,304)
	volume_row("Звуки","sound",2,394)
	section("Игровой отклик",518,429)
	toggle_row("Вибрация","vibration",3,570,game.toggle_vibration)
	section("Уведомления",694,357)
	toggle_row("Ежедневные награды","daily_notifications_enabled",4,730,game.toggle_daily_notifications)
	toggle_row("Прогресс города","city_notifications_enabled",5,802,game.toggle_city_notifications)
	toggle_row("Переводы монет","gift_notifications_enabled",-1,874,game.toggle_gift_notifications)
	section("Чат",955,180)
	toggle_row("Текстовый чат","text_chat_enabled",6,1007,game.toggle_text_chat)
	section("Оформление игры",1124,487)
	add_appearance_picker()
	toggle_row("Снег", "snow_enabled", -1, 1248, game.toggle_snow)
	if game.can_offer_account_sign_out():
		add_sign_out()
	plain_button("Об игре",Rect2(177,1525,145,60),show_about,32)
	plain_button("Конфиденциальность",Rect2(392,1525,345,60),game.open_privacy,32)
	var version := str(game.display_build_version())
	var version_label := text("Версия " + version,Rect2(250,1605,410,50),26,Color("#c5c8c9"),false,HORIZONTAL_ALIGNMENT_CENTER)
	version_label.name = "SettingsBuildVersion"
	var done := plain_button("Готово",Rect2(177,1679,554,116),game.close_settings,48)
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
	done.set_meta("keep_original_appearance",true)
	resized.connect(layout)
	layout()
	refresh_values()
	close.grab_focus()

func add_appearance_picker() -> void:
	var picker := OptionButton.new()
	picker.name = "GameAppearancePicker"
	picker.accessibility_name = "Оформление игры"
	picker.position = Vector2(84,1175)
	picker.size = Vector2(744,66)
	picker.add_theme_font_override("font",regular)
	picker.add_theme_font_size_override("font_size",32)
	for id in GameAppearance.NAMES:
		picker.add_item(GameAppearance.NAMES[id],id)
	picker.select(picker.get_item_index(game.appearance_mode))
	for state in ["normal","hover","pressed","focus"]:
		picker.add_theme_stylebox_override(state,exit_surface(Color("#152c40"),Color("#7fa8c2"),15))
	picker.item_selected.connect(func(index: int): game.change_game_appearance(picker.get_item_id(index)))
	canvas.add_child(picker)

func add_sign_out() -> void:
	section("Аккаунт", 1352, 268)
	var mark := TextureRect.new()
	mark.set_meta("theme_ink",true)
	mark.texture = preload("res://ui/icons/account_exit.svg")
	mark.position = Vector2(91, 1395)
	mark.size = Vector2(51, 51)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(mark)
	var account := text("Вход через Google", Rect2(182, 1383, 460, 73), 36, IVORY)
	account.name = "SettingsAccountLabel"
	var action := plain_button("Выйти", Rect2(654, 1392, 175, 56), show_sign_out_prompt, 27)
	action.name = "SettingsSignOut"
	action.accessibility_name = "Выйти из аккаунта на этом устройстве"
	style_exit_action(action)
	sign_out_status = text("", Rect2(90, 1455, 730, 58), 24, Color("#ffe1a5"),
			false, HORIZONTAL_ALIGNMENT_CENTER)
	sign_out_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func exit_surface(fill: Color, stroke: Color, radius: int) -> StyleBoxFlat:
	var surface := StyleBoxFlat.new()
	surface.bg_color = fill
	surface.border_color = stroke
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(radius)
	surface.set_content_margin_all(9)
	return surface

func style_exit_action(action: Button) -> void:
	var idle := exit_surface(Color("#20302a"), Color("#8d8263"), 17)
	var hover := exit_surface(Color("#334138"), Color("#e0c591"), 17)
	var focus := exit_surface(Color.TRANSPARENT, Color("#eed6a4"), 17)
	focus.set_border_width_all(2)
	action.add_theme_stylebox_override("normal", idle)
	action.add_theme_stylebox_override("hover", hover)
	action.add_theme_stylebox_override("pressed", hover)
	action.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		action.add_theme_color_override(state, Color("#ead5ae"))

func show_sign_out_error(message: String) -> void:
	if is_instance_valid(sign_out_status):
		sign_out_status.text = message

func sign_out_details() -> VBoxContainer:
	var body := VBoxContainer.new()
	body.name = "SignOutDetails"
	body.add_theme_constant_override("separation", 13)
	var crest := TextureRect.new()
	crest.set_meta("theme_ink",true)
	crest.texture = preload("res://ui/icons/account_exit.svg")
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.custom_minimum_size = Vector2(62, 62)
	crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(crest)
	var heading := sign_out_caption("Выйти на этом устройстве?", 29, Color("#ffe4aa"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(heading)
	var divider := HSeparator.new()
	var brass := StyleBoxLine.new()
	brass.color = Color("#aa8c57")
	brass.thickness = 1
	divider.add_theme_stylebox_override("separator", brass)
	body.add_child(divider)
	for detail in [
		["Прогресс сохранится", "Монеты, достижения и игровой аккаунт не удалятся."],
		["Чтобы продолжить игру", "Войди через Google с тем же аккаунтом. На других устройствах выходить не нужно."],
	]:
		var card := PanelContainer.new()
		var surface := exit_surface(Color("#132722"), Color("#74745a"), 14)
		surface.set_content_margin_all(13)
		card.add_theme_stylebox_override("panel", surface)
		body.add_child(card)
		preload("res://ui/tap_reference.gd").add_live_reflection(card,surface.corner_radius_top_left,0.48)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 4)
		card.add_child(column)
		column.add_child(sign_out_caption(detail[0], 22, Color("#efcb85")))
		column.add_child(sign_out_caption(detail[1], 19, IVORY))
	return body

func sign_out_caption(value: String, points: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	return label

func sign_out_dialog_theme() -> Theme:
	var sheet := Theme.new()
	sheet.default_font = regular
	sheet.default_font_size = 21
	var panel := exit_surface(Color("#1a3028"), Color("#bb9c62"), 19)
	panel.set_border_width_all(2)
	panel.set_content_margin_all(25)
	sheet.set_stylebox("panel", "AcceptDialog", panel)
	var trim := exit_surface(Color("#1a3028"), Color("#bb9c62"), 19)
	trim.set_content_margin(SIDE_TOP, 40)
	sheet.set_stylebox("embedded_border", "Window", trim)
	sheet.set_stylebox("embedded_unfocused_border", "Window", trim)
	sheet.set_color("title_color", "Window", Color("#f0dbaf"))
	sheet.set_color("font_color", "Label", IVORY)
	sheet.set_constant("title_height", "Window", 37)
	sheet.set_constant("buttons_min_width", "AcceptDialog", 154)
	sheet.set_constant("buttons_min_height", "AcceptDialog", 54)
	sheet.set_constant("buttons_separation", "AcceptDialog", 12)
	return sheet

func show_sign_out_prompt() -> void:
	show_sign_out_error("")
	if not is_instance_valid(sign_out_confirm):
		sign_out_dimmer = ColorRect.new()
		sign_out_dimmer.color = Color("#060f19bf")
		sign_out_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
		sign_out_dimmer.z_index = 2
		add_child(sign_out_dimmer)
		sign_out_dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sign_out_dimmer.hide()
		sign_out_confirm = ConfirmationDialog.new()
		sign_out_confirm.name = "SignOutConfirmation"
		sign_out_confirm.title = "Выход из аккаунта"
		sign_out_confirm.ok_button_text = "Выйти"
		sign_out_confirm.get_cancel_button().text = "Отмена"
		sign_out_confirm.theme = sign_out_dialog_theme()
		sign_out_confirm.add_child(sign_out_details())
		style_exit_action(sign_out_confirm.get_ok_button())
		style_exit_action(sign_out_confirm.get_cancel_button())
		var stay := exit_surface(Color("#473d27"), Color("#d4ae68"), 17)
		sign_out_confirm.get_cancel_button().add_theme_stylebox_override("normal", stay)
		sign_out_confirm.confirmed.connect(game.sign_out_current_account, CONNECT_DEFERRED)
		add_child(sign_out_confirm)
		sign_out_confirm.visibility_changed.connect(sync_sign_out_dimmer)
	sign_out_confirm.popup_centered(Vector2i(550, 427))
	sign_out_confirm.get_cancel_button().grab_focus()

func sync_sign_out_dimmer() -> void:
	if is_instance_valid(sign_out_dimmer) and is_instance_valid(sign_out_confirm):
		sign_out_dimmer.visible = sign_out_confirm.visible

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
	if index == 4:
		art.name = "SettingsDailyRewardIcon"
		art.texture = preload("res://assets/redesign/icons/calendar.svg")
	else:
		var tile := AtlasTexture.new()
		tile.atlas = CONTROLS
		tile.region = Rect2((index % 3) * 256 + 30,floori(index / 3.0) * 256 + 38,196,196)
		tile.filter_clip = true
		art.texture = tile
	art.set_meta("theme_ink",true)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = rect.position
	art.size = rect.size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(art)
	if index == 4:
		game.appearance.apply_node(art)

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
	slider.accessibility_name = title + " · 0% выключает звук"
	slider.value_changed.connect(change_volume.bind(key))
	canvas.add_child(slider)
	sliders[key] = slider

func toggle_row(title: String, key: String, icon_index: int, y: float, action: Callable):
	if icon_index >= 0:
		icon(icon_index,Rect2(81,y + 4,76,76))
	text(title,Rect2(182 if icon_index >= 0 else 90,y,496,84),35 if key == "daily_notifications_enabled" else 38,IVORY)
	var button := plain_button("",Rect2(692,y + 10,135,64),action,20)
	button.name = "SettingsToggle_" + key
	# These recessed switch textures are padded with transparent pixels.
	button.set_meta("snow_no_ledge",true)
	button.toggle_mode = true
	button.accessibility_name = title
	toggles[key] = button

func refresh_values():
	for key in toggles:
		var enabled := bool(game.get(key))
		var button := toggles[key]
		button.set_pressed_no_signal(enabled)
		button.accessibility_name = ("Выключить " if enabled else "Включить ") + button.accessibility_name.trim_prefix("Выключить ").trim_prefix("Включить ")
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			var surface := StyleBoxTexture.new()
			surface.texture = control_texture(0 if enabled else 1)
			button.add_theme_stylebox_override(state,surface)
		game.appearance.apply_node(button)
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
	for y in [392,482,660,802,874,955,1098,1246]:
		rules.draw_line(Vector2(84,y),Vector2(827,y),Color("#71879755"),1,true)
	rules.draw_line(Vector2(226,218),Vector2(690,218),Color("#edc66288"),1,true)
	for span in [Vector3(181,315,1575),Vector3(397,728,1575)]:
		rules.draw_line(Vector2(span.x,span.z),Vector2(span.y,span.z),GOLD,1,true)

func show_about():
	if is_instance_valid(info_layer):
		return
	info_layer = PanelContainer.new()
	info_layer.set_meta("appearance_modal_panel",true)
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
	preload("res://ui/tap_reference.gd").add_live_reflection(info_layer,surface.corner_radius_top_left,0.48)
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
