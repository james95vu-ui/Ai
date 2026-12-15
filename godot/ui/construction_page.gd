extends VBoxContainer

const Rules = preload("res://construction_rules.gd")
const Economy = preload("res://economy.gd")
const ShiftPlan := preload("res://ui/shift_plan.gd")
const GOLD := Color("#f0c77c")
const LIGHT := Color("#d0e3ef")
const TEAL := Color("#65ded1")
var game: Node
var screen := "homes"
var selected_home := 0
var manager_stage := 0
var update_clock := 0.0
var submitting := false
var server_wallet_enabled := false
var personal_wallet_status := "offline"
var server_wallet_balance := 0
var server_rank_cap := 1
var pending_specialist_requests: Dictionary = {}
var pending_manager_income_nonce := ""
var pending_manager_income_account := ""
var status: Label
var page_tween: Tween
var focused_order := -1

func render() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	status = null
	game.set_header_visible(screen != "shift")
	if screen == "shift":
		var overview := ShiftPlan.new()
		add_child(overview)
		overview.setup(self)
		return
	add_theme_constant_override("separation", 10)
	action(self, "‹ План смены", navigate.bind("shift"))
	caption(self, "Частное строительство", 28, GOLD)
	var tabs := HBoxContainer.new()
	add_child(tabs)
	for option in [["Дома", "homes"], ["Менеджеры", "specialists"], ["Заказы", "orders"]]:
		var tab := action(tabs, option[0], navigate.bind(option[1]))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if screen == "orders":
		show_orders()
	elif screen == "specialists":
		show_specialists()
	elif screen == "new":
		show_form()
	elif screen == "passport":
		show_passport()
	else:
		show_homes()
	action(self, "Вернуться к тапалке", game.show_screen.bind(3))

func navigate(next: String) -> void:
	if next != "orders":
		focused_order = -1
	var changed := screen != next
	screen = next
	render()
	if changed:
		if page_tween != null and page_tween.is_valid():
			page_tween.kill()
		modulate.a = 1.0
		if game.effects_enabled:
			modulate.a = 0.0
			page_tween = create_tween()
			page_tween.tween_property(self, "modulate:a", 1.0, 0.16)

func back_to_plan() -> void:
	if screen != "shift":
		navigate("shift")
	else:
		var plan := get_node_or_null("ShiftPlan")
		if plan != null and plan.handle_back():
			return
		game.show_screen(3)

func open_order_details(id: int) -> void:
	focused_order = id
	navigate("orders")

func caption(parent: Node, message: String, font_size: int = 17, color: Color = LIGHT) -> Label:
	var item := Label.new()
	item.text = message
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	parent.add_child(item)
	return item

func action(parent: Node, title: String, pressed: Callable) -> Button:
	var item := Button.new()
	item.text = title
	item.custom_minimum_size.y = 46
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", 17)
	item.pressed.connect(pressed)
	parent.add_child(item)
	return item

func card() -> VBoxContainer:
	var panel := PanelContainer.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#13263d")
	frame.border_color = Color("#355c63")
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(12)
	frame.content_margin_left = 12
	frame.content_margin_right = 12
	frame.content_margin_top = 9
	frame.content_margin_bottom = 9
	panel.add_theme_stylebox_override("panel", frame)
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	return column

func refresh_orders() -> void:
	if screen == "orders" and is_inside_tree() and not submitting:
		render()

func request_id() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 15) | 64
	bytes[8] = (bytes[8] & 63) | 128
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0,8), hex.substr(8,4), hex.substr(12,4), hex.substr(16,4), hex.substr(20)]

func submit_order_rpc(method: String, payload: Dictionary, notice: Label) -> void:
	if submitting:
		return
	submitting = true
	notice.text = "Отправляем запрос…"
	var response: Dictionary = await game.online_client.call_rpc(method, payload)
	submitting = false
	if not is_instance_valid(notice) or not notice.is_inside_tree():
		return
	if not response.ok:
		notice.text = str(response.get("error", "Не удалось подтвердить операцию. Обновите список."))
		return
	navigate("orders")

