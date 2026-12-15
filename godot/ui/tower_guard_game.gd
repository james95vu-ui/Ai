extends Control

signal close_requested

const FIELD := Vector2(390.0, 740.0)
const SHIELD_CENTER := Vector2(195.0, 420.0)
const SHIELD_RADIUS := Vector2(72.0, 78.0)
const BACKDROP: Texture2D = preload("res://assets/redesign/minigames/tower-guard-night.png")
const SHARD_TYPES: Array[Texture2D] = [
	preload("res://assets/redesign/minigames/rune-shard-1.png"),
	preload("res://assets/redesign/minigames/rune-shard-2.png"),
	preload("res://assets/redesign/minigames/rune-shard-3.png")
]
const TOWER_STAGES: Array[Texture2D] = [
	preload("res://assets/redesign/minigames/tower-stage-1.png"),
	preload("res://assets/redesign/minigames/tower-stage-2.png"),
	preload("res://assets/redesign/minigames/tower-stage-3.png")
]
const Characters = preload("res://ui/character_avatars.gd")
const HUD_FACE: Font = preload("res://ui/visual_refresh/fonts/Nunito_700Bold.ttf")

var host: Node
var api: Node
var enemies: Array[Dictionary] = []
var impacts: Array[Dictionary] = []
var leaderboard_rows: Array = []
var leaderboard_status := "Загружаем рейтинг…"
var score := 0
var best := 0
var lives := 3
var combo := 0
var spawn_clock := 0.0
var shield_cooldown := 0.0
var game_over := false
var leaderboard_open := false
var leaderboard_busy := false
var field_scale := 1.0
var field_scale_x := 1.0
var field_origin := Vector2.ZERO
var pulse := 0.0
var server_task_mode := false
var server_task_account_id := ""
var server_challenge_id := ""
var server_wave: Array = []
var server_destroyed: Dictionary = {}
var server_impacted: Dictionary = {}
var server_action_sequence := 0
var server_action_busy := false
var server_action_failed := false
var server_pending_action: Dictionary = {}
var server_validation_closed := false
var server_finish_busy := false
var server_finish_failed := false
var server_task_finished := false
var server_task_abandoned := false
var server_task_result: Dictionary = {}
var server_task_message := ""
var server_anchor_elapsed_ms := 0.0
var server_anchor_local_msec := 0
var server_rtt_ms := 0.0
var server_finish_retry_at := 0

func configure(game_host: Node) -> void:
	host = game_host
	api = host.get("online_client") if host != null else null

func configure_server_task(game_host: Node, run_data: Dictionary, account_id: String, request_rtt_ms: int) -> void:
	configure(game_host)
	server_task_mode = true
	server_task_account_id = account_id
	server_challenge_id = str(run_data.get("challenge_id",""))
	server_wave = run_data.get("wave",[]).duplicate(true) if run_data.get("wave",[]) is Array else []
	server_anchor_elapsed_ms = float(run_data.get("elapsed_ms",0)) + float(maxi(0,request_rtt_ms)) * 0.5
	server_anchor_local_msec = Time.get_ticks_msec()
	server_rtt_ms = float(maxi(0,request_rtt_ms))
	server_action_sequence = maxi(0,int(run_data.get("action_count",0)))
	lives = clampi(int(run_data.get("lives",3)),0,3)
	shield_cooldown = float(maxi(0,int(run_data.get("shield_cooldown_remaining_ms",0)))) / 1000.0
	score = maxi(0,int(run_data.get("shards_destroyed",0)))
	for state_value in run_data.get("shard_state",[]):
		if state_value is Dictionary:
			var shard_id := int(state_value.get("shard_id",0))
			match str(state_value.get("status","flying")):
				"destroyed": server_destroyed[shard_id] = true
				"impacted": server_impacted[shard_id] = true
	if lives <= 0:
		server_validation_closed = true
	server_task_message = "Схема, координаты и время заданы сервером"

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	grab_focus()
	best = 0 if server_task_mode else _load_best()
	resized.connect(queue_redraw)
	if server_task_mode:
		_reset_server_round()
	else:
		_reset_round()
		_load_leaderboard()

func _load_best() -> int:
	var file := ConfigFile.new()
	if file.load("user://tower_guard.cfg") == OK:
		return int(file.get_value("game", "best", 0))
	return 0

func _save_best() -> void:
	var file := ConfigFile.new()
	file.set_value("game", "best", best)
	file.save("user://tower_guard.cfg")

func _preview_ranking_data() -> Array:
	var names := [
		["Исаев М.", 12840], ["Хаджиев А.", 11970], ["Даудова З.", 11420],
		["Игрок", 10300], ["Арсанукаев А.", 9870], ["Эльдаров Х.", 9530],
		["Мусаева А.", 9280], ["Саидов Р.", 8910], ["Магомадов И.", 8560], ["Кадырова Л.", 8120]
	]
	var rows: Array = []
	for i in range(names.size()):
		var entry: Array = names[i]
		var entry_score := maxi(int(entry[1]), best) if str(entry[0]) == "Игрок" else int(entry[1])
		rows.append({"rank": i + 1, "nickname": str(entry[0]), "best_score": entry_score, "avatar_id": str(host.get("avatar_id")) if str(entry[0]) == "Игрок" and host != null else ""})
	return rows

func _reset_round() -> void:
	enemies.clear()
	impacts.clear()
	score = 0
	lives = 3
	combo = 0
	spawn_clock = 2.8
	shield_cooldown = 0.0
	game_over = false
	pulse = 0.0
	var opening_spawns: Array[Vector2] = [Vector2(58, 158), Vector2(332, 174), Vector2(106, 292), Vector2(292, 310)]
	for spawn in opening_spawns:
		_spawn_shard(spawn, false)
	queue_redraw()

