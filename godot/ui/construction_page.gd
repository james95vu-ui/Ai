extends VBoxContainer

const Rules = preload("res://construction_rules.gd")
const Economy = preload("res://economy.gd")
const ShiftPlan := preload("res://ui/shift_plan.gd")
const CitySkin := preload("res://ui/city_screen_skin.gd")
const GOLD := CitySkin.INK
const LIGHT := CitySkin.MUTED
const TEAL := Color("#216352")
const ICON_HOME := preload("res://assets/redesign/icons/build.svg")
const ICON_CREW := preload("res://assets/redesign/icons/friends.svg")
const ICON_ORDERS := preload("res://assets/redesign/icons/tasks.svg")
var detail_surface: VBoxContainer
var fields: Theme
var city_modal: CanvasLayer
var order_manage := false
var order_intent_tokens: Dictionary = {}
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
	detail_surface = null
	city_modal = null
	game.set_header_visible(false)
	if screen == "shift":
		var overview := ShiftPlan.new()
		add_child(overview)
		overview.setup(self)
		return
	if fields == null:
		fields = CitySkin.field_theme()
	add_theme_constant_override("separation",10)
	var header := CitySkin.panel(self,CitySkin.DARK,Color.TRANSPARENT,0,15)
	header.name = "CityDetailHeader"
	var route := HBoxContainer.new()
	route.add_theme_constant_override("separation",12)
	header.add_child(route)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	route.add_child(heading)
	caption(heading, "Возрождение ЧР · Города", 18, CitySkin.LIGHT_INK)
	var titles := {"homes":"Мои дома","new":"Новый дом","passport":"Паспорт дома","specialists":"Бригада","orders":"Городские заказы"}
	caption(heading,str(titles.get(screen,"Частное строительство")),32,CitySkin.WHITE)
	CitySkin.picture(route,CitySkin.CITY_ART,123,76)
	action(header,"‹ План смены",navigate.bind("shift"),false,true)
	var group := "homes" if screen in ["homes","passport","new"] else screen
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation",8)
	header.add_child(tabs)
	for option in [["Дома","homes",ICON_HOME],["Бригада","specialists",ICON_CREW],["Заказы","orders",ICON_ORDERS]]:
		var tab := action(tabs,option[0],open_category.bind(option[1]),group == option[1],true)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.icon = option[2]
		tab.expand_icon = true
		tab.add_theme_constant_override("icon_max_width",22)
		if group == option[1]:
			tab.add_theme_color_override("icon_normal_color",CitySkin.DARK)
	detail_surface = CitySkin.panel(self,CitySkin.PAGE,Color.TRANSPARENT,0,14)
	detail_surface.name = "CityDetailSurface"
	detail_surface.theme = fields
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


func open_category(next: String) -> void:
	if next == "orders":
		focused_order = -1
		order_manage = false
	navigate(next)

func open_network_builds() -> void:
	focused_order = -1
	order_manage = true
	navigate("orders")

func navigate(next: String) -> void:
	if next != "orders":
		focused_order = -1
		order_manage = false
	var changed := screen != next
	screen = next
	render()
	if changed:
		reset_scroll_position.call_deferred()
		if page_tween != null and page_tween.is_valid():
			page_tween.kill()
		modulate.a = 1.0
		if game.effects_enabled:
			modulate.a = 0.0
			page_tween = create_tween()
			page_tween.tween_property(self, "modulate:a", 1.0, 0.16)

func reset_scroll_position() -> void:
	if not is_inside_tree():
		return
	var current_node := get_parent()
	while current_node != null:
		if current_node is ScrollContainer:
			current_node.scroll_vertical = 0
			return
		current_node = current_node.get_parent()

func back_to_plan() -> void:
	if is_instance_valid(city_modal):
		close_city_modal()
		return
	if screen != "shift":
		navigate("shift")
	else:
		var plan := get_node_or_null("ShiftPlan")
		if plan != null and plan.handle_back():
			return
		game.show_screen(3)