func server_controls(snapshot: Dictionary, notice: Label) -> void:
	var form := card()
	caption(form, "Новый дом в сетевом городе", 20, GOLD)
	caption(form, "Первый дом — один этаж площадью до 60 м². Стройка занимает время. До сдачи дохода нет.")
	var title := LineEdit.new()
	title.max_length = 48
	title.placeholder_text = "Название дома"
	form.add_child(title)
	var floors := server_number(form, "Этажность", 1, 1 if snapshot.homes.is_empty() else Rules.MAX_FLOORS)
	var area := server_number(form, "Площадь этажа, м²", Rules.MIN_AREA, 60 if snapshot.homes.is_empty() else Rules.MAX_AREA)
	var token := request_id()
	action(form, "Создать сетевой дом", func():
		if title.text.strip_edges().is_empty():
			notice.text = "Введите название дома."
			return
		submit_order_rpc("private_build_create_v1", {"p_request":token, "p_name":title.text.strip_edges(), "p_floors":int(floors.value), "p_area":int(area.value)}, notice))
	if snapshot.specialists.is_empty():
		var choice := OptionButton.new()
		for id in range(40):
			choice.add_item(Rules.specialist_name(id), id)
		form.add_child(choice)
		action(form, "Выбрать первого сетевого специалиста бесплатно", func():
			submit_order_rpc("private_build_choose_first_v1", {"p_specialist":choice.get_selected_id()}, notice))
	var occupied := {}
	for job in snapshot.my_jobs:
		if job.status in ["active", "open"]:
			occupied[int(job.home_id)] = true
		var line := card()
		caption(line, "%s · %s" % [job.name, {"active":"В работе","open":"Опубликован","finished":"Завершён","cancelled":"Отменён"}.get(job.status, job.status)])
		if job.status in ["active", "open"]:
			action(line, "Отменить задание", submit_order_rpc.bind("private_build_work_v1", {"p_order":job.id,"p_seq":0,"p_cancel":true}, notice))
		else:
			caption(line, "Выплачено: %d" % int(job.payout))
	for home in snapshot.homes:
		var line := card()
		caption(line, str(home.name), 20, GOLD)
		if int(home.phase) >= 10:
			caption(line, "Дом сдан")
			action(line, "Начислить доход сданных домов", submit_order_rpc.bind("private_build_collect_v1", {}, notice))
			continue
		caption(line, "%s · подэтап %d" % [Rules.STAGES[int(home.phase)][0],int(home.step_idx)+1])
		if occupied.has(int(home.id)):
			continue
		var post_token := request_id()
		action(line, "Подготовить задание своему менеджеру", submit_order_rpc.bind("private_build_post_v1", {"p_home":home.id,"p_request":post_token,"p_rate":0}, notice))
		if int(snapshot.city_balance) > 0:
			var rate := server_number(line, "Ставка помощнику", 1, mini(int(snapshot.city_balance),9007199254740991))
			action(line, "Опубликовать за указанную ставку", func():
				submit_order_rpc("private_build_post_v1", {"p_home":home.id,"p_request":post_token,"p_rate":int(rate.value)}, notice))

func server_number(parent: Node, title: String, low: int, high: int) -> SpinBox:
	caption(parent, title)
	var field := SpinBox.new()
	field.min_value = low
	field.max_value = high
	field.value = low
	parent.add_child(field)
	return field

