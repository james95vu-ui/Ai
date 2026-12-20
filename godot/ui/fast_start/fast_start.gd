extends Control

signal submitted(player_name: String, city_name: String)
signal window_created(window: Control)

const ART := preload("res://ui/fast_start/fast_start.webp")
const CONFIRM_ART := preload("res://ui/fast_start/fast_confirm.webp")
const FONT := preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")
const DESIGN := Vector2(900,1747)
const IVORY := Color("#fff1cc")
const GOLD := Color("#ffcc67")
const DEFAULT_CITY := "Грозный"

var cities: Array = []
var selected_city := ""
var initial_name := ""
var members := {}
var ranking: Array[String] = []
var page := Control.new()
var modal: Control
var picker: Control
var name_field: LineEdit
var city_value: Label
var place_value: Label
var members_value: Label
var status: Label
var city_button: Button
var start_button: Button
var confirm_button: Button
var back_button: Button
var busy := false

func configure(choices: Array, current_city: String, current_name: String) -> void:
	cities = choices.duplicate()
	selected_city = current_city if current_city in cities else (DEFAULT_CITY if DEFAULT_CITY in cities else str(cities.front()) if not cities.is_empty() else "")
	initial_name = current_name.left(8)

func _ready() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("#031020")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(page)
	page.size = DESIGN
	place_texture(page,ART,Rect2(Vector2.ZERO,DESIGN))
	name_field = LineEdit.new()
	name_field.name = "FastStartName"
	name_field.accessibility_name = "Имя игрока"
	name_field.placeholder_text = "Введи имя"
	name_field.max_length = 8
	name_field.text = initial_name
	name_field.add_theme_font_override("font",FONT)
	name_field.add_theme_font_size_override("font_size",49)
	name_field.add_theme_color_override("font_color",IVORY)
	name_field.add_theme_color_override("font_placeholder_color",Color("#94a6bb"))
	name_field.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	name_field.add_theme_stylebox_override("focus",focus_border())
	put(page,name_field,Rect2(86,578,715,81))
	name_field.text_changed.connect(func(_value: String) -> void:
		status.hide()
		update_actions()
	)
	name_field.text_submitted.connect(func(_value: String) -> void: open_confirm())
	city_value = place_label(page,"",Rect2(185,781,545,96),48)
	city_button = art_button(page,"FastStartCity","Выбрать город",Rect2(53,781,794,96),open_picker)
	place_value = place_label(page,"",Rect2(54,977,251,63),53,HORIZONTAL_ALIGNMENT_CENTER)
	members_value = place_label(page,"",Rect2(330,977,248,63),53,HORIZONTAL_ALIGNMENT_CENTER)
	start_button = art_button(page,"FastStartBegin","Начать игру",Rect2(28,1493,844,117),open_confirm)
	status = place_label(page,"",Rect2(52,1615,796,100),29,HORIZONTAL_ALIGNMENT_CENTER)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_color_override("font_color",GOLD)
	status.hide()
	update_city()
	resized.connect(fit_page)
	fit_page()

func set_statistics(entries: Array) -> void:
	members.clear()
	ranking.clear()
	for entry in entries:
		if entry is Dictionary and entry.has("member_count") and not str(entry.get("city_name","")).is_empty():
			members[str(entry.city_name)] = maxi(0,int(entry.member_count))
	for key in members:
		ranking.append(str(key))
	ranking.sort_custom(func(a: String,b: String) -> bool:
		return a.naturalnocasecmp_to(b) < 0 if members[a] == members[b] else members[a] > members[b])
	update_city()

func fit_page() -> void:
	var zoom := minf(size.x / DESIGN.x,size.y / DESIGN.y)
	var aspect := size.x / maxf(size.y,1.0)
	page.scale = size / DESIGN if aspect >= 0.43 and aspect <= 0.60 else Vector2.ONE * zoom
	page.position = (size - DESIGN * page.scale) / 2.0

func update_city() -> void:
	if not is_instance_valid(city_value):
		return
	city_value.text = selected_city if not selected_city.is_empty() else "Выбери город"
	city_value.add_theme_font_size_override("font_size",48 if city_value.text.length() <= 15 else 37)
	city_button.accessibility_name = "Город: " + city_value.text
	place_value.text = "№ %d" % (ranking.find(selected_city)+1) if members.has(selected_city) else "—"
	members_value.text = str(members[selected_city]) if members.has(selected_city) else "—"
	update_actions()

func valid_selection() -> bool:
	var count := name_field.text.strip_edges().length()
	return count >= 2 and count <= 8 and selected_city in cities

func update_actions() -> void:
	var blocked := is_instance_valid(modal) or is_instance_valid(picker)
	name_field.editable = not blocked
	name_field.focus_mode = Control.FOCUS_NONE if blocked else Control.FOCUS_ALL
	city_button.disabled = blocked or cities.size() <= 1
	start_button.disabled = blocked or not valid_selection()

