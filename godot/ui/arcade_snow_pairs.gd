extends VBoxContainer

signal completed(moves: Array[int])

const CARD_COUNT := 12
const ICON_COUNT := 6
const FACE_COLORS := [Color("#8cecff"), Color("#75e4c3"), Color("#ff9d8d"), Color("#ffd079"), Color("#dbc0ff"), Color("#abd2ff")]
const ICON_PARTS := [
	'<path d="M32 9v46M12 20l40 24M12 44l40-24M25 14l7 6 7-6M25 50l7-6 7 6M13 28l9-2-2-9M51 36l-9 2 2 9M13 36l9 2-2 9M51 28l-9-2 2-9"/>',
	'<path d="M32 9 18 28h7L14 44h36L39 28h7L32 9zM32 44v11M24 55h16"/><path d="M21 39l7 2 8-3 7 2"/>',
	'<path d="M20 49V23c0-7 4-11 9-11 6 0 9 4 9 10v10l5-4c5-3 10 2 7 7L42 49zM19 48h24v7H19z"/><path d="M25 22c1-3 3-4 5-4"/>',
	'<path d="M25 15a7 7 0 0 1 14 0m-16 7h18l6 8H17l6-8zm-3 8h24l-3 22H23l-3-22zm1 22h22m-18 4h14"/><path d="M32 34c-5 5-7 7-5 10 2 4 8 4 10 0 2-3-1-6-5-10z"/>',
	'<path d="m32 9 6.6 14.2 15.4 2-11.3 10.4 2.9 15.1L32 43.1l-13.6 7.6 2.9-15.1L10 25.2l15.4-2L32 9z"/><path d="M32 24v12m-6-6h12"/>',
	'<path d="M18 29 32 12l14 17H18zm6 0-3 24h22l-3-24M15 54h34M30 35h4v5h-4zM30 47h4v6"/><path d="M21 24h22M25 19h14"/>'
]

var _board: Array[int] = []
var _matched: Array[bool] = []
var _moves: Array[int] = []
var _cards: Array[Button] = []
var _card_icons: Array[TextureRect] = []
var _card_marks: Array[TextureRect] = []
var _back_texture: Texture2D
var animations_enabled := true
var _textures: Array[Texture2D] = []
var _styles: Dictionary = {}
var _first := -1
var _second := -1
var _pairs := 0
var _round_id := 0
var _locked := false
var _finished := false
var _grid: GridContainer
var _counter: Label
var _pair_count: Label
var _progress: ProgressBar
var _status: Label
var _status_panel: PanelContainer

func setup(board: Array) -> void:
	_round_id += 1
	_board.clear()
	_matched.clear()
	_moves.clear()
	_first = -1
	_second = -1
	_pairs = 0
	_locked = false
	_finished = false
	var values: Array[int] = []
	var counts: Array[int] = [0,0,0,0,0,0]
	if board.size() == CARD_COUNT:
		for value in board:
			if not value is int or value < 0 or value >= ICON_COUNT:
				break
			values.append(value)
			counts[value] += 1
		if values.size() == CARD_COUNT and counts == [2,2,2,2,2,2]:
			_board.assign(values)
			_matched.resize(CARD_COUNT)
			_matched.fill(false)
	if is_instance_valid(_grid):
		_render()
		_set_status("Открой две карточки" if not _board.is_empty() else "Карточки недоступны", Color("#aec6e5"))