func show_orders() -> void:
	var cell := card()
	var notice := caption(cell, "Загружаем заказы города…", 17, TEAL)
	var response: Dictionary = await game.online_client.call_rpc("private_build_view_v1")
	if not is_instance_valid(cell) or not cell.is_inside_tree():
		return
	action(cell, "Обновить", navigate.bind("orders"))
	if not response.get("ok", false) or not response.get("data") is Dictionary:
		notice.text = str(response.get("error", "Не удалось прочитать ответ сервера."))
		return
	var snapshot: Dictionary = response.data
	game.construction_presence.observe(snapshot)
	if not game.construction_presence.job_finished.is_connected(refresh_orders):
		game.construction_presence.job_finished.connect(refresh_orders)
	var connection := caption(cell, "", 15, TEAL)
	game.construction_presence.network_changed.connect(connection.set_text)
	if focused_order < 0:
		server_controls(snapshot, notice)
	else:
		action(cell, "Ко всем заказам", open_order_details.bind(-1))
	notice.text = "Мой городской баланс: %s монет" % game.format_number(int(snapshot.city_balance))
	caption(cell, "Открытые заказы" if focused_order < 0 else "Условия заказа", 22, GOLD)
	if snapshot.board.is_empty():
		caption(cell, "В городе пока нет открытых заказов.")
	var shown := false
	for order in snapshot.board:
		if focused_order >= 0 and int(order.id) != focused_order:
			continue
		shown = true
		var row := card()
		caption(row, str(order.name), 20, GOLD)
		caption(row, "%s · подэтап %d" % [Rules.STAGES[int(order.phase)][0], int(order.step_idx) + 1])
		caption(row, "Свой менеджер" if int(order.rate) == 0 else "Оплата за подэтап: %d" % int(order.rate))
		for specialist in snapshot.specialists:
			var id := int(specialist.specialist)
			var speed := 1.0 + (int(specialist.level) - 1) * 0.1 if Rules.manager_stage(id) == int(order.phase) else 1.0 / 3.0
			caption(row, "%s · около %s" % [Rules.specialist_name(id), duration(ceili(float(order.remaining) / speed))])
			if bool(order.own) == (int(order.rate) == 0):
				action(row, "Назначить" if order.own else "Принять заказ", submit_order_rpc.bind("private_build_accept_v1", {"p_order":order.id,"p_specialist":id}, notice))
	if focused_order >= 0:
		if not shown:
			caption(cell, "Заказ уже недоступен. Открой общий список.")
		return
	for report in snapshot.completion_reports:
		var row := card()
		caption(row, "Отчёт о сдаче дома №%d" % int(report.home_id), 20, GOLD)
		caption(row, "Помощников: %d · назначений: %d · расходы: %d" % [report.helpers, report.orders, report.spent])

func show_homes() -> void:
	action(self, "Запланировать дом", navigate.bind("new"))
	var count := 0
	for home in game.construction_state.homes:
		if String(home.get("city", "")) != game.city:
			continue
		count += 1
		var cell := card()
		var progress := Rules.totals(home)
		caption(cell, String(home.name), 22, GOLD)
		caption(cell, "%d эт. · %d м² на этаж · %d из %d работ" % [home.floors, home.area, progress.x, progress.y])
		action(cell, "Открыть паспорт", open_home.bind(int(home.id)))
	if count == 0:
		caption(self, "В этом городе пока нет частных домов.")

func show_form() -> void:
	var cell := card()
	var first: bool = game.construction_state.homes.is_empty()
	caption(cell, "Строительство занимает время. До полной сдачи дом не приносит доход.", 17, GOLD)
	if first:
		caption(cell, "Первый дом: один этаж, от 24 до 60 м². Начните с небольшого участка.")
	var entry := LineEdit.new()
	entry.placeholder_text = "Название дома"
	entry.max_length = 48
	entry.custom_minimum_size.y = 44
	cell.add_child(entry)
	caption(cell, "Этажей")
	var floors := SpinBox.new()
	floors.min_value = 1
	floors.max_value = 1 if first else Rules.MAX_FLOORS
	floors.custom_minimum_size.y = 44
	cell.add_child(floors)
	caption(cell, "Площадь одного этажа, м²")
	var area := SpinBox.new()
	area.min_value = Rules.MIN_AREA
	area.max_value = 60 if first else Rules.MAX_AREA
	area.value = 42
	area.custom_minimum_size.y = 44
	cell.add_child(area)
	var estimate := caption(cell, "", 16, TEAL)
	var update := func(_value: float = 0.0):
		var phases := Rules.plan(int(floors.value), int(area.value))
		var parts: PackedStringArray = []
		for phase in range(phases.size()):
			parts.append("%s: %d" % [Rules.STAGES[phase][0], phases[phase].size()])
		estimate.text = "%s\nОценка непрерывной работы: %s (профильные менеджеры 1-го уровня, без пауз)." % ["\n".join(parts), duration(Rules.estimated_seconds(phases))]
	floors.value_changed.connect(update)
	area.value_changed.connect(update)
	update.call()
	action(cell, "Создать дом", func():
		var created := Rules.create_home(game.construction_state, entry.text, int(floors.value), int(area.value))
		if created.is_empty():
			game.notify("Проверьте название и параметры дома.")
			return
		created.city = game.city
		game.save_game()
		open_home(int(created.id)))

