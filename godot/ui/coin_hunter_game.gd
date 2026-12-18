extends Control

signal close_requested

const FIELD := Vector2(390.0, 740.0)
const PLAYER_SIZE := Vector2(24.0, 38.0)
const GRAVITY := 1050.0
const RUN_SPEED := 155.0
const BACKDROP: Texture2D = preload("res://assets/redesign/minigames/coin-hunter-caucasus.png")
const Characters = preload("res://ui/character_avatars.gd")
const HUD_FACE: Font = preload("res://ui/visual_refresh/fonts/Nunito_700Bold.ttf")

var host: Node
var api: Node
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
var hazards: Array[Vector2] = []
var score := 0
var best := 0
var dead := false
var pointer_id := -1
var field_scale := 1.0
var field_origin := Vector2.ZERO
var leaderboard_open := false
var leaderboard_busy := false
var leaderboard_rows: Array = []
var leaderboard_status := "Нажми, чтобы загрузить рейтинг"
var result_sent := false
var start_screen := true
var server_run_id := ""
var server_run_account_id := ""
var server_run_starting := false
var server_run_active := false
var server_run_action_busy := false
var server_run_action_sequence := 0
var server_run_action_queue: Array[String] = []
var server_run_finish_pending := false
var server_run_status := ""
var server_run_generation := 0
var server_run_start_request_id := ""
var server_run_test_override := false
var server_coin_challenge: Dictionary = {}
var server_coin_caught := false

func configure(game_host: Node) -> void:
	host = game_host
	api = host.get("online_client") if host != null else null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	grab_focus()
	best = int(_load_best())
	resized.connect(queue_redraw)
	_reset_game()
	start_screen = true
	_load_leaderboard()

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
	hazards.clear()
	score = 0
	dead = false
	result_sent = false
	pointer_id = -1
	_generate_ahead()
	queue_redraw()

func _new_run_request_id() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 15) | 64
	bytes[8] = (bytes[8] & 63) | 128
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0,8),hex.substr(8,4),hex.substr(12,4),hex.substr(16,4),hex.substr(20,12)]

func _begin_run() -> void:
	server_run_generation += 1
	start_screen = false
	_reset_game()
	server_run_starting = false
	server_run_action_busy = false
	server_run_id = ""
	server_run_account_id = ""
	server_run_action_sequence = 0
	server_run_action_queue.clear()
	server_run_finish_pending = false
	server_run_active = false
	server_run_status = ""
	server_coin_challenge.clear()
	server_coin_caught = false
	server_run_start_request_id = _new_run_request_id()
	call_deferred("_request_server_run",server_run_generation,0)

func _request_server_run(generation: int, attempt: int = 0) -> void:
	if (VisualPreview.active() and not server_run_test_override) or host == null or api == null or not api.has_method("call_rpc"):
		return
	if not bool(host.get("server_manager_income_active")) or str(host.get("personal_wallet_status")) != "server":
		return
	var account_id := str(host.get("personal_wallet_account_id"))
	if account_id.is_empty() or account_id != str(api.get("user_id")):
		return
	server_run_account_id = account_id
	server_run_starting = true
	server_run_status = "Открываю серверный забег…"
	queue_redraw()
	var response: Dictionary = await api.call_rpc("game_personal_coin_hunter_run_start_v2", {"p_request":server_run_start_request_id})
	if generation != server_run_generation:
		return
	if not response.get("ok",false) and attempt == 0:
		await get_tree().create_timer(0.5).timeout
		if generation == server_run_generation:
			await _request_server_run(generation,1)
		return
	server_run_starting = false
	if not is_inside_tree() or account_id != str(api.get("user_id")) or account_id != str(host.get("personal_wallet_account_id")):
		server_run_status = ""
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		server_run_status = "Сеть не подтвердила забег; награда за этот заход недоступна."
		queue_redraw()
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled",false)) or int(data.get("rules_version",0)) != 1 or str(data.get("status","")) != "active" or not data.has("run_id") or not data.get("coin_challenge",{}) is Dictionary:
		server_run_status = "Серверный забег сейчас недоступен; локальная игра остаётся доступна."
		queue_redraw()
		return
	server_run_id = str(data.run_id)
	server_coin_challenge = data.coin_challenge.duplicate(true)
	server_run_action_sequence = maxi(0,int(data.get("action_count",0)))
	server_run_active = true
	server_run_status = "Сервер записывает события забега; локальный рекорд не является основанием награды."
	queue_redraw()
	_drain_server_run_actions()
	if server_run_finish_pending:
		_finish_server_run()