func _reset_server_round() -> void:
	enemies.clear()
	impacts.clear()
	# Preserve server-confirmed state supplied by start_v2 when resuming an active run.
	server_action_busy = false
	server_action_failed = false
	server_pending_action.clear()
	server_finish_busy = false
	server_finish_failed = false
	server_task_finished = false
	server_task_abandoned = false
	server_task_result.clear()
	score = maxi(0,int(server_destroyed.size()))
	lives = clampi(lives,0,3)
	combo = 0
	game_over = false
	pulse = 0.0
	queue_redraw()

func _server_elapsed_ms(include_input_latency: bool = true) -> float:
	var elapsed := server_anchor_elapsed_ms + float(Time.get_ticks_msec() - server_anchor_local_msec)
	if include_input_latency:
		elapsed += server_rtt_ms * 0.5
	return elapsed

func _server_account_matches() -> bool:
	return host != null and api != null and str(api.get("user_id")) == server_task_account_id

func _process_server_wave(delta: float) -> void:
	if server_task_abandoned:
		return
	if not _server_account_matches():
		server_task_abandoned = true
		server_task_message = "Аккаунт изменился. Серверный забег остановлен без награды."
		queue_redraw()
		return
	pulse += delta
	shield_cooldown = maxf(0.0,shield_cooldown-delta)
	var elapsed_ms := _server_elapsed_ms()
	var survivors: Array[Dictionary] = []
	var wave_end_ms := 0
	for shard_value in server_wave:
		if not shard_value is Dictionary:
			continue
		var shard: Dictionary = shard_value
		var shard_id := int(shard.get("shard_id",shard.get("id",0)))
		var spawn_ms := int(shard.get("spawn_after_ms",shard.get("spawn_ms",0)))
		var duration_ms := int(shard.get("duration_ms",0))
		wave_end_ms = maxi(wave_end_ms,spawn_ms+duration_ms)
		if server_destroyed.has(shard_id) or elapsed_ms < spawn_ms:
			continue
		var start := Vector2(float(shard.start_x),float(shard.start_y))
		var control := Vector2(float(shard.control_x),float(shard.control_y))
		var target := Vector2(float(shard.target_x),float(shard.target_y))
		if elapsed_ms >= spawn_ms+duration_ms:
			if not server_impacted.has(shard_id):
				server_impacted[shard_id] = true
				impacts.append({"position":target,"age":0.0,"color":Color("#f08b62")})
			continue
		var progress := clampf((elapsed_ms-float(spawn_ms))/float(maxi(duration_ms,1)),0.0,1.0)
		survivors.append({"position":_bezier_point(start,control,target,progress),"start":start,"control":control,"target":target,
			"progress":progress,"duration":float(duration_ms)/1000.0,"radius":float(shard.get("radius",17.0)),
			"points":0,"elite":false,"variant":posmod(shard_id-1,SHARD_TYPES.size()),"server_shard_id":shard_id})
	enemies = survivors
	for i in range(impacts.size()-1,-1,-1):
		impacts[i].age = float(impacts[i].age)+delta
		if float(impacts[i].age)>0.42:
			impacts.remove_at(i)
	if not server_task_finished and not server_task_abandoned and not server_action_busy and server_pending_action.is_empty():
		if server_finish_failed:
			if Time.get_ticks_msec()>=server_finish_retry_at:
				call_deferred("_finish_server_wave")
		elif elapsed_ms>=wave_end_ms+100:
			call_deferred("_finish_server_wave")
	queue_redraw()

func _submit_server_action(point: Vector2) -> void:
	if not server_task_mode or server_task_finished or server_task_abandoned or server_validation_closed or server_action_busy or not server_pending_action.is_empty():
		return
	server_pending_action = {"sequence":server_action_sequence+1,"x":clampf(point.x,0.0,FIELD.x),"y":clampf(point.y,0.0,FIELD.y)}
	server_action_failed = false
	_send_pending_server_action()

func _send_pending_server_action() -> void:
	if server_action_busy or server_pending_action.is_empty() or not _server_account_matches():
		return
	server_action_busy = true
	var sent_at := Time.get_ticks_msec()
	var request := server_pending_action.duplicate(true)
	var response: Dictionary = await api.call_rpc("game_personal_tower_guard_wave_action_v2",{
		"p_challenge_id":server_challenge_id,"p_sequence":int(request.sequence),"p_x":float(request.x),"p_y":float(request.y)})
	var rtt := maxi(0,Time.get_ticks_msec()-sent_at)
	server_action_busy = false
	if not _server_account_matches():
		server_task_abandoned = true
		server_task_message = "Аккаунт изменился. Ответ сервера не применён."
		queue_redraw()
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		server_action_failed = true
		server_task_message = "Связь прервалась. Коснись экрана, чтобы повторить то же действие."
		queue_redraw()
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled",false)):
		server_action_failed = true
		server_task_message = "Сервер не подтвердил действие. Коснись экрана для повтора."
		queue_redraw()
		return
	server_pending_action.clear()
	server_action_failed = false
	server_task_message = "Действие проверено сервером"
	if bool(data.get("expired",false)):
		server_validation_closed = true
		server_finish_failed = true
		server_finish_retry_at = Time.get_ticks_msec()
		server_task_message = "Время серверного забега истекло. Получи итог без локальной награды."
		return
	if bool(data.get("accepted",false)):
		server_action_sequence = int(data.get("action_count",server_action_sequence+1))
		lives = clampi(int(data.get("lives",lives)),0,3)
		var hit_id := int(data.get("hit_shard_id",0))
		if bool(data.get("hit",false)) and hit_id > 0:
			server_destroyed[hit_id] = true
			score += 1
			combo += 1
			impacts.append({"position":Vector2(float(request.x),float(request.y)),"age":0.0})
	if data.has("elapsed_ms"):
		server_rtt_ms = float(rtt) if server_rtt_ms <= 0.0 else lerpf(server_rtt_ms,float(rtt),0.35)
		server_anchor_elapsed_ms = float(data.elapsed_ms)+server_rtt_ms*0.5
		server_anchor_local_msec = Time.get_ticks_msec()
	if bool(data.get("finished",false)) and not bool(data.get("qualified",false)):
		server_validation_closed = true
		lives = 0
	queue_redraw()

