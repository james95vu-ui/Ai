extends Control

signal close_requested

const FIELD := Vector2(390.0, 740.0)
const PLAYER_SIZE := Vector2(24.0, 38.0)
const GRAVITY := 1050.0
const RUN_SPEED := 155.0

var player := Vector2(42.0, 390.0)
var velocity_y := 0.0
var on_ground := false
var held := false
var hold_time := 0.0
var jump_buffer := 0.0
var world_x := 42.0
var camera_x := 0.0
var platforms: Array[Dictionary] = []
var coins: Array[Vector2] = []
var score := 0
var best := 0
var dead := false
var boost_time := 0.0
var boost_cooldown := 0.0
var pointer_id := -1
var field_scale := 1.0
var field_origin := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	grab_focus()
	best = int(_load_best())
	resized.connect(queue_redraw)
	_reset_game()

func _load_best() -> int:
	var file := ConfigFile.new()
	if file.load("user://coin_hunter.cfg") == OK:
		return int(file.get_value("game", "best", 0))	
	return 0

func _save_best() -> void:
	var file := ConfigFile.new()
	file.set_value("game", "best", best)
	file.save("user://coin_hunter.cfg")

func _reset_game() -> void:
	player = Vector2(42.0, 390.0)
	velocity_y = 0.0
	on_ground = false
	held = false
	hold_time = 0.0
	jump_buffer = 0.0
	world_x = player.x
	camera_x = 0.0
	platforms = [{"x": 0.0, "y": 430.0, "w": 230.0}]
	coins.clear()
	score = 0
	dead = false
	boost_time = 0.0
	boost_cooldown = 0.0
	pointer_id = -1
	_generate_ahead()
	queue_redraw()

func _generate_ahead() -> void:
	while not platforms.is_empty() and float(platforms.back().x) + float(platforms.back().w) < camera_x + FIELD.x + 450.0:
		var previous: Dictionary = platforms.back()
		var previous_end := float(previous.x) + float(previous.w)
		var next_x := previous_end + randf_range(42.0, 82.0)
		var next_y := clampf(float(previous.y) + randf_range(-70.0, 70.0), 300.0, 475.0)
		var width := randf_range(145.0, 235.0)
		platforms.append({"x": next_x, "y": next_y, "w": width})
		for i in range(6, int(width) - 8, 24):
			coins.append(Vector2(next_x + i, next_y - 42.0))
		for i in range(4):
			var ratio := float(i + 1) / 5.0
			var gap_coin_x := lerpf(previous_end, next_x, ratio)
			var arc_y := lerpf(float(previous.y), next_y, ratio) - 55.0 - 42.0 * sin(PI * ratio)
			coins.append(Vector2(gap_coin_x, arc_y - 32.0))

func _process(delta: float) -> void:
	if dead:
		return
	boost_time = maxf(0.0, boost_time - delta)
	boost_cooldown = maxf(0.0, boost_cooldown - delta)
	jump_buffer = maxf(0.0, jump_buffer - delta)
	if jump_buffer > 0.0 and on_ground:
		velocity_y = -430.0 if held else -345.0
		on_ground = false
		hold_time = 0.0
		jump_buffer = 0.0
	var old_bottom := player.y + PLAYER_SIZE.y
	var speed := RUN_SPEED * (1.58 if boost_time > 0.0 else 1.0)
	world_x += speed * delta
	player.x = world_x
	hold_time += delta
	var gravity := 520.0 if held and velocity_y < 0.0 and hold_time < 0.30 else GRAVITY
	velocity_y += gravity * delta
	player.y += velocity_y * delta
	on_ground = false
	for platform in platforms:
		var px := float(platform.x)
		var py := float(platform.y)
		var pw := float(platform.w)
		if world_x + PLAYER_SIZE.x > px and world_x < px + pw and velocity_y >= 0.0 and old_bottom <= py + 1.0 and player.y + PLAYER_SIZE.y >= py:
			player.y = py - PLAYER_SIZE.y
			velocity_y = 0.0
			on_ground = true
			break
	camera_x = maxf(0.0, world_x - 112.0)
	_generate_ahead()
	platforms = platforms.filter(func(platform: Dictionary) -> bool: return float(platform.x) + float(platform.w) > camera_x - 100.0)
	var collected: Array[Vector2] = []
	for coin in coins:
		if Vector2(world_x + PLAYER_SIZE.x * 0.5, player.y + PLAYER_SIZE.y * 0.45).distance_to(coin) < 30.0:
			score += 1
			collected.append(coin)
			if score > best:
				best = score
				_save_best()
	coins = coins.filter(func(coin: Vector2) -> bool: return not collected.has(coin) and coin.x > camera_x - 100.0)
	if player.y > FIELD.y + 100.0:
		dead = true
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if pointer_id != -1:
				return
			pointer_id = event.index
			_handle_press(event.position)
		else:
			if pointer_id == event.index:
				pointer_id = -1
				held = false
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_handle_press(event.position)
		else:
			held = false
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_BACKSPACE:
			close_requested.emit()
		elif event.keycode == KEY_SPACE:
			_press_jump()
		elif event.keycode == KEY_SHIFT:
			_activate_boost()
	elif event is InputEventKey and not event.pressed and event.keycode == KEY_SPACE:
		held = false

func _handle_press(screen_point: Vector2) -> void:
	if field_scale <= 0.0:
		return
	var point := (screen_point - field_origin) / field_scale
	if point.y < 76.0 and point.x < 84.0:
		close_requested.emit()
		return
	if dead:
		_reset_game()
		return
	if point.x > 292.0 and point.y > 620.0:
		_activate_boost()
		return
	_press_jump()

func _press_jump() -> void:
	held = true
	jump_buffer = 0.16