func _queue_server_run_action() -> void:
	if not server_run_starting and not server_run_active:
		return
	if server_run_action_queue.size() < 600:
		server_run_action_queue.append("jump")
	if server_run_active:
		_drain_server_run_actions()

func _drain_server_run_actions() -> void:
	if server_run_action_busy or not server_run_active or not is_inside_tree():
		return
	server_run_action_busy = true
	while not server_run_action_queue.is_empty() and server_run_active:
		var action: String = server_run_action_queue.pop_front()
		var next_sequence := server_run_action_sequence + 1
		var account_id := server_run_account_id
		var generation := server_run_generation
		var response: Dictionary = await api.call_rpc("game_personal_coin_hunter_run_action_v2", {
			"p_run_id":server_run_id,"p_sequence":next_sequence,"p_action":action
		})
		if not is_inside_tree() or generation != server_run_generation or account_id != str(api.get("user_id")) or account_id != str(host.get("personal_wallet_account_id")):
			server_run_action_queue.clear()
			server_run_active = false
			break
		if not response.get("ok",false) or not response.get("data") is Dictionary or not bool(response.data.get("accepted",false)):
			server_run_status = "Событие не подтверждено сервером; забег не засчитывается."
			server_run_action_queue.clear()
			break
		server_run_action_sequence = int(response.data.get("action_count",next_sequence))
		server_coin_caught = bool(response.data.get("coin_caught",server_coin_caught))
		if not server_run_action_queue.is_empty():
			await get_tree().create_timer(0.11).timeout
	server_run_action_busy = false
	queue_redraw()
	if server_run_finish_pending:
		_finish_server_run()

func _finish_server_run() -> void:
	if server_run_starting:
		server_run_finish_pending = true
		return
	if not server_run_active or server_run_action_busy:
		return
	if not server_run_action_queue.is_empty():
		server_run_finish_pending = true
		_drain_server_run_actions()
		return
	server_run_finish_pending = false
	server_run_active = false
	var account_id := server_run_account_id
	var generation := server_run_generation
	var response: Dictionary = await api.call_rpc("game_personal_coin_hunter_run_finish_v2", {"p_run_id":server_run_id})
	if not is_inside_tree() or generation != server_run_generation or account_id != str(api.get("user_id")) or account_id != str(host.get("personal_wallet_account_id")):
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		server_run_status = "Сервер не подтвердил завершение; награда не начислена."
	else:
		var data: Dictionary = response.data
		if bool(data.get("qualified",false)) and bool(data.get("coin_caught",false)):
			server_coin_caught = true
			server_run_status = "Забег подтверждён сервером; проверь задание в разделе «Задания»."
			if host != null and host.has_method("refresh_personal_daily_tasks_status"):
				host.call_deferred("refresh_personal_daily_tasks_status",account_id)
		else:
			server_run_status = "Забег завершён, но серверные условия задания не выполнены."
	queue_redraw()

func _difficulty() -> int:
	return 1 + score / 12

