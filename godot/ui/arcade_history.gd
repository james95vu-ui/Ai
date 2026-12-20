extends VBoxContainer

const Client = preload("res://online/client.gd")
const Rules = preload("res://ui/arcade_rules.gd")
const GAMES := ["snow_pairs","mountain_route","ice_lights"]
const NAMES := {"snow_pairs":"Пары","mountain_route":"Маршрут","ice_lights":"Узоры"}

var game: Control
var button: Button
var section: VBoxContainer
var loading := false
var cache_actor := ""
var cache: Array = []
var scale_factor := 1.0

func setup(host: Control, ui_scale: float) -> void:
	game = host
	scale_factor = ui_scale
	name = "ArcadeHistory"
	add_theme_constant_override("separation",7)
	button = host.workshop_style_button("Мои прошлые недели  ▾",toggle_history,"navy",px(14))
	button.name = "ArcadeHistoryToggle"
	button.custom_minimum_size.y = px(52)
	add_child(button)
	section = VBoxContainer.new()
	section.name = "ArcadeWeeklyArchive"
	section.add_theme_constant_override("separation",6)
	add_child(section)
	section.hide()

func px(value: float) -> int:
	return roundi(value*scale_factor)

func toggle_history() -> void:
	section.visible = not section.visible
	button.text = "Мои прошлые недели  ▴" if section.visible else "Мои прошлые недели  ▾"
	if section.visible:
		refresh()

func clear_section() -> void:
	for child in section.get_children():
		section.remove_child(child)
		child.queue_free()

func show_note(message: String) -> void:
	clear_section()
	var note := game.label(message,px(14),Color("#bbcad9")) as Label
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	section.add_child(note)

func refresh() -> void:
	if loading or not is_instance_valid(game.online_client):
		return
	var actor := str(game.online_client.user_id)
	if actor != cache_actor:
		cache_actor = actor
		cache.clear()
	if not Client.valid_account_id(actor) or VisualPreview.active():
		show_note("История появляется после входа через Google и рейтинговой игры.")
		return
	if not cache.is_empty():
		draw_weeks(cache)
		return

	loading = true
	show_note("Загружаем результаты прошлых недель…")
	var result := await Client.request_rpc(game.online_client,"game_arcade_history_v1",{"p_weeks":4},true,true)
	if not is_inside_tree() or is_queued_for_deletion():
		return
	loading = false
	if actor != str(game.online_client.user_id):
		show_note("Открой историю снова, чтобы загрузить её для текущего аккаунта.")
		return
	var data: Variant = result.get("data")
	if not result.get("ok",false) or not data is Dictionary or not data.get("weeks") is Array:
		show_note("История недоступна. Сверни и открой её снова, чтобы повторить.")
		return
	cache.assign(data.weeks.slice(0,4))
	draw_weeks(cache)

func draw_weeks(weeks: Array) -> void:
	var played := false
	for entry in weeks:
		if entry is Dictionary and int(entry.get("played_count",0)) > 0:
			played = true
			break
	if not played:
		show_note("За последние четыре недели ещё нет результатов. Очки появятся здесь после окончания недели.")
		return
	clear_section()
	for entry in weeks:
		if entry is Dictionary:
			_add_week(entry)

func _short_day(value: Variant) -> String:
	var raw := str(value)
	return "%s.%s" % [raw.substr(8,2),raw.substr(5,2)] if raw.length() >= 10 else "—"

func _add_week(entry: Dictionary) -> void:
	var count := clampi(int(entry.get("played_count",0)),0,3)
	var total := clampi(int(entry.get("total_score",0)),0,300)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",game.minigame_frame(Color("#789db0"),Color("#111d2a")))
	section.add_child(card)
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation",5)
	card.add_child(group)

	var line := HBoxContainer.new()
	group.add_child(line)
	var dates := game.label("%s → %s" % [_short_day(entry.get("week_start","")),_short_day(entry.get("week_ends_at",""))],px(15),Color("#e4edf4")) as Label
	dates.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	dates.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(dates)
	var result := game.label("%d / 300" % total if count else "Не сыграно",px(15),Color("#e9c779") if count else Color("#abb8c7")) as Label
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(result)

	if count == 0:
		return
	var detail := HBoxContainer.new()
	detail.add_theme_constant_override("separation",5)
	group.add_child(detail)
	var scores: Dictionary = entry.scores if entry.get("scores") is Dictionary else {}
	for id in GAMES:
		var value := clampi(int(scores.get(id,0)),0,100)
		var metric := game.label("%s %s" % [NAMES[id],str(value) if value > 0 else "—"],px(12),Rules.GAMES[id].accent) as Label
		metric.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		metric.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detail.add_child(metric)

	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y = 7
	bar.show_percentage = false
	bar.max_value = 300
	bar.value = total
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#203145")
	track.set_corner_radius_all(3)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color("#72d1cb")
	bar.add_theme_stylebox_override("background",track)
	bar.add_theme_stylebox_override("fill",fill)
	group.add_child(bar)