func open_home(id: int) -> void:
	selected_home = id
	navigate("passport")

func find_home() -> Dictionary:
	for item in game.construction_state.homes:
		if int(item.id) == selected_home and String(item.get("city", "")) == game.city:
			return item
	return {}

# A phase records the current work. Show the most recently completed milestone.
func passport_texture(stage: int) -> Texture2D:
	if stage == Rules.STAGES.size():
		return preload("res://ui/visual_refresh/art/house-complete.webp")
	if stage >= 5:
		return preload("res://ui/visual_refresh/art/house-roof.webp")
	if stage >= 4:
		return preload("res://ui/visual_refresh/art/house-walls.webp")
	if stage >= 2:
		return preload("res://ui/visual_refresh/art/house-foundation.webp")
	return null

func show_passport() -> void:
	var home := find_home()
	if home.is_empty():
		action(self, "К списку домов", navigate.bind("homes"))
		return
	var cell := card()
	caption(cell, "Паспорт дома · " + String(home.name), 23, GOLD)
	caption(cell, "%d эт. · %d м² на этаж · оценка: %s" % [home.floors, home.area, duration(Rules.estimated_seconds(home.plan))])
	cell.theme = preload("res://ui/visual_refresh/theme.tres")
	var art := passport_texture(int(home.stage)) if int(home.floors) == 1 else null
	if art != null:
		var view := TextureRect.new()
		view.name = "HousePhaseArt"
		view.texture = art
		view.custom_minimum_size.y = 168
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(view)
	else:
		var sketch := Blueprint.new()
		sketch.floor_count = int(home.floors)
		sketch.floor_area = int(home.area)
		sketch.phase = int(home.stage)
		cell.add_child(sketch)
	var progress := Rules.totals(home)
	var meter := ProgressBar.new()
	meter.max_value = progress.y
	meter.value = progress.x
	meter.show_percentage = false
	cell.add_child(meter)
	caption(cell, "%d из %d подэтапов" % [progress.x, progress.y], 19, TEAL)
	var phase := int(home.stage)
	if phase == Rules.STAGES.size():
		caption(cell, "Дом сдан. Подэтапы завершены.", 19, GOLD)
		return
	caption(cell, "%s · подэтап %d из %d" % [Rules.STAGES[phase][0], int(home.step) + 1, home.plan[phase].size()], 18, GOLD)
	if not home.assignment.is_empty():
		status = caption(cell, assignment_text(home), 17, TEAL)
		return
	var any_free := false
	for id in range(40):
		var level := Rules.level(game.construction_state, id)
		if level == 0 or Rules.busy(game.construction_state, id):
			continue
		any_free = true
		var fit := "профильный" if Rules.manager_stage(id) == phase else "другая стадия"
		var length := duration(Rules.step_duration(home, id, level))
		action(cell, "%s · %s · %s" % [Rules.specialist_name(id), fit, length], assign.bind(id))
	if not any_free:
		caption(cell, "Нет свободных специалистов. Купите менеджера или дождитесь окончания его работы.")
	action(cell, "Подобрать менеджера", open_stage.bind(phase))

func open_stage(phase: int) -> void:
	manager_stage = phase
	navigate("specialists")