func _generate_ahead() -> void:
	while not platforms.is_empty() and float(platforms.back().x) + float(platforms.back().w) < camera_x + FIELD.x + 450.0:
		var previous: Dictionary = platforms.back()
		var previous_end := float(previous.x) + float(previous.w)
		var tier := mini(score / 20, 4)
		var next_x := previous_end + randf_range(42.0 + tier * 2.0, 82.0 + tier * 3.0)
		var next_y := clampf(float(previous.y) + randf_range(-70.0, 70.0), 300.0, 475.0)
		var width := randf_range(145.0 - tier * 5.0, 235.0 - tier * 5.0)
		var platform := {"x": next_x, "y": next_y, "w": width}
		platforms.append(platform)
		for i in range(6, int(width) - 8, 24):
			coins.append(Vector2(next_x + i, next_y - 42.0))
		for i in range(4):
			var ratio := float(i + 1) / 5.0
			var gap_coin_x := lerpf(previous_end, next_x, ratio)
			var arc_y := lerpf(float(previous.y), next_y, ratio) - 55.0 - 42.0 * sin(PI * ratio)
			coins.append(Vector2(gap_coin_x, arc_y - 32.0))
		if score >= 10 and randf() < minf(0.18 + tier * 0.055, 0.38):
			hazards.append(Vector2(next_x + randf_range(58.0, maxf(62.0, width - 36.0)), next_y))

func _process(delta: float) -> void:
	if dead or leaderboard_open or start_screen:
		return
	jump_buffer = maxf(0.0, jump_buffer - delta)
	if jump_buffer > 0.0 and on_ground:
		velocity_y = -430.0 if held else -345.0
		on_ground = false
		hold_time = 0.0
		jump_buffer = 0.0
	var old_bottom := player.y + PLAYER_SIZE.y
	var speed := RUN_SPEED * (1.0 + minf(float(score) * 0.0012, 0.2))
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
	for spike in hazards:
		var player_box := Rect2(world_x + 3.0, player.y + 3.0, PLAYER_SIZE.x - 6.0, PLAYER_SIZE.y - 3.0)
		var spike_box := Rect2(spike.x + 4.0, spike.y - 23.0, 22.0, 23.0)
		if player_box.intersects(spike_box):
			_end_run()
			return
	camera_x = maxf(0.0, world_x - 112.0)
	_generate_ahead()
	platforms = platforms.filter(func(platform: Dictionary) -> bool: return float(platform.x) + float(platform.w) > camera_x - 100.0)
	hazards = hazards.filter(func(spike: Vector2) -> bool: return spike.x > camera_x - 100.0)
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
		_end_run()
	queue_redraw()

func _end_run() -> void:
	dead = true
	_finish_server_run()
	if not result_sent:
		result_sent = true
		if score > 0:
			_submit_score()
	queue_redraw()

func _submit_score() -> void:
	if VisualPreview.active():
		leaderboard_rows = [{"rank": 1, "nickname": "Игрок", "best_score": maxi(score, int(_load_best())), "avatar_id": str(host.get("avatar_id")) if host != null else ""}]
		leaderboard_status = "Тестовый рекорд сохранён локально"
		queue_redraw()
		return
	if api == null or not api.has_method("call_rpc"):
		leaderboard_status = "Рейтинг временно недоступен"
		return
	var player_name := str(host.get("nickname")) if host != null else "Игрок"
	var portrait := str(host.get("avatar_id")) if host != null else ""
	var response: Dictionary = await api.call_rpc("game_coin_hunter_submit_v1", {"p_score": score, "p_nickname": player_name, "p_avatar_id": portrait})
	if response.get("ok", false):
		leaderboard_status = "Рекорд отправлен в общий рейтинг"
		_load_leaderboard()
	else:
		leaderboard_status = "Не удалось отправить рекорд"
	queue_redraw()

func _load_leaderboard() -> void:
	if leaderboard_busy:
		return
	leaderboard_busy = true
	leaderboard_status = "Загружаем рейтинг…"
	queue_redraw()
	if VisualPreview.active():
		leaderboard_rows = [{"rank": 1, "nickname": "Игрок", "best_score": int(_load_best()), "avatar_id": str(host.get("avatar_id")) if host != null else ""}]
		leaderboard_status = "Тестовый профиль"
		leaderboard_busy = false
		queue_redraw()
		return
	if api == null or not api.has_method("call_rpc"):
		leaderboard_status = "Рейтинг временно недоступен"
		leaderboard_busy = false
		queue_redraw()
		return
	var response: Dictionary = await api.call_rpc("game_coin_hunter_ranking_v1", {"p_limit": 10})
	if response.get("ok", false) and response.get("data") is Array:
		leaderboard_rows = response.data
		leaderboard_status = "Лучшие охотники за монетами"
	else:
		leaderboard_status = "Рейтинг временно недоступен"
	leaderboard_busy = false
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
			if leaderboard_open:
				leaderboard_open = false
				queue_redraw()
			else:
				close_requested.emit()
		elif event.keycode == KEY_SPACE:
			if start_screen:
				_begin_run()
			else:
				_press_jump()
	elif event is InputEventKey and not event.pressed and event.keycode == KEY_SPACE:
		held = false