func _ready() -> void:
	add_theme_constant_override("separation", 13)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_styles = {
		"back": _surface(Color("#162a46"), Color("#506e94"), 14, 2),
		"hover": _surface(Color("#244366"), Color("#a8d1ff"), 14, 2),
		"face": _surface(Color("#1b3d59"), Color("#85cfec"), 14, 2),
		"mismatch": _surface(Color("#452d40"), Color("#eea291"), 14, 2),
		"match": _surface(Color("#153b39"), Color("#79d3b3"), 14, 2),
		"focus": _surface(Color.TRANSPARENT, Color("#f1dc99"), 14, 2),
	}
	for i in range(ICON_COUNT):
		var color: String = FACE_COLORS[i].to_html(false)
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 64 64"><circle cx="32" cy="32" r="29" fill="#%s" fill-opacity="0.13"/><g fill="none" stroke="#%s" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % [color,color,ICON_PARTS[i]]
		var image := Image.new()
		image.load_svg_from_string(svg)
		_textures.append(ImageTexture.create_from_image(image))

	var back_image := Image.new()
	back_image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="56" height="56" viewBox="0 0 64 64"><path d="M32 6l26 26-26 26L6 32z" fill="#435f87" fill-opacity="0.22" stroke="#6888af" stroke-width="2"/><path d="M32 17v30M19 24l26 16M19 40l26-16M27 21l5 4 5-4M27 43l5-4 5 4" fill="none" stroke="#b0d1ee" stroke-width="2.4" stroke-linecap="round"/></svg>')
	_back_texture = ImageTexture.create_from_image(back_image)

	var heading := _label("СНЕЖНЫЕ ПАРЫ", 26, Color("#edf6ff"))
	heading.name = "SnowPairsTitle"
	add_child(heading)
	var description := _label("Запоминай значки и найди все шесть пар.", 15, Color("#b7cde4"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(description)

	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override("separation", 8)
	add_child(metrics)
	_pair_count = _metric(metrics, "НАЙДЕНО ПАР", Color("#a6f1db"))
	_counter = _metric(metrics, "ХОДЫ", Color("#f6dfaa"))

	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.max_value = ICON_COUNT
	_progress.custom_minimum_size.y = 9
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.add_theme_stylebox_override("background", _surface(Color("#192a43"), Color("#425a79"), 5, 1))
	_progress.add_theme_stylebox_override("fill", _surface(Color("#7acfae"), Color("#acf1d2"), 5, 1))
	add_child(_progress)

	_grid = GridContainer.new()
	_grid.name = "SnowPairsBoard"
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 7)
	_grid.add_theme_constant_override("v_separation", 7)
	add_child(_grid)
	for index in range(CARD_COUNT):
		_make_card(index)
	_status_panel = PanelContainer.new()
	_status_panel.custom_minimum_size.y = 45
	_status_panel.add_theme_stylebox_override("panel", _surface(Color("#111f33"), Color("#405773"), 11, 1))
	add_child(_status_panel)
	_status = _label("", 15, Color("#aec6e5"))
	_status.name = "SnowPairsFeedback"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_panel.add_child(_status)
	resized.connect(_fit_cards)
	_fit_cards()
	_render()
	_set_status("Открой две карточки" if not _board.is_empty() else "Карточки недоступны", Color("#aec6e5"))

func _surface(fill: Color, rim: Color, radius: int, border: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_border_width_all(border)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(5)
	return style

func _label(text: String, pixels: int, tint: Color) -> Label:
	var result := Label.new()
	result.text = text
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_color_override("font_color", tint)
	result.add_theme_font_size_override("font_size", pixels)
	return result

func _metric(parent: Control, name_text: String, tint: Color) -> Label:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", _surface(Color("#14253b"), Color("#425c7a"), 11, 1))
	parent.add_child(box)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	box.add_child(stack)
	stack.add_child(_label(name_text, 12, Color("#a6bed8")))
	var value := _label("0", 22, tint)
	stack.add_child(value)
	return value

func _make_card(index: int) -> void:
	var card := Button.new()
	card.name = "Card%d" % index
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(42, 74)
	card.pressed.connect(_pick.bind(index))
	card.add_theme_stylebox_override("focus", _styles.focus)
	_grid.add_child(card)
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 12
	icon.offset_top = 9
	icon.offset_right = -12
	icon.offset_bottom = -9
	var mark := TextureRect.new()
	mark.texture = _back_texture
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(mark)
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark.offset_left = 14
	mark.offset_top = 12
	mark.offset_right = -14
	mark.offset_bottom = -12
	_cards.append(card)
	_card_icons.append(icon)
	_card_marks.append(mark)

func _fit_cards() -> void:
	if not is_instance_valid(_grid):
		return
	var edge := clampf((size.x - 21.0) / 4.0, 42.0, 116.0)
	for card in _cards:
		card.custom_minimum_size.y = edge * 0.93

func _render() -> void:
	_counter.text = str(_moves.size() >> 1)
	_pair_count.text = "%d / %d" % [_pairs, ICON_COUNT]
	_progress.value = _pairs
	for i in range(CARD_COUNT):
		var has_value := not _board.is_empty()
		var match_visible := has_value and _matched[i]
		var open := has_value and (i == _first or i == _second)
		var style: StyleBoxFlat = _styles.match if match_visible else (_styles.mismatch if _locked and open else (_styles.face if open else _styles.back))
		var card := _cards[i]
		card.disabled = not has_value or _locked or _finished or match_visible or i == _first
		card.add_theme_stylebox_override("normal", style)
		card.add_theme_stylebox_override("disabled", style)
		card.add_theme_stylebox_override("pressed", _styles.face)
		card.add_theme_stylebox_override("hover", _styles.hover)
		_card_marks[i].visible = not match_visible and not open
		_card_icons[i].visible = open or match_visible
		if has_value and _card_icons[i].visible:
			_card_icons[i].texture = _textures[_board[i]]
			_card_icons[i].modulate = Color(1,1,1,0.82 if match_visible else 1.0)

func _set_status(message: String, tint: Color) -> void:
	_status.text = message
	_status.add_theme_color_override("font_color", tint)

func _animate_flip(index: int) -> void:
	if not animations_enabled:
		return
	var face := _card_icons[index]
	face.pivot_offset = face.size * 0.5
	face.scale.x = 0.3
	var flip := create_tween().bind_node(face)
	flip.tween_property(face, "scale:x", 1.0, 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

func _pick(index: int) -> void:
	if _board.size() != CARD_COUNT or index < 0 or index >= CARD_COUNT or _finished or _locked or _matched[index] or index == _first:
		return
	_moves.append(index)
	if _first < 0:
		_first = index
		_render()
		_animate_flip(index)
		_set_status("Где вторая такая карточка?", Color("#b7d7fa"))
		return
	if _board[_first] == _board[index]:
		_matched[_first] = true
		_matched[index] = true
		_pairs += 1
		_first = -1
		_finished = _pairs == ICON_COUNT
		_render()
		_animate_flip(index)
		if _finished:
			_set_status("Все пары найдены! Ходов: %d" % (_moves.size() >> 1), Color("#a6f1db"))
			completed.emit(_moves.duplicate())
		else:
			_set_status("Пара найдена!", Color("#a6f1db"))
		return
	_second = index
	_locked = true
	_render()
	_animate_flip(index)
	_set_status("Не пара. Запомни эти значки!", Color("#efad9a"))
	var current_round := _round_id
	await get_tree().create_timer(0.65).timeout
	if not is_inside_tree() or current_round != _round_id:
		return
	_first = -1
	_second = -1
	_locked = false
	_render()
	_set_status("Открой ещё две карточки", Color("#aec6e5"))