func _retry_server_action() -> void:
	if server_action_failed and not server_pending_action.is_empty() and not server_action_busy:
		server_action_failed = false
		_send_pending_server_action()

func _finish_server_wave() -> void:
	if not server_task_mode or server_task_finished or server_task_abandoned or server_finish_busy or server_action_busy or not server_pending_action.is_empty():
		return
	var wave_end_ms := 0
	for shard_value in server_wave:
		if shard_value is Dictionary:
			wave_end_ms = maxi(wave_end_ms,int(shard_value.get("spawn_after_ms",shard_value.get("spawn_ms",0)))+int(shard_value.get("duration_ms",0)))
	if _server_elapsed_ms(false)<wave_end_ms:
		return
	if not _server_account_matches():
		server_task_abandoned = true
		server_task_message = "Аккаунт изменился. Забег не выплачивается этому профилю."
		queue_redraw()
		return
	server_finish_busy = true
	server_finish_failed = false
	var response: Dictionary = await api.call_rpc("game_personal_tower_guard_wave_finish_v2",{"p_challenge_id":server_challenge_id})
	server_finish_busy = false
	if not _server_account_matches():
		server_task_abandoned = true
		server_task_message = "Аккаунт изменился. Ответ и выплата не применены к новому профилю."
		queue_redraw()
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		server_finish_failed = true
		server_finish_retry_at = Time.get_ticks_msec()+1500
		server_task_message = "Не удалось получить серверный итог. Коснись экрана, чтобы повторить."
		queue_redraw()
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled",false)):
		server_finish_failed = true
		server_finish_retry_at = Time.get_ticks_msec()+1500
		server_task_message = "Сервер не подтвердил итог. Награды локально нет. Повтори отправку."
		queue_redraw()
		return
	if not bool(data.get("finished",false)):
		server_finish_retry_at = Time.get_ticks_msec()+250
		server_task_message = "Ждём серверное завершение волны…"
		queue_redraw()
		return
	server_task_finished = true
	server_task_result = data.duplicate(true)
	server_task_message = "Результат рассчитан сервером"
	if host != null and host.has_method("complete_personal_tower_guard_task"):
		host.call_deferred("complete_personal_tower_guard_task",data,server_task_account_id)
	game_over = true
	if data.has("lives"):
		lives = clampi(int(data.lives),0,3)
	queue_redraw()

func _process(delta: float) -> void:
	if game_over or leaderboard_open:
		return
	if server_task_mode:
		_process_server_wave(delta)
		return
	pulse += delta
	shield_cooldown = maxf(0.0, shield_cooldown - delta)
	spawn_clock -= delta
	if spawn_clock <= 0.0:
		_spawn_enemy()
		spawn_clock = maxf(0.48, 1.18 - float(score) * 0.009) * randf_range(0.82, 1.18)
	var survivors: Array[Dictionary] = []
	for enemy in enemies:
		var progress := minf(1.0, float(enemy.progress) + delta / float(enemy.duration))
		enemy.progress = progress
		enemy.position = _bezier_point(enemy.start, enemy.control, enemy.target, progress)
		if progress >= 1.0:
			var impact_position: Vector2 = enemy.target
			if shield_cooldown <= 0.0:
				lives -= 1
				combo = 0
				shield_cooldown = 0.85
				impacts.append({"position": impact_position, "age": 0.0, "color": Color("#f08b62")})
				if lives <= 0:
					_end_game()
			else:
				impacts.append({"position": impact_position, "age": 0.0, "color": Color("#5be1ce")})
		else:
			survivors.append(enemy)
	enemies = survivors
	for i in range(impacts.size() - 1, -1, -1):
		impacts[i].age = float(impacts[i].age) + delta
		if float(impacts[i].age) > 0.42:
			impacts.remove_at(i)
	queue_redraw()

func _spawn_enemy() -> void:
	var spawn: Vector2
	var edge := randi_range(0, 3)
	match edge:
		0:
			spawn = Vector2(randf_range(34.0, FIELD.x - 34.0), randf_range(122.0, 190.0))
		1:
			spawn = Vector2(-18.0, randf_range(175.0, 325.0))
		2:
			spawn = Vector2(FIELD.x + 18.0, randf_range(175.0, 325.0))
		_:
			spawn = Vector2(randf_range(24.0, FIELD.x - 24.0), randf_range(190.0, 285.0))
	var elite := randf() < minf(0.10 + float(score) * 0.003, 0.24)
	_spawn_shard(spawn, elite)

