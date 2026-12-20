extends VBoxContainer

signal completed(moves: Array[int])

const SIDE := 4
const SIZE := 16
const MOVE_LIMIT := 200
const CRYSTAL := '<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 64 64"><path d="M32 5 51 18l7 23-26 17L6 41l7-23z" fill="#50badd" stroke="#baf5ff" stroke-width="2"/><path d="m32 5 13 24-13 29-19-40z" fill="#a9efff"/><path d="m45 29 13 12-26 17z" fill="#288cae"/><path d="m32 5 13 24L6 41m39-12 6-11M32 58l-9-24" fill="none" stroke="#e1fbff" stroke-width="1.5"/><path d="M9 10v12M3 16h12m39 38v8m-4-4h8" stroke="#effcff" stroke-width="2" stroke-linecap="round"/></svg>'
const THAWED := '<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 64 64"><circle cx="32" cy="33" r="13" fill="#254960" fill-opacity=".72" stroke="#426681" stroke-width="2" stroke-dasharray="3 5"/><path d="m32 28 5 5-5 5-5-5z" fill="#7faac7"/></svg>'

var _board: Array[int] = []
var _moves: Array[int] = []
var _tiles: Array[Button] = []
var _finished := false
var _counter: Label
var _status: Label
var _progress: ProgressBar
var _ice_icon: Texture2D
var _water_icon: Texture2D
var _styles: Dictionary
var animations_enabled := true


func setup(board: Array) -> void:
	_board.clear()
	_moves.clear()
	_finished = false
	if board.size() == SIZE:
		for value in board:
			if not (value is int or value is float) or (value != 0 and value != 1):
				_board.clear()
				break
			_board.append(int(value))
	_render()


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_styles = {
		"ice": _surface(Color("#22516c"), Color("#75cbe7"), 12),
		"water": _surface(Color("#152538"), Color("#42617a"), 12),
		"hover": _surface(Color("#294861"), Color("#b7e5ff"), 12),
		"down": _surface(Color("#1a3e52"), Color("#effcff"), 12),
		"focus": _surface(Color.TRANSPARENT, Color("#ffde94"), 12),
	}
	_ice_icon = _texture(CRYSTAL)
	_water_icon = _texture(THAWED)
	var instructions := _label("Растопи весь лёд: нажатие меняет клетку и её соседей по вертикали и горизонтали.", 16, Color("#cbdff3"))
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(instructions)
	_counter = _label("", 16, Color("#eefaff"))
	add_child(_counter)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.max_value = SIZE
	_progress.custom_minimum_size.y = 7
	_progress.add_theme_stylebox_override("background", _surface(Color("#1a2e47"), Color("#416080"), 4, 1))
	_progress.add_theme_stylebox_override("fill", _surface(Color("#65d6f1"), Color("#adeaff"), 4, 1))
	add_child(_progress)
	var center := CenterContainer.new()
	add_child(center)
	var grid := GridContainer.new()
	grid.columns = SIDE
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	center.add_child(grid)
	for index in range(SIZE):
		var tile := Button.new()
		tile.custom_minimum_size = Vector2(49, 49)
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.expand_icon = true
		tile.add_theme_constant_override("icon_max_width", 34)
		tile.add_theme_stylebox_override("hover", _styles.hover)
		tile.add_theme_stylebox_override("pressed", _styles.down)
		tile.add_theme_stylebox_override("focus", _styles.focus)
		tile.pressed.connect(try_move.bind(index))
		grid.add_child(tile)
		_tiles.append(tile)
	_status = _label("", 15, Color("#cbdff3"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	resized.connect(_resize_tiles)
	_resize_tiles()
	_render()


func try_move(index: int) -> bool:
	if index < 0 or index >= SIZE or _board.size() != SIZE or _finished:
		return false
	if _moves.size() >= MOVE_LIMIT or not _board.has(1):
		return false
	var affected: Array[int] = [index]
	if index >= SIDE:
		affected.append(index - SIDE)
	if index < SIZE - SIDE:
		affected.append(index + SIDE)
	if index % SIDE > 0:
		affected.append(index - 1)
	if index % SIDE < SIDE - 1:
		affected.append(index + 1)
	for cell in affected:
		_board[cell] = 1 - _board[cell]
	_moves.append(index)
	_finished = not _board.has(1)
	_render()
	if animations_enabled and is_instance_valid(_counter):
		for cell in affected:
			var tile := _tiles[cell]
			tile.modulate = Color(0.76, 0.92, 1.0)
			create_tween().tween_property(tile, "modulate", Color.WHITE, 0.18)
	if _finished:
		completed.emit(move_history())
	return true


func move_history() -> Array[int]:
	return _moves.duplicate()


func _resize_tiles() -> void:
	var side := clampf(floorf((size.x - 18.0) / SIDE), 44.0, 96.0)
	for tile in _tiles:
		tile.custom_minimum_size = Vector2(side, side)


func _render() -> void:
	if not is_instance_valid(_counter):
		return
	var valid := _board.size() == SIZE
	var frozen := _board.count(1)
	var enabled := valid and frozen > 0 and _moves.size() < MOVE_LIMIT
	for index in range(_tiles.size()):
		var tile := _tiles[index]
		var has_ice := valid and _board[index] == 1
		var style: StyleBoxFlat = _styles.ice if has_ice else _styles.water
		tile.add_theme_stylebox_override("normal", style)
		tile.add_theme_stylebox_override("disabled", style)
		tile.add_theme_color_override("icon_disabled_color", Color.WHITE)
		tile.icon = _ice_icon if has_ice else _water_icon
		tile.accessibility_name = "Ряд %d, клетка %d: %s" % [index / SIDE + 1, index % SIDE + 1, "лёд" if has_ice else "чисто"]
		tile.disabled = not enabled
	_counter.text = "Лёд: %d / %d    ·    Ходы: %d" % [frozen, SIZE, _moves.size()] if valid else ""
	_progress.value = SIZE - frozen if valid else 0
	_status.text = "Светлый кристалл — лёд. Тёмная клетка — чисто."
	_status.modulate = Color.WHITE
	if _finished:
		_status.text = "Весь лёд растаял!"
		_status.modulate = Color("#84f2d5")
	elif not valid or frozen == 0:
		_status.text = "Поле недоступно. Начни новый раунд."
	elif not enabled:
		_status.text = "Лимит ходов исчерпан. Начни новый раунд."


func _surface(fill: Color, outline: Color, radius: int, border: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(border)
	style.set_corner_radius_all(radius)
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style


func _label(words: String, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	return label


func _texture(svg: String) -> Texture2D:
	var image := Image.new()
	image.load_svg_from_string(svg)
	return ImageTexture.create_from_image(image)
