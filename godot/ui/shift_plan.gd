extends VBoxContainer
## Player-owned projects (save) and city orders (server) use separate balances and rules.
const CitySkin := preload("res://ui/city_screen_skin.gd")
const Rules := preload("res://construction_rules.gd")
const CITY := preload("res://ui/visual_refresh/art/city.webp")
const FOUNDATION := preload("res://ui/visual_refresh/art/house-foundation.webp")
const ICONS := {
	"team": preload("res://assets/redesign/icons/friends.svg"),
	"work": preload("res://assets/redesign/icons/build.svg"),
	"coins": preload("res://assets/redesign/icons/coin.svg"),
	"city": preload("res://assets/redesign/icons/cities.svg")
}
const DARK := CitySkin.DARK
const DARK_CARD := CitySkin.DARK_CARD
const PAGE := CitySkin.PAGE
const INK := CitySkin.INK
const MUTED := CitySkin.MUTED
const WHITE := CitySkin.WHITE
const AMBER := CitySkin.AMBER
const GREEN := CitySkin.GREEN

var page: Node
var game: Node
var selected := -1
var target := -1
var order_target := -1
var fetching := false
var submitting := false
var online_ready := false
var server_mode := false
var team_ready := false
var online_data: Dictionary = {}
var income_data: Dictionary = {}
var player_account := ""
var snapshot_scope := ""
var feedback := ""
var all_workers := false
var chosen_worker_card: Control
var chosen_site_card: Control
var poll_clock := 0.0
var clock_ticks: Array[Dictionary] = []

func setup(parent_page: Node) -> void:
	page = parent_page
	game = page.game
	name = "ShiftPlan"
	add_theme_constant_override("separation", 0)
	player_account = str(game.online_client.user_id)
	snapshot_scope = game.city_snapshot_scope()
	online_data = game.city_snapshot("private_build_view_v1")
	online_ready = not online_data.is_empty() and game.city_snapshot_fresh("private_build_view_v1")
	var cached_wallet: Dictionary = game.city_snapshot("game_personal_manager_income_status_v1")
	team_ready = player_account.is_empty() or (cached_wallet.get("enabled") is bool and game.city_snapshot_fresh("game_personal_manager_income_status_v1"))
	server_mode = not player_account.is_empty() and (not team_ready or bool(cached_wallet.get("enabled", false)))
	income_data = cached_wallet if team_ready and server_mode else {}
	draw_page()
	load_online()

func _process(delta: float) -> void:
	poll_clock += delta
	if poll_clock < 1.0 or not is_instance_valid(game):
		return
	poll_clock = 0.0
	var now := int(Time.get_unix_time_from_system())
	if game.city_snapshot_scope() != snapshot_scope and not fetching and not submitting:
		player_account = str(game.online_client.user_id)
		snapshot_scope = game.city_snapshot_scope()
		online_ready = false
		online_data.clear()
		income_data.clear()
		server_mode = false
		team_ready = false
		selected = -1
		target = -1
		order_target = -1
		draw_page()
		load_online()
		return
	for entry in clock_ticks:
		var line: Label = entry.line
		if not is_instance_valid(line):
			continue
		var seconds := int(entry.finish) - now
		if seconds <= 0:
			# The main game owns settlement. Refresh only after it has advanced the work.
			var house := find_local_home(int(entry.house))
			if house.is_empty() or house.assignment.is_empty():
				draw_page()
				return
		line.text = str(entry.prefix) + ("Проверяем завершение…" if seconds <= 0 else page.duration(seconds))