func _handle_press(screen_point: Vector2) -> void:
	if field_scale <= 0.0:
		return
	var point := (screen_point - field_origin) / field_scale
	if leaderboard_open:
		if point.y < 210.0 and point.x > FIELD.x - 78.0:
			leaderboard_open = false
			queue_redraw()
		elif point.y > FIELD.y - 94.0:
			_load_leaderboard()
		return
	if point.y < 120.0 and point.x < 76.0:
		close_requested.emit()
		return
	if start_screen:
		if point.y >= 610.0 and point.y <= 700.0:
			_begin_run()
		else:
			_load_leaderboard()
		return
	if point.y < 78.0 and point.x > FIELD.x - 100.0:
		leaderboard_open = true
		_load_leaderboard()
		return
	if dead:
		_begin_run()
		return
	_press_jump()

func _press_jump() -> void:
	if not leaderboard_open and not dead:
		held = true
		jump_buffer = 0.16
		_queue_server_run_action()

func _draw() -> void:
	var viewport := size
	if viewport.x <= 0.0 or viewport.y <= 0.0:
		return
	field_scale = minf(viewport.x / FIELD.x, viewport.y / FIELD.y)
	field_origin = (viewport - FIELD * field_scale) * 0.5
	draw_rect(Rect2(Vector2.ZERO, viewport), Color("#07111f"))
	draw_set_transform(field_origin, 0.0, Vector2(field_scale, field_scale))
	draw_texture_rect(BACKDROP, Rect2(Vector2.ZERO, FIELD), false, Color(0.65, 0.82, 0.92, 0.72))
	draw_rect(Rect2(Vector2.ZERO, FIELD), Color(0.02, 0.07, 0.13, 0.33))
	if start_screen:
		_draw_start_screen()
		return
	for i in range(5):
		var x := fposmod(float(i) * 112.0 - camera_x * 0.12, FIELD.x + 90.0) - 40.0
		var y := 130.0 + float((i * 47) % 205)
		draw_circle(Vector2(x, y), 1.6 + float(i % 2), Color(0.57, 0.93, 0.9, 0.44))
	draw_set_transform(field_origin + Vector2(-camera_x * field_scale, 65.0 * field_scale), 0.0, Vector2(field_scale, field_scale))
	for platform in platforms:
		var x := float(platform.x)
		var y := float(platform.y)
		var w := float(platform.w)
		draw_rect(Rect2(Vector2(x, y + 7.0), Vector2(w, 27.0)), Color("#101f32"))
		draw_rect(Rect2(Vector2(x, y + 7.0), Vector2(w, 18.0)), Color("#2f4050"))
		draw_rect(Rect2(Vector2(x, y), Vector2(w, 8.0)), Color("#16a6a0"))
		draw_rect(Rect2(Vector2(x, y), Vector2(w, 2.0)), Color("#b9efd9"))
	for spike in hazards:
		var sx := spike.x
		var sy := spike.y
		for i in range(3):
			var left := sx + i * 9.0
			draw_colored_polygon(PackedVector2Array([Vector2(left, sy), Vector2(left + 8.0, sy), Vector2(left + 4.0, sy - 22.0)]), Color("#d28b46"))
			draw_line(Vector2(left + 4.0, sy - 20.0), Vector2(left + 4.0, sy - 4.0), Color("#ffdb8d"), 1.0)
	for coin in coins:
		var bob := sin(float(Time.get_ticks_msec()) * 0.006 + coin.x) * 2.0
		draw_circle(coin + Vector2(0, bob), 14.0, Color(0.95, 0.63, 0.15, 0.22))
		draw_circle(coin + Vector2(0, bob), 9.0, Color("#efb541"))
		draw_arc(coin + Vector2(0, bob), 8.0, 0.0, TAU, 28, Color("#fff0b0"), 2.0)
		draw_circle(coin + Vector2(-2.0, bob - 2.0), 2.2, Color("#fff9da"))
	if server_run_active and not server_coin_caught and not server_coin_challenge.is_empty():
		var target_coin := Vector2(float(server_coin_challenge.get("target_x",0)),float(server_coin_challenge.get("target_y",0)))
		var target_bob := sin(float(Time.get_ticks_msec()) * 0.006 + target_coin.x) * 2.0
		draw_circle(target_coin + Vector2(0,target_bob),16.0,Color(0.35,0.95,0.72,0.32))
		draw_circle(target_coin + Vector2(0,target_bob),10.0,Color("#72f0c0"))
		draw_arc(target_coin + Vector2(0,target_bob),9.0,0.0,TAU,28,Color.WHITE,2.0)
	_draw_player(Vector2(world_x, player.y))
	draw_set_transform(field_origin, 0.0, Vector2(field_scale, field_scale))
	_draw_hud()
	if dead:
		draw_rect(Rect2(Vector2.ZERO, FIELD), Color(0.02, 0.06, 0.11, 0.72))
		_draw_panel(Rect2(24.0, 278.0, FIELD.x - 48.0, 176.0), Color("#101f32"))
		draw_string(ThemeDB.fallback_font, Vector2(0, 324), "РАЗБЕГ ОКОНЧЕН", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 19, Color("#f4cb73"))
		draw_string(ThemeDB.fallback_font, Vector2(0, 369), "Монеты: %d" % score, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 28, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(0, 404), leaderboard_status, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 12, Color("#a8c9d2"))
		draw_string(ThemeDB.fallback_font, Vector2(0, 482), "Коснись экрана, чтобы начать снова", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 14, Color("#e6edf2"))
	if leaderboard_open:
		_draw_leaderboard()