func _activate_boost() -> void:
	if boost_cooldown <= 0.0 and not dead:
		boost_time = 1.6
		boost_cooldown = 5.0

func _draw() -> void:
	var viewport := size
	if viewport.x <= 0.0 or viewport.y <= 0.0:
		return
	field_scale = minf(viewport.x / FIELD.x, viewport.y / FIELD.y)
	field_origin = (viewport - FIELD * field_scale) * 0.5
	draw_rect(Rect2(Vector2.ZERO, viewport), Color("#07140f"))
	draw_set_transform(field_origin, 0.0, Vector2(field_scale, field_scale))
	draw_rect(Rect2(Vector2.ZERO, FIELD), Color("#132d49"))
	draw_rect(Rect2(Vector2.ZERO, Vector2(FIELD.x, 285.0)), Color("#397eb0"))
	draw_rect(Rect2(Vector2(0, 285), Vector2(FIELD.x, 455)), Color("#79b9db"))
	draw_rect(Rect2(Vector2(0, 455), Vector2(FIELD.x, FIELD.y - 455)), Color("#d9edc6"))
	for i in range(4):
		var cloud_x := fposmod(float(i) * 139.0 - camera_x * 0.15, FIELD.x + 110.0) - 45.0
		var cloud_y := 90.0 + float((i * 43) % 115)
		_draw_cloud(Vector2(cloud_x, cloud_y))
	draw_set_transform(field_origin + Vector2(-camera_x * field_scale, 65.0 * field_scale), 0.0, Vector2(field_scale, field_scale))
	for platform in platforms:
		var x := float(platform.x)
		var y := float(platform.y)
		var w := float(platform.w)
		draw_rect(Rect2(Vector2(x, y), Vector2(w, 24.0)), Color("#79503a"))
		draw_rect(Rect2(Vector2(x, y), Vector2(w, 8.0)), Color("#48a85b"))
		draw_rect(Rect2(Vector2(x, y + 8.0), Vector2(w, 3.0)), Color("#a5e66c"))
	for coin in coins:
		var bob := sin(float(Time.get_ticks_msec()) * 0.006 + coin.x) * 2.0
		draw_circle(coin + Vector2(0, bob), 10.0, Color("#e99a16"))
		draw_arc(coin + Vector2(0, bob), 9.0, 0.0, TAU, 28, Color("#fff098"), 2.0)
		draw_circle(coin + Vector2(-2.0, bob - 2.0), 2.2, Color("#fff4b7"))
	_draw_player(Vector2(world_x, player.y))
	draw_set_transform(field_origin, 0.0, Vector2(field_scale, field_scale))
	draw_string(ThemeDB.fallback_font, Vector2(18, 38), "●  %d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color("#fff7dd"))
	draw_string(ThemeDB.fallback_font, Vector2(FIELD.x - 18, 36), "Рекорд: %d" % best, HORIZONTAL_ALIGNMENT_RIGHT, -1, 15, Color("#fff7dd"))
	draw_string(ThemeDB.fallback_font, Vector2(18, 78), "×", HORIZONTAL_ALIGNMENT_LEFT, 48, 34, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(68, 73), "Охотник за монетами", HORIZONTAL_ALIGNMENT_LEFT, FIELD.x - 85.0, 18, Color("#fff7dd"))
	_draw_boost_button()
	if dead:
		draw_rect(Rect2(Vector2.ZERO, FIELD), Color(0.02, 0.08, 0.12, 0.72))
		draw_string(ThemeDB.fallback_font, Vector2(0, 330), "Монеты: %d" % score, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 30, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(0, 372), "Коснись экрана, чтобы начать снова", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 15, Color("#e6edf2"))

func _draw_cloud(point: Vector2) -> void:
	draw_circle(point, 19.0, Color(0.92, 0.97, 1.0, 0.75))
	draw_circle(point + Vector2(19, -4), 23.0, Color(0.92, 0.97, 1.0, 0.82))
	draw_circle(point + Vector2(42, 2), 17.0, Color(0.92, 0.97, 1.0, 0.75))

func _draw_player(position: Vector2) -> void:
	var body := Rect2(position + Vector2(3, 10), Vector2(18, 19))
	var leg_offset := sin(float(Time.get_ticks_msec()) * 0.018) * 3.0 if on_ground else 2.0
	draw_rect(Rect2(position + Vector2(4, 27 + leg_offset), Vector2(6, 11 - leg_offset)), Color("#263b55"))
	draw_rect(Rect2(position + Vector2(14, 27 - leg_offset), Vector2(6, 11 + leg_offset)), Color("#263b55"))
	draw_rect(body, Color("#ed6347"))
	draw_rect(Rect2(position + Vector2(4, -7), Vector2(16, 17)), Color("#ffcf9c"))
	draw_rect(Rect2(position + Vector2(3, -9), Vector2(18, 6)), Color("#49392e"))
	draw_rect(Rect2(position + Vector2(15, -1), Vector2(3, 4)), Color("#263b55"))

func _draw_boost_button() -> void:
	var center := Vector2(FIELD.x - 58.0, FIELD.y - 58.0)
	draw_circle(center, 39.0, Color("#ed9228") if boost_cooldown <= 0.0 else Color("#657c91"))
	draw_arc(center, 39.0, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.7), 2.0)
	draw_string(ThemeDB.fallback_font, center + Vector2(-21, -2), "⚡", HORIZONTAL_ALIGNMENT_LEFT, 42, 24, Color.WHITE)
	var caption := "РЫВОК" if boost_cooldown <= 0.0 else "%dс" % ceili(boost_cooldown)
	draw_string(ThemeDB.fallback_font, center + Vector2(-28, 17), caption, HORIZONTAL_ALIGNMENT_LEFT, 56, 10, Color.WHITE)