func load_online(force := false) -> void:
	if fetching or submitting:
		return
	player_account = str(game.online_client.user_id)
	var actor := player_account
	if actor.is_empty() or game.city_snapshot_scope().is_empty():
		team_ready = true
		return
	var scope: String = game.city_snapshot_scope()
	snapshot_scope = scope
	var was_ready := online_ready
	var was_team_ready := team_ready
	var previous_view := online_data
	var previous_wallet := income_data
	fetching = true
	var view: Dictionary = await game.read_city_snapshot("private_build_view_v1", force)
	if not is_inside_tree() or game.city_snapshot_scope() != scope:
		fetching = false
		return
	online_ready = view.get("ok", false) and view.get("data") is Dictionary and view.data.has("city_balance")
	if online_ready:
		online_data = view.data
		game.construction_presence.observe(online_data)
		if not game.construction_presence.job_finished.is_connected(on_job_finished):
			game.construction_presence.job_finished.connect(on_job_finished)
	var wallet: Dictionary = await game.read_city_snapshot("game_personal_manager_income_status_v1", force)
	fetching = false
	if not is_inside_tree() or game.city_snapshot_scope() != scope:
		return
	var current_wallet: Dictionary = wallet.data if wallet.get("ok", false) and wallet.get("data") is Dictionary else {}
	team_ready = current_wallet.get("enabled") is bool
	server_mode = not team_ready or bool(current_wallet.get("enabled", false))
	income_data = current_wallet if team_ready and server_mode else {}
	if force or was_ready != online_ready or was_team_ready != team_ready or previous_view != online_data or previous_wallet != income_data:
		draw_page()


func on_job_finished() -> void:
	if is_inside_tree() and not submitting:
		load_online(true)

func frame(color: Color, edge: Color = Color.TRANSPARENT, border: int = 0, inset: int = 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_corner_radius_all(16)
	box.set_content_margin_all(inset)
	return box

func panel(parent: Node, color: Color, edge: Color = Color.TRANSPARENT, border: int = 0, inset: int = 12) -> VBoxContainer:
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel", frame(color, edge, border, inset))
	parent.add_child(shell)
	if color == DARK or color == DARK_CARD:
		preload("res://ui/tap_reference.gd").add_live_reflection(shell,16,0.57)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	shell.add_child(content)
	return content

func row(parent: Node, gap: int = 10) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box

func label_in(parent: Node, value: String, points: int, color: Color = INK, center := false) -> Label:
	var item := Label.new()
	item.text = value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_color_override("font_color", color)
	item.add_theme_font_size_override("font_size", points)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if center:
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(item)
	return item

func picture(parent: Node, tex: Texture2D, width: int, height: int, crop := false) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.custom_minimum_size = Vector2(width, height)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if crop else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect

func button_in(parent: Node, title: String, handler: Callable, primary := false, disabled := false) -> Button:
	var button := Button.new()
	button.text = title
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 82
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 22)
	for variant in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(variant, INK)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_stylebox_override("normal", frame(AMBER if primary else WHITE, Color("#B7C7D0"), 1, 8))
	button.add_theme_stylebox_override("hover", frame(AMBER.lightened(0.13) if primary else Color("#F2F6F8"), DARK, 2, 8))
	button.add_theme_stylebox_override("pressed", frame(AMBER.darkened(0.09) if primary else PAGE, DARK, 2, 8))
	button.add_theme_stylebox_override("disabled", frame(Color("#EDF1F3"), Color("#D4DDE2"), 1, 8))
	button.add_theme_stylebox_override("focus", frame(Color.TRANSPARENT, Color("#976409"), 3, 8))
	button.disabled = disabled
	button.pressed.connect(handler)
	parent.add_child(button)
	return button