func open_picker() -> void:
	if is_instance_valid(picker) or is_instance_valid(modal) or cities.size() <= 1:
		return
	picker = shade()
	update_actions()
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel",sheet_style())
	put(picker,shell,Rect2(46,567,808,722))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",16)
	shell.add_child(stack)
	var heading := Label.new()
	heading.text = "Выбери город"
	heading.add_theme_font_override("font",FONT)
	heading.add_theme_font_size_override("font_size",48)
	heading.add_theme_color_override("font_color",IVORY)
	stack.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	stack.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var back := list_button("Вернуться")
	stack.add_child(back)
	back.pressed.connect(close_picker)
	for city in cities:
		var city_name := str(city)
		var row := list_button(("✓  " if city_name == selected_city else "") + city_name)
		list.add_child(row)
		row.pressed.connect(func() -> void:
			selected_city = city_name
			close_picker()
			update_city()
		)
	back.grab_focus()

func close_picker() -> void:
	if is_instance_valid(picker):
		picker.hide()
		picker.queue_free()
	picker = null
	update_actions()
	city_button.grab_focus()

func open_confirm() -> void:
	if not valid_selection() or is_instance_valid(modal) or is_instance_valid(picker):
		return
	name_field.release_focus()
	modal = shade()
	modal.name = "FastStartConfirmation"
	place_texture(modal,CONFIRM_ART,Rect2(39,404,822,906))
	place_label(modal,name_field.text.strip_edges(),Rect2(432,632,360,78),46)
	var selected := place_label(modal,selected_city,Rect2(432,728,360,87),54 if selected_city.length() < 12 else 33)
	selected.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	# The decorative plate is shared with the approved reference; the rule itself is live text.

	place_label(modal,"Правило переезда",Rect2(236,857,550,60),37).add_theme_color_override("font_color",GOLD)
	place_label(modal,"Переезд откроется, когда твой\nгород достигнет 5-го уровня.",Rect2(237,915,570,69),28)
	confirm_button = art_button(modal,"FastStartConfirm","Подтвердить и начать",Rect2(76,1043,750,111),confirm)
	back_button = art_button(modal,"FastStartBack","Вернуться к выбору",Rect2(84,1175,732,80),close_confirm)
	update_actions()
	back_button.grab_focus()

func close_confirm() -> void:
	if busy or not is_instance_valid(modal):
		return
	modal.hide()
	modal.queue_free()
	modal = null
	update_actions()
	start_button.grab_focus()

func confirm() -> void:
	if busy or not is_instance_valid(modal) or not valid_selection():
		return
	busy = true
	confirm_button.disabled = true
	back_button.disabled = true
	submitted.emit(name_field.text.strip_edges(),selected_city)

func fail(message: String) -> void:
	busy = false
	close_confirm()
	status.text = message
	status.show()

func go_back() -> bool:
	if is_instance_valid(picker):
		close_picker()
		return true
	if is_instance_valid(modal):
		close_confirm()
		return true
	return false

func shade() -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(0,0.015,0.035,0.67)
	put(page,rect,Rect2(Vector2.ZERO,DESIGN))
	window_created.emit(rect)
	return rect

func place_texture(parent: Control, texture: Texture2D, rect: Rect2) -> void:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(parent,picture,rect)

func place_label(parent: Control, caption: String, rect: Rect2, font_size: int, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",FONT)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",IVORY)
	put(parent,label,rect)
	return label

func art_button(parent: Control, id: String, caption: String, rect: Rect2, action: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.accessibility_name = caption
	button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	button.add_theme_stylebox_override("disabled",StyleBoxEmpty.new() if id == "FastStartCity" else button_fill(Color(0.02,0.04,0.08,0.45)))
	button.add_theme_stylebox_override("hover",button_fill(Color(1.0,0.86,0.56,0.11)))
	button.add_theme_stylebox_override("pressed",button_fill(Color(0.0,0.02,0.05,0.19)))
	button.add_theme_stylebox_override("focus",focus_border())
	button.pressed.connect(action)
	put(parent,button,rect)
	return button

func list_button(caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 96
	button.add_theme_font_override("font",FONT)
	button.add_theme_font_size_override("font_size",36)
	button.add_theme_color_override("font_color",IVORY)
	button.add_theme_stylebox_override("normal",button_fill(Color("#132f49")))
	button.add_theme_stylebox_override("hover",button_fill(Color("#294861")))
	button.add_theme_stylebox_override("focus",focus_border())
	return button

func sheet_style() -> StyleBoxFlat:
	var style := button_fill(Color("#091a2c"))
	style.set_border_width_all(3)
	style.border_color = GOLD
	style.content_margin_top = 30
	style.content_margin_bottom = 30
	style.content_margin_left = 30
	style.content_margin_right = 30
	return style

func focus_border() -> StyleBoxFlat:
	var style := button_fill(Color(0,0,0,0))
	style.set_border_width_all(3)
	style.border_color = IVORY
	return style

func button_fill(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(17)
	return style

func put(parent: Control, control: Control, rect: Rect2) -> void:
	parent.add_child(control)
	control.position = rect.position
	control.size = rect.size
