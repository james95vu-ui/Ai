extends VBoxContainer

signal selected(city: String)
signal confirmed
signal back_requested
signal retry_requested

const BG := Color("#061f2a")
const LINE := Color("#315563")
const PANEL := Color("#0e2935")
const ROW := Color("#0e2c38")
const PALE := Color("#f4e7cd")
const MUTED := Color("#acc9d4")
const AMBER := Color("#fbb43f")
const TEAL := Color("#2bd1cb")
const FONT := preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")
const BOLD := preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")

const AMBER_SURFACE = preload("res://ui/onboarding_city_icons/amber-button.svg")
const PICKED_SURFACE = preload("res://ui/onboarding_city_icons/selected-city.svg")
const ROW_SURFACE = preload("res://ui/onboarding_city_icons/city-row.svg")
const CARD_SURFACE = preload("res://ui/onboarding_city_icons/city-card.svg")
const ICONS := {
	"search": preload("res://ui/onboarding_city_icons/search.svg"),
	"rank": preload("res://ui/onboarding_city_icons/rank.svg"),
	"people": preload("res://ui/onboarding_city_icons/people.svg"),
	"online": preload("res://ui/onboarding_city_icons/online.svg"),
	"list": preload("res://ui/onboarding_city_icons/list.svg"),
	"back": preload("res://ui/onboarding_city_icons/back.svg"),
	"check": preload("res://ui/onboarding_city_icons/check.svg"),
	"compare": preload("res://ui/onboarding_city_icons/compare.svg"),
	"trend": preload("res://ui/onboarding_city_icons/trend.svg"),
	"info": preload("res://ui/onboarding_city_icons/info.svg")
}

var names: Array[String] = []
var stats := {}
var chosen := ""
var query := ""
var by_members := true
var detail_open := false
var stats_state := "loading"
var can_retry := false
var rows: VBoxContainer
var list_scroll: ScrollContainer
var details: Button
var choose: Button
var status: Label
var retry: Button
var saved_scroll := 0
var heavy: FontVariation

func set_cities(available: Array, current: String) -> void:
	names.clear()
	for city in available:
		names.append(str(city))
	chosen = current if names.has(current) else ""
	if not detail_open:
		_refresh_rows()

func set_statistics(payload: Variant, available: bool) -> void:
	stats.clear()
	stats_state = "ready" if available and payload is Array else "unavailable"
	if stats_state == "ready":
		for entry in payload:
			if not entry is Dictionary:
				continue
			var key := str(entry.get("city_name", ""))
			var members := _count(entry.get("member_count"))
			var active := _count(entry.get("online_count"))
			if not key.is_empty():
				stats[key] = {"members": members, "online": active}
	if detail_open:
		show_details()
	else:
		_update_status()
		_refresh_rows()

func _count(x: Variant) -> int:
	if x is int or x is float:
		return int(x) if x >= 0 else -1
	if x is String and x.is_valid_int():
		return int(x) if int(x) >= 0 else -1
	return -1