func draw_page() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	clock_ticks.clear()
	chosen_worker_card = null
	chosen_site_card = null
	var local_owned := local_crew()
	var crew: Array = income_data.get("specialists", []) if server_mode else local_owned
	var ready := team_ready or str(game.online_client.user_id).is_empty()
	var busy_count := 0
	for person in crew:
		if bool(person.get("busy", false)):
			busy_count += 1
	var title_block := panel(self, DARK, Color.TRANSPARENT, 0, 16)
	var head := row(title_block)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	label_in(words, "Возрождение ЧР", 19, Color("#C6E0E6"))
	label_in(words, "План смены", 38, WHITE)
	picture(head, CITY, 142, 72, true)
	var summary := row(title_block, 7)
	var hourly := int(income_data.get("hourly_rate", 0)) if server_mode else Rules.team_rate(game.construction_state) * 3600
	for category in [
		["team", "%d свободны" % (crew.size() - busy_count) if ready else "Бригада · —"],
		["work", "%d в работе" % busy_count if ready else "В работе · —"],
		["coins", "%s / ч" % game.format_number(hourly) if ready else "Доход · —"]
	]:
		var statistic := panel(summary, DARK_CARD, Color("#42616B"), 1, 8)
		statistic.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var content := row(statistic, 5)
		picture(content, ICONS[category[0]], 22, 23)
		label_in(content, category[1], 19, WHITE)
	var balance := panel(title_block, DARK_CARD, Color("#76929A"), 1, 9)
	balance.name = "CityBalance"
	var balance_row := row(balance)
	picture(balance_row, ICONS.city, 28, 28)
	label_in(balance_row, "Мой городской баланс", 21, WHITE)
	var value := "Войди через Google" if str(game.online_client.user_id).is_empty() else ("Загрузка…" if fetching else "Недоступен")
	if online_data.has("city_balance"):
		value = ("%s монет" % game.format_number(int(online_data.city_balance))) + ("" if online_ready else " · последние данные")
	var amount := label_in(balance_row, value, 21, WHITE)
	amount.name = "CityBalanceValue"
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var exchange := button_in(title_block, "Обмен монет", page.navigate.bind("exchange"))
	exchange.name = "OpenCityExchange"
	var specialists := button_in(title_block, "Специалисты", page.navigate.bind("specialists"))
	specialists.name = "OpenCitySpecialists"
	var surface := panel(self, PAGE, Color.TRANSPARENT, 0, 15)
	if not feedback.is_empty():
		label_in(surface, feedback, 21)
	label_in(surface, "Бригада", 30)
	if not ready:
		label_in(surface, "Проверяем режим кошелька. Назначения недоступны, пока сервер не подтвердит данные.", 21, MUTED)
	if crew.is_empty():
		label_in(surface, "Пока нет специалистов. Открой бригаду, чтобы нанять первого.", 21, MUTED)
	else:
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		surface.add_child(grid)
		var shown := 0
		for person in crew:
			if not all_workers and shown >= 3 and int(person.specialist) != selected:
				continue
			draw_person(grid, person, ready)
			shown += 1
		if crew.size() > 3:
			button_in(surface, "Свернуть бригаду" if all_workers else "Показать всех (%d)" % crew.size(), toggle_workers)
	label_in(surface, "Участки и заказы", 30)
	if not server_mode:
		draw_local_houses(surface)
	else:
		draw_online_houses(surface)
	draw_orders(surface)
	var links := row(surface)
	button_in(links, "Новый дом", page.navigate.bind("new") if not server_mode else page.open_network_builds)
	button_in(links, "Все заказы", page.open_category.bind("orders"))
	if not online_ready and not fetching and not player_account.is_empty():
		button_in(surface, "Обновить городской баланс", refresh_connection, false, submitting)
	if target >= 0 or order_target >= 0:
		draw_confirmation()
		connect_cards.call_deferred()

func toggle_workers() -> void:
	all_workers = not all_workers
	draw_page()

func handle_back() -> bool:
	if submitting:
		return true
	if target < 0 and order_target < 0:
		return false
	cancel_assignment()
	return true

func connect_cards() -> void:
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(chosen_worker_card) or not is_instance_valid(chosen_site_card):
		return
	var inv := get_global_transform().affine_inverse()
	var a := chosen_worker_card.get_global_rect()
	var b := chosen_site_card.get_global_rect()
	var begin := inv * Vector2(a.get_center().x,a.end.y)
	var finish := inv * Vector2(b.end.x - 26,b.position.y)
	var edge := inv * Vector2(b.end.x + 5,b.position.y)
	var route := Line2D.new()
	route.default_color = AMBER
	route.width = 3
	route.antialiased = true
	route.points = PackedVector2Array([begin, Vector2(begin.x,begin.y + 5), Vector2(edge.x,begin.y + 5), edge, finish])
	add_child(route)

func refresh_connection() -> void:
	load_online(true)

func local_crew() -> Array:
	var result := []
	for id in range(40):
		var level := Rules.level(game.construction_state, id)
		if level > 0:
			result.append({"specialist":id,"level":level,"busy":Rules.busy(game.construction_state,id)})
	return result

func work_for_worker(id: int) -> Dictionary:
	for home in game.construction_state.homes:
		if not home.assignment.is_empty() and int(home.assignment.specialist) == id:
			return home
	return {}