func assign(id: int) -> void:
	var home := find_home()
	if not home.is_empty() and Rules.assign_own(game.construction_state, home, id, int(Time.get_unix_time_from_system())):
		game.save_game()
	render()

func show_specialists() -> void:
	var income_status: Dictionary = await game.online_client.call_rpc("game_personal_manager_income_status_v1")
	if screen != "specialists" or not is_inside_tree():
		return
	if income_status.get("ok", false) and income_status.get("data") is Dictionary:
		var income_data: Dictionary = income_status.data
		game.remember_server_manager_income_activation(bool(income_data.get("enabled", false)))
		if bool(income_data.get("enabled", false)):
			personal_wallet_status = "bigint_server"
			show_server_manager_income(income_data)
			return
	if game.server_manager_income_active:
		personal_wallet_status = "offline_server_active"
		caption(self, "Доход начисляется на сервере. Подключись к сети, чтобы посмотреть сумму или забрать монеты.", 14, GOLD)
		action(self, "Проверить подключение", render)
		return
	var wallet_response: Dictionary
	if income_status.get("ok", false) and income_status.get("data") is Dictionary and income_status.data.get("source", "") == "legacy_save" and income_status.data.get("enabled") == false:
		wallet_response = {"ok":true,"data":{"enabled":false}}
	else:
		wallet_response = await game.online_client.call_rpc("game_personal_wallet_v1")
	if screen != "specialists" or not is_inside_tree():
		return
	server_wallet_enabled = wallet_response.get("ok", false) and wallet_response.get("data") is Dictionary and bool(wallet_response.data.get("enabled", false))
	if server_wallet_enabled:
		personal_wallet_status = "server"
		show_server_specialists(wallet_response.data)
		return
	if wallet_response.get("ok", false) and wallet_response.get("data") is Dictionary:
		personal_wallet_status = "disabled"
		caption(self, "Серверный кошелёк не подключён. Покупки на этом экране оплачиваются местными монетами.", 14, GOLD)
	else:
		personal_wallet_status = "offline"
		caption(self, "Нет связи с сервером. Покупки на этом экране доступны офлайн." , 14, GOLD)
	var cap := Rules.rank_cap(int(game.coins))
	caption(self, "Предел прокачки по текущему званию: %d" % cap, 17, TEAL)
	if int(game.managers) > 0:
		caption(self, "Доход прежней команды сохранён: %d монет/с." % game.manager_income_per_second(int(game.managers), int(game.manager_level)))
	var picker := OptionButton.new()
	picker.custom_minimum_size.y = 46
	for phase in range(Rules.STAGES.size()):
		picker.add_item(Rules.STAGES[phase][0], phase)
	picker.selected = manager_stage
	picker.item_selected.connect(open_stage)
	add_child(picker)
	for id in range(manager_stage * 4, manager_stage * 4 + 4):
		var cell := card()
		caption(cell, Rules.specialist_name(id), 20, GOLD)
		var level := Rules.level(game.construction_state, id)
		if level == 0:
			var price := Rules.hire_price(game.construction_state.specialists.size() + int(game.managers))
			action(cell, "Нанять · %s монет" % game.format_number(price), confirm_purchase.bind(id, 0, price))
			continue
		var on_job := Rules.busy(game.construction_state, id)
		caption(cell, "Ур. %d · %s · %d монет/с в тапалке" % [level, "занят" if on_job else "свободен", 0 if on_job else Economy.manager_rate(level)])
		var price := Rules.next_upgrade_price(id, level)
		if level < cap and price >= 0:
			action(cell, "Улучшить до ур. %d · %s монет" % [level + 1, game.format_number(price)], confirm_purchase.bind(id, level, price))
		elif price >= 0:
			caption(cell, "Следующий уровень откроется с более высоким званием.", 15)

