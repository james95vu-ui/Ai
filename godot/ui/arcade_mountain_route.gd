extends VBoxContainer

signal completed(moves: Array[int])

const FONT = preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")
const SIDE := 5
const MOVE_LIMIT := 200
const GOLD := Color("#ebc27a")
const ICE := Color("#72e4dc")
const TEXT := Color("#f0f3f5")
const SOFT := Color("#b3c9d9")

enum { OPEN, WALL, START, GATE, BEACON }

class TileMark extends Control:
	var role := 0
	var occupied := false
	var visited := false
	var collected := false
	var unlocked := false

	func _draw() -> void:
		var s := minf(size.x, size.y) / 32.0
		draw_set_transform(size * 0.5 - Vector2(16.0, 16.0) * s, 0.0, Vector2(s, s))
		var cyan := Color("#84f5ed")
		var gold := Color("#f3c778")
		if occupied:
			draw_circle(Vector2(16, 16), 10, Color("#6fe9df24"))
			draw_arc(Vector2(16, 16), 9, 0, TAU, 28, cyan, 1.15, true)
			draw_polyline(PackedVector2Array([Vector2(12, 19), Vector2(16, 12), Vector2(20, 19)]), cyan, 1.8, true)
		elif role == 1:
			var snow := Color("#adc8df")
			draw_colored_polygon(PackedVector2Array([Vector2(5, 23), Vector2(14, 8), Vector2(19, 16), Vector2(23, 12), Vector2(28, 23)]), Color("#5d7b97"))
			draw_colored_polygon(PackedVector2Array([Vector2(11, 13), Vector2(14, 8), Vector2(18, 14), Vector2(15, 13), Vector2(14, 15)]), snow)
			draw_colored_polygon(PackedVector2Array([Vector2(21, 14), Vector2(23, 12), Vector2(26, 17), Vector2(23, 16)]), snow)
		elif role == 2:
			draw_circle(Vector2(16, 16), 7.5, Color("#77b2d62c"))
			draw_arc(Vector2(16, 16), 7, 0, TAU, 22, Color("#9fc9e7"), 1.5, true)
			draw_circle(Vector2(16, 16), 2.4, Color("#b7ddf0"))
		elif role == 3:
			var ink := gold if unlocked else Color("#98a9ba")
			draw_polyline(PackedVector2Array([Vector2(8, 24), Vector2(8, 13), Vector2(16, 8), Vector2(24, 13), Vector2(24, 24)]), ink, 1.7, true)
			draw_line(Vector2(6, 24), Vector2(26, 24), ink, 1.4, true)
			if unlocked:
				draw_line(Vector2(12, 16), Vector2(20, 16), gold, 1.2, true)
				draw_polyline(PackedVector2Array([Vector2(17, 13), Vector2(20, 16), Vector2(17, 19)]), gold, 1.2, true)
			else:
				draw_rect(Rect2(12, 17, 8, 5), ink, false, 1.1)
				draw_arc(Vector2(16, 17), 2.6, PI, TAU, 14, ink, 1.1, true)
		elif role == 4:
			if collected:
				draw_arc(Vector2(16, 16), 7.5, 0, TAU, 24, Color("#78d8cd9c"), 1.1, true)
				draw_polyline(PackedVector2Array([Vector2(12, 16), Vector2(15, 19), Vector2(20, 13)]), cyan, 1.45, true)
			else:
				draw_colored_polygon(PackedVector2Array([Vector2(16, 6), Vector2(25, 16), Vector2(16, 26), Vector2(7, 16)]), Color("#dcaa4e3a"))
				draw_polyline(PackedVector2Array([Vector2(16, 6), Vector2(25, 16), Vector2(16, 26), Vector2(7, 16), Vector2(16, 6)]), gold, 1.15, true)
				draw_circle(Vector2(16, 16), 3.2, gold)
		elif visited:
			draw_circle(Vector2(16, 16), 2.6, Color("#75ddcd8c"))
		else:
			draw_circle(Vector2(16, 16), 1.4, Color("#65809896"))

var _cells: Array[int] = []
var _tiles: Array[Button] = []
var _marks: Array[TileMark] = []
var _moves: Array[int] = []
var _collected: Dictionary = {}
var _visited: Dictionary = {}
var _style_cache: Dictionary = {}
var _position := -1
var _target := -1
var _needed := 0
var _done := false
var _grid: GridContainer
var _board_panel: PanelContainer
var _goal_count: Label
var _move_count: Label
var _hint: Label
var _tile_edge := 50.0

func _ready() -> void:
	_build()
	var host := get_parent_control()
	if host != null:
		host.resized.connect(_fit_tiles)
	_fit_tiles.call_deferred()
	_draw_board()