func _draw_start_screen() -> void:
	draw_rect(Rect2(Vector2.ZERO, FIELD), Color(0.01, 0.04, 0.09, 0.67))
	draw_string(ThemeDB.fallback_font, Vector2(18, 83), "×", HORIZONTAL_ALIGNMENT_LEFT, 48, 34, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(0, 111), "ОХОТНИК ЗА МОНЕТАМИ", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 23, Color("#f4cb73"))
	draw_string(ThemeDB.fallback_font, Vector2(0, 138), "Пробеги дальше всех и собери монеты", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 12, Color("#b9d6dc"))
	_draw_panel(Rect2(18, 157, FIELD.x - 36.0, 405), Color(0.04, 0.09, 0.15, 0.95))
	draw_string(ThemeDB.fallback_font, Vector2(0, 190), "РЕЙТИНГ ЛУЧШИХ ИГРОКОВ", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 16, Color("#f2ce7e"))
	draw_string(ThemeDB.fallback_font, Vector2(44, 217), "МЕСТО", HORIZONTAL_ALIGNMENT_LEFT, 48, 9, Color("#8fb8c5"))
	draw_string(ThemeDB.fallback_font, Vector2(109, 217), "ИГРОК", HORIZONTAL_ALIGNMENT_LEFT, 120, 9, Color("#8fb8c5"))
	draw_string(ThemeDB.fallback_font, Vector2(FIELD.x - 94, 217), "РЕКОРД", HORIZONTAL_ALIGNMENT_RIGHT, 48, 9, Color("#8fb8c5"))
	if leaderboard_rows.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(35, 364), leaderboard_status, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x - 70, 13, Color("#c3d4df"))
	else:
		for i in range(mini(leaderboard_rows.size(), 10)):
			var row: Dictionary = leaderboard_rows[i]
			var y := 247.0 + float(i) * 28.0
			var row_color := Color("#192b42") if i % 2 == 0 else Color("#15263a")
			_draw_panel(Rect2(32, y - 22.0, FIELD.x - 64.0, 25.0), row_color)
			var place := int(row.get("rank", i + 1))
			var medal := Color("#f3ca69") if place == 1 else (Color("#c4d2df") if place == 2 else (Color("#d89a64") if place == 3 else Color("#95abbc")))
			draw_string(ThemeDB.fallback_font, Vector2(43, y - 4.0), "%02d" % place, HORIZONTAL_ALIGNMENT_LEFT, 28, 12, medal)
			var avatar := Characters.texture(str(row.get("avatar_id", "")), str(row.get("nickname", "")))
			if avatar != null:
				draw_texture_rect(avatar, Rect2(77, y - 20.0, 19, 19), false)
			draw_string(ThemeDB.fallback_font, Vector2(105, y - 4.0), str(row.get("nickname", "Игрок")), HORIZONTAL_ALIGNMENT_LEFT, 164, 11, Color("#edf3f4"))
			draw_string(ThemeDB.fallback_font, Vector2(FIELD.x - 94, y - 4.0), "%d" % int(row.get("best_score", 0)), HORIZONTAL_ALIGNMENT_RIGHT, 48, 12, Color("#f2ce7e"))
	draw_string(ThemeDB.fallback_font, Vector2(24, 548), "Личный рекорд: %d" % best, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x - 48, 12, Color("#b9d6dc"))
	_draw_panel(Rect2(74, 616, FIELD.x - 148.0, 58), Color("#147f83"))
	draw_string(ThemeDB.fallback_font, Vector2(0, 652), "ИГРАТЬ", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 19, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(0, 704), "Прыжок — касание экрана или пробел", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 11, Color("#b9d6dc"))