func show_server_specialists(wallet: Dictionary) -> void:
	server_wallet_balance = int(wallet.balance)
	server_rank_cap = int(wallet.rank_cap)
	var catalogue: Dictionary = await game.online_client.call_rpc("private_build_view_v1")
	if catalogue.get("ok", false) and catalogue.get("data") is Dictionary:
		game.construction_presence.observe(catalogue.data)
		for specialist in catalogue.data.get("specialists", []):
			game.construction_state.specialists[str(specialist.specialist)] = int(specialist.level)
	caption(self, "На серверном счёте: %s · Максимальный уровень: %d" % [game.format_number(server_wallet_balance), server_rank_cap], 17, TEAL)
	caption(self, "В этом режиме другие покупки оплачиваются местными монетами.", 14, LIGHT)
	var picker := OptionButton.new()
	for phase in range(Rules.STAGES.size()):
		picker.add_item(Rules.STAGES[phase][0], phase)
	picker.selected = manager_stage
	picker.item_selected.connect(open_stage)
	add_child(picker)
	for id in range(manager_stage * 4, manager_stage * 4 + 4):
		var cell := card()
		caption(cell, Rules.specialist_name(id), 20, GOLD)
		var level := Rules.level(game.construction_state, id)
		if level == 0:
			action(cell, "Нанять за серверные монеты", request_server_purchase.bind(id, false))
		elif level < server_rank_cap:
			caption(cell, "Уровень %d · Нанят через сервер" % level)
			action(cell, "Улучшить за серверные монеты", request_server_purchase.bind(id, true))
		else:
			caption(cell, "Уровень %d · Предел для этого звания" % level)
	for key in pending_specialist_requests:
		action(self, "Проверить незавершённую покупку", retry_server_purchase.bind(int(key)))

func show_server_manager_income(data: Dictionary) -> void:
	server_wallet_enabled = true
	server_wallet_balance = int(data.get("balance", 0))
	caption(self, "Серверный доход специалистов", 19, TEAL)
	caption(self, "На серверном счёте: %s" % game.format_number(server_wallet_balance), 17, LIGHT)
	caption(self, "Можно забрать: %s" % game.format_number(int(data.get("claimable", 0))), 17, GOLD)
	caption(self, "Доход свободных специалистов: %s монет в час" % game.format_number(int(data.get("hourly_rate", 0))), 15, LIGHT)
	action(self, "Забрать доход специалистов", claim_server_manager_income)
	for entry in data.get("specialists", []):
		if not entry is Dictionary:
			continue
		var id := int(entry.get("specialist", -1))
		if id < 0 or id >= 40:
			continue
		var busy_now := bool(entry.get("busy", false))
		var cell := card()
		caption(cell, Rules.specialist_name(id), 18, GOLD)
		caption(cell, "Уровень %d · %s · %s монет в час · Можно забрать: %s" % [int(entry.get("level", 0)), "на заказе" if busy_now else "свободен", game.format_number(int(entry.get("hourly_rate", 0))), game.format_number(int(entry.get("claimable", 0)))], 15, LIGHT)
	caption(self, "Доход на этом экране начисляется только через сервер. Покупки за местные монеты здесь недоступны.", 14, LIGHT)

func manager_income_nonce() -> String:
	var account_id := str(game.online_client.user_id)
	if pending_manager_income_account != account_id:
		pending_manager_income_nonce = ""
		pending_manager_income_account = account_id
	if not VisualPreview.active() and not account_id.is_empty():
		if pending_manager_income_nonce.is_empty():
			var config := ConfigFile.new()
			if config.load("user://personal_manager_income_nonce.cfg") == OK:
				pending_manager_income_nonce = str(config.get_value("accounts", account_id, ""))
	if pending_manager_income_nonce.is_empty():
		var bytes := Crypto.new().generate_random_bytes(16)
		bytes[6] = (bytes[6] & 15) | 64
		bytes[8] = (bytes[8] & 63) | 128
		var hex := bytes.hex_encode()
		pending_manager_income_nonce = "%s-%s-%s-%s-%s" % [hex.substr(0,8),hex.substr(8,4),hex.substr(12,4),hex.substr(16,4),hex.substr(20)]
	manager_income_nonce_save(pending_manager_income_nonce)
	return pending_manager_income_nonce