func _spawn_shard(start: Vector2, elite: bool) -> void:
	var angle := randf_range(-PI, PI)
	var target := SHIELD_CENTER + Vector2(cos(angle) * SHIELD_RADIUS.x, sin(angle) * SHIELD_RADIUS.y)
	var side := -1.0 if randf() < 0.5 else 1.0
	var control := start.lerp(target, 0.5) + Vector2(randf_range(24.0, 58.0) * side, -randf_range(8.0, 34.0))
	var travel_speed := 82.0 + minf(float(score) * 0.35, 38.0)
	if elite:
		travel_speed *= 1.25
	var variant := 2 if elite else randi_range(0, SHARD_TYPES.size() - 1)
	enemies.append({
		"position": start,
		"start": start,
		"control": control,
		"target": target,
		"progress": 0.0,
		"duration": maxf(1.5, start.distance_to(target) / travel_speed),
		"radius": 19.0 if elite else 17.0,
		"points": 3 if elite else 1,
		"elite": elite,
		"variant": variant
	})

func _bezier_point(start: Vector2, control: Vector2, finish: Vector2, progress: float) -> Vector2:
	var inverse := 1.0 - progress
	return start * inverse * inverse + control * 2.0 * inverse * progress + finish * progress * progress

func _end_game() -> void:
	game_over = true
	if score > 0:
		_submit_score()

func _submit_score() -> void:
	if server_task_mode:
		return
	if VisualPreview.active():
		leaderboard_rows = _preview_ranking_data()
		leaderboard_status = "Тестовый результат сохранён локально"
		queue_redraw()
		return
	if api == null or not api.has_method("call_rpc"):
		leaderboard_status = "Рейтинг временно недоступен"
		return
	var player_name := str(host.get("nickname")) if host != null else "Игрок"
	var portrait := str(host.get("avatar_id")) if host != null else ""
	var response: Dictionary = await api.call_rpc("game_tower_guard_submit_v1", {"p_score": score, "p_nickname": player_name, "p_avatar_id": portrait})
	leaderboard_status = "Рекорд добавлен в общий рейтинг" if response.get("ok", false) else "Не удалось отправить рекорд"
	if response.get("ok", false):
		_load_leaderboard()
	queue_redraw()

