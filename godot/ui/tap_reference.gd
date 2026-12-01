extends Control

const ART = preload("res://assets/redesign/ui/tapper-background.webp")
const MEDALLION = preload("res://assets/redesign/ui/urus-martan-medallion.webp")
const NavigationArt = preload("res://ui/navigation_art.gd")
const ICON_CELLS = [0, 1, 2, 3, 3, 4, 5, 6, 7, 19, 9, 8, 7, 1, 10, 11, 6, 7, 12, 16, 17, 13, 14, 3]
const SPARKS = preload("res://ui/tap_sparks.gd")
const CHAT = preload("res://online/panel.gd")
const ART_SIZE = Vector2(941, 1672)
const CHAT_ROWS = 4
const IVORY = Color("#fff4d8")
const GOLD = Color("#ffda72")

var game
var artwork: Control
var header_layer: Control
var placing_header := false
var mic_icon: TextureRect
var muted_mic_art: Texture2D
var unmuted_mic_art: Texture2D
static var panel_appearances: Dictionary = {}
var screen_font := SystemFont.new()
var headline_font := SystemFont.new()
var chat_lines: Array[RichTextLabel] = []
var chat_row_icons: Array[TextureRect] = []
var chat_row_dividers: Array[Panel] = []
var fields: Dictionary = {}
var stage_meter: ProgressBar
var build_meter: ProgressBar
var upgrade_button: Button
var contribute_button: Button
var voice_join: Button
var voice_mic: Button
var chat_open_button: Button
var chat_input: LineEdit
var chat_send: Button
var chat_room := 0
var chat_busy := false
var chat_messages: Array = []
var muted_authors: Array = []

func configure(host: Control):
	game = host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_font.font_names = PackedStringArray(["Georgia", "Noto Serif", "DejaVu Serif"])
	headline_font.font_names = screen_font.font_names
	headline_font.font_weight = 700
	var background := TextureRect.new()
	background.texture = ART
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	artwork = Control.new()
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(artwork)
	header_layer = Control.new()
	header_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_layer.size = Vector2(1024, 1536)
	add_child(header_layer)
	resized.connect(resize_scene)
	resize_scene()
	setup_header()
	setup_progress()
	setup_actions()
	setup_chat()
	field("notice", Rect2(220, 617, 501, 40), 22, GOLD)
	update_values()