func _draw_hud() -> void:
	_draw_panel(Rect2(12, 12, 207, 72), Color("#24312bed"))
	draw_string(HUD_FACE, Vector2(25, 39), "ОХОТНИК ЗА МОНЕТАМИ", HORIZONTAL_ALIGNMENT_LEFT, 196, 11, Color("#bccabf"))
	draw_string(HUD_FACE, Vector2(24, 70), "●  %d" % score, HORIZONTAL_ALIGNMENT_LEFT, 88, 25, Color("#e9d8b2"))
	draw_string(HUD_FACE, Vector2(113, 67), "Рекорд %d" % best, HORIZONTAL_ALIGNMENT_LEFT, 105, 13, Color("#e6f4f1"))
	_draw_panel(Rect2(226, 12, 70, 38), Color("#24312bed"))
	draw_string(HUD_FACE, Vector2(235, 37), "ЭТАП %d" % _difficulty(), HORIZONTAL_ALIGNMENT_CENTER, 54, 12, Color("#f0ca78"))
	_draw_panel(Rect2(302, 12, 76, 38), Color("#24312bed"))
	draw_string(HUD_FACE, Vector2(310, 37), "♛  ТОП", HORIZONTAL_ALIGNMENT_CENTER, 60, 14, Color("#77dad1"))
	draw_string(HUD_FACE, Vector2(18, 110), "×", HORIZONTAL_ALIGNMENT_LEFT, 48, 34, Color.WHITE)
	if not server_run_status.is_empty():
		draw_string(HUD_FACE, Vector2(18, FIELD.y - 14.0), server_run_status, HORIZONTAL_ALIGNMENT_LEFT, FIELD.x - 36.0, 11, Color("#d2e4e8"))