func _load_leaderboard() -> void:
	if server_task_mode:
		return
	if leaderboard_busy:
		return
	leaderboard_busy = true
	leaderboard_status = "Загружаем рейтинг…"
	if VisualPreview.active():
		leaderboard_rows = _preview_ranking_data()
		leaderboard_status = "Тестовый профиль"
		leaderboard_busy = false
		queue_redraw()
		return
	if api == null or not api.has_method("call_rpc"):
		leaderboard_status = "Рейтинг временно недоступен"
		leaderboard_busy = false
		queue_redraw()
		return
	var response: Dictionary = await api.call_rpc("game_tower_guard_ranking_v1", {"p_limit": 10})
	if response.get("ok", false) and response.get("data") is Array:
		leaderboard_rows = response.data
		leaderboard_status = "Топ защитников башни"
	else:
		leaderboard_status = "Рейтинг временно недоступен"
	leaderboard_busy = false
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_handle_tap(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_handle_tap(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_BACKSPACE:
			if leaderboard_open:
				leaderboard_open = false
				queue_redraw()
			else:
				close_requested.emit()

func _handle_tap(screen_point: Vector2) -> void:
	if field_scale <= 0.0 or field_scale_x <= 0.0:
		return
	var point := Vector2(
		(screen_point.x - field_origin.x) / field_scale_x,
		(screen_point.y - field_origin.y) / field_scale
	)
	if leaderboard_open:
		if point.y < 58.0 and point.x < 118.0:
			leaderboard_open = false
			queue_redraw()
			return
		if point.y < 145.0 and point.x > FIELD.x - 90.0:
			leaderboard_open = false
			queue_redraw()
		elif point.y > FIELD.y - 88.0:
			_load_leaderboard()
		return
	if point.y < 54.0 and point.x < 112.0:
		close_requested.emit()
		return
	if not server_task_mode and point.y > FIELD.y - 168.0 and point.x > FIELD.x - 104.0:
		leaderboard_open = true
		_load_leaderboard()
		return
	if game_over:
		if server_task_mode:
			close_requested.emit()
		else:
			_reset_round()
		return
	if server_task_mode:
		if server_task_abandoned:
			close_requested.emit()
		elif server_action_failed:
			_retry_server_action()
		elif server_finish_failed:
			_finish_server_wave()
		elif server_validation_closed:
			return
		else:
			_submit_server_action(point)
		return
	var target_index := -1
	var nearest := INF
	for i in range(enemies.size()):
		var enemy: Dictionary = enemies[i]
		var distance := point.distance_to(enemy.position)
		var hit_radius := float(enemy.radius) + 6.0
		if distance <= hit_radius and distance < nearest:
			nearest = distance
			target_index = i
	if target_index >= 0:
		var defeated: Dictionary = enemies[target_index]
		impacts.append({"position": defeated.position, "age": 0.0})
		enemies.remove_at(target_index)
		combo += 1
		score += int(defeated.get("points", 1)) + mini(combo / 5, 4)
		if score > best:
			best = score
			_save_best()
		queue_redraw()

func _draw() -> void:
	var viewport := size
	if viewport.x <= 0.0 or viewport.y <= 0.0:
		return
	field_scale = viewport.y / FIELD.y
	field_scale_x = viewport.x / FIELD.x
	field_origin = Vector2.ZERO
	draw_rect(Rect2(Vector2.ZERO, viewport), Color("#07111f"))
	draw_set_transform(field_origin, 0.0, Vector2(field_scale_x, field_scale))
	var background_size := BACKDROP.get_size()
	var background_scale := maxf(FIELD.x / background_size.x, FIELD.y / background_size.y)
	var fitted_background_size := background_size * background_scale
	var background_origin := (FIELD - fitted_background_size) * 0.5
	draw_texture_rect(BACKDROP, Rect2(background_origin, fitted_background_size), false)
	draw_rect(Rect2(Vector2.ZERO, FIELD), Color(0.01, 0.04, 0.09, 0.10))
	_draw_tower()
	draw_set_transform(field_origin, 0.0, Vector2(field_scale_x, field_scale))
	_draw_hud()
	for enemy in enemies:
		_draw_enemy(enemy)
	if game_over:
		_draw_game_over()
	for impact in impacts:
		_draw_impact(impact)
	if server_task_mode:
		_draw_server_schedule()
	else:
		_draw_compact_leaderboard()
	if leaderboard_open:
		_draw_leaderboard()

func _draw_server_schedule() -> void:
	_draw_panel(Rect2(12,552,FIELD.x-24.0,178),Color("#091a2a"))
	draw_string(ThemeDB.fallback_font,Vector2(0,574),"СЕРВЕРНАЯ СХЕМА: старт · контроль · цель (390×740)",HORIZONTAL_ALIGNMENT_CENTER,FIELD.x,9,Color("#f0cc7b"))
	for index in range(mini(server_wave.size(),4)):
		var shard: Dictionary = server_wave[index]
		var shard_id := int(shard.get("shard_id",shard.get("id",index+1)))
		var y := 600.0+float(index)*27.0
		var marker := "ПОПАДАНИЕ" if server_destroyed.has(shard_id) else ("УДАР" if server_impacted.has(shard_id) else "ПОЛЁТ")
		var route := "#%d [%d,%d] C[%d,%d] -> [%d,%d]  %d ms  %s" % [shard_id,int(shard.start_x),int(shard.start_y),int(shard.control_x),int(shard.control_y),int(shard.target_x),int(shard.target_y),int(shard.duration_ms),marker]
		draw_string(ThemeDB.fallback_font,Vector2(18,y),route,HORIZONTAL_ALIGNMENT_LEFT,FIELD.x-36.0,8,Color("#9fd8d2" if server_destroyed.has(shard_id) else "#d4e2ec"))
	var message_color := Color("#f1bd72") if server_action_failed or server_finish_failed or server_task_abandoned else Color("#8dd8cd")
	draw_string(ThemeDB.fallback_font,Vector2(16,718),server_task_message,HORIZONTAL_ALIGNMENT_CENTER,FIELD.x-32.0,8,message_color)

func _draw_tower() -> void:
	var base := SHIELD_CENTER
	var damage_stage := 0 if lives >= 3 else (1 if lives == 2 else 2)
	draw_circle(base, 96.0 + sin(pulse * 2.0) * 2.0, Color(0.12, 0.78, 0.73, 0.08))
	draw_texture_rect(TOWER_STAGES[damage_stage], Rect2(115, 329, 160, 220), false)
	var shield_points := PackedVector2Array()
	for i in range(49):
		var angle := TAU * float(i) / 48.0
		var wobble := sin(pulse * 2.8 + angle * 3.0) * 1.5
		shield_points.append(base + Vector2(cos(angle) * (SHIELD_RADIUS.x + wobble), sin(angle) * (SHIELD_RADIUS.y + wobble)))
	var shield_alpha := 0.42 if shield_cooldown <= 0.0 else 0.9
	draw_polyline(shield_points, Color(0.32, 0.93, 0.88, shield_alpha), 1.25 if shield_cooldown <= 0.0 else 2.8, true)
	draw_arc(base, 87.0 + sin(pulse * 3.0) * 1.5, PI * 0.08, PI * 0.92, 40, Color(0.43, 0.90, 0.82, 0.22), 1.0)
	if shield_cooldown > 0.0:
		var strength := shield_cooldown / 0.85
		draw_arc(base, 91.0, -PI * 0.5, TAU * strength - PI * 0.5, 48, Color(0.54, 0.97, 0.86, 0.25 + 0.65 * strength), 2.0)

func _draw_hud() -> void:
	if server_task_mode:
		draw_string(HUD_FACE,Vector2(0,150),"\u0412\u043e\u043b\u043d\u0430 \u0437\u0430\u0434\u0430\u043d\u0438\u044f \u00b7 \u0434\u0435\u0439\u0441\u0442\u0432\u0438\u0439: %d" % server_action_sequence,HORIZONTAL_ALIGNMENT_CENTER,FIELD.x,10,Color("#d4e6e8"))
	_draw_back_button("‹ НАЗАД")
	_draw_panel(Rect2(112, 11, 166, 52), Color("#27332c"))
	draw_colored_polygon(PackedVector2Array([Vector2(189, 14), Vector2(195, 10), Vector2(201, 14), Vector2(195, 21)]), Color("#e9c16e"))
	draw_string(HUD_FACE, Vector2(0, 43), "ЩИТ ХРЕБТА", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 18, Color("#f4d18a"))
	draw_string(HUD_FACE, Vector2(0, 57), "ОБОРОНА КРЕПОСТИ", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 8, Color("#bdc9bc"))
	_draw_panel(Rect2(16, 70, 128, 42), Color("#23302a"))
	draw_string(HUD_FACE, Vector2(27, 87), "СЧЁТ", HORIZONTAL_ALIGNMENT_LEFT, 54, 9, Color("#bdc9bc"))
	draw_string(HUD_FACE, Vector2(27, 105), "%06d" % score, HORIZONTAL_ALIGNMENT_LEFT, 104, 18, Color("#fff0c8"))
	_draw_panel(Rect2(246, 70, 128, 42), Color("#23302a"))
	draw_string(HUD_FACE, Vector2(257, 87), "ЦЕЛОСТНОСТЬ", HORIZONTAL_ALIGNMENT_LEFT, 103, 9, Color("#bdc9bc"))
	for i in range(3):
		_draw_shield_icon(Vector2(278.0 + float(i) * 32.0, 99.0), i < lives)
	if combo >= 2:
		_draw_panel(Rect2(135, 117, 120, 23), Color("#0c3841"))
		draw_string(HUD_FACE, Vector2(135, 133), "СЕРИЯ  ×%d" % combo, HORIZONTAL_ALIGNMENT_CENTER, 120, 10, Color("#75ded4"))
	else:
		var shield_caption := "КУПОЛ АКТИВЕН" if shield_cooldown <= 0.0 else "ЩИТ ВОССТАНАВЛИВАЕТСЯ"
		draw_string(HUD_FACE, Vector2(0, 135), shield_caption, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 9, Color("#68d3cd" if shield_cooldown <= 0.0 else "#f1bd72"))

func _draw_shield_icon(center: Vector2, active: bool) -> void:
	var color := Color("#5be7dc") if active else Color("#52616d")
	var points := PackedVector2Array([
		center + Vector2(0, -13), center + Vector2(11, -8), center + Vector2(9, 5),
		center + Vector2(0, 14), center + Vector2(-9, 5), center + Vector2(-11, -8),
		center + Vector2(0, -13)
	])
	draw_polyline(points, color, 2.2, true)
	draw_circle(center + Vector2(-3, -1), 2.4, color)
	draw_circle(center + Vector2(3, -1), 2.4, color)
	draw_colored_polygon(PackedVector2Array([center + Vector2(-5, 0), center + Vector2(5, 0), center + Vector2(0, 6)]), color)

func _draw_enemy(enemy: Dictionary) -> void:
	var position: Vector2 = enemy.position
	var radius := float(enemy.radius)
	var elite := bool(enemy.get("elite", false))
	var variant := clampi(int(enemy.get("variant", 0)), 0, SHARD_TYPES.size() - 1)
	var glow := Color(0.22, 0.88, 0.82, 0.15) if not elite else Color(1.0, 0.66, 0.28, 0.21)
	draw_circle(position, radius + 8.0, glow)
	var shard_size := radius * (2.65 if elite else 2.35)
	var shard_rect := Rect2(position - Vector2.ONE * shard_size * 0.5, Vector2.ONE * shard_size)
	draw_texture_rect(SHARD_TYPES[variant], shard_rect, false)
	var ring_color := Color("#ffd274") if elite else Color(0.52, 0.91, 0.85, 0.62)
	var ring := PackedVector2Array()
	for i in range(7):
		var angle := TAU * float(i) / 6.0 + PI / 6.0 + pulse * (0.25 if elite else -0.18)
		ring.append(position + Vector2(cos(angle), sin(angle)) * (radius + 4.0))
	draw_polyline(ring, ring_color, 1.5 if elite else 1.0, true)

func _draw_impact(effect: Dictionary) -> void:
	var age := float(effect.age)
	var center: Vector2 = effect.position
	var radius := 10.0 + age * 105.0
	var alpha := 1.0 - age / 0.42
	var effect_color: Color = effect.get("color", Color(0.49, 0.98, 0.86))
	var burst := PackedVector2Array()
	for i in range(7):
		var angle := TAU * float(i) / 6.0
		burst.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_polyline(burst, Color(effect_color.r, effect_color.g, effect_color.b, alpha), 2.0, true)
	for i in range(6):
		var angle := TAU * float(i) / 6.0
		var inner := center + Vector2(cos(angle), sin(angle)) * (radius * 0.48)
		var outer := center + Vector2(cos(angle), sin(angle)) * (radius * 0.82)
		draw_line(inner, outer, Color(effect_color.r, effect_color.g, effect_color.b, alpha), 2.0, true)

func _draw_compact_leaderboard() -> void:
	_draw_panel(Rect2(8, 563, FIELD.x - 16.0, 167), Color("#091a2a"))
	draw_colored_polygon(PackedVector2Array([Vector2(188, 566), Vector2(195, 561), Vector2(202, 566), Vector2(195, 572)]), Color("#e1ba6b"))
	draw_line(Vector2(22, 606), Vector2(FIELD.x - 22.0, 606), Color(0.81, 0.65, 0.34, 0.55), 1.0, true)
	draw_string(ThemeDB.fallback_font, Vector2(0, 600), "ЛЕТОПИСЬ ЗАЩИТНИКОВ", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 14, Color("#f0cc7b"))
	for side in [-1.0, 1.0]:
		var laurel_center := Vector2(94.0 if side < 0.0 else 296.0, 596.0)
		draw_arc(laurel_center, 10.0, PI * 0.18 if side < 0.0 else PI * 0.82, PI * 0.82 if side < 0.0 else PI * 1.82, 16, Color("#d8b260"), 1.2)
		for leaf_index in range(3):
			var leaf_point := laurel_center + Vector2(float(leaf_index - 1) * 5.0, -float(leaf_index) * 2.0)
			draw_circle(leaf_point, 1.4, Color("#e9c873"))
	for i in range(mini(leaderboard_rows.size(), 3)):
		var entry: Dictionary = leaderboard_rows[i]
		var y := 630.0 + float(i) * 29.0
		var rank := int(entry.get("rank", i + 1))
		var medal := Color("#f2c65f") if rank == 1 else (Color("#c6d3db") if rank == 2 else Color("#d5905d"))
		_draw_panel(Rect2(17, y - 18.0, 266, 24), Color("#102238" if i == 0 else "#0b1c2d"))
		draw_circle(Vector2(31, y - 6), 8.5, Color(medal.r, medal.g, medal.b, 0.17))
		draw_arc(Vector2(31, y - 6), 8.5, 0, TAU, 20, medal, 1.0)
		draw_string(ThemeDB.fallback_font, Vector2(26, y - 2), str(rank), HORIZONTAL_ALIGNMENT_LEFT, 12, 10, medal)
		var avatar := Characters.texture(str(entry.get("avatar_id", "")), str(entry.get("nickname", "Игрок")))
		if avatar != null:
			draw_texture_rect(avatar, Rect2(46, y - 16, 20, 20), false)
		draw_string(ThemeDB.fallback_font, Vector2(73, y - 2), str(entry.get("nickname", "Игрок")), HORIZONTAL_ALIGNMENT_LEFT, 116, 11, Color("#edf3f4"))
		draw_string(ThemeDB.fallback_font, Vector2(196, y - 2), "%d" % int(entry.get("best_score", 0)), HORIZONTAL_ALIGNMENT_RIGHT, 78, 12, Color("#f2ce7e"))
	if leaderboard_rows.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(18, 661), "Рейтинг загружается…", HORIZONTAL_ALIGNMENT_CENTER, 266, 12, Color("#afc2cc"))
	_draw_panel(Rect2(FIELD.x - 92.0, 643, 78, 42), Color("#0d3841"))
	draw_string(ThemeDB.fallback_font, Vector2(FIELD.x - 90.0, 668), "ВСЕ 10  ›", HORIZONTAL_ALIGNMENT_CENTER, 74, 10, Color("#dff9ee"))

func _draw_game_over() -> void:
	if server_task_mode:
		draw_rect(Rect2(Vector2.ZERO,FIELD),Color(0.01,0.04,0.09,0.78))
		_draw_panel(Rect2(28,268,FIELD.x-56.0,190),Color("#102035"))
		var passed := bool(server_task_result.get("qualified",false))
		var reward := int(server_task_result.get("reward_coins",0))
		var title := "ВОЛНА ПРОЙДЕНА" if passed else "ВОЛНА НЕ ПРОЙДЕНА"
		draw_string(ThemeDB.fallback_font,Vector2(0,316),title,HORIZONTAL_ALIGNMENT_CENTER,FIELD.x,18,Color("#f2ce7e" if passed else "#ed9676"))
		draw_string(ThemeDB.fallback_font,Vector2(0,361),"Сервер начислил: +%s" % str(reward),HORIZONTAL_ALIGNMENT_CENTER,FIELD.x,18,Color.WHITE)
		draw_string(ThemeDB.fallback_font,Vector2(0,398),"Звание ×%d · день UTC %s" % [int(server_task_result.get("reward_multiplier",1)),str(server_task_result.get("period_start",""))],HORIZONTAL_ALIGNMENT_CENTER,FIELD.x-34.0,10,Color("#b9d6dc"))
		draw_string(ThemeDB.fallback_font,Vector2(0,500),"Коснись экрана, чтобы вернуться к заданиям",HORIZONTAL_ALIGNMENT_CENTER,FIELD.x,12,Color("#edf3f4"))
		return
	draw_rect(Rect2(Vector2.ZERO, FIELD), Color(0.01, 0.04, 0.09, 0.72))
	_draw_panel(Rect2(28, 268, FIELD.x - 56.0, 190), Color("#102035"))
	draw_string(ThemeDB.fallback_font, Vector2(0, 316), "ОБОРОНА ЗАВЕРШЕНА", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 20, Color("#f2ce7e"))
	draw_string(ThemeDB.fallback_font, Vector2(0, 361), "Осколков расколото: %d" % score, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 24, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(0, 398), "Лучший результат: %d" % best, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 15, Color("#b9d6dc"))
	draw_string(ThemeDB.fallback_font, Vector2(0, 500), "Коснись экрана, чтобы сыграть ещё", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 14, Color("#edf3f4"))

func _draw_leaderboard() -> void:
	draw_rect(Rect2(Vector2.ZERO, FIELD), Color(0.01, 0.04, 0.09, 0.84))
	_draw_panel(Rect2(20, 116, FIELD.x - 40.0, 505), Color("#101e31"))
	draw_colored_polygon(PackedVector2Array([Vector2(186, 128), Vector2(195, 120), Vector2(204, 128), Vector2(195, 137)]), Color("#e9c16e"))
	draw_string(ThemeDB.fallback_font, Vector2(0, 164), "ЗАЛ СЛАВЫ", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 20, Color("#f1cb79"))
	draw_string(ThemeDB.fallback_font, Vector2(0, 184), "ТОП 10 ЗАЩИТНИКОВ", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 10, Color("#9bbdc5"))
	draw_string(ThemeDB.fallback_font, Vector2(350, 155), "×", HORIZONTAL_ALIGNMENT_CENTER, 30, 25, Color.WHITE)
	_draw_leaderboard_rows(224.0, 31.0, 10)
	_draw_back_button("‹ В ИГРУ")
	draw_string(ThemeDB.fallback_font, Vector2(20, 568), leaderboard_status, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x - 40.0, 12, Color("#a9c5cf"))
	_draw_panel(Rect2(112, FIELD.y - 78.0, FIELD.x - 224.0, 40.0), Color("#167f83"))
	draw_string(ThemeDB.fallback_font, Vector2(0, FIELD.y - 51.0), "ОБНОВИТЬ", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 13, Color.WHITE)

func _draw_leaderboard_rows(start_y: float, spacing: float, limit: int) -> void:
	if leaderboard_rows.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(24, start_y + spacing * 2.0), leaderboard_status, HORIZONTAL_ALIGNMENT_CENTER, FIELD.x - 48.0, 12, Color("#b9d6dc"))
		return
	for i in range(mini(leaderboard_rows.size(), limit)):
		var entry: Dictionary = leaderboard_rows[i]
		var y := start_y + float(i) * spacing
		var color := Color("#44391f") if i == 0 else (Color("#263447") if i == 1 else (Color("#3d3028") if i == 2 else (Color("#192b42") if i % 2 == 0 else Color("#15263a"))))
		_draw_panel(Rect2(30, y - 18.0, FIELD.x - 60.0, spacing - 3.0), color)
		var rank := int(entry.get("rank", i + 1))
		var medal := Color("#f3ca69") if rank == 1 else (Color("#c4d2df") if rank == 2 else (Color("#d89a64") if rank == 3 else Color("#95abbc")))
		draw_string(ThemeDB.fallback_font, Vector2(40, y), "%02d" % rank, HORIZONTAL_ALIGNMENT_LEFT, 28, 12, medal)
		var avatar := Characters.texture(str(entry.get("avatar_id", "")), str(entry.get("nickname", "")))
		if avatar != null:
			draw_texture_rect(avatar, Rect2(76, y - 15.0, 20, 20), false)
		draw_string(ThemeDB.fallback_font, Vector2(105, y), str(entry.get("nickname", "Игрок")), HORIZONTAL_ALIGNMENT_LEFT, 158, 12, Color("#edf3f4"))
		draw_string(ThemeDB.fallback_font, Vector2(FIELD.x - 91.0, y), "%d" % int(entry.get("best_score", 0)), HORIZONTAL_ALIGNMENT_RIGHT, 48, 13, Color("#f2ce7e"))