func draw_person(parent: Node, person: Dictionary, ready: bool) -> void:
	var id := int(person.specialist)
	var is_busy := bool(person.get("busy", false))
	var content := panel(parent, DARK_CARD, AMBER if selected == id else Color.TRANSPARENT, 3 if selected == id else 0, 8)
	content.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if selected == id:
		chosen_worker_card = content.get_parent() as Control
	var art := specialist_portrait(id)
	if art != null:
		var portrait := picture(content, art, 0, 108, true)
		portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		picture(content, ICONS.team, 0, 72)
	var name_tag := label_in(content, "Машинист" if id == 2 else Rules.specialist_name(id), 20, WHITE, true)
	name_tag.accessibility_name = Rules.specialist_name(id)
	var state := "В работе" if is_busy else "Свободен"
	if not ready:
		state = "Нет подтверждения"
	var line := label_in(content, "%s · Ур. %d" % [state, int(person.level)], 17, WHITE, true)
	if is_busy and not server_mode and ready:
		var work := work_for_worker(id)
		if not work.is_empty():
			clock_ticks.append({"line":line,"finish":work.assignment.finish_at,"house":work.id,"prefix":"Занят · "})
			line.text = "Занят · " + page.duration(maxi(0, int(work.assignment.finish_at) - int(Time.get_unix_time_from_system())))
	var pick := button_in(content, "Выбран" if selected == id else ("Занят" if is_busy else "Выбрать"), select_worker.bind(id), selected == id, not ready or is_busy or submitting)
	pick.name = "ChooseWorker_%d" % id
	pick.custom_minimum_size.y = 65

static func specialist_portrait(id: int) -> Texture2D:
	var path := "res://ui/visual_refresh/art/shift-crew.webp"
	if not ResourceLoader.exists(path):
		return null
	var index: int = {0:0,2:1,12:2}.get(id,-1)
	if index < 0:
		return null
	var sheet := load(path) as Texture2D
	var width := float(sheet.get_width()) / 3.0
	var portrait := AtlasTexture.new()
	portrait.atlas = sheet
	portrait.region = Rect2(width * index + 1.0, 1, width - 2.0, sheet.get_height() - 2.0)
	portrait.filter_clip = true
	return portrait

func find_local_home(id: int) -> Dictionary:
	for home in game.construction_state.homes:
		if int(home.id) == id and str(home.get("city", "")) == str(game.city):
			return home
	return {}

func draw_local_houses(parent: VBoxContainer) -> void:
	var count := 0
	for home in game.construction_state.homes:
		if str(home.get("city", "")) != str(game.city):
			continue
		count += 1
		var phase := int(home.stage)
		var total := Rules.totals(home)
		var percent := roundi(100.0 * float(total.x) / maxi(1, total.y))
		var eligible := local_can_assign(home, selected)
		var cell := panel(parent, WHITE, AMBER if eligible else Color("#C5D1D8"), 3 if eligible else 1)
		if target == int(home.id):
			chosen_site_card = cell.get_parent() as Control
		var details := row(cell)
		var art: Texture2D = page.passport_texture(phase)
		picture(details, art if art != null else FOUNDATION, 118, 100, true)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_child(text)
		label_in(text, str(home.name), 25)
		var phase_name: String = Rules.STAGES[phase][0] if phase < Rules.STAGES.size() else "Дом сдан"
		label_in(text, "%s · %d этаж · %d м²" % [phase_name,int(home.floors),int(home.area)], 19, MUTED)
		var meter_row := row(text)
		var meter := ProgressBar.new()
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meter.custom_minimum_size.y = 18
		meter.value = percent
		meter.show_percentage = false
		meter.add_theme_stylebox_override("background", frame(Color("#D7E0E4"), Color.TRANSPARENT, 0, 0))
		meter.add_theme_stylebox_override("fill", frame(GREEN, Color.TRANSPARENT, 0, 0))
		meter_row.add_child(meter)
		label_in(meter_row, "%d%%" % percent, 19, INK)
		if not home.assignment.is_empty():
			var prefix := Rules.specialist_name(int(home.assignment.specialist)) + " · "
			var busy_line := label_in(cell, prefix + page.duration(maxi(0, int(home.assignment.finish_at) - int(Time.get_unix_time_from_system()))), 20, MUTED)
			clock_ticks.append({"line":busy_line,"finish":home.assignment.finish_at,"house":home.id,"prefix":prefix})
		var controls := row(cell)
		button_in(controls, "Паспорт", page.open_home.bind(int(home.id)), false, submitting)
		if phase < Rules.STAGES.size() and home.assignment.is_empty():
			var fit := "Подходит" if Rules.manager_stage(selected) == phase else "Другой профиль · дольше"
			var c := button_in(controls, "Назначить · " + fit if eligible else "Назначить", choose_home.bind(int(home.id)), eligible, submitting)
			c.name = "ChooseHome_%d" % int(home.id)
	if count == 0:
		label_in(parent, "В этом городе пока нет твоих домов.", 22, MUTED)