func _draw_leaderboard() -> void:
	draw_rect(Rect2(Vector2.ZERO, FIELD), Color(0.01, 0.04, 0.09, 0.84))
	_draw_panel(Rect2(17, 146, FIELD.x - 34.0, 438), Color("#101e31"))
	draw_string(ThemeDB.fallback_font, Vector2(0, 190), "ЗАЛ СЛАВЫ", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 22, Color("#f1cb79"))
	draw_string(ThemeDB.fallback_font, Vector2(0, 215), "ОХОТНИК ЗА МОНЕТАМИ", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 11, Color("#9fc9d0"))
	draw_string(ThemeDB.fallback_font, Vector2(350, 190), "×", HORIZONTAL_ALIGNMENT_CENTER, 30, 26, Color.WHITE)
	if leaderboard_rows.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(35, 330), leaderboard_status, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x - 70, 14, Color("#c3d4df"))
	else:
		for i in range(mini(leaderboard_rows.size(), 10)):
			var row: Dictionary = leaderboard_rows[i]
			var y := 251.0 + float(i) * 31.0
			var row_color := Color("#44391f") if i == 0 else (Color("#263447") if i == 1 else (Color("#3d3028") if i == 2 else (Color("#192b42") if i % 2 == 0 else Color("#15263a"))))
			_draw_panel(Rect2(32, y - 25.0, FIELD.x - 64.0, 31.0), row_color)
			var place := int(row.get("rank", i + 1))
			var medal := Color("#f3ca69") if place == 1 else (Color("#c4d2df") if place == 2 else (Color("#d89a64") if place == 3 else Color("#95abbc")))
			draw_string(ThemeDB.fallback_font, Vector2(43, y - 3.0), "%02d" % place, HORIZONTAL_ALIGNMENT_LEFT, 28, 14, medal)
			var avatar := Characters.texture(str(row.get("avatar_id", "")), str(row.get("nickname", "")))
			if avatar != null:
				draw_texture_rect(avatar, Rect2(77, y - 21.0, 23, 23), false)
			draw_string(ThemeDB.fallback_font, Vector2(109, y - 3.0), str(row.get("nickname", "Игрок")), HORIZONTAL_ALIGNMENT_LEFT, 160, 13, Color("#edf3f4"))
			draw_string(ThemeDB.fallback_font, Vector2(FIELD.x - 94, y - 3.0), "%d" % int(row.get("best_score", 0)), HORIZONTAL_ALIGNMENT_RIGHT, 48, 15, Color("#f2ce7e"))
	draw_string(ThemeDB.fallback_font, Vector2(31, 546), leaderboard_status, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x - 62, 11, Color("#a9c5cf"))
	_draw_panel(Rect2(106, FIELD.y - 88.0, FIELD.x - 212.0, 42.0), Color("#167f83"))
	draw_string(ThemeDB.fallback_font, Vector2(0, FIELD.y - 61.0), "ОБНОВИТЬ", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 14, Color.WHITE)

func _draw_panel(rect: Rect2, color: Color) -> void:
	draw_rect(rect, color)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1.0)), Color(0.5, 0.87, 0.84, 0.45))
	draw_rect(Rect2(Vector2(rect.position.x, rect.end.y - 1.0), Vector2(rect.size.x, 1.0)), Color(0.02, 0.04, 0.08, 0.55))

func _draw_player(position: Vector2) -> void:
	var leg_offset := sin(float(Time.get_ticks_msec()) * 0.018) * 3.0 if on_ground else 2.0
	draw_circle(position + Vector2(12, 14), 18.0, Color(0.05, 0.13, 0.19, 0.35))
	draw_rect(Rect2(position + Vector2(4, 27 + leg_offset), Vector2(6, 11 - leg_offset)), Color("#182b42"))
	draw_rect(Rect2(position + Vector2(14, 27 - leg_offset), Vector2(6, 11 + leg_offset)), Color("#182b42"))
	draw_rect(Rect2(position + Vector2(2, 12), Vector2(20, 18)), Color("#137f83"))
	draw_rect(Rect2(position + Vector2(7, 15), Vector2(10, 4)), Color("#e9bd67"))
	draw_rect(Rect2(position + Vector2(4, -7), Vector2(16, 17)), Color("#f3c58f"))
	draw_rect(Rect2(position + Vector2(3, -9), Vector2(18, 6)), Color("#203044"))
	draw_rect(Rect2(position + Vector2(15, -1), Vector2(3, 4)), Color("#263b55"))