# May be called before the node enters the tree or to start a fresh run.
func setup(board: Array) -> void:
	_cells.clear()
	_moves.clear()
	_visited.clear()
	_collected.clear()
	_needed = 0
	_position = -1
	_target = -1
	_done = false
	if not _validate_board(board):
		_cells.clear()
		_position = -1
		if is_instance_valid(_grid):
			_draw_board()
		return
	_visited[_position] = true
	if is_instance_valid(_grid):
		_draw_board()

func _validate_board(board: Array) -> bool:
	if board.size() != SIDE * SIDE:
		return false
	for i in board.size():
		var raw: Variant = board[i]
		if not (raw is int or raw is float) or not is_finite(float(raw)):
			return false
		var cell := int(raw)
		if cell < OPEN or cell > BEACON or float(raw) != float(cell):
			return false
		if cell == START:
			if _position >= 0:
				return false
			_position = i
		elif cell == GATE:
			if _target >= 0:
				return false
			_target = i
		elif cell == BEACON:
			_needed += 1
		_cells.append(cell)
	return _position >= 0 and _target >= 0 and _needed > 0

func _build() -> void:
	add_theme_constant_override("separation", 9)
	var marker := _label("ЭКСПЕДИЦИЯ     /     5 × 5", 13, GOLD)
	add_child(marker)
	var instructions := _label("Собери все маяки и доберись до ворот. Нажимай на соседние клетки или используй стрелки.", 16, SOFT)
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(instructions)
	var counters := HBoxContainer.new()
	counters.add_theme_constant_override("separation", 8)
	add_child(counters)
	_goal_count = _stat(counters, GOLD)
	_move_count = _stat(counters, ICE)

	var center := CenterContainer.new()
	add_child(center)
	_board_panel = PanelContainer.new()
	_board_panel.name = "RouteBoard"
	var border := _surface(Color("#0c1726"), Color("#466477"), 15, 1)
	border.set_content_margin_all(9)
	_board_panel.add_theme_stylebox_override("panel", border)
	_board_panel.set_meta("keep_original_appearance", true)
	center.add_child(_board_panel)
	_grid = GridContainer.new()
	_grid.columns = SIDE
	_grid.add_theme_constant_override("h_separation", 5)
	_grid.add_theme_constant_override("v_separation", 5)
	_board_panel.add_child(_grid)
	for i in SIDE * SIDE:
		var tile := Button.new()
		tile.custom_minimum_size = Vector2(50, 50)
		tile.name = "RouteTile%02d" % i
		tile.set_meta("keep_original_appearance", true)
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tile.pressed.connect(try_move.bind(i))
		_grid.add_child(tile)
		_tiles.append(tile)
		var art := TileMark.new()
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_marks.append(art)
	_hint = _label("", 15, SOFT)
	_hint.name = "RouteHint"
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.y = 31
	add_child(_hint)

func _fit_tiles() -> void:
	var host := get_parent_control()
	if host == null or host.size.x <= 0.0:
		return
	# The game renders to a 720-unit portrait canvas even on small phones.
	var edge := floorf(clampf((host.size.x - 42.0) / SIDE, 45.0, 96.0))
	if edge == _tile_edge:
		return
	_tile_edge = edge
	for tile in _tiles:
		tile.custom_minimum_size = Vector2(edge, edge)

func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.set_meta("keep_original_appearance", true)
	return label

func _stat(row: HBoxContainer, color: Color) -> Label:
	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := _surface(Color("#17283a"), color.darkened(0.55), 9, 1)
	box.set_content_margin_all(5)
	pill.add_theme_stylebox_override("panel", box)
	pill.set_meta("keep_original_appearance", true)
	row.add_child(pill)
	var value := _label("", 15, color)
	pill.add_child(value)
	return value