func open_order_details(id: int) -> void:
	order_manage = false
	focused_order = id
	navigate("orders")

func target_parent(parent: Node) -> Node:
	return detail_surface if parent == self and is_instance_valid(detail_surface) else parent

func caption(parent: Node, message: String, font_size: int = 17, color: Color = LIGHT) -> Label:
	var item := Label.new()
	item.text = message
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size",font_size + 2)
	item.add_theme_color_override("font_color",color)
	target_parent(parent).add_child(item)
	return item

func action(parent: Node, title: String, pressed: Callable, primary := false, dark := false) -> Button:
	var item := Button.new()
	item.text = title
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	CitySkin.button(item,primary,dark)
	item.pressed.connect(pressed)
	target_parent(parent).add_child(item)
	return item

func card() -> VBoxContainer:
	return CitySkin.panel(target_parent(self),CitySkin.WHITE,CitySkin.LINE,1,12)

func feature_art(parent: Node, art: Texture2D, height: int) -> TextureRect:
	var result := CitySkin.picture(parent,art,0,height)
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return result

func adorned_role(parent: Node, id: int) -> void:
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation",11)
	parent.add_child(strip)
	var portrait := ShiftPlan.specialist_portrait(id)
	if portrait != null:
		CitySkin.picture(strip,portrait,88,80)
	var title := caption(strip,Rules.specialist_name(id),21,GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER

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
	if submitting or not is_instance_valid(notice) or not notice.is_inside_tree():
		return
	var actor := str(game.online_client.user_id)
	submitting = true
	notice.text = "Отправляем запрос…"
	var response: Dictionary = await game.online_client.call_rpc(method, payload)
	submitting = false
	if not is_instance_valid(notice) or not notice.is_inside_tree():
		return
	if actor != str(game.online_client.user_id):
		notice.text = "Аккаунт изменился. Обнови данные перед следующим действием."
		return
	if not response.ok:
		notice.text = "Сервер не подтвердил действие. Обнови список и проверь состояние заказа."
		return
	navigate("orders")

func order_intent_token(home: Dictionary, rate: int) -> String:
	# Two different choices are not a retry of the same transaction. Keep a
	# stable id for retrying the same quote on the same step in this panel.
	var key := "%s/%d/%d/%d/%d" % [str(game.online_client.user_id), int(home.id), int(home.phase), int(home.step_idx), rate]
	if not order_intent_tokens.has(key):
		order_intent_tokens[key] = request_id()
	return str(order_intent_tokens[key])

func prompt_order_action(title: String, detail: String, method: String, payload: Dictionary, notice: Label) -> void:
	if submitting:
		return
	var actor := str(game.online_client.user_id)
	var city_at_quote := str(game.city)
	open_city_confirmation(title, detail, func():
		if actor != str(game.online_client.user_id) or city_at_quote != str(game.city) or actor.is_empty():
			game.notify("Аккаунт или город изменился. Заново открой заказ.")
			return
		submit_order_rpc(method,payload,notice)
	,"Подтвердить","CityOrderSheet")

static func server_specialist_busy(snapshot: Dictionary, id: int) -> bool:
	for job in snapshot.get("my_jobs",[]):
		if bool(job.get("mine",false)) and job.get("status","") == "active" and int(job.get("specialist",-1)) == id:
			return true
	return false

func server_controls(snapshot: Dictionary, notice: Label) -> void:
	var form := card()
	caption(form, "Новый дом в сетевом городе", 20, GOLD)
	caption(form, "Первый дом — один этаж площадью до 60 м². Стройка занимает время. До сдачи дохода нет.")
	var title := LineEdit.new()
	title.custom_minimum_size.y = 70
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
		CitySkin.button(choice)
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
			var refund := "Если работа началась, сервер оплатит выполненную часть. Остаток резерва вернётся владельцу." if int(job.get("rate",0)) > 0 else "Работа остановится. Выполненная часть сохранится."
			action(line,"Отменить задание",prompt_order_action.bind("Отменить задание",refund,"private_build_work_v1",{"p_order":job.id,"p_seq":0,"p_cancel":true},notice))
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
		action(line,"Подготовить задание своему менеджеру",func():
			submit_order_rpc("private_build_post_v1",{"p_home":home.id,"p_request":order_intent_token(home,0),"p_rate":0},notice))
		if int(snapshot.city_balance) > 0:
			var rate := server_number(line,"Ставка помощнику, городские монеты",1,mini(int(snapshot.city_balance),9007199254740991))
			action(line,"Опубликовать за указанную ставку",func():
				var quote := int(rate.value)
				var text := "%s монет зарезервируется из твоего городского баланса. Личные монеты не списываются." % game.format_number(quote)
				prompt_order_action("Опубликовать заказ",text,"private_build_post_v1",{"p_home":home.id,"p_request":order_intent_token(home,quote),"p_rate":quote},notice))
		else:
			caption(line,"Для платного заказа нужны средства на городском балансе. Задание своему специалисту можно подготовить бесплатно.",18)


func server_number(parent: Node, title: String, low: int, high: int) -> SpinBox:
	caption(parent, title)
	var field := SpinBox.new()
	field.min_value = low
	field.max_value = high
	field.value = low
	field.custom_minimum_size.y = 70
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
		notice.text = "Не удалось загрузить городские заказы. Проверь подключение и нажми «Обновить»."
		return
	var snapshot: Dictionary = response.data
	game.construction_presence.observe(snapshot)
	if not game.construction_presence.job_finished.is_connected(refresh_orders):
		game.construction_presence.job_finished.connect(refresh_orders)
	var connection := caption(cell, "", 15, TEAL)
	connection.hide()
	var connection_signal: Signal = game.construction_presence.network_changed
	var show_connection := func(message: String):
		connection.text = message
		connection.visible = not message.is_empty()
	connection_signal.connect(show_connection)
	connection.tree_exiting.connect(func():
		if connection_signal.is_connected(show_connection):
			connection_signal.disconnect(show_connection), CONNECT_ONE_SHOT)
	notice.text = "Мой городской баланс: %s монет" % game.format_number(int(snapshot.city_balance))
	if order_manage:
		caption(cell,"Мои сетевые стройки",23,GOLD)
		action(cell,"К открытым заказам",open_order_details.bind(-1))
		server_controls(snapshot,notice)
		for report in snapshot.completion_reports:
			var report_card := card()
			caption(report_card,"Отчёт о сдаче дома №%d" % int(report.home_id),22,GOLD)
			caption(report_card,"Помощников: %d · назначений: %d · расходы: %d" % [report.helpers,report.orders,report.spent])
		return
	if focused_order >= 0:
		action(cell,"Ко всем заказам",open_order_details.bind(-1))
	else:
		action(cell,"Мои сетевые стройки",open_network_builds)
	caption(cell, "Открытые заказы" if focused_order < 0 else "Условия заказа", 22, GOLD)
	if snapshot.board.is_empty():
		caption(cell, "В городе пока нет открытых заказов.")
	var shown := false
	for order in snapshot.board:
		if focused_order >= 0 and int(order.id) != focused_order:
			continue
		shown = true
		var row := card()
		feature_art(row,CitySkin.PLOT_ART,104)
		caption(row, str(order.name), 22, GOLD)
		caption(row, "%s · подэтап %d" % [Rules.STAGES[int(order.phase)][0], int(order.step_idx) + 1])
		caption(row, "Свой специалист" if int(order.rate) == 0 else "Оплата за подэтап: %s монет" % game.format_number(int(order.rate)))
		var selectable := false
		if bool(order.own) and int(order.rate) > 0:
			caption(row,"Опубликован для других игроков. Управлять можно в «Моих сетевых стройках».",18)
			continue
		for specialist in snapshot.specialists:
			var id := int(specialist.specialist)
			if server_specialist_busy(snapshot,id):
				caption(row,"%s · занят на другом заказе" % Rules.specialist_name(id),18)
				continue
			var speed := 1.0 + (int(specialist.level) - 1) * 0.1 if Rules.manager_stage(id) == int(order.phase) else 1.0 / 3.0
			var estimate := duration(ceili(float(order.remaining) / speed))
			var worker := Rules.specialist_name(id)
			caption(row,"%s · около %s" % [worker,estimate])
			if bool(order.own) == (int(order.rate) == 0):
				selectable = true
				var prompt := "%s: около %s. Пока специалист занят, его обычный доход приостанавливается." % [worker,estimate]
				if int(order.rate) > 0:
					prompt += " Оплата за подэтап: %s городских монет." % game.format_number(int(order.rate))
				var title := "Назначить" if bool(order.own) else "Принять заказ"
				action(row,title,prompt_order_action.bind(title,prompt,"private_build_accept_v1",{"p_order":order.id,"p_specialist":id},notice),true)
		if not selectable:
			caption(row,"Нет свободного сетевого специалиста. Локальная бригада не выполняет городские заказы.",18,CitySkin.NOTE)
	if focused_order >= 0:
		if not shown:
			caption(cell, "Заказ уже недоступен. Открой общий список.")
		return

func show_homes() -> void:
	action(self, "Запланировать дом", navigate.bind("new"), true)
	var count := 0
	for home in game.construction_state.homes:
		if String(home.get("city", "")) != game.city:
			continue
		count += 1
		var cell := card()
		var progress := Rules.totals(home)
		var art := passport_texture(int(home.stage))
		feature_art(cell, art if art != null else CitySkin.PLOT_ART,143)
		caption(cell, String(home.name), 22, GOLD)
		var meter := ProgressBar.new()
		meter.max_value = progress.y
		meter.value = progress.x
		CitySkin.meter(meter)
		cell.add_child(meter)
		caption(cell, "%d эт. · %d м² на этаж · %d из %d работ" % [home.floors, home.area, progress.x, progress.y])
		action(cell, "Открыть паспорт", open_home.bind(int(home.id)), true)
	if count == 0:
		caption(self, "В этом городе пока нет частных домов.")

func show_form() -> void:
	var cell := card()
	feature_art(cell,CitySkin.PLOT_ART,145)
	var first: bool = game.construction_state.homes.is_empty()
	caption(cell, "Строительство занимает время. До полной сдачи дом не приносит доход.", 17, GOLD)
	if first:
		caption(cell, "Первый дом: один этаж, от 24 до 60 м². Начните с небольшого участка.")
	var entry := LineEdit.new()
	entry.placeholder_text = "Название дома"
	entry.max_length = 48
	entry.custom_minimum_size.y = 70
	cell.add_child(entry)
	caption(cell, "Этажей")
	var floors := SpinBox.new()
	floors.min_value = 1
	floors.max_value = 1 if first else Rules.MAX_FLOORS
	floors.custom_minimum_size.y = 70
	cell.add_child(floors)
	caption(cell, "Площадь одного этажа, м²")
	var area := SpinBox.new()
	area.min_value = Rules.MIN_AREA
	area.max_value = 60 if first else Rules.MAX_AREA
	area.value = 42
	area.custom_minimum_size.y = 70
	cell.add_child(area)
	var estimate := caption(cell, "", 19, TEAL)
	var breakdown := Label.new()
	breakdown.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	breakdown.add_theme_color_override("font_color",CitySkin.MUTED)
	breakdown.visible = false
	var update := func(_value: float = 0.0):
		var phases := Rules.plan(int(floors.value),int(area.value))
		var parts: PackedStringArray = []
		for phase in range(phases.size()):
			parts.append("%02d. %s · %d" % [phase + 1,Rules.STAGES[phase][0],phases[phase].size()])
		estimate.text = "%s · оценка работы без пауз" % duration(Rules.estimated_seconds(phases))
		breakdown.text = "\n".join(parts)
	floors.value_changed.connect(update)
	area.value_changed.connect(update)
	update.call()
	action(cell, "Создать дом", func():
		var created := Rules.create_home(game.construction_state, entry.text, int(floors.value), int(area.value))
		if created.is_empty():
			game.notify("Проверь название и параметры дома.")
			return
		created.city = game.city
		game.save_game()
		open_home(int(created.id))
	,true)
	action(cell,"Этапы и объём работ",func(): breakdown.visible = not breakdown.visible)
	cell.add_child(breakdown)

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
	CitySkin.meter(meter)
	cell.add_child(meter)
	caption(cell, "%d из %d подэтапов" % [progress.x, progress.y], 19, TEAL)
	var phase := int(home.stage)
	add_passport_stages(cell,phase)
	if phase == Rules.STAGES.size():
		caption(cell, "Дом сдан. Подэтапы завершены.", 19, GOLD)
		return
	caption(cell, "%s · подэтап %d из %d" % [Rules.STAGES[phase][0], int(home.step) + 1, home.plan[phase].size()], 18, GOLD)
	if not home.assignment.is_empty():
		status = caption(cell, assignment_text(home), 17, TEAL)
		return
	if game.personal_wallet_blocks_local_economy():
		caption(cell,"Для этого профиля локальное назначение недоступно. Условия сетевых работ смотри в «Заказах».",19,CitySkin.NOTE)
		action(cell,"Сетевые заказы",open_category.bind("orders"))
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

func add_passport_stages(parent: VBoxContainer, phase: int) -> void:
	var order := VBoxContainer.new()
	order.visible = false
	action(parent,"Все этапы строительства",func(): order.visible = not order.visible)
	parent.add_child(order)
	for index in range(Rules.STAGES.size()):
		var stone := CitySkin.panel(order,CitySkin.AMBER.lightened(0.55) if index == phase else CitySkin.PAGE)
		var stage_status := "Готово" if index < phase else ("Сейчас" if index == phase else "Дальше")
		caption(stone,"%02d · %s  /  %s" % [index + 1,Rules.STAGES[index][0],stage_status],18,CitySkin.INK)

func open_stage(phase: int) -> void:
	manager_stage = phase
	navigate("specialists")

func can_assign_local(home: Dictionary, id: int) -> bool:
	return id >= 0 and not home.is_empty() and not game.transfer_busy and game.game_unlocked and not game.personal_wallet_blocks_local_economy() and str(home.get("city","")) == str(game.city) and Rules.level(game.construction_state,id) > 0 and home.assignment.is_empty() and not Rules.busy(game.construction_state,id) and int(home.stage) < Rules.STAGES.size()

func local_quote(home: Dictionary, id: int) -> Dictionary:
	return {
		"house":int(home.id), "stage":int(home.stage), "step":int(home.step),
		"worker":id, "level":Rules.level(game.construction_state,id),
		"account":str(game.online_client.user_id), "city":str(game.city)
	}

func commit_local_assignment(home: Dictionary, quote: Dictionary) -> bool:
	var id := int(quote.get("worker",-1))
	if not can_assign_local(home,id) or quote != local_quote(home,id):
		return false
	if not Rules.assign_own(game.construction_state,home,id,int(Time.get_unix_time_from_system())):
		return false
	game.save_game()
	return true

func assign(id: int) -> void:
	var home := find_home()
	if not can_assign_local(home,id):
		game.notify("Назначение недоступно. Проверь режим кошелька и занятость бригады.")
		return
	var quote := local_quote(home,id)
	var estimate := duration(Rules.step_duration(home,id,int(quote.level)))
	var detail := "%s → %s. Около %s. Доход специалиста приостановится на время работы." % [Rules.specialist_name(id),str(home.name),estimate]
	open_city_confirmation("Назначение",detail,func():
		if not commit_local_assignment(find_home(),quote):
			game.notify("Этап или специалист изменился. Выбери назначение заново.")
		render()
	,"Подтвердить","CityAssignSheet")

func show_specialists() -> void:
	var source_surface := detail_surface
	var income_status: Dictionary = await game.online_client.call_rpc("game_personal_manager_income_status_v1")
	if screen != "specialists" or not is_inside_tree() or not is_instance_valid(source_surface) or source_surface != detail_surface:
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
	if screen != "specialists" or not is_inside_tree() or not is_instance_valid(source_surface) or source_surface != detail_surface:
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
		caption(self, "Серверный статус не подтверждён. Доступность покупки проверяется при подтверждении.", 17, CitySkin.NOTE)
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
	target_parent(self).add_child(picker)
	picker.theme = fields
	CitySkin.button(picker)
	for id in range(manager_stage * 4, manager_stage * 4 + 4):
		var cell := card()
		adorned_role(cell,id)
		var level := Rules.level(game.construction_state, id)
		if level == 0:
			var price := Rules.hire_price(game.construction_state.specialists.size() + int(game.managers))
			action(cell, "Нанять · %s монет" % game.format_number(price), confirm_purchase.bind(id, 0, price), true)
			continue
		var on_job := Rules.busy(game.construction_state, id)
		caption(cell, "Ур. %d · %s · %d монет/с в тапалке" % [level, "занят" if on_job else "свободен", 0 if on_job else Economy.manager_rate(level)])
		var price := Rules.next_upgrade_price(id, level)
		if level < cap and price >= 0:
			action(cell, "Улучшить до ур. %d · %s монет" % [level + 1, game.format_number(price)], confirm_purchase.bind(id, level, price))
		elif price >= 0:
			caption(cell, "Следующий уровень откроется с более высоким званием.", 15)

func show_server_specialists(wallet: Dictionary) -> void:
	var source_surface := detail_surface
	server_wallet_balance = int(wallet.balance)
	server_rank_cap = int(wallet.rank_cap)
	var catalogue: Dictionary = await game.online_client.call_rpc("private_build_view_v1")
	if not is_inside_tree() or not is_instance_valid(source_surface) or detail_surface != source_surface:
		return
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
	target_parent(self).add_child(picker)
	picker.theme = fields
	CitySkin.button(picker)
	for id in range(manager_stage * 4, manager_stage * 4 + 4):
		var cell := card()
		adorned_role(cell,id)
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
		adorned_role(cell,id)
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
	var title := "Нанять специалиста" if level == 0 else "Улучшить до ур. %d" % (level + 1)
	open_city_confirmation(title,"%s. Стоимость: %s личных монет." % [Rules.specialist_name(id),game.format_number(price)],func():
		game.purchase_construction_specialist(id,level,price)
		render()
	,"Подтвердить","CityPurchaseSheet")

func open_city_confirmation(title: String, detail: String, next: Callable, confirm_label: String, view_name: String) -> void:
	if is_instance_valid(city_modal):
		return
	city_modal = CanvasLayer.new()
	city_modal.layer = 15
	add_child(city_modal)
	var shade := ColorRect.new()
	shade.color = Color(0.02,0.07,0.09,0.29)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	city_modal.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dock := VBoxContainer.new()
	dock.alignment = BoxContainer.ALIGNMENT_END
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(dock)
	dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dock.offset_left = 12
	dock.offset_right = -12
	dock.offset_bottom = -18
	var sheet := CitySkin.panel(dock,CitySkin.WHITE,CitySkin.LINE,2,12)
	sheet.name = view_name
	caption(CitySkin.panel(sheet,CitySkin.DARK),title,25,CitySkin.WHITE)
	caption(sheet,detail,22,GOLD)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",8)
	sheet.add_child(actions)
	var confirm := action(actions,confirm_label,func():
		if not is_instance_valid(city_modal):
			return
		close_city_modal()
		next.call()
	,true)
	confirm.name = "ConfirmCityPurchase" if view_name == "CityPurchaseSheet" else "ConfirmCityAction"
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cancel := action(actions,"Отмена",close_city_modal)
	cancel.name = "CancelCityPurchase"
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.grab_focus()
	if game.effects_enabled:
		sheet.modulate.a = 0.0
		sheet.create_tween().tween_property(sheet,"modulate:a",1.0,0.16)

func close_city_modal() -> void:
	if is_instance_valid(city_modal):
		remove_child(city_modal)
		city_modal.queue_free()
	city_modal = null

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