func _draw_back_button(caption: String) -> void:
	var rect := Rect2(12, 16, 88, 36)
	var shape := PackedVector2Array([
		Vector2(rect.position.x + 12, rect.position.y), Vector2(rect.end.x - 8, rect.position.y),
		Vector2(rect.end.x, rect.position.y + 8), Vector2(rect.end.x, rect.end.y - 8),
		Vector2(rect.end.x - 8, rect.end.y), Vector2(rect.position.x + 12, rect.end.y),
		Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5), Vector2(rect.position.x + 12, rect.position.y),
	])
	draw_colored_polygon(shape, Color("#10263a"))
	draw_polyline(shape, Color("#d6b66e"), 1.4, true)
	draw_polyline(PackedVector2Array([Vector2(25, 19), Vector2(89, 19), Vector2(96, 26)]), Color(0.91, 0.78, 0.49, 0.42), 0.8, true)
	draw_line(Vector2(32, 34), Vector2(23, 34), Color("#f1d58f"), 2.0, true)
	draw_line(Vector2(23, 34), Vector2(31, 26), Color("#f1d58f"), 2.0, true)
	draw_line(Vector2(23, 34), Vector2(31, 42), Color("#f1d58f"), 2.0, true)
	var label := "НАЗАД" if caption.contains("НАЗАД") else "В ИГРУ"
	draw_string(ThemeDB.fallback_font, Vector2(37, 39), label, HORIZONTAL_ALIGNMENT_LEFT, 58, 10, Color("#f3e5bf"))

