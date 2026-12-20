extends VBoxContainer

const Client = preload("res://online/client.gd")
const COLORS := {"coin_hunter":Color("#ebc56b"),"tower_guard":Color("#8bd6d6")}

var game: Control
var rows: VBoxContainer
var status_label: Label
var personal: Label
var week: Label
var selected := "coin_hunter"
var tabs := {}
var cached_boards: Dictionary = {}
var cache_actor := ""
var loading := false
var current_request := ""
var queued_read := false
var queued_force := false
var ui_scale := 1.0
func setup(host: Control) -> void:
	game = host
	ui_scale = clampf(host.get_viewport_rect().size.x / 430.0,1.0,1.58)
	name = "ArcadeClassicHub"
	add_theme_constant_override("separation",8)
	var panel := PanelContainer.new()
	panel.name = "ArcadeClassicRankingPanel"
	panel.add_theme_stylebox_override("panel",game.minigame_frame(Color("#b89756"),Color("#111d30")))
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",7)
	panel.add_child(column)
	var title := game.upgrade_heading("Рейтинг классики",px(23)) as Label
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	week = game.label(_leaderboard_rule(),px(13),Color("#afc3d6")) as Label
	week.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(week)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation",5)
	column.add_child(bar)
	var captions := {"coin_hunter":"Охота","tower_guard":"Страж"}
	for id in captions:
		var button := game.workshop_style_button(captions[id],_select.bind(id),"amber" if id == selected else "navy",px(14)) as Button
		button.custom_minimum_size.y = px(54)
		button.set_meta("selected",id == selected)
		tabs[id] = button
		bar.add_child(button)
	status_label = game.label("",px(14),Color("#bdd3df")) as Label
	status_label.name = "ArcadeLeaderboardStatus"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(status_label)
	rows = VBoxContainer.new()
	rows.name = "ArcadeLeaderboardRows"
	rows.add_theme_constant_override("separation",4)
	column.add_child(rows)
	personal = game.label("",px(14),Color("#f0ce84")) as Label
	personal.name = "ArcadePersonalRank"
	personal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(personal)
	refresh.call_deferred()

func _select(id: String) -> void:
	if not tabs.has(id) or id == selected:
		return
	tabs[selected].set_meta("selected",false)
	game.apply_upgrade_reference_button(tabs[selected],"navy")
	selected = id
	tabs[selected].set_meta("selected",true)
	game.apply_upgrade_reference_button(tabs[selected],"amber")
	refresh()

func px(baseline: float) -> int:
	return roundi(baseline * ui_scale)

func refresh(force: bool = false) -> void:
	if not is_inside_tree() or not is_instance_valid(rows):
		return
	if VisualPreview.active():
		status_label.text = "Предпросмотр · результаты не отправляются"
		return
	var actor := str(game.online_client.user_id)
	if actor != cache_actor:
		cache_actor = actor
		cached_boards.clear()
		_clear_rows()
	var scope := selected
	var cached: Dictionary = cached_boards.get(scope,{})
	if not cached.is_empty():
		_show_ranking(cached.data)
		if not force and Time.get_ticks_msec() - int(cached.fetched_at) < 15000:
			return
	else:
		_clear_rows()
		status_label.text = "Загружаем рейтинг…"
	if loading:
		if current_request != scope or force:
			queued_read = true
			queued_force = queued_force or force
		return

	loading = true
	current_request = scope
	var result := await Client.request_rpc(game.online_client,"game_arcade_classic_ranking_v1",{"p_game":scope,"p_limit":10},true,true)
	if not is_inside_tree() or is_queued_for_deletion():
		return
	loading = false
	current_request = ""
	var data: Variant = result.get("data")
	if actor == str(game.online_client.user_id) and actor == cache_actor:
		if result.get("ok",false) and data is Dictionary and data.get("rows") is Array:
			cached_boards[scope] = {"data":data,"fetched_at":Time.get_ticks_msec()}
			if scope == selected:
				_show_ranking(data)
		elif scope == selected:
			status_label.text = "Показан последний загруженный рейтинг." if not cached.is_empty() else "Рейтинг временно недоступен."
	if queued_read:
		var force_followup := queued_force
		queued_read = false
		queued_force = false
		refresh.call_deferred(force_followup)

func _clear_rows() -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	personal.text = ""
	week.text = _leaderboard_rule()

func _show_ranking(data: Dictionary) -> void:
	_clear_rows()
	var duration := utc_week_label(data.get("week_ends_at",""))
	if not duration.is_empty():
		week.text = _leaderboard_rule() + " · " + duration
	status_label.text = "Пока нет результатов. Сыграй первым!" if data.rows.is_empty() else ""
	for entry in data.rows:
		if entry is Dictionary:
			_row(entry)
	var me: Variant = data.get("me")
	personal.text = "Твоё место: %d · %s" % [int(me.rank),_score_text(int(me.score))] if me is Dictionary else "Твоё место появится после первой игры"

func _leaderboard_rule() -> String:
	match selected:
		"coin_hunter": return "Дни с подтверждённой поимкой"
		"tower_guard": return "Осколков за лучший раунд"
		_: return "Лучший результат за неделю"

func _score_text(score: int) -> String:
	match selected:
		"coin_hunter": return "%d дн." % score
		"tower_guard": return "%d оск." % score
		_: return "%d очк." % score

func _row(entry: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = px(34)
	row.add_theme_constant_override("separation",6)
	rows.add_child(row)
	var rank := int(entry.get("rank",0))
	var place := game.label("%02d" % rank,px(15),COLORS[selected] if rank <= 3 else Color("#bcc7d7")) as Label
	place.custom_minimum_size.x = px(42)
	row.add_child(place)
	var name_label := game.label(str(entry.get("nickname","Игрок")),px(16),Color("#e6edf5")) as Label
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_label)
	var points := game.label(_score_text(int(entry.get("score",0))),px(14),COLORS[selected]) as Label
	points.custom_minimum_size.x = px(85)
	points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(points)

func utc_week_label(value: Variant) -> String:
	var iso := str(value)
	if iso.length() < 10 or iso.substr(4,1) != "-" or iso.substr(7,1) != "-":
		return ""
	return "До %s.%s, 00:00 UTC" % [iso.substr(8,2),iso.substr(5,2)]
