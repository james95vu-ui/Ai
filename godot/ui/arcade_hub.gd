extends VBoxContainer

const Rules = preload("res://ui/arcade_rules.gd")
const Session = preload("res://ui/arcade_session.gd")
const Client = preload("res://online/client.gd")
const COLORS := {"all":Color("#e6bf77"),"snow_pairs":Color("#9bd6ef"),"mountain_route":Color("#dfbf7d"),"coin_hunter":Color("#ebc56b"),"tower_guard":Color("#8bd6d6"),"ice_lights":Color("#aadded")}

var game: Control
var rows: VBoxContainer
var status_label: Label
var personal: Label
var week: Label
var selected := "all"
var tabs := {}
var cached_boards: Dictionary = {}
var cache_actor := ""
var loading := false
var current_request := ""
var queued_read := false
var queued_force := false
var ui_scale := 1.0
var classic := false
var weekly_checklist: Label
var marks: Dictionary[String,Label] = {}
var ranking_panel: Control

func setup(host: Control, use_classic: bool = false) -> void:
	game = host
	ui_scale = clampf(host.get_viewport_rect().size.x / 430.0,1.0,1.58)
	classic = use_classic
	if classic:
		selected = "coin_hunter"
	name = "ArcadeClassicHub" if classic else "ArcadeWinterHub"
	add_theme_constant_override("separation",8)
	if not classic:
		var heading := game.upgrade_heading("Зимние испытания",px(25)) as Label
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(heading)
		var description := game.label("Три головоломки, один недельный рейтинг",px(15),Color("#a8d0dd")) as Label
		description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(description)

		var weekly := PanelContainer.new()
		weekly.add_theme_stylebox_override("panel",game.minigame_frame(Color("#94b5cb"),Color("#111d30")))
		add_child(weekly)
		var progress := VBoxContainer.new()
		progress.add_theme_constant_override("separation",5)
		weekly.add_child(progress)
		var stripe := HBoxContainer.new()
		stripe.alignment = BoxContainer.ALIGNMENT_CENTER
		progress.add_child(stripe)
		weekly_checklist = game.label("Испытания недели · — / 3",px(17),Color("#dceafa")) as Label
		weekly_checklist.name = "ArcadeWeeklyChecklist"
		weekly_checklist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stripe.add_child(weekly_checklist)
		var jump := game.workshop_style_button("К рейтингу",_scroll_to_ranking,"navy",px(13)) as Button
		jump.size_flags_horizontal = Control.SIZE_SHRINK_END
		jump.custom_minimum_size = Vector2(px(104),px(49))
		stripe.add_child(jump)
		var targets := HBoxContainer.new()
		targets.add_theme_constant_override("separation",4)
		progress.add_child(targets)
		for id in ["snow_pairs","mountain_route","ice_lights"]:
			var title: String = {"snow_pairs":"Пары","mountain_route":"Маршрут","ice_lights":"Узоры"}[id]
			var mark := game.label(title + "\n—",px(14),Color("#bbcfe0")) as Label
			mark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			targets.add_child(mark)
			marks[id] = mark
		for id in Rules.GAMES:
			_add_game(id)

	var panel := PanelContainer.new()
	ranking_panel = panel
	panel.name = "ArcadeClassicRankingPanel" if classic else "ArcadeRankingPanel"
	panel.add_theme_stylebox_override("panel",game.minigame_frame(Color("#b89756"),Color("#111d30")))
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",7)
	panel.add_child(column)
	var title := game.upgrade_heading("Рейтинг классики" if classic else "Рейтинг недели",px(23)) as Label
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	week = game.label("Лучшие результаты каждой игры складываются",px(13),Color("#afc3d6")) as Label
	week.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(week)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation",5)
	column.add_child(bar)
	var captions := {"coin_hunter":"Охота","tower_guard":"Страж"} if classic else {"all":"Общий","snow_pairs":"Пары","mountain_route":"Маршрут","ice_lights":"Узоры"}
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
	if not classic:
		var archive := preload("res://ui/arcade_history.gd").new()
		column.add_child(archive)
		archive.setup(game,ui_scale)
	refresh.call_deferred()