func _draw_panel(rect: Rect2, color: Color) -> void:
	var corner := minf(7.0, minf(rect.size.x * 0.12, rect.size.y * 0.28))
	var points := PackedVector2Array([
		Vector2(rect.position.x + corner, rect.position.y), Vector2(rect.end.x - corner, rect.position.y),
		Vector2(rect.end.x, rect.position.y + corner), Vector2(rect.end.x, rect.end.y - corner),
		Vector2(rect.end.x - corner, rect.end.y), Vector2(rect.position.x + corner, rect.end.y),
		Vector2(rect.position.x, rect.end.y - corner), Vector2(rect.position.x, rect.position.y + corner),
		Vector2(rect.position.x + corner, rect.position.y)
	])
	draw_colored_polygon(points, color)
	draw_polyline(points, Color(0.86, 0.68, 0.36, 0.88), 1.0 if rect.size.y < 30.0 else 1.35, true)
	var inner_rect := Rect2(rect.position + Vector2(3.0, 3.0), rect.size - Vector2(6.0, 6.0))
	if inner_rect.size.x > 8.0 and inner_rect.size.y > 8.0:
		var inner_corner := minf(4.0, minf(inner_rect.size.x * 0.12, inner_rect.size.y * 0.28))
		var inner_points := PackedVector2Array([
			Vector2(inner_rect.position.x + inner_corner, inner_rect.position.y), Vector2(inner_rect.end.x - inner_corner, inner_rect.position.y),
			Vector2(inner_rect.end.x, inner_rect.position.y + inner_corner), Vector2(inner_rect.end.x, inner_rect.end.y - inner_corner),
			Vector2(inner_rect.end.x - inner_corner, inner_rect.end.y), Vector2(inner_rect.position.x + inner_corner, inner_rect.end.y),
			Vector2(inner_rect.position.x, inner_rect.end.y - inner_corner), Vector2(inner_rect.position.x, inner_rect.position.y + inner_corner),
			Vector2(inner_rect.position.x + inner_corner, inner_rect.position.y)
		])
		draw_polyline(inner_points, Color(0.78, 0.62, 0.37, 0.23), 0.65, true)
	if rect.size.y >= 30.0:
		draw_circle(Vector2(rect.position.x + corner, rect.position.y + corner), 1.25, Color("#edcb79"))
		draw_circle(Vector2(rect.end.x - corner, rect.position.y + corner), 1.25, Color("#edcb79"))
		draw_circle(Vector2(rect.end.x - corner, rect.end.y - corner), 1.25, Color("#edcb79"))
		draw_circle(Vector2(rect.position.x + corner, rect.end.y - corner), 1.25, Color("#edcb79"))
