extends Control

signal closed(refresh_scores: bool)

const Rules = preload("res://ui/arcade_rules.gd")
const Client = preload("res://online/client.gd")
const FontFace = preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")

var client: Node
var game_id := ""
var ui_scale := 1.0
var animate_puzzle := true
var account := ""
var run_id := ""
var practice := false
var saving := false
var generation := 0
var refresh_scores := false
var detail: Label
var state_label: Label
var body: VBoxContainer
var board_area: VBoxContainer
var actions: HBoxContainer
var moves_to_save: Array[int] = []

func setup(host: Control, selected_game: String, use_practice: bool) -> void:
	if not Rules.GAMES.has(selected_game):
		queue_free()
		return
	client = host.online_client
	ui_scale = clampf(host.get_viewport_rect().size.x / 430.0,1.0,1.58)
	animate_puzzle = bool(host.effects_enabled)
	account = str(client.user_id) if is_instance_valid(client) else ""
	game_id = selected_game
	name = "ArcadeSession"
	z_index = 117
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var veil := ColorRect.new()
	veil.color = Color("#071223b8")
	veil.set_meta("appearance_modal_dim",veil.color)
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var scroller := ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroller)
	scroller.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroller.offset_top = 18
	scroller.offset_bottom = -18
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroller.add_child(center)
	var panel := PanelContainer.new()
	panel.set_meta("appearance_modal_panel",true)
	var frame := host.minigame_frame(Rules.GAMES[game_id].accent,Color("#152034f5")) as StyleBoxFlat
	frame.set_content_margin_all(15)
	panel.add_theme_stylebox_override("panel",frame)
	var measure := func() -> void: panel.custom_minimum_size.x = clampf(size.x - 42.0,240.0,610.0)
	resized.connect(measure)
	center.add_child(panel)
	measure.call()
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation",10)
	panel.add_child(body)

	var top := HBoxContainer.new()
	body.add_child(top)
	var title := caption(Rules.GAMES[game_id].title,26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var exit := make_button("×",close)
	exit.accessibility_name = "Закрыть мини-игру"
	exit.size_flags_horizontal = Control.SIZE_SHRINK_END
	exit.custom_minimum_size.x = roundf(46.0*ui_scale)
	top.add_child(exit)
	detail = caption(Rules.GAMES[game_id].rule,15)
	body.add_child(detail)
	state_label = caption("",17)
	state_label.name = "ArcadeSessionState"
	body.add_child(state_label)
	board_area = VBoxContainer.new()
	body.add_child(board_area)
	actions = HBoxContainer.new()
	actions.add_theme_constant_override("separation",7)
	body.add_child(actions)
	exit.grab_focus()
	begin.call_deferred(use_practice)

func close() -> void:
	generation += 1
	closed.emit(refresh_scores)
	queue_free()

func caption(value: String, points: int) -> Label:
	var item := Label.new()
	item.text = value
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_override("font",FontFace)
	item.add_theme_font_size_override("font_size",roundi(points*ui_scale))
	item.add_theme_color_override("font_color",Color("#eaf3fa"))
	return item

func make_button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = roundf(56.0*ui_scale)
	button.add_theme_font_override("font",FontFace)
	button.add_theme_font_size_override("font_size",roundi(15.0*ui_scale))
	button.pressed.connect(action,CONNECT_DEFERRED)
	return button

func clear_container(container: Control) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

func same_account() -> bool:
	return is_instance_valid(client) and Client.valid_account_id(account) and account == str(client.user_id)

func begin(use_practice: bool, retry_rate_limit: bool = true) -> void:
	if is_queued_for_deletion():
		return
	generation += 1
	var serial := generation
	run_id = ""
	practice = use_practice
	saving = false
	moves_to_save.clear()
	clear_container(board_area)
	clear_container(actions)
	if practice:
		show_board(Rules.practice_board(game_id))
		return
	if not same_account():
		show_unavailable("Для участия в рейтинге нужен аккаунт Google.")
		return
	state_label.text = "Готовим поле для рейтинговой игры…"
	var result := await Client.request_rpc(client,"game_arcade_start_v1",{"p_game":game_id},true,false)
	if serial != generation or not is_inside_tree() or is_queued_for_deletion() or not same_account():
		return
	var value: Variant = result.get("data")
	if not result.get("ok",false) or not value is Dictionary:
		if retry_rate_limit and str(result.get("error","")).contains("arcade_start_rate_limited"):
			state_label.text = "Готовим следующий раунд…"
			await get_tree().create_timer(2.1).timeout
			if serial == generation and is_inside_tree() and not is_queued_for_deletion() and same_account():
				begin(false,false)
			return
		show_unavailable("Не удалось начать рейтинговую игру.")
		return
	var server_run := str(value.get("run_id",""))
	if not Client.valid_account_id(server_run) or str(value.get("game","")) != game_id or not Rules.valid_board(game_id,value.get("board")):
		show_unavailable("Сервер не выдал поле. Можно сыграть в тренировке.")
		return
	run_id = server_run
	# Godot JSON decodes number values as floats; boards use discrete cells.
	var integers: Array[int] = []
	for tile in value.board:
		integers.append(int(tile))
	show_board(integers)

func show_unavailable(message: String) -> void:
	state_label.text = message
	clear_container(actions)
	actions.add_child(make_button("Повторить",begin.bind(false)))
	actions.add_child(make_button("Тренировка",begin.bind(true)))

func show_board(data: Array) -> void:
	var scripts := {"snow_pairs":"res://ui/arcade_snow_pairs.gd","mountain_route":"res://ui/arcade_mountain_route.gd","ice_lights":"res://ui/arcade_ice_lights.gd"}
	var path := str(scripts.get(game_id,""))
	if not ResourceLoader.exists(path):
		show_unavailable("Поле пока недоступно.")
		return
	var panel_script := load(path) as Script
	var puzzle := panel_script.new() as Control
	if puzzle == null:
		show_unavailable("Поле пока недоступно.")
		return
	state_label.text = "Тренировка · результат не попадёт в рейтинг" if practice else "Недельный рейтинг · результат проверяет сервер"
	if "animations_enabled" in puzzle:
		puzzle.set("animations_enabled",animate_puzzle)
	board_area.add_child(puzzle)
	puzzle.connect("completed",finish_game,CONNECT_ONE_SHOT)
	puzzle.call("setup",data)
	actions.add_child(make_button("Начать заново",begin.bind(practice)))

func finish_game(moves: Array[int]) -> void:
	clear_container(actions)
	if practice:
		state_label.text = "Решено! %s\nТренировка не влияет на рейтинг." % _move_summary(moves.size())
		actions.add_child(make_button("Сыграть ещё",begin.bind(true)))
		actions.add_child(make_button("В рейтинг",begin.bind(false)))
		return
	moves_to_save.assign(moves)
	submit_result()

func submit_result() -> void:
	if saving or run_id.is_empty() or moves_to_save.is_empty() or not same_account() or is_queued_for_deletion():
		return
	saving = true
	refresh_scores = true
	var serial := generation
	clear_container(actions)
	state_label.text = "Сервер проверяет результат…"
	var result := await Client.request_rpc(client,"game_arcade_finish_v1",{"p_run":run_id,"p_moves":moves_to_save},true,false)
	if serial != generation or not is_inside_tree() or is_queued_for_deletion() or not same_account():
		return
	saving = false
	var value: Variant = result.get("data")
	if result.get("ok",false) and value is Dictionary and int(value.get("score",0)) > 0:
		refresh_scores = true
		var record := " · новый личный рекорд!" if bool(value.get("improved",false)) else ""
		state_label.text = "%d из 100 очков%s · %s\nЛучший результат недели: %d" % [int(value.score),record,_move_summary(moves_to_save.size()),int(value.get("best",value.score))]
		moves_to_save.clear()
		actions.add_child(make_button("Сыграть ещё",begin.bind(false)))
	else:
		var message_code := str(result.get("error",""))
		var invalid := "arcade_" in message_code
		if not invalid:
			state_label.text = "Не удалось подтвердить результат. Можно повторить отправку."
			actions.add_child(make_button("Отправить ещё раз",submit_result))
		else:
			state_label.text = "Время рейтингового раунда истекло. Начни новый раунд." if "arcade_run_expired" in message_code else "Результат не засчитан. Начни новый раунд."
			actions.add_child(make_button("Новый раунд",begin.bind(false)))
	actions.add_child(make_button("Готово",close))

func _move_summary(count: int) -> String:
	return "Попыток: %d" % (count >> 1) if game_id == "snow_pairs" else "Ходов: %d" % count