func draw_online_houses(parent: VBoxContainer) -> void:
	for home in online_data.get("homes", []):
		var phase := int(home.phase)
		var cell := panel(parent, WHITE, Color("#C5D1D8"), 1)
		label_in(cell, str(home.name), 25)
		label_in(cell, "Сетевой дом · " + (str(Rules.STAGES[phase][0]) if phase < Rules.STAGES.size() else "Дом сдан"), 20, MUTED)
		button_in(cell, "Открыть сетевую стройку", page.open_network_builds)

func draw_orders(parent: VBoxContainer) -> void:
	if not online_ready:
		label_in(parent, "Подключись, чтобы увидеть городские заказы." if not fetching else "Загружаем заказы…", 20, MUTED)
		return
	var count := 0
	var board: Array = online_data.get("board", [])
	for order in board:
		if count >= 5:
			break
		count += 1
		var id := int(order.id)
		var eligible := online_can_assign(order, selected)
		var cell := panel(parent, WHITE, AMBER if eligible else Color("#C5D1D8"), 3 if eligible else 1)
		if order_target == id:
			chosen_site_card = cell.get_parent() as Control
		var details := row(cell)
		picture(details, FOUNDATION, 118, 86, true)
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_child(column)
		label_in(column, "Моё сетевое задание" if bool(order.own) else "Заказ города", 17, MUTED)
		label_in(column, str(order.name), 24)
		var phase := int(order.phase)
		if phase >= 0 and phase < Rules.STAGES.size():
			label_in(column, str(Rules.STAGES[phase][0]), 19, MUTED)
		label_in(column, "%s монет" % game.format_number(int(order.rate)) if int(order.rate) > 0 else "Без оплаты", 20)
		var controls := row(cell)
		if eligible:
			button_in(controls, "Назначить" if bool(order.own) else "Принять заказ", choose_order.bind(id), true, submitting)
		button_in(controls, "Условия", page.open_order_details.bind(id), false, submitting)
	if board.is_empty():
		label_in(parent, "Открытых городских заказов пока нет.", 20, MUTED)

func select_worker(id: int) -> void:
	if submitting:
		return
	selected = -1 if selected == id else id
	target = -1
	order_target = -1
	feedback = ""
	draw_page()

func local_can_assign(home: Dictionary, id: int) -> bool:
	return id >= 0 and not home.is_empty() and not server_mode and str(game.online_client.user_id) == player_account and team_ready and not game.personal_wallet_blocks_local_economy() and Rules.level(game.construction_state, id) > 0 and home.assignment.is_empty() and not Rules.busy(game.construction_state,id) and int(home.stage) < Rules.STAGES.size()

func find_order(id: int) -> Dictionary:
	for order in online_data.get("board", []):
		if int(order.id) == id:
			return order
	return {}

func online_level(id: int) -> int:
	for person in online_data.get("specialists", []):
		if int(person.specialist) == id:
			return int(person.level)
	return 0

func online_can_assign(order: Dictionary, id: int) -> bool:
	# Ownership is server-side; a similarly titled local manager is not a server specialist.
	if not server_mode or not online_ready or str(game.online_client.user_id) != player_account or id < 0 or order.is_empty() or online_level(id) < 1 or bool(order.own) != (int(order.rate) == 0):
		return false
	for person in income_data.get("specialists", []):
		if int(person.specialist) == id:
			return not bool(person.get("busy", false))
	return false