func _surface(fill: Color, rim: Color, radius: int, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = rim
	box.set_corner_radius_all(radius)
	box.set_border_width_all(width)
	return box

func _tile_style(state: String, hover: bool) -> StyleBoxFlat:
	var id := state + (":hover" if hover else "")
	if _style_cache.has(id):
		return _style_cache[id]
	var base := Color("#172a3d")
	var rim := Color("#35536c")
	match state:
		"rock":
			base = Color("#28384a")
			rim = Color("#43566d")
		"here":
			base = Color("#204b55")
			rim = ICE
		"gate":
			base = Color("#3d3425")
			rim = GOLD
		"sealed":
			base = Color("#293748")
			rim = Color("#516174")
		"beacon":
			base = Color("#382f24")
			rim = Color("#b78946")
		"possible":
			base = Color("#1c3c4f")
			rim = Color("#548a9a")
		"trail":
			base = Color("#1b303a")
			rim = Color("#386372")
	if hover and state != "rock" and state != "sealed":
		base = base.lightened(0.11)
		rim = rim.lightened(0.14)
	var result := _surface(base, rim, 8, 2 if state in ["here", "gate"] else 1)
	_style_cache[id] = result
	return result

func _draw_board() -> void:
	if not is_instance_valid(_grid):
		return
	var active := _cells.size() == SIDE * SIDE and _position >= 0
	var gate_open := active and _collected.size() == _needed
	_goal_count.text = "Маяки  %d / %d" % [_collected.size(), _needed] if active else "Маяки  —"
	_move_count.text = "Ходы  %d" % _moves.size()
	var states := ["Тропа", "Скала", "старт", "Ворота", "Маяк"]
	for i in _tiles.size():
		var role := _cells[i] if active else OPEN
		var mark := _marks[i]
		mark.role = role
		mark.occupied = active and _position == i
		mark.visited = _visited.has(i)
		mark.collected = _collected.has(i)
		mark.unlocked = gate_open
		mark.queue_redraw()
		var tile := _tiles[i]
		var state := "base"
		if mark.occupied:
			state = "here"
		elif role == WALL:
			state = "rock"
		elif role == GATE:
			state = "gate" if gate_open else "sealed"
		elif role == BEACON and not mark.collected:
			state = "beacon"
		elif active and _adjacent(_position, i):
			state = "possible"
		elif mark.visited:
			state = "trail"
		tile.add_theme_stylebox_override("normal", _tile_style(state, false))
		tile.add_theme_stylebox_override("hover", _tile_style(state, true))
		tile.add_theme_stylebox_override("pressed", _tile_style(state, true))
		tile.add_theme_stylebox_override("disabled", _tile_style(state, false))
		if not _style_cache.has("focus"):
			var focus := _surface(Color.TRANSPARENT, Color("#eef9fd"), 8, 2)
			focus.draw_center = false
			_style_cache["focus"] = focus
		tile.add_theme_stylebox_override("focus", _style_cache["focus"])
		tile.disabled = not active or _done or _moves.size() >= MOVE_LIMIT
		tile.accessibility_name = "%s · ряд %d, клетка %d" % [states[role], floori(float(i) / SIDE) + 1, i % SIDE + 1]
		if mark.occupied:
			tile.accessibility_name += " · ты здесь"
		elif role == GATE and not gate_open:
			tile.accessibility_name += " · закрыто"
		elif mark.collected:
			tile.accessibility_name += " · собран"
	if not active:
		_status("Не удалось открыть карту. Попробуй начать заново.", GOLD)
	elif _done:
		_status("Маршрут пройден · %d ходов" % _moves.size(), ICE)
	elif _moves.size() >= MOVE_LIMIT:
		_status("Лимит ходов достигнут. Начни новый маршрут.", GOLD)
	elif gate_open:
		_status("Все маяки собраны. Ворота открыты!", ICE)
	else:
		_status("Маяки отмечены золотыми ромбами.", SOFT)

func _status(value: String, color: Color) -> void:
	if is_instance_valid(_hint):
		_hint.text = value
		_hint.add_theme_color_override("font_color", color)

func _adjacent(from: int, to: int) -> bool:
	return absi(from % SIDE - to % SIDE) + absi(floori(float(from) / SIDE) - floori(float(to) / SIDE)) == 1

func move_history() -> Array[int]:
	return _moves.duplicate()

func try_move(index: int) -> bool:
	if _done or _position < 0 or _moves.size() >= MOVE_LIMIT:
		return false
	if index < 0 or index >= _cells.size() or not _adjacent(_position, index):
		_status("Можно двигаться только на соседнюю клетку по прямой.", GOLD)
		return false
	if _cells[index] == WALL:
		_status("Скала преграждает путь. Найди обход.", GOLD)
		return false
	if index == _target and _collected.size() != _needed:
		_status("Ворота закрыты. Сначала собери все маяки.", GOLD)
		return false
	_position = index
	_moves.append(index)
	_visited[index] = true
	if _cells[index] == BEACON:
		_collected[index] = true
	_done = index == _target
	_draw_board()
	if _done:
		completed.emit(move_history())
	return true

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
		return
	if _position < 0 or _done or _moves.size() >= MOVE_LIMIT or not is_visible_in_tree():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	var direction := Vector2i.ZERO
	match event.keycode:
		KEY_UP, KEY_W: direction.y = -1
		KEY_DOWN, KEY_S: direction.y = 1
		KEY_LEFT, KEY_A: direction.x = -1
		KEY_RIGHT, KEY_D: direction.x = 1
		_: return
	get_viewport().set_input_as_handled()
	var cell := Vector2i(_position % SIDE, floori(float(_position) / SIDE)) + direction
	if cell.x >= 0 and cell.x < SIDE and cell.y >= 0 and cell.y < SIDE:
		var destination := cell.y * SIDE + cell.x
		if try_move(destination) and not _done and is_instance_valid(focus) and _grid.is_ancestor_of(focus):
			_tiles[destination].grab_focus()
	else:
		_status("Дальше край карты.", GOLD)