func setup_header():
	placing_header = true
	panel(Rect2(28, 34, 968, 112), game.ornate_style())
	var avatar_frame := circle_style()
	avatar_frame.bg_color = Color("#041a13")
	avatar_frame.set_border_width_all(3)
	avatar_frame.set_corner_radius_all(50)
	panel(Rect2(56, 51, 82, 82), avatar_frame)
	field("player", Rect2(151, 42, 188, 32), 27, IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	field("city", Rect2(151, 76, 110, 28), 21, Color("#f1d27b"), HORIZONTAL_ALIGNMENT_LEFT)
	field("level", Rect2(260, 76, 83, 28), 21, Color("#f1d27b"), HORIZONTAL_ALIGNMENT_LEFT)
	hit(Rect2(48, 42, 292, 88), "Профиль", game.open_profile.bind(3))

	panel(Rect2(354, 52, 1, 80), divider_style())
	panel(Rect2(378, 52, 266, 80), reference_panel("header_hud"))
	texture_at(load("res://ui/icons/coin.svg"), Rect2(397, 59, 31, 31))
	texture_at(load("res://ui/icons/tap_hand.svg"), Rect2(397, 96, 31, 31))
	text_at("Монеты", Rect2(440, 57, 86, 31), 19, Color("#f0e2bf"), HORIZONTAL_ALIGNMENT_LEFT)
	text_at("Тапы", Rect2(440, 94, 86, 31), 19, Color("#f0e2bf"), HORIZONTAL_ALIGNMENT_LEFT)
	field("coins", Rect2(526, 55, 105, 34), 28, Color("#ffda72"), HORIZONTAL_ALIGNMENT_RIGHT)
	field("taps", Rect2(526, 92, 105, 34), 28, Color("#ffda72"), HORIZONTAL_ALIGNMENT_RIGHT)
	var wallet_divider := panel(Rect2(392, 91, 238, 1), divider_style())
	wallet_divider.modulate.a = 0.6
	hit(Rect2(378, 52, 266, 39), "Личный кошелёк", game.statistics_page.bind(true))
	hit(Rect2(378, 92, 266, 40), "Статистика нажатий", game.statistics_page.bind(true))

	panel(Rect2(663, 52, 1, 80), divider_style())
	texture_at(load("res://ui/icons/income.svg"), Rect2(683, 65, 43, 44))
	field("income", Rect2(731, 68, 92, 40), 27, Color("#ffda72"), HORIZONTAL_ALIGNMENT_LEFT)
	hit(Rect2(675, 52, 153, 80), "Доход в секунду", game.income_page)
	panel(Rect2(832, 52, 1, 80), divider_style())
	texture_at(load("res://ui/icons/chat.svg"), Rect2(855, 65, 49, 50))
	hit(Rect2(847, 52, 60, 80), "Чат города", game.online_page.bind("chat"))
	reference_icon(18, Rect2(921, 65, 48, 50))
	hit(Rect2(913, 52, 63, 80), "Уведомления", game.notifications_page)

	texture_at(NavigationArt.icon(13), Rect2(156, 100, 34, 33))
	mic_icon = texture_at(NavigationArt.icon(15), Rect2(203, 100, 31, 33))
	muted_mic_art = NavigationArt.icon(15)
	unmuted_mic_art = NavigationArt.icon(15)
	voice_join = hit(Rect2(150, 98, 43, 38), "Войти в голосовой чат", toggle_voice)
	voice_mic = hit(Rect2(198, 98, 42, 38), "Включить микрофон", game.voice_session.toggle_mic)
	placing_header = false

func header_rect(rect: Rect2) -> Rect2:
	return rect
func setup_progress():
	panel(Rect2(398, 158, 460, 110), reference_panel("stage"))
	reference_icon(9, Rect2(436, 177, 95, 71))
	field("stage", Rect2(531, 164, 270, 28), 25, GOLD)
	field("stage_name", Rect2(531, 189, 270, 34), 33)
	stage_meter = meter(Rect2(545, 230, 279, 25))
	field("stage_progress", Rect2(545, 230, 279, 25), 21)

	panel(Rect2(387, 278, 475, 93), reference_panel("building"))
	field("building", Rect2(412, 286, 279, 32), 23, IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	build_meter = meter(Rect2(412, 328, 266, 25))
	field("build_progress", Rect2(412, 328, 266, 25), 21)
	panel(Rect2(702, 289, 1, 68), divider_style())
	text_at("Сменить ›", Rect2(710, 286, 139, 34), 22, GOLD)
	hit(Rect2(708, 282, 146, 41), "Выбрать другую стройку", game.show_building_picker)
	contribute_button = hit(Rect2(708, 324, 146, 42), "Внести монеты", game.fund_selected_building)
	field("contribute", Rect2(710, 325, 139, 34), 20)

func setup_actions():
	tile(Rect2(34, 686, 173, 119), 0, "Ежедневные задания", game.open_quests.bind(0))
	tile(Rect2(34, 822, 173, 119), 1, "Достижения", game.open_quests.bind(2))
	tile(Rect2(34, 956, 173, 119), 2, "События", game.events_page)
	tile(Rect2(713, 822, 193, 119), 4, "Улучшения", game.critical_page)
	tile(Rect2(713, 956, 193, 119), 5, "Менеджеры", game.manager_page)

	panel(Rect2(713, 686, 193, 119))
	reference_icon(3, Rect2(739, 692, 46, 61))
	text_at("Энергия", Rect2(779, 695, 114, 28), 23)
	field("energy", Rect2(776, 728, 120, 25), 22)
	panel(Rect2(736, 760, 145, 1), divider_style())
	texture_at(NavigationArt.icon(23), Rect2(797, 769, 23, 23))
	hit(Rect2(713, 686, 193, 119), "Запас энергии", game.energy_page)

	var tap_rect := Rect2(238, 671, 451, 426)
	texture_at(MEDALLION, tap_rect)
	game.tap_btn = hit(tap_rect, "Заработать личные монеты", game.tap)
	game.tap_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	var sparks = SPARKS.new()
	sparks.variant = game.equipped_cosmetics.tap
	game.tap_btn.add_child(sparks)
	sparks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.tap_sparks = sparks

	tile(Rect2(122, 1108, 172, 101), 23, "Энергия", game.energy_page, false)
	field("energy_level", Rect2(150, 1180, 116, 25), 21)
	panel(Rect2(300, 1108, 338, 101))
	reference_icon(8, Rect2(318, 1123, 54, 67))
	text_at("Улучшить нажатие", Rect2(393, 1118, 232, 34), 24, IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	field("power", Rect2(393, 1158, 110, 30), 23, IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	reference_icon(7, Rect2(516, 1152, 43, 34))
	field("price", Rect2(557, 1153, 69, 37), 25)
	upgrade_button = hit(Rect2(300, 1108, 338, 101), "Улучшить нажатие", game.buy.bind("power"))
	tile(Rect2(643, 1108, 170, 101), 6, "Бусты", game.boost_page, false)

func resize_scene():
	var factor := minf(size.x / ART_SIZE.x, size.y / ART_SIZE.y)
	artwork.scale = Vector2.ONE * factor
	artwork.position = (size - ART_SIZE * factor) / 2.0
	var header_factor := minf(size.x / 1024.0, size.y / 1536.0)
	header_layer.scale = Vector2.ONE * header_factor
	header_layer.position = (size - Vector2(1024.0, 1536.0) * header_factor) / 2.0

func place(control: Control, rect: Rect2):
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(header_layer if placing_header else artwork).add_child(control)
	control.position = rect.position
	control.size = rect.size

func panel(rect: Rect2, appearance: StyleBox = null) -> Panel:
	var node := Panel.new()
	node.add_theme_stylebox_override("panel", reference_panel() if appearance == null else appearance)
	place(node, rect)
	return node

func circle_style() -> StyleBoxFlat:
	var appearance := StyleBoxFlat.new()
	appearance.bg_color = Color("#062d20ec")
	appearance.border_color = Color("#dfb95d")
	appearance.set_border_width_all(2)
	appearance.set_corner_radius_all(40)
	return appearance

func divider_style() -> StyleBoxFlat:
	var appearance := StyleBoxFlat.new()
	appearance.bg_color = Color("#a17e3e")
	return appearance

func reference_panel(kind: String = "button") -> StyleBoxTexture:
	if panel_appearances.has(kind):
		return panel_appearances[kind]
	var shape := '<rect x="3" y="3" width="154" height="89" rx="26"/>'
	var ornaments := ""
	var radius := 31
	var inside := "#053820"
	var outline := 3.2
	var top_color := "#0a4629"
	var bottom_color := "#022517"
	var metal_light := "#ffe29a"
	var metal_mid := "#d5a74d"
	match kind:
		"hud":
			radius = 24
			inside = "#142e29"
			top_color = "#24403a"
			bottom_color = "#091b18"
			metal_light = "#deb985"
			metal_mid = "#9c774b"
			outline = 2.4
			shape = '<rect x="3" y="3" width="154" height="89" rx="18"/>'
		"header_hud":
			radius = 18
			inside = "#063a28"
			top_color = "#0a5338"
			bottom_color = "#03251a"
			metal_light = "#ffe29a"
			metal_mid = "#d5a74d"
			outline = 2.6
			shape = '<rect x="3" y="3" width="154" height="89" rx="18"/>'
		"stage":
			radius = 31
			inside = "#083c26"
			shape = '<path d="M25 3H135Q146 3 149 14L155 19V32L159 39V58L155 65V77L148 83Q144 92 134 92H26Q16 92 12 83L5 77V65L1 58V39L5 32V19L11 14Q14 3 25 3Z"/>'
			ornaments = '<g stroke="#c9933f" fill="none" stroke-width="1.2"><path d="M12 32L4 48l8 16 7-16-7-16zm0 9-4 7 4 7 3-7-3-7zm136-9-7 16 7 16 8-16-8-16zm0 9-3 7 3 7 4-7-4-7z"/></g>'
		"building":
			inside = "#04331e"
			shape = '<path d="M18 3H142L146 7H151L157 16V77L150 87H146L142 92H18L14 87H10L3 77V16L9 7H14Z"/>'
			radius = 25
		"chat":
			inside = "#04331d"
			shape = '<rect x="3" y="3" width="154" height="89" rx="23"/>'
			radius = 28
			outline = 3.0
	var image := Image.new()
	image.load_svg_from_string("""
<svg xmlns="http://www.w3.org/2000/svg" width="160" height="96">
<defs>
<linearGradient id="jade" x2="0" y2="1"><stop stop-color="%s"/><stop offset=".25" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>
<linearGradient id="gold" x2=".28" y2="1"><stop stop-color="%s"/><stop offset=".25" stop-color="%s"/><stop offset=".60" stop-color="#966025"/><stop offset=".88" stop-color="#e4b760"/><stop offset="1" stop-color="#ffe29b"/></linearGradient>
</defs>
<g fill="#02130d" opacity=".22" transform="translate(0 3)">%s</g>
<g fill="url(#jade)" fill-opacity=".92" stroke="url(#gold)" stroke-width="%s">%s</g>
<g fill="none" stroke="#ffe8b0" stroke-width=".75" opacity=".55" transform="translate(3 3) scale(.9625 .9375)">%s</g>
%s
</svg>""" % [top_color, inside, bottom_color, metal_light, metal_mid, shape, outline, shape, shape, ornaments])
	var appearance := StyleBoxTexture.new()
	appearance.texture = ImageTexture.create_from_image(image)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		appearance.set_texture_margin(side, radius)
	panel_appearances[kind] = appearance
	return appearance

func reference_icon(index: int, rect: Rect2) -> TextureRect:
	return texture_at(NavigationArt.icon(ICON_CELLS[index]), rect)

func texture_at(texture: Texture2D, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place(image, rect)
	return image

func text_at(value: String, rect: Rect2, font_size: int, color: Color = IVORY, alignment: int = HORIZONTAL_ALIGNMENT_CENTER):
	var caption := make_caption(rect, font_size, color, alignment)
	var width := caption.get_theme_font("font").get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if width > rect.size.x - 4:
		caption.add_theme_font_size_override("font_size", maxi(1, floori(font_size * (rect.size.x - 4) / width)))
	caption.text = value

func tile(rect: Rect2, icon: int, title: String, action: Callable, centered: bool = true):
	panel(rect)
	var icon_slot := Vector2(65, 58) if centered else Vector2(52, 43)
	var icon_top := rect.position.y + (9 if centered else 7)
	reference_icon(icon, Rect2(Vector2(rect.get_center().x - icon_slot.x * 0.5, icon_top), icon_slot))
	var label_top := rect.position.y + (70 if centered else 51)
	text_at("Задания" if title == "Ежедневные задания" else title, Rect2(rect.position.x + 5, label_top, rect.size.x - 10, 29), 25)
	hit(rect, title, action)

func field(key: String, rect: Rect2, font_size: int, color: Color = IVORY, alignment: int = HORIZONTAL_ALIGNMENT_CENTER):
	var caption := make_caption(rect, font_size, color, alignment)
	caption.set_meta("preferred_font_size", font_size)
	if key in ["player", "coins", "taps", "income", "stage_name"]:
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

func make_caption(rect: Rect2, font_size: int, color: Color, alignment: int) -> Label:
	var caption: Label = game.label("", font_size, color)
	caption.add_theme_font_override("font", screen_font)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.clip_text = true
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.horizontal_alignment = alignment
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_constant_override("outline_size", 3)
	caption.add_theme_color_override("font_outline_color", Color("#15120b"))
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
	track.bg_color = Color("#041a13")
	track.border_color = Color("#d2ab5a")
	track.set_border_width_all(1)
	track.set_corner_radius_all(14)
	bar.add_theme_stylebox_override("background", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#2b8a49")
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

func setup_chat():
	panel(Rect2(48, 1235, 845, 214), reference_panel("chat"))
	var input_outline := circle_style()
	input_outline.bg_color = Color("#03291cec")
	input_outline.set_corner_radius_all(31)
	panel(Rect2(77, 1361, 702, 65), input_outline)
	panel(Rect2(787, 1361, 83, 65), reference_panel("chat"))
	reference_icon(19, Rect2(803, 1378, 48, 42))
	for index in range(CHAT_ROWS):
		var top := 1245.0 + index * 28.0
		var icon := reference_icon(20, Rect2(88, top + 1, 31, 26))
		icon.visible = index == 0
		chat_row_icons.append(icon)
		if index > 0:
			var divider := panel(Rect2(88, top - 1, 765, 1), divider_style())
			divider.modulate.a = 0.35
			divider.hide()
			chat_row_dividers.append(divider)
		var line := RichTextLabel.new()
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.scroll_active = false
		line.clip_contents = true
		line.add_theme_font_override("normal_font", screen_font)
		line.add_theme_font_override("bold_font", headline_font)
		line.add_theme_font_size_override("normal_font_size", 23)
		line.add_theme_font_size_override("bold_font_size", 23)
		line.add_theme_color_override("default_color", IVORY)
		place(line, Rect2(136, top + 1, 721, 27))
		chat_lines.append(line)
	chat_open_button = hit(Rect2(78, 1241, 784, 116), "Открыть текстовый чат", game.online_page.bind("chat"))
	chat_open_button.disabled = not game.text_chat_enabled
	chat_input = LineEdit.new()
	chat_input.placeholder_text = "Написать сообщение…"
	chat_input.max_length = 1000
	chat_input.add_theme_font_override("font", screen_font)
	chat_input.add_theme_font_size_override("font_size", 26)
	chat_input.add_theme_color_override("font_color", IVORY)
	chat_input.add_theme_color_override("font_placeholder_color", Color("#e0d5bb"))
	for state in ["normal", "read_only"]:
		chat_input.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var input_focus := StyleBoxFlat.new()
	input_focus.draw_center = false
	input_focus.border_color = Color("#dcb666")
	input_focus.set_border_width_all(1)
	input_focus.set_corner_radius_all(20)
	chat_input.add_theme_stylebox_override("focus", input_focus)
	place(chat_input, Rect2(104, 1367, 651, 54))
	chat_input.mouse_filter = Control.MOUSE_FILTER_STOP
	chat_input.text_submitted.connect(func(_value): send_message())
	chat_send = hit(Rect2(788, 1361, 83, 68), "Отправить сообщение", send_message)
	if not game.text_chat_enabled:
		set_chat_line(0,"Текстовый чат выключен в настройках")
		chat_input.editable = false
		chat_send.disabled = true
		return
	if VisualPreview.active() and not VisualPreview.web():
		set_chat_line(0, "Чат недоступен в локальном предпросмотре")
		chat_input.editable = false
		chat_send.disabled = true
		return
	var f := FileAccess.open("user://chat_mutes.json", FileAccess.READ)
	if f:
		var stored = JSON.parse_string(f.get_as_text())
		if stored is Array:
			muted_authors = stored
	var timer := Timer.new()
	timer.wait_time = 8.0
	timer.autostart = true
	timer.timeout.connect(refresh_chat)
	add_child(timer)
	refresh_chat()

func refresh_chat():
	if chat_busy:
		return
	if VisualPreview.web():
		if chat_messages.is_empty():
			set_chat_line(0, "Пока нет сообщений")
		return
	chat_busy = true
	var api: Node = game.online_client
	if chat_room == 0:
		var membership: Dictionary = await api.call_rpc("city_my_progress")
		if membership.ok and membership.data is Array and not membership.data.is_empty():
			var row: Dictionary = membership.data[0]
			if str(row.get("city_name", "")) == game.city:
				chat_room = int(CHAT.ROOM_IDS.get(str(row.get("city_id", "")), 0))
	if chat_room == 0:
		set_chat_line(0, "Откройте чат, чтобы подключить город")
		chat_busy = false
		return
	var response: Dictionary = await api.call_rpc("game_chat_messages_v2", {"p_room_id": chat_room, "p_limit": 30})
	chat_busy = false
	if response.ok and response.data is Array:
		chat_messages = response.data.filter(func(row): return row is Dictionary and str(row.get("author", "")) not in muted_authors)
		render_messages()
	elif chat_messages.is_empty():
		set_chat_line(0, "Не удалось загрузить сообщения")

func render_messages():
	var shown := mini(CHAT_ROWS, chat_messages.size())
	for index in range(CHAT_ROWS):
		var has_message := index < shown
		chat_row_icons[index].visible = index == 0 or has_message
		if index > 0:
			chat_row_dividers[index - 1].visible = has_message
		if has_message:
			var message: Dictionary = chat_messages[index]
			set_chat_line(index, str(message.get("body", "")), str(message.get("author_name", "Игрок")))
		else:
			set_chat_line(index, "Пока нет сообщений" if index == 0 else "")

func set_chat_line(index: int, message: String, author: String = ""):
	var line := chat_lines[index]
	line.clear()
	if not author.is_empty():
		line.push_color(GOLD)
		line.push_bold()
		line.add_text(author.replace("\n", " ") + ": ")
		line.pop()
		line.pop()
	line.add_text(message.replace("\n", " "))


func send_message():
	var message := chat_input.text.strip_edges()
	if message.is_empty() or chat_busy:
		return
	if VisualPreview.web():
		chat_messages.push_front({"author_name": game.nickname, "body": message})
		chat_input.clear()
		render_messages()
		return
	if chat_room == 0:
		game.online_page("chat")
		return
	chat_busy = true
	chat_send.disabled = true
	var result: Dictionary = await game.online_client.call_rpc("game_public_send_message", {"p_room_id": chat_room, "p_body": message})
	chat_send.disabled = false
	chat_busy = false
	if result.ok:
		if chat_input.text.strip_edges() == message:
			chat_input.clear()
		refresh_chat()
	else:
		game.notify(str(result.get("error", "Не удалось отправить сообщение")))

func update_values():
	fitted_field("player", game.nickname if not game.nickname.is_empty() and not VisualPreview.active() else "Игрок")
	fitted_field("city", game.city)
	fields.level.text = "• Ур. %d" % game.player_level()
	fitted_field("coins", game.format_number(game.coins))
	fitted_field("taps", game.format_number(game.taps))
	fitted_field("income", "+" + game.format_number(game.passive_income()) + " /с")
	fields.stage.text = "Этап %d из 20" % game.stage
	fitted_field("stage_name", game.STAGES[game.stage - 1])
	stage_meter.value = game.stage_progress()
	fields.stage_progress.text = "%d%%" % roundi(stage_meter.value)
	fields.energy.text = "%s / %s" % [game.format_number(int(game.energy)), game.format_number(game.capacity)]
	fields.power.text = "Ур. %d" % game.power
	fields.price.text = game.format_number(game.power * 100)
	upgrade_button.disabled = game.coins < game.power * 100
	fields.energy_level.text = "Ур. %d" % (1 + floori(float(game.capacity - 400) / 50))
	update_construction()
	voice_join.tooltip_text = "Выйти из голосового чата" if game.voice_session.active() else "Войти в голосовой чат"
	voice_join.disabled = not game.voice_chat_enabled or not game.voice_session.available()
	voice_mic.disabled = not game.voice_chat_enabled or not game.voice_session.connected()
	var mic_on: bool = game.voice_session.mic_enabled()
	voice_mic.tooltip_text = "Выключить микрофон" if mic_on else "Включить микрофон"
	mic_icon.texture = unmuted_mic_art if mic_on else muted_mic_art
	fields.notice.text = game.toast.text if game.toast.visible else ""

func update_construction():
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
	var funded: int = game.funded_building(key)
	var cost: int = game.building_stage_cost(key)
	build_meter.max_value = cost
	build_meter.value = cost if completed else funded
	fields.build_progress.text = "Завершено" if completed else "%s / %s" % [
		game.format_number(funded), game.format_number(cost)]
	fields.contribute.text = "Готово" if completed else (
		"Внести %s" % game.format_number(payment) if payment > 0 else "Нет монет")
	contribute_button.disabled = payment <= 0 or completed