func show_comparison() -> void:
	detail_open = false
	_reset_surface()
	_spacer(self, 22)
	var heading := _vertical(self, 2)
	heading.add_child(_label("Возрождение ЧР", 40, PALE, true, HORIZONTAL_ALIGNMENT_CENTER))
	heading.add_child(_label("Стратегия развития городов", 24, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER))
	_spacer(self, 4)
	_divider(self)
	add_child(_label("Выбери город", 48, PALE, true))
	add_child(_label("Присоединись к команде и развивай свой город.", 25, PALE))
	var tabs := _horizontal(self, 10)
	_tab(tabs, "По числу игроков", _sort.bind(true), by_members, "rank")
	_tab(tabs, "По названию", _sort.bind(false), not by_members, "list")
	var field := LineEdit.new()
	field.placeholder_text = "Найти город"
	field.text = query
	field.clear_button_enabled = true
	field.custom_minimum_size.y = 60
	field.add_theme_font_override("font", FONT)
	field.add_theme_font_size_override("font_size", 25)
	field.add_theme_color_override("font_color", PALE)
	field.add_theme_color_override("font_placeholder_color", MUTED)
	_flat_field(field)
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.text_changed.connect(_search)
	var search_shell := PanelContainer.new()
	search_shell.add_theme_stylebox_override("panel", _style(PANEL, LINE, 16, 10))
	add_child(search_shell)
	var search_row := _horizontal(search_shell, 7)
	search_row.add_child(_glyph("search", MUTED, 27))
	search_row.add_child(field)
	var columns := _horizontal(self, 10)
	var rank_col := _label("Место", 21, PALE, true, HORIZONTAL_ALIGNMENT_CENTER)
	rank_col.custom_minimum_size.x = 82
	columns.add_child(rank_col)
	var city_col := _label("Город", 23, PALE, true)
	city_col.size_flags_horizontal = SIZE_EXPAND_FILL
	columns.add_child(city_col)
	var count_col := _label("Игроки", 23, PALE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	count_col.custom_minimum_size.x = 112
	columns.add_child(count_col)
	var online_col := _label("В сети", 22, PALE, true, HORIZONTAL_ALIGNMENT_CENTER)
	online_col.custom_minimum_size.x = 116
	columns.add_child(online_col)
	_spacer(self, 9)
	list_scroll = ScrollContainer.new()
	list_scroll.name = "CitySelectionList"
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	list_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	list_scroll.custom_minimum_size.y = 230
	add_child(list_scroll)
	rows = _vertical(list_scroll, 6)
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	var status_chip := PanelContainer.new()
	status_chip.size_flags_horizontal = SIZE_SHRINK_BEGIN
	status_chip.custom_minimum_size.x = 478
	status_chip.add_theme_stylebox_override("panel", _style(Color("#0c2933"), Color("#0c2933"), 18, 8))
	add_child(status_chip)
	var status_row := _horizontal(status_chip, 8)
	status_row.add_child(_glyph("info", MUTED, 22))
	status = _label("", 20, MUTED)
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	status_row.add_child(status)
	retry = _button(self, "Повторить подключение", func(): retry_requested.emit(), false, 60)
	retry.visible = can_retry
	var actions := _horizontal(self, 12)
	details = _button(actions, "Подробнее", show_details, false, 90)
	choose = _button(actions, "Выбрать город", _confirm, true, 96)
	details.size_flags_stretch_ratio = 0.9
	choose.size_flags_stretch_ratio = 1.1
	_spacer(self, 19)
	_update_status()
	_refresh_rows()
	list_scroll.set_deferred("scroll_vertical", saved_scroll)

func show_details() -> void:
	if not names.has(chosen):
		return
	if is_instance_valid(list_scroll) and not detail_open:
		saved_scroll = list_scroll.scroll_vertical
	detail_open = true
	_reset_surface()
	_spacer(self, 77)
	var title_row := _horizontal(self, 12)
	var back_button := _button(title_row, "", show_comparison, false, 52)
	back_button.icon = ICONS.back
	back_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back_button.add_theme_constant_override("icon_max_width", 30)
	back_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	back_button.custom_minimum_size.x = 60
	back_button.size_flags_horizontal = SIZE_SHRINK_BEGIN
	back_button.accessibility_name = "Назад к списку городов"
	var title := _label(chosen, 49, PALE, true, HORIZONTAL_ALIGNMENT_CENTER)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title_row.add_child(title)
	add_child(_label("Команда города", 25, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER))
	_spacer(self, 15)
	var entry: Dictionary = stats.get(chosen, {})
	var metrics := _horizontal(self, 12)
	var rank := _member_rank(chosen)
	_metric(metrics, "Место", "№%d" % rank if rank > 0 else "—", "rank")
	_metric(metrics, "Игроки", _number(int(entry.get("members", -1))), "people")
	_metric(metrics, "Сейчас в игре", _number(int(entry.get("online", -1))), "online")
	var chart := _panel(self)
	chart.get_parent().size_flags_vertical = SIZE_EXPAND_FILL
	chart.get_parent().size_flags_stretch_ratio = 2.8
	chart.add_theme_constant_override("separation", 12)
	var chart_head := _horizontal(chart, 12)
	var chart_title := _label("Игроки по городам", 30, PALE, true)
	chart_title.size_flags_horizontal = SIZE_EXPAND_FILL
	chart_head.add_child(chart_title)
	var chart_units := _label("участники", 20, MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT)
	chart_units.autowrap_mode = TextServer.AUTOWRAP_OFF
	chart_units.custom_minimum_size.x = 115
	chart_head.add_child(chart_units)
	var comparable: Array[String] = []
	for n in stats:
		if int(stats[n].get("members", -1)) >= 0:
			comparable.append(n)
	comparable.sort_custom(_members_compare)
	var displayed := comparable.slice(0, 3)
	if chosen in comparable and chosen not in displayed:
		displayed[displayed.size() - 1] = chosen
	if displayed.is_empty():
		chart.add_child(_label("Нет подтверждённых данных об игроках.", 23, MUTED))
	else:
		var step := _graph_step(int(stats[comparable[0]].members))
		var plot := _vertical(chart, 3)
		plot.size_flags_vertical = SIZE_EXPAND_FILL
		for n in displayed:
			var item := _horizontal(plot, 12)
			item.size_flags_vertical = SIZE_EXPAND_FILL
			var city_label := _label(n, 22, PALE, n == chosen)
			city_label.custom_minimum_size = Vector2(189, 57)
			city_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			item.add_child(city_label)
			var count := int(stats[n].members)
			item.add_child(_chart_bar(step, count, TEAL))
			var value := _label(_number(count), 21, PALE, true, HORIZONTAL_ALIGNMENT_RIGHT)
			value.custom_minimum_size.x = 76
			value.autowrap_mode = TextServer.AUTOWRAP_OFF
			value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			item.add_child(value)
		var axis := _horizontal(chart, 12)
		var offset := Control.new()
		offset.custom_minimum_size.x = 189
		axis.add_child(offset)
		var tick_box := Control.new()
		tick_box.custom_minimum_size.y = 25
		tick_box.size_flags_horizontal = SIZE_EXPAND_FILL
		axis.add_child(tick_box)
		for i in range(5):
			var tick := _label(_number(step*i), 15, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
			tick.autowrap_mode = TextServer.AUTOWRAP_OFF
			tick_box.add_child(tick)
			tick.anchor_left = i * 0.25
			tick.anchor_right = i * 0.25
			tick.offset_left = -37
			tick.offset_right = 37
		var units := _label("Игроки", 16, MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT)
		units.custom_minimum_size.x = 76
		axis.add_child(units)
	var note_bg := PanelContainer.new()
	note_bg.add_theme_stylebox_override("panel", _style(PALE, PALE, 13, 16))
	add_child(note_bg)
	var note := _label("Место города зависит от числа игроков в его команде.", 26, BG, true)
	note.custom_minimum_size.y = 90
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var note_row := _horizontal(note_bg, 14)
	note_row.add_child(_glyph("trend", BG, 46))
	note.size_flags_horizontal = SIZE_EXPAND_FILL
	note_row.add_child(note)
	var compare := _panel(self)
	var action := _horizontal(compare, 12)
	action.add_child(_glyph("compare", MUTED, 35))
	var msg := _label("Сравнить с другими городами", 23, PALE)
	msg.size_flags_horizontal = SIZE_EXPAND_FILL
	action.add_child(msg)
	var compare_button := _button(action, "Сравнить", show_comparison, false, 68)
	compare_button.size_flags_horizontal = SIZE_SHRINK_END
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	gap.size_flags_stretch_ratio = 0.35
	add_child(gap)
	_button(self, "Выбрать " + chosen, _confirm, true, 96)
	_spacer(self, 19)

func show_membership_error(message: String) -> void:
	can_retry = true
	if not detail_open:
		status.text = message
		retry.show()

func show_membership_ready() -> void:
	can_retry = false
	if not detail_open:
		retry.hide()
		_update_status()

func go_back() -> void:
	if detail_open:
		show_comparison()
	else:
		back_requested.emit()

func _confirm() -> void:
	if names.has(chosen):
		confirmed.emit()

func _select(value: String) -> void:
	if not names.has(value):
		return
	chosen = value
	selected.emit(value)
	_refresh_rows()

func _search(value: String) -> void:
	query = value
	list_scroll.scroll_vertical = 0
	_refresh_rows()

func _sort(value: bool) -> void:
	if by_members == value:
		return
	by_members = value
	saved_scroll = 0
	show_comparison()

func _members_compare(a: String, b: String) -> bool:
	var aa := int(stats.get(a, {}).get("members", -1))
	var bb := int(stats.get(b, {}).get("members", -1))
	return a.naturalnocasecmp_to(b) < 0 if aa == bb else aa > bb

func _refresh_rows() -> void:
	if not is_instance_valid(rows) or not rows.is_inside_tree() or not is_instance_valid(details):
		return
	for node in rows.get_children():
		rows.remove_child(node)
		node.queue_free()
	var sorted := names.duplicate()
	if by_members:
		sorted.sort_custom(_members_compare)
	else:
		sorted.sort_custom(func(a: String, b: String): return a.naturalnocasecmp_to(b) < 0)
	var highest_online := 1
	for n in names:
		highest_online = maxi(highest_online, int(stats.get(n, {}).get("online", -1)))
	var needle := query.strip_edges().to_lower()
	var shown := 0
	for n in sorted:
		if not needle.is_empty() and not n.to_lower().contains(needle):
			continue
		shown += 1
		var active: bool = n == chosen
		var btn := _button(rows, "", _select.bind(n), false, 92)
		btn.name = "CityRow" + str(shown)
		btn.accessibility_name = n
		btn.add_theme_stylebox_override("normal", _surface(PICKED_SURFACE if active else ROW_SURFACE, 17, 14))
		var content := HBoxContainer.new()
		content.mouse_filter = MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation", 13)
		btn.add_child(content)
		content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		content.offset_left = 17
		content.offset_right = -13
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		var rank := _member_rank(n)
		var rank_label := _label(_number(rank), 25, AMBER if active else PALE, true, HORIZONTAL_ALIGNMENT_CENTER)
		rank_label.custom_minimum_size.x = 61
		rank_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		content.add_child(rank_label)
		var item := _label(n, 26, PALE, true)
		item.size_flags_horizontal = SIZE_EXPAND_FILL
		item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		content.add_child(item)
		var entry: Dictionary = stats.get(n, {})
		var count := int(entry.get("members", -1))
		var online := int(entry.get("online", -1))
		var participants := _horizontal(content, 6)
		participants.custom_minimum_size.x = 94
		participants.alignment = BoxContainer.ALIGNMENT_CENTER
		participants.add_child(_glyph("people", Color("#a1d9e3"), 26))
		var amount := _label(_number(count), 22, PALE, true, HORIZONTAL_ALIGNMENT_CENTER)
		amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		amount.autowrap_mode = TextServer.AUTOWRAP_OFF
		participants.add_child(amount)
		var presence := _vertical(content, 4)
		presence.custom_minimum_size.x = 99
		presence.alignment = BoxContainer.ALIGNMENT_CENTER
		presence.accessibility_name = "Число игроков в сети относительно самого активного города."
		presence.add_child(_label(_number(online), 22, PALE, true, HORIZONTAL_ALIGNMENT_CENTER))
		if online >= 0:
			presence.add_child(_bar(highest_online, online, TEAL, 11))
		var mark := _glyph("check", Color.WHITE, 28)
		mark.self_modulate.a = 1.0 if active else 0.0
		content.add_child(mark)
	if shown == 0:
		rows.add_child(_label("Города не найдены." if not names.is_empty() else "Получаем список городов…", 24, MUTED))
	details.disabled = not names.has(chosen) or (not needle.is_empty() and not chosen.to_lower().contains(needle))
	choose.disabled = details.disabled

func _update_status() -> void:
	if not is_instance_valid(status) or can_retry:
		return
	match stats_state:
		"loading": status.text = "Загружаем статистику…"
		"unavailable": status.text = "Статистика недоступна. Город всё равно можно выбрать."
		_: status.text = "Место по числу игроков · Данные сервера"

func _graph_step(maximum: int) -> int:
	var raw := maxf(1.0, maximum / 4.0)
	var unit := pow(10.0, floor(log(raw) / log(10.0)))
	for multiple in [1.0, 2.0, 2.5, 4.0, 5.0, 6.0, 7.5, 10.0]:
		if float(multiple) * unit >= raw:
			return maxi(1, ceili(float(multiple) * unit))
	return maxi(1, ceili(raw))

func _chart_bar(step: int, count: int, tint: Color) -> Control:
	var track := Control.new()
	track.size_flags_horizontal = SIZE_EXPAND_FILL
	track.mouse_filter = MOUSE_FILTER_IGNORE
	for i in range(5):
		var grid := ColorRect.new()
		grid.color = LINE if i == 0 else Color("#254c5e")
		grid.mouse_filter = MOUSE_FILTER_IGNORE
		track.add_child(grid)
		grid.anchor_left = i * 0.25
		grid.anchor_right = i * 0.25
		grid.anchor_bottom = 1.0
		grid.offset_right = 1.0
	var fill := Panel.new()
	fill.mouse_filter = MOUSE_FILTER_IGNORE
	fill.add_theme_stylebox_override("panel", _style(tint, tint, 4, 0))
	fill.visible = count > 0
	track.add_child(fill)
	fill.anchor_right = clampf(float(count) / float(step * 4), 0.0, 1.0)
	fill.anchor_top = 0.5
	fill.anchor_bottom = 0.5
	fill.offset_top = -14
	fill.offset_bottom = 14
	return track

func _member_rank(value: String) -> int:
	var count := int(stats.get(value, {}).get("members", -1))
	if count < 0:
		return -1
	var rank := 1
	for n in stats:
		if int(stats[n].get("members", -1)) > count:
			rank += 1
	return rank

func _spacer(parent: Control, height: int) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = height
	space.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(space)

func _number(x: int) -> String:
	if x < 0:
		return "—"
	var s := str(x)
	for idx in range(s.length() - 3, 0, -3):
		s = s.insert(idx, " ")
	return s

func _reset_surface() -> void:
	for node in get_children():
		remove_child(node)
		node.queue_free()
	add_theme_constant_override("separation", 17)
	size_flags_vertical = SIZE_EXPAND_FILL

func _style(bg: Color, border: Color, radius: int, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_corner_radius_all(radius)
	box.set_border_width_all(2)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		box.set_content_margin(side, margin)
	return box

func _surface(texture: Texture2D, edge: int, padding: int) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = texture
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		box.set_texture_margin(side, edge)
		box.set_content_margin(side, padding)
	return box

func _bold_font() -> Font:
	if heavy == null:
		heavy = FontVariation.new()
		heavy.base_font = BOLD
		heavy.variation_embolden = 0.35
	return heavy

func _label(value: String, px: int, tone: Color, bold := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", tone)
	label.add_theme_font_override("font", _bold_font() if bold else FONT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label

func _button(parent: Control, caption: String, action: Callable, primary: bool, height: int) -> Button:
	var btn := Button.new()
	btn.text = caption
	btn.custom_minimum_size.y = height
	btn.size_flags_horizontal = SIZE_EXPAND_FILL
	btn.add_theme_font_override("font", _bold_font())
	btn.add_theme_font_size_override("font_size", 25)
	btn.add_theme_color_override("font_color", BG if primary else PALE)
	btn.add_theme_color_override("font_hover_color", BG if primary else PALE)
	btn.add_theme_color_override("font_pressed_color", BG if primary else PALE)
	btn.add_theme_color_override("font_disabled_color", MUTED.darkened(0.35))
	for kind in ["normal", "hover", "pressed", "disabled"]:
		var bg := AMBER if primary else PANEL
		if kind == "hover":
			bg = bg.lightened(0.10)
		elif kind == "pressed":
			bg = bg.darkened(0.16)
		elif kind == "disabled":
			bg = PANEL.darkened(0.12)
		btn.add_theme_stylebox_override(kind, _surface(AMBER_SURFACE, 22, 10) if primary and kind == "normal" else _style(bg, AMBER if primary and kind != "disabled" else LINE, 17, 10))
	var focus := _style(Color.TRANSPARENT, TEAL, 12, 0)
	btn.add_theme_stylebox_override("focus", focus)
	parent.add_child(btn)
	btn.pressed.connect(action)
	return btn

func _horizontal(parent: Control, spacing: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", spacing)
	parent.add_child(box)
	return box

func _vertical(parent: Control, spacing: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", spacing)
	parent.add_child(box)
	return box

func _panel(parent: Control) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _surface(CARD_SURFACE, 20, 17))
	parent.add_child(panel)
	return _vertical(panel, 12)

func _tab(parent: Control, caption: String, action: Callable, is_selected: bool, icon_key: String) -> void:
	var tab := _button(parent, caption, action, false, 62)
	var color := BG if is_selected else MUTED
	for state in ["normal", "hover", "pressed"]:
		var bg := PALE if is_selected else PANEL
		if state == "hover":
			bg = bg.lightened(0.06)
		elif state == "pressed":
			bg = bg.darkened(0.10)
		tab.add_theme_stylebox_override(state, _style(bg, PALE if is_selected else LINE, 12, 10))
	tab.add_theme_color_override("font_color", color)
	tab.add_theme_color_override("font_hover_color", color)
	tab.add_theme_color_override("font_pressed_color", color)
	tab.icon = ICONS[icon_key]
	tab.add_theme_color_override("icon_normal_color", color)
	tab.add_theme_color_override("icon_hover_color", color)
	tab.add_theme_color_override("icon_pressed_color", color)
	tab.add_theme_constant_override("icon_max_width", 26)
	tab.add_theme_constant_override("h_separation", 10)

func _glyph(key: String, tone: Color, pixels: int) -> TextureRect:
	var glyph := TextureRect.new()
	glyph.texture = ICONS[key]
	glyph.custom_minimum_size = Vector2(pixels,pixels)
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.size_flags_horizontal = SIZE_SHRINK_CENTER
	glyph.size_flags_vertical = SIZE_SHRINK_CENTER
	glyph.self_modulate = tone
	glyph.mouse_filter = MOUSE_FILTER_IGNORE
	return glyph

func _flat_field(field: LineEdit) -> void:
	var transparent := StyleBoxEmpty.new()
	transparent.set_content_margin(SIDE_LEFT, 4)
	transparent.set_content_margin(SIDE_RIGHT, 5)
	for state in ["normal", "focus", "read_only"]:
		field.add_theme_stylebox_override(state, transparent)

func _metric(parent: Control, title: String, value: String, icon: String) -> void:
	var metric := _panel(parent)
	metric.get_parent().custom_minimum_size.y = 199
	metric.alignment = BoxContainer.ALIGNMENT_CENTER
	metric.add_child(_glyph(icon, Color("#99dce5"), 34))
	metric.add_child(_label(title, 23, MUTED, true, HORIZONTAL_ALIGNMENT_CENTER))
	metric.add_child(_label(value, 38, PALE, true, HORIZONTAL_ALIGNMENT_CENTER))

func _bar(maximum: int, count: int, tint: Color, height: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = maximum
	bar.value = count
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", _style(ROW.lightened(0.12), ROW.lightened(0.12), 4, 0))
	bar.add_theme_stylebox_override("fill", _style(tint, tint, 4, 0))
	return bar

func _divider(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = LINE
	line.custom_minimum_size.y = 2
	line.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(line)