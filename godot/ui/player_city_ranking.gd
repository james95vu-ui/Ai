extends VBoxContainer

const Client = preload("res://online/client.gd")
const NavigationArt = preload("res://ui/navigation_art.gd")

var game: Control
var cities: OptionButton
var rows: VBoxContainer
var own: Label
var status: Label
var retry: Button
var reading := false
var pending := false

func setup(host: Control) -> void:
	game = host
	name = "PlayerCityRanking"
	add_theme_constant_override("separation",10)
	var back: Button = game.workshop_style_button("‹ Назад",game.show_screen.bind(3),"navy",18)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(back)
	var heading: Label = game.upgrade_heading("Рейтинг игроков",32)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(heading)
	var caption: Label = game.label("По числу тапов за всё время",17,ink(true))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(caption)
	cities = OptionButton.new()
	cities.name = "PlayerRankingCity"
	cities.add_theme_icon_override("arrow",game.appearance.picker_arrow())
	cities.accessibility_name = "Город в рейтинге"
	cities.custom_minimum_size.y = 56
	cities.fit_to_longest_item = false
	cities.clip_text = true
	cities.add_theme_font_override("font",game.UI_FONT)
	cities.add_theme_font_size_override("font_size",19)
	for state in ["normal","hover","pressed","focus"]:
		cities.add_theme_stylebox_override(state,NavigationArt.panel())
		cities.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",ink())
	add_child(cities)
	cities.add_item("Все города")
	for city in game.CITIES:
		cities.add_item(city)
	cities.select(0)
	cities.item_selected.connect(select_city)
	own = text_label("",18)
	own.name = "PlayerRankingOwn"
	add_child(own)
	status = text_label("",17,true)
	status.name = "PlayerRankingStatus"
	add_child(status)
	rows = VBoxContainer.new()
	rows.name = "PlayerRankingRows"
	rows.add_theme_constant_override("separation",6)
	add_child(rows)
	retry = game.workshop_style_button("Повторить",read_board,"navy",17)
	retry.name = "PlayerRankingRetry"
	retry.hide()
	add_child(retry)
	read_board.call_deferred()

func ink(muted := false) -> Color:
	if game.appearance_mode == 1:
		return Color("#344b62") if muted else Color("#14283a")
	return Color("#acccdd") if muted else Color("#f0f7fb")

func text_label(value: String, size: int, muted := false) -> Label:
	var caption: Label = game.label(value,size,ink(muted))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return caption

func select_city(_index: int) -> void:
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	own.text = ""
	status.text = "Загружаем рейтинг…"
	status.show()
	retry.hide()
	read_board()

func read_board() -> void:
	if reading:
		pending = true
		return
	var actor := str(game.online_client.user_id)
	if actor.is_empty():
		status.text = "Войди в аккаунт, чтобы открыть рейтинг."
		return
	var filter_index := cities.selected
	var city_filter: Variant = null if filter_index==0 else cities.get_item_text(filter_index)
	reading = true
	retry.hide()
	status.text = "Загружаем рейтинг…"
	status.show()
	var result := await Client.request_rpc(game.online_client,"game_player_city_ranking_v1",{"p_city":city_filter,"p_limit":20})
	if not is_inside_tree() or is_queued_for_deletion():
		return
	reading = false
	if actor != str(game.online_client.user_id):
		return
	if pending:
		pending = false
		read_board()
		return
	if filter_index != cities.selected:
		return
	var data: Variant = result.get("data")
	if not result.get("ok",false) or not data is Dictionary or not data.get("rows") is Array:
		status.text = "Не удалось загрузить рейтинг."
		retry.show()
		return
	var me: Variant = data.get("me")
	own.text = "Твоё место: %s  ·  %s тапов" % [game.format_number(int(me.rank)),game.format_number(int(me.taps))] if me is Dictionary else ""
	status.text = "В этом списке пока нет игроков." if data.rows.is_empty() else ""
	status.visible = data.rows.is_empty()
	for entry in data.rows:
		if entry is Dictionary:
			add_rank_row(entry)

func add_rank_row(entry: Dictionary) -> void:
	var shell := PanelContainer.new()
	var rank := int(entry.get("rank",0))
	var surface := NavigationArt.selection(true) if rank==1 else NavigationArt.panel()
	surface.set_content_margin_all(9.0)
	shell.add_theme_stylebox_override("panel",surface)
	rows.add_child(shell)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",8)
	shell.add_child(line)
	var place := text_label("#%s" % rank,18)
	place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place.custom_minimum_size.x = 40
	line.add_child(place)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(identity)
	var nick := text_label(str(entry.get("nickname","")),20)
	nick.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	nick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nick.autowrap_mode = TextServer.AUTOWRAP_OFF
	identity.add_child(nick)
	var city := text_label(str(entry.get("city","")),14,true)
	city.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	identity.add_child(city)
	var points := text_label(game.compact_stat(int(entry.get("taps",0))),19)
	points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(points)
	game.appearance.apply_tree(shell)