func choose_home(id: int) -> void:
	if submitting:
		return
	var home := find_local_home(id)
	if not local_can_assign(home, selected):
		feedback = "Сначала выбери свободного специалиста в бригаде."
		draw_page()
		return
	target = id
	order_target = -1
	draw_page()

func choose_order(id: int) -> void:
	if not submitting and online_can_assign(find_order(id), selected):
		order_target = id
		target = -1
		draw_page()

func cancel_assignment() -> void:
	target = -1
	order_target = -1
	draw_page()

func draw_confirmation() -> void:
	var network := order_target >= 0
	var project := find_order(order_target) if network else find_local_home(target)
	if not (online_can_assign(project, selected) if network else local_can_assign(project, selected)):
		return
	var overlay := CanvasLayer.new()
	overlay.layer = 15
	add_child(overlay)
	game.register_window_sound(overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.02,0.07,0.09,0.24)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dock := VBoxContainer.new()
	dock.alignment = BoxContainer.ALIGNMENT_END
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(dock)
	dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dock.offset_left = 12
	dock.offset_right = -12
	dock.offset_bottom = -18
	var sheet := panel(dock, WHITE, Color("#B5C6D0"), 2, 12)
	if game.effects_enabled:
		sheet.modulate.a = 0.0
		sheet.create_tween().tween_property(sheet,"modulate:a",1.0,0.16)
	sheet.name = "ShiftConfirmation"
	label_in(panel(sheet, DARK), "Назначение", 29, WHITE)
	label_in(sheet, "%s  →  %s" % [Rules.specialist_name(selected),str(project.name)], 24)
	var seconds := Rules.step_duration(project, selected, Rules.level(game.construction_state, selected)) if not network else network_seconds(project)
	label_in(sheet, "Около %s · доход специалиста на паузе" % page.duration(seconds), 21, MUTED)
	if network and int(project.rate) > 0:
		label_in(sheet, "Оплата за подэтап: %s монет" % game.format_number(int(project.rate)), 21)
	var buttons := row(sheet)
	var accept := button_in(buttons, "Подтвердить", confirm_assignment, true, submitting)
	accept.name = "ConfirmShift"
	var cancel := button_in(buttons, "Отмена", cancel_assignment, false, submitting)
	cancel.name = "CancelShift"

func network_seconds(order: Dictionary) -> int:
	var rate := (1.0 + 0.1 * (online_level(selected) - 1)) if Rules.manager_stage(selected) == int(order.phase) else 1.0 / 3.0
	return ceili(float(order.remaining) / rate)

func confirm_assignment() -> void:
	if submitting:
		return
	if order_target >= 0:
		await send_order_assignment()
		return
	var home := find_local_home(target)
	if not local_can_assign(home, selected):
		feedback = "Назначение уже недоступно. Проверь бригаду."
		target = -1
		draw_page()
		return
	if Rules.assign_own(game.construction_state, home, selected, int(Time.get_unix_time_from_system())):
		game.save_game()
		feedback = "Назначено: %s · %s." % [Rules.specialist_name(selected),str(home.name)]
		selected = -1
	else:
		feedback = "Специалист или участок уже занят."
	target = -1
	draw_page()

func send_order_assignment() -> void:
	var order := find_order(order_target)
	if not game.city_snapshot_fresh("private_build_view_v1") or not online_can_assign(order, selected):
		feedback = "Заказ больше недоступен. Обнови список."
		order_target = -1
		draw_page()
		load_online(true)
		return
	var actor := player_account
	var id := order_target
	var worker := selected
	submitting = true
	draw_page()
	var response: Dictionary = await game.online_client.call_rpc("private_build_accept_v1", {"p_order":id,"p_specialist":worker})
	game.clear_city_snapshots()
	submitting = false
	if not is_inside_tree() or actor != str(game.online_client.user_id):
		return
	order_target = -1
	selected = -1
	feedback = "Назначение подтверждено сервером." if response.get("ok", false) else "Нет подтверждения. Проверяем состояние заказа."
	await load_online(true)