func _add_game(id: String) -> void:
	var content: Dictionary = Rules.GAMES[id]
	var card := PanelContainer.new()
	card.name = "ArcadeCard_" + id
	card.add_theme_stylebox_override("panel",game.minigame_frame(content.accent,Color("#101b2c")))
	add_child(card)
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation",6)
	card.add_child(block)
	var banner := TextureRect.new()
	banner.texture = load(content.art) as Texture2D
	banner.custom_minimum_size.y = px(72)
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(banner)
	var title := game.upgrade_heading(content.title,px(22)) as Label
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	block.add_child(title)
	var rule := game.label(content.rule,px(15),Color("#c0d0e0")) as Label
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	block.add_child(rule)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation",6)
	block.add_child(buttons)
	var ranked := game.workshop_style_button("Играть за очки",_open.bind(id,false),"amber",px(15)) as Button
	ranked.name = "ArcadeStart_" + id
	ranked.custom_minimum_size.y = px(61)
	buttons.add_child(ranked)
	var practice := game.workshop_style_button("Тренировка",_open.bind(id,true),"navy",px(15)) as Button
	practice.name = "ArcadePractice_" + id
	practice.custom_minimum_size.y = px(61)
	buttons.add_child(practice)

func _open(id: String, practice: bool) -> void:
	if is_instance_valid(game.get_node_or_null("ArcadeSession")):
		return
	var panel := Session.new()
	panel.name = "ArcadeSession"
	game.add_child(panel)
	panel.closed.connect(func(changed: bool) -> void:
		if changed and is_inside_tree():
			cached_boards.clear()
			refresh(true)
	)
	panel.setup(game,id,practice)
	game.register_window_sound(panel)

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
	var method := "game_arcade_classic_ranking_v1" if classic else "game_arcade_ranking_v1"
	var result := await Client.request_rpc(game.online_client,method,{"p_game":scope,"p_limit":10},true,true)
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
			status_label.text = "Показан последний загруженный рейтинг." if not cached.is_empty() else ("Рейтинг временно недоступен." if classic else "Рейтинг недоступен. В тренировку можно играть без сети.")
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
	var duration := Rules.utc_week_label(data.get("week_ends_at",""))
	if not duration.is_empty():
		week.text = _leaderboard_rule() + " · " + duration
	if not classic and data.get("my_bests") is Dictionary:
		_update_checklist(data.my_bests)
	status_label.text = "Пока нет результатов. Сыграй первым!" if data.rows.is_empty() else ""
	for entry in data.rows:
		if entry is Dictionary:
			_row(entry)
	var me: Variant = data.get("me")
	personal.text = "Твоё место: %d · %s" % [int(me.rank),_score_text(int(me.score))] if me is Dictionary else "Твоё место появится после первой игры"

func _scroll_to_ranking() -> void:
	if is_instance_valid(ranking_panel) and is_instance_valid(game.scroll_view):
		game.scroll_view.ensure_control_visible(ranking_panel)

func _update_checklist(bests: Dictionary) -> void:
	var cleared := 0
	var short_names := {"snow_pairs":"Пары","mountain_route":"Маршрут","ice_lights":"Узоры"}
	for id in marks:
		var score := clampi(int(bests.get(id,0)),0,100)
		if score > 0:
			cleared += 1
		marks[id].text = "%s\n%s" % [short_names[id],("%d очк." % score) if score > 0 else "Не сыграно"]
	weekly_checklist.text = "Испытания недели · %d / 3" % cleared

func _leaderboard_rule() -> String:
	match selected:
		"coin_hunter": return "Дни с подтверждённой поимкой"
		"tower_guard": return "Осколков за лучший раунд"
		"all": return "Сумма лучших очков в трёх головоломках"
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