func manager_income_nonce_save(value: String) -> void:
	if VisualPreview.active():
		return
	var account_id := str(game.online_client.user_id)
	if account_id.is_empty():
		return
	var config := ConfigFile.new()
	config.load("user://personal_manager_income_nonce.cfg")
	config.set_value("accounts", account_id, value)
	config.save("user://personal_manager_income_nonce.cfg")

func claim_server_manager_income() -> void:
	if not game.server_manager_income_active or submitting:
		return
	submitting = true
	var request_account_id := str(game.online_client.user_id)
	var nonce := manager_income_nonce()
	var response: Dictionary = await game.online_client.call_rpc("game_personal_manager_income_v1", {"p_request": nonce})
	submitting = false
	if str(game.online_client.user_id) != request_account_id:
		return
	if not response.get("ok", false) or not response.get("data") is Dictionary:
		game.notify("Ответ не получен. Повтори запрос, чтобы проверить начисление.")
		render()
		return
	var result: Dictionary = response.data
	if not bool(result.get("enabled", false)):
		game.notify("Не удалось забрать доход. Местные монеты не начислены.")
		render()
		return
	server_wallet_balance = int(result.get("balance", server_wallet_balance))
	game.remember_server_manager_income_activation(true)
	pending_manager_income_nonce = ""
	manager_income_nonce_save("")
	game.notify("Получено монет: %s." % game.format_number(int(result.get("amount", 0))))
	render()

func request_server_purchase(id: int, upgrade: bool) -> void:
	var key := str(id)
	if not pending_specialist_requests.has(key):
		var bytes := Crypto.new().generate_random_bytes(16)
		bytes[6] = (bytes[6] & 15) | 64
		bytes[8] = (bytes[8] & 63) | 128
		var hex := bytes.hex_encode()
		var nonce := "%s-%s-%s-%s-%s" % [hex.substr(0,8),hex.substr(8,4),hex.substr(12,4),hex.substr(16,4),hex.substr(20)]
		pending_specialist_requests[key] = {"nonce":nonce,"upgrade":upgrade}
	var request: Dictionary = pending_specialist_requests[key]
	if bool(request.upgrade) != upgrade:
		game.notify("Сначала проверь предыдущую покупку.")
		return
	var response: Dictionary = await game.online_client.call_rpc("game_purchase_specialist_v1", {
		"p_request":request.nonce, "p_specialist":id, "p_upgrade":upgrade
	})
	if not response.get("ok", false) or not response.get("data") is Dictionary:
		game.notify("Ответ не получен. Повтори запрос, чтобы проверить покупку.")
		render()
		return
	var result: Dictionary = response.data
	if not result.get("enabled", false):
		server_wallet_enabled = false
		pending_specialist_requests.erase(key)
		game.notify("Серверный кошелёк отключён. Монеты не списаны.")
		render()
		return
	server_wallet_balance = int(result.balance)
	server_rank_cap = int(result.rank_cap)
	game.construction_state.specialists[key] = int(result.level)
	pending_specialist_requests.erase(key)
	game.save_game()
	render()

func retry_server_purchase(id: int) -> void:
	var request: Dictionary = pending_specialist_requests.get(str(id), {})
	if not request.is_empty():
		request_server_purchase(id, bool(request.upgrade))

func confirm_purchase(id: int, level: int, price: int) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Подтвердите покупку"
	dialog.dialog_text = "%s · %s монет" % [Rules.specialist_name(id), game.format_number(price)]
	add_child(dialog)
	dialog.confirmed.connect(func(): game.purchase_construction_specialist(id, level, price); render())
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func _process(delta: float) -> void:
	if not is_instance_valid(status):
		return
	update_clock += delta
	if update_clock < 1:
		return
	update_clock = 0
	if screen != "passport":
		return
	var home := find_home()
	if home.is_empty() or home.assignment.is_empty():
		render()
	else:
		status.text = assignment_text(home)

func assignment_text(home: Dictionary) -> String:
	return "%s · осталось %s. Следующий подэтап назначается вручную." % [Rules.specialist_name(int(home.assignment.specialist)), duration(maxi(0, int(home.assignment.finish_at) - int(Time.get_unix_time_from_system())))]

static func duration(seconds: int) -> String:
	if seconds < 60:
		return "%d с" % seconds
	if seconds < 3600:
		return "%d мин" % ceili(seconds / 60.0)
	var minutes := ceili(seconds / 60.0)
	@warning_ignore("integer_division")
	return "%d ч %02d мин" % [minutes / 60, minutes % 60]

class Blueprint extends Control:
	var phase := 0
	var floor_count := 1
	var floor_area := 42

	func _ready() -> void:
		custom_minimum_size.y = 168
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0c192b"))
		for x in range(0, int(size.x), 14):
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color("#192e47"))
		for y in range(0, int(size.y), 14):
			draw_line(Vector2(0, y), Vector2(size.x, y), Color("#192e47"))
		var center := Vector2(size.x * 0.5, 127)
		var span := minf(size.x * 0.30, 48.0 + sqrt(float(floor_area)) * 3.0)
		var a := center + Vector2(-span, -4)
		var b := center + Vector2(0, -28)
		var c := center + Vector2(span, -4)
		var d := center + Vector2(0, 21)
		var ink := Color("#75d8cc")
		var paper := Color("#e6bc76")
		var base := PackedVector2Array([a, b, c, d])
		draw_colored_polygon(base, Color("#1d4d47") if phase >= 1 else Color("#163143"))
		draw_polyline(PackedVector2Array([a, b, c, d, a]), ink, 1.5, true)
		if phase >= 2:
			draw_polyline(PackedVector2Array([a + Vector2(0, 6), d + Vector2(0, 6), c + Vector2(0, 6)]), paper, 2.0, true)
		if phase < 3:
			return
		var band := clampf(82.0 / float(floor_count), 9.0, 27.0)
		var top := Vector2(0, -band * float(floor_count))
		if phase >= 4:
			draw_colored_polygon(PackedVector2Array([a, a + top, d + top, d]), Color("#497870"))
			draw_colored_polygon(PackedVector2Array([d, d + top, c + top, c]), Color("#2c5656"))
		for level in range(floor_count + 1):
			var lift := Vector2(0, -band * float(level))
			draw_polyline(PackedVector2Array([a + lift, d + lift, c + lift]), ink, 1.4, true)
			if level < floor_count and phase >= 6:
				for points in [[a, d], [d, c]]:
					for place in [0.24, 0.64]:
						var left: Vector2 = points[0].lerp(points[1], place) + lift + Vector2(0, -band * 0.20)
						var right: Vector2 = points[0].lerp(points[1], place + 0.15) + lift + Vector2(0, -band * 0.20)
						draw_colored_polygon(PackedVector2Array([left, right, right - Vector2(0, band * 0.42), left - Vector2(0, band * 0.42)]), paper)
		for point in [a, d, c]:
			draw_line(point, point + top, ink, 1.5, true)
		if phase >= 5:
			var ridge := d + top + Vector2(0, -30)
			var roof := PackedVector2Array([a + top, ridge, c + top, d + top])
			draw_colored_polygon(roof, Color("#3d626e"))
			draw_polyline(PackedVector2Array([a + top, ridge, c + top, d + top, a + top]), paper, 1.6, true)
		if phase >= 7:
			draw_polyline(PackedVector2Array([d, d + Vector2(0, 9), c + Vector2(12, 9)]), ink, 1.5, true)
		if phase >= 8:
			draw_line(a + Vector2(0, 3), d + Vector2(0, 3), paper, 2.5, true)
		if phase >= 9:
			draw_circle(d + Vector2(-7, -5), 3.0, paper, true, -1.0, true)
		if phase == 10:
			var check := Vector2(size.x - 26, 22)
			draw_polyline(PackedVector2Array([check + Vector2(-7, 0), check + Vector2(-2, 5), check + Vector2(8, -7)]), ink, 2.5, true)
