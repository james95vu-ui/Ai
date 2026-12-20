extends VBoxContainer

const OnlineClient = preload("res://online/client.gd")
const ChatArt = preload("res://ui/chat_art.gd")
const HomeChat = preload("res://ui/home_chat.gd")
const ChatStyles = preload("res://ui/chat_styles.gd")
const Emblems = preload("res://ui/player_emblems.gd")
const Characters = preload("res://ui/character_avatars.gd")

const ROOM_IDS = {"achkhoy_martan":1,"argun":2,"grozny":3,"gudermes":4,"kurchaloy":5,"oyskhara":6,"sernovodskoye":7,"shali":8,"shatoy":9,"urus_martan":10}
var api: Node
var host: Control
var mode = ""
var busy = false
var city_rows: Array = []
var membership: Dictionary = {}
var room_id = 0
var status: Label
var results: VBoxContainer
var input: LineEdit
var last_tap = 0
var timer: Timer
var active_room = 0
var room_title = ""
var muted_authors: Array = []
var public_drafts: Dictionary = {}
var project_filter: LineEdit
var project_rows: Array = []
var project_list: VBoxContainer
var admin_rows: Array = []
var admin_list: VBoxContainer
var admin_reason: LineEdit
var message_list: VBoxContainer
var message_scroll: ScrollContainer
var rendered_room = -1
var rendered_mode = ""
var message_signature = ""
var rendered_messages: Dictionary = {}
var preview_messages: Array = [
	{"author":"demo-2","author_name":"Мадина","avatar_id":"f_22_25_1","body":"Отлично! Когда откроется следующий этап, давайте улучшим парк в центре.","created_at":"2000-01-01T14:37"},
	{"author":"demo-1","author_name":"Аслан","avatar_id":"m_22_25_2","body":"Строительство идёт по плану. Сейчас собираем ресурсы на второй этап.","created_at":"2000-01-01T14:31"},
	{"author":"demo-3","author_name":"Муса","avatar_id":"m_18_21_3","body":"Ассаламу алейкум, жители города! Как продвигается строительство школы?","created_at":"2000-01-01T14:24"},
]

func configure(client: Node, owner: Control, screen: String):
	api = client
	host = owner
	mode = screen
	muted_authors = read_muted_authors()
	add_theme_constant_override("separation",10)
	status = host.label("Подключение…",18)
	if screen in ["chat","chat_rooms"]:
		status.custom_minimum_size.y = 48
		status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(status)
	results = VBoxContainer.new()
	results.add_theme_constant_override("separation",7)
	if screen in ["chat","chat_rooms"]:
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(results)
	timer = Timer.new()
	timer.wait_time = 12 if screen in ["chat","chat_rooms"] else 30
	timer.timeout.connect(auto_refresh)
	add_child(timer)
	timer.start()
	refresh_page()

func add_button(title: String, action: Callable):
	var b = host.button(title,action,62,21)
	if host.theme_index == 0:
		ChatArt.decorate(b)
	results.add_child(b)

func note(title: String, detail: String):
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel",host.style(Color("#102a2b"),14,1))
	results.add_child(p)
	var v = VBoxContainer.new()
	p.add_child(v)
	v.add_child(host.label(title,25,Color("#eac477")))
	v.add_child(host.label(detail,20))

func reset_results():
	rendered_room = -1
	rendered_mode = ""
	message_signature = ""
	message_list = null
	message_scroll = null
	input = null
	for child in results.get_children():
		results.remove_child(child)
		child.queue_free()

func alive() -> bool:
	return is_inside_tree() and not is_queued_for_deletion()

func begin() -> bool:
	if busy or not alive():
		return false
	busy = true
	if not (mode in ["cities","players","chat"] and results.get_child_count() > 0):
		status.text = "Соединение с сервером…"
	return true

func finish(response: Dictionary):
	if not alive():
		return
	busy = false
	status.text = "● Онлайн" if response.ok else str(response.get("error","Ошибка"))
	if not response.ok and mode in ["cities","players"]:
		status.text = "Не удалось загрузить рейтинг. Попробуй ещё раз."
	status.add_theme_color_override("font_color",Color("#7bdca1") if response.ok else Color("#ffb9a2"))
	if mode == "chat":
		host.appearance.apply_node(status)

func auto_refresh():
	if mode in ["cities","players","chat"] and not has_node("ChatRulesLayer"):
		refresh_page(true)

func refresh_page(background: bool = false):
	if VisualPreview.web() and mode in ["chat"]:
		membership = {"city_name":host.city,"city_id":host.city_server_id(host.city)}
		status.text = "Предпросмотр • локальная переписка"
		room_id = selected_public_room()
		render_chat([] if room_id == HomeChat.GENERAL_ROOM else preview_messages)
		return
	if not begin():
		return
	if mode == "cities":
		var response = await OnlineClient.request_rpc(api,"city_leaderboard",{},false,background)
		if not alive():
			return
		finish(response)
		if response.ok and response.data is Array:
			city_rows = response.data
			reset_results()
			var rank = 0
			for row in city_rows:
				rank += 1
				var mine = str(row.city_name) == str(host.city)
				rank_card(rank,str(row.city_name),"Этап %d • Игроков %d" % [int(row.city_level),int(row.member_count)],str(row.total_contribution),mine)
			if city_rows.is_empty():
				note("Пока нет данных","Рейтинг обновляется автоматически.")
		elif results.get_child_count() == 0:
			add_refresh()
		return
	if mode == "connect":
		var connection = await api.ensure_session()
		if not alive():
			return
		finish(connection)
		reset_results()
		if connection.ok:
			note("Google подключён","Аккаунт используется для онлайн-функций.")
			add_button("Открыть профиль",host.online_page.bind("account"))
		else:
			note("Требуется Google","Повторите подключение к интернету или перезапустите игру для входа.")
			if OS.get_name() == "Windows" and not VisualPreview.active():
				add_button("Войти через Google",host.open_online_google_login)
			add_refresh()
		return
	var session = await api.ensure_session(false,false) if background and api.has_method("call_background_rpc") else await api.ensure_session()
	if not alive():
		return
	if not session.ok:
		finish(session)
		reset_results()
		add_button("Подключить аккаунт",host.online_page.bind("connect"))
		return
	if mode in ["admin","admin_reports","admin_rooms"]:
		await owner_page()
		return
	if mode == "players":
		var response = await OnlineClient.request_rpc(api,"game_tap_ranking_v2",{"p_limit":50},true,background)
		if not alive():
			return
		finish(response)
		if response.ok and response.data is Array:
			reset_results()
			for row in response.data:
				rank_card(int(row.rank),str(row.nickname),"Нажатий: "+host.format_number(int(row.taps))+" • Серверный доход",str(row.earned),false,str(row.get("avatar_id","")))
			if response.data.is_empty():
				note("Пока нет участников","Рейтинг обновляется автоматически.")
		elif results.get_child_count() == 0:
			add_refresh()
		return
	var progress = await OnlineClient.request_rpc(api,"city_my_progress",{},true,background)
	if not alive():
		return
	if not progress.ok:
		finish(progress)
		return
	membership = {}
	if progress.data is Array and not progress.data.is_empty():
		membership = progress.data[0]
	if membership.is_empty():
		finish(progress)
		reset_results()
		note("Город ещё не подключён","Для онлайн-функций используется уже выбранный в игре город: "+str(host.city))
		var city_id = host.city_server_id(str(host.city))
		if city_id.is_empty():
			note("Нужно согласовать город","Этот город из старой версии отсутствует на сервере. Локальный прогресс сохранён; автоматически менять город нельзя.")
		else:
			add_button("Подключить "+str(host.city),join_city.bind(city_id))
		return
	if str(membership.get("city_name","")) != str(host.city):
		finish(api.failure("Города не совпадают"))
		reset_results()
		note("Разные города в старой версии","В игре: "+str(host.city)+" • На сервере: "+str(membership.get("city_name",""))+". Прогресс не изменён. Требуется отдельное согласование.")
		return
	if mode == "account":
		var profile = await api.call_rpc("game_my_nickname")
		if not alive():
			return
		finish(profile)
		reset_results()
		note(str(membership.city_name),"Серверный этап %s • Личный вклад %s" % [str(membership.city_level),str(membership.personal_contribution)])
		if profile.ok and profile.data is Array and not profile.data.is_empty():
			note("Имя",str(profile.data[0].get("nickname","Игрок")))
		add_button("Открыть профиль",host.open_profile.bind(host.current))
		note("Онлайн-прогресс","Локальные монеты пока не синхронизируются с серверным рейтингом.")
		return
	if mode == "tap":
		finish(progress)
		reset_results()
		note(str(membership.city_name),"Вклад на сервере: "+str(membership.personal_contribution))
		note("Серверная тапалка","За принятое нажатие сервер начисляет 20 монет. Локальный баланс не меняется.")
		add_button("20",record_tap)
		add_refresh()
		return
	if mode == "chat_rooms":
		await load_projects()
		return
	if mode in ["chat"]:
		room_id = selected_public_room()
		if room_id == 0:
			finish(api.failure("Чат не найден"))
			return
		var response = await OnlineClient.request_rpc(api,"game_chat_messages_v2",{"p_room_id":room_id,"p_limit":30},true,background)
		if not alive():
			return
		finish(response)
		if response.ok and response.data is Array:
			render_chat(response.data)
		elif not is_instance_valid(message_list):
			reset_results()
			chat_heading()
			note("Текстовый чат недоступен","Попробуйте обновить сообщения.")
			add_refresh()
		return
	finish(api.failure("Неизвестный раздел"))

func rank_card(place: int, title: String, detail: String, score: String, mine: bool, character_id: String = ""):
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel",ChatArt.surface("gold" if mine or place == 1 else "frame" if place <= 3 else "bubble"))
	results.add_child(panel)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	panel.add_child(row)
	var number = host.display_label(str(place),28,Color("#eac477"))
	number.custom_minimum_size.x = 50
	number.autowrap_mode = TextServer.AUTOWRAP_OFF
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(number)
	if mode == "players":
		row.add_child(Characters.view(character_id,title,56))
	var info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var name_label = host.label(title+(" • Ваш город" if mine else ""),22)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(name_label)
	var sub = host.label(detail,16,Color("#baccc1"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(sub)
	var value = host.label(host.format_number(int(score)),20,Color("#eac477"))
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value)

func add_refresh():
	if not is_instance_valid(results):
		return
	if results.get_child_count() == 0 or results.get_child(results.get_child_count()-1).name != "RefreshButton":
		var button = host.button("Обновить",refresh_page,58,20)
		button.name = "RefreshButton"
		results.add_child(button)

func join_city(id: String):
	if not begin():
		return
	var result = await api.call_rpc("city_join",{"p_city_id":id})
	if not alive():
		return
	finish(result)
	if result.ok:
		refresh_page()

func save_nickname():
	if not is_instance_valid(input) or not begin():
		return
	var result = await api.call_rpc("game_set_nickname",{"p_nickname":input.text.strip_edges()})
	if not alive():
		return
	finish(result)
	if result.ok:
		refresh_page()

func record_tap():
	if Time.get_ticks_msec()-last_tap < 250 or not begin():
		return
	last_tap = Time.get_ticks_msec()
	var result = await api.call_rpc("tycoon_record_tap")
	if not alive():
		return
	finish(result)
	if result.ok:
		status.text = "Сервер принял нажатие"
		if result.data is Array and not result.data.is_empty():
			status.text += " • Всего "+str(result.data[0].taps)

func send_message():
	if not is_instance_valid(input) or not begin():
		return
	var message = input.text.strip_edges()
	if message == "":
		finish(api.failure("Введите сообщение"))
		return
	if VisualPreview.web():
		preview_messages.push_front({"message_id":preview_messages.size()+1,"author":api.user_id,"author_name":host.nickname,"avatar_id":host.avatar_id,"body":message,"created_at":Time.get_datetime_string_from_system(true)})
		input.clear()
		busy = false
		refresh_page()
		return
	var result = await api.call_rpc("game_public_send_message",{"p_room_id":room_id,"p_body":message})
	if not alive():
		return
	finish(result)
	if result.ok:
		input.text = ""
		refresh_page()

func open_room_list():
	if busy:
		return
	mode = "chat_rooms"
	active_room = 0
	room_title = ""
	refresh_page()

func load_projects():
	var response = await api.call_rpc("city_project_list",{"p_city_id":str(membership.city_id)})
	if not alive():
		return
	finish(response)
	reset_results()
	chat_heading()
	note("Комнаты строительства","Общайтесь с участниками своего города и отдельных объектов.")
	add_button("Чат города",open_city_chat)
	if not response.ok or not response.data is Array:
		add_refresh()
		return
	project_rows = response.data
	project_filter = LineEdit.new()
	project_filter.placeholder_text = "Поиск объекта строительства"
	project_filter.custom_minimum_size.y = 58
	results.add_child(project_filter)
	project_list = VBoxContainer.new()
	results.add_child(project_list)
	project_filter.text_changed.connect(filter_projects)
	filter_projects("")

func filter_projects(query: String):
	if not is_instance_valid(project_list):
		return
	for child in project_list.get_children():
		project_list.remove_child(child)
		child.queue_free()
	for project in project_rows:
		var title = str(project.get("title","Объект"))
		if not query.is_empty() and not title.to_lower().contains(query.to_lower()):
			continue
		project_list.add_child(host.button(title,open_project_chat.bind(int(project.project_id)),58,20))

func selected_public_room() -> int:
	if active_room > 0:
		return active_room
	if host.home_chat_general:
		return HomeChat.GENERAL_ROOM
	return int(ROOM_IDS.get(str(membership.get("city_id","")),0))

func open_city_chat():
	select_public_room(false)

func select_public_room(general: bool) -> void:
	if busy or not host.text_chat_enabled:
		return
	if mode == "chat" and active_room == 0 and host.home_chat_general == general and is_instance_valid(message_list):
		return
	if is_instance_valid(input):
		public_drafts[room_id] = input.text
	host.home_chat_general = general
	active_room = 0
	room_title = ""
	mode = "chat"
	reset_results()
	chat_heading()
	refresh_page()

func open_project_chat(id: int):
	if not begin():
		return
	var response = await api.call_rpc("game_project_chat_room",{"p_project_id":id})
	if not alive():
		return
	finish(response)
	if not response.ok or not response.data is Array or response.data.is_empty():
		status.text = "Комната объекта недоступна"
		return
	active_room = int(response.data[0].room_id)
	room_title = str(response.data[0].room_title)
	mode = "chat"
	refresh_page()

func chat_button(button: Button, selected := false) -> void:
	button.set_meta("selected",selected)
	button.add_theme_constant_override("outline_size",0)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var box: StyleBoxFlat = host.profile_card_style(selected)
		box.set_content_margin_all(4)
		button.add_theme_stylebox_override(state,box)

func show_chat_rules() -> void:
	if has_node("ChatRulesLayer"):
		return
	var layer := CanvasLayer.new()
	layer.name = "ChatRulesLayer"
	layer.layer = 90
	host.chat_rules_layer = layer
	add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color("#071421aa")
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.set_meta("appearance_modal_panel",true)
	var style: StyleBoxFlat = host.profile_card_style()
	style.bg_color.a = 0.96
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel",style)
	center.add_child(panel)
	preload("res://ui/tap_reference.gd").add_live_reflection(panel,14,0.55)
	var content := HomeChat.rules_content(minf(480.0,get_viewport_rect().size.x-76.0))
	panel.add_child(content)
	var title: Label = host.label("Правила чата",28)
	content.add_child(title)
	content.move_child(title,0)
	var done: Button = host.button("Понятно",layer.queue_free,54,21)
	done.name = "ChatRulesDone"
	chat_button(done,true)
	content.add_child(done)
	done.focus_next = NodePath(".")
	done.focus_previous = NodePath(".")
	done.grab_focus()

func chat_heading():
	var banner = PanelContainer.new()
	banner.add_theme_stylebox_override("panel",host.profile_card_style())
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preload("res://ui/tap_reference.gd").add_live_reflection(banner,14,0.60)
	results.add_child(banner)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation",0)
	banner.add_child(v)
	var title: Label = host.label("Общий чат" if active_room == 0 and host.home_chat_general and mode == "chat" else "Чат города",32,Color("#fff6dc"))
	title.add_theme_color_override("font_shadow_color",Color("#020e09"))
	title.add_theme_constant_override("shadow_offset_y",2)
	v.add_child(title)
	v.add_child(host.label("Все города" if active_room == 0 and host.home_chat_general and mode == "chat" else str(membership.get("city_name","")),22))
	if mode == "chat":
		var scope := HBoxContainer.new()
		scope.add_theme_constant_override("separation",8)
		results.add_child(scope)
		for general in [false,true]:
			var selected: bool = active_room == 0 and host.home_chat_general == general
			var tab: Button = host.button("Общий чат" if general else "Чат города",select_public_room.bind(general),50,18)
			tab.name = "OnlineGlobalChat" if general else "OnlineCityChat"
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			chat_button(tab,selected)
			scope.add_child(tab)
		var rules: Button = host.button("Правила",show_chat_rules,50,17)
		rules.name = "OnlineChatRules"
		chat_button(rules)
		scope.add_child(rules)

func chat_left_label(value: String, size: int, color: Color = Color.WHITE) -> Label:
	var l: Label = host.label(value,size,color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l

func render_chat(messages: Array):
	muted_authors = read_muted_authors()
	var first = not is_instance_valid(message_list) or rendered_room != room_id or rendered_mode != mode
	if first:
		reset_results()
		rendered_room = room_id
		rendered_mode = mode
		chat_heading()
		var bar = HBoxContainer.new()
		bar.add_theme_constant_override("separation",8)
		results.add_child(bar)
		var title = room_title if room_title != "" else "Сообщения"
		var title_label = chat_left_label(title,20,Color("#eac477"))
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(title_label)
		var rooms = host.button("",open_room_list,42,18)
		rooms.custom_minimum_size.x = 52
		rooms.size_flags_horizontal = Control.SIZE_SHRINK_END
		rooms.accessibility_name = "Комнаты строительства"
		chat_button(rooms)
		ChatArt.button_icon(rooms,ChatArt.icon("rooms"),27)
		bar.add_child(rooms)
		var hidden = host.button("•••",show_muted,42,18)
		hidden.custom_minimum_size.x = 50
		hidden.size_flags_horizontal = Control.SIZE_SHRINK_END
		chat_button(hidden)
		bar.add_child(hidden)
		message_scroll = ScrollContainer.new()
		message_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		message_scroll.custom_minimum_size.y = 210
		message_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		message_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		results.add_child(message_scroll)
		message_list = VBoxContainer.new()
		message_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		message_list.add_theme_constant_override("separation",10)
		message_scroll.add_child(message_list)
		var composer = PanelContainer.new()
		composer.add_theme_stylebox_override("panel",ChatArt.surface("frame"))
		results.add_child(composer)
		var line = HBoxContainer.new()
		line.add_theme_constant_override("separation",8)
		composer.add_child(line)
		input = LineEdit.new()
		input.name = "ChatInput"
		input.text = str(public_drafts.get(room_id,""))
		input.placeholder_text = "Написать сообщение…"
		input.max_length = 1000
		input.custom_minimum_size.y = 64
		input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		input.add_theme_font_size_override("font_size",22)
		input.add_theme_stylebox_override("normal",ChatArt.surface("bubble"))
		input.add_theme_stylebox_override("focus",ChatArt.surface("dark"))
		input.text_submitted.connect(func(_value): send_message())
		line.add_child(input)
		var send = host.button("",send_message,62,24)
		chat_button(send,true)
		ChatArt.button_icon(send,ChatArt.icon("send"),38)
		send.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		send.custom_minimum_size.x = 72
		send.size_flags_horizontal = Control.SIZE_SHRINK_END
		send.name = "ChatSend"
		send.accessibility_name = "Отправить сообщение"
		line.add_child(send)
	var signature = JSON.stringify([messages,muted_authors,host.equipped_cosmetics.chat,host.equipped_cosmetics.chat_bg])
	if signature == message_signature:
		return
	message_signature = signature
	var scroll_bar = message_scroll.get_v_scroll_bar()
	var old_scroll = message_scroll.scroll_vertical
	var follow = first or scroll_bar.value >= scroll_bar.max_value-scroll_bar.page-50
	for child in message_list.get_children():
		message_list.remove_child(child)
		child.queue_free()
	var shown = 0
	var current_messages: Dictionary = {}
	var ordered = messages.duplicate()
	ordered.reverse()
	for msg in ordered:
		if str(msg.get("author","")) in muted_authors:
			continue
		var id = msg.get("message_id",JSON.stringify([msg.get("author"),msg.get("body"),msg.get("created_at")]))
		message_card(msg,not first and not rendered_messages.has(id))
		current_messages[id] = true
		shown += 1
	rendered_messages = current_messages
	if shown == 0:
		message_list.add_child(host.label("Пока нет сообщений. Начните общение!",20,Color("#a8bfb6")))
	await get_tree().process_frame
	if is_instance_valid(message_scroll):
		message_scroll.scroll_vertical = int(message_scroll.get_v_scroll_bar().max_value) if follow else old_scroll

func message_card(msg: Dictionary, animate: bool):
	var own = str(msg.get("author","")) == str(api.user_id)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	message_list.add_child(row)
	var avatar = Characters.view(str(msg.get("avatar_id","")),str(msg.get("author","")),56)
	if not avatar.texture is AtlasTexture:
		Characters.add_gold_ring(avatar)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var author_name = str(msg.get("author_name","Игрок"))
	if not own:
		row.add_child(avatar)
	var column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	var heading = HBoxContainer.new()
	column.add_child(heading)
	var sender = chat_left_label(author_name,21,Color("#eac477"))
	sender.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sender.autowrap_mode = TextServer.AUTOWRAP_OFF
	sender.clip_text = true
	sender.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.add_child(sender)
	var stamp = host.label(str(msg.get("created_at","")).replace("T"," ").left(16).right(5)+" UTC",14,Color("#a8bfb6"))
	stamp.autowrap_mode = TextServer.AUTOWRAP_OFF
	stamp.custom_minimum_size.x = 94
	stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(stamp)
	if not own:
		var menu = host.button("•••",func(): show_message_actions(msg),28,16)
		menu.size_flags_horizontal = Control.SIZE_SHRINK_END
		menu.custom_minimum_size.x = 42
		chat_button(menu)
		heading.add_child(menu)
	var bubble = PanelContainer.new()
	bubble.add_theme_stylebox_override("panel",ChatArt.surface("own" if own else "bubble"))
	column.add_child(bubble)
	ChatStyles.apply_background(bubble,host.equipped_cosmetics.chat_bg)
	var content = chat_left_label(str(msg.get("body","")),21)
	bubble.add_child(content)
	if own:
		ChatStyles.apply(bubble,content,host.equipped_cosmetics.chat,animate and host.effects_enabled)
		row.add_child(avatar)

func show_message_actions(msg: Dictionary):
	if busy:
		return
	var menu = PopupMenu.new()
	add_child(menu)
	menu.add_item("Скрыть участника",0)
	menu.id_pressed.connect(func(id):
		if id == 0:
			mute_author(str(msg.author))
	)
	menu.popup_hide.connect(menu.queue_free)
	menu.popup_centered()

func save_mutes():
	var f = FileAccess.open("user://chat_mutes.json",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(muted_authors))
		f.flush()
		f.close()

func read_muted_authors() -> Array:
	if not FileAccess.file_exists("user://chat_mutes.json"):
		return []
	var f = FileAccess.open("user://chat_mutes.json",FileAccess.READ)
	if f == null:
		return []
	var stored: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not stored is Array:
		return []
	var result: Array = []
	for author in stored:
		if author is String and not author.is_empty() and author not in result:
			result.append(author)
	return result

func mute_author(author: String):
	if busy:
		return
	muted_authors = read_muted_authors()
	if author not in muted_authors:
		muted_authors.append(author)
		save_mutes()
	refresh_page()

func show_muted():
	if busy:
		return
	muted_authors = read_muted_authors()
	mode = "muted"
	reset_results()
	note("Скрытые участники","Сообщения этих участников скрываются только на вашем устройстве.")
	for author in muted_authors.duplicate():
		add_button("Показать снова • "+str(author).left(8),unmute_author.bind(str(author)))

func unmute_author(author: String):
	muted_authors.erase(author)
	save_mutes()
	show_muted()

func return_to_chat():
	mode = "chat"
	refresh_page()

func owner_page():
	var rights = await api.call_rpc("game_is_owner")
	if not alive():
		return
	if not rights.ok or rights.data != true:
		finish(api.failure("Нет подтверждённых прав владельца"))
		reset_results()
		note("Доступ закрыт","Права проверяются на сервере.")
		return
	match mode:
		"admin":
			var response = await api.call_rpc("game_owner_dashboard")
			if not alive():
				return
			finish(response)
			reset_results()
			if response.ok and response.data is Dictionary:
				for item in [["users","Аккаунты"],["members","Участники"],["pending_complaints","Жалобы"],["pending_appeals","Апелляции"],["active_bans","Блокировки"]]:
					note(item[1],str(response.data.get(item[0],0)))
			add_button("Жалобы на сообщения",open_admin.bind("admin_reports"))
			add_button("Управление комнатами",open_admin.bind("admin_rooms"))
		"admin_reports":
			var response = await api.call_rpc("game_owner_chat_reports")
			if not alive():
				return
			finish(response)
			reset_results()
			note("Жалобы на сообщения","Рассмотрение только владельцем. Решения фиксируются на сервере.")
			if response.ok and response.data is Array:
				if response.data.is_empty():
					note("Нет новых жалоб","Очередь пуста")
				for report in response.data:
					note("Жалоба №"+str(report.report_id),str(report.reason)+"\nСообщение: "+str(report.body))
					add_button("Рассмотреть №"+str(report.report_id),review_report.bind(report))
		"admin_rooms":
			var response = await api.call_rpc("game_owner_rooms")
			if not alive():
				return
			finish(response)
			reset_results()
			note("Управление комнатами","Поиск по названию города или объекта")
			if response.ok and response.data is Array:
				admin_rows = response.data
				var search = LineEdit.new()
				search.placeholder_text = "Поиск комнаты"
				search.custom_minimum_size.y = 58
				results.add_child(search)
				admin_list = VBoxContainer.new()
				results.add_child(admin_list)
				search.text_changed.connect(filter_admin_rooms)
				filter_admin_rooms("")
	add_refresh()

func open_admin(screen: String):
	if busy:
		return
	mode = screen
	refresh_page()

func filter_admin_rooms(query: String):
	if not is_instance_valid(admin_list):
		return
	for child in admin_list.get_children():
		admin_list.remove_child(child)
		child.queue_free()
	var shown = 0
	for room in admin_rows:
		var title = str(room.city_name)+" • "+str(room.title)
		if not query.is_empty() and not title.to_lower().contains(query.to_lower()):
			continue
		if shown >= 50:
			break
		shown += 1
		var text = title+" • "+("Открыта" if room.enabled else "Закрыта")
		admin_list.add_child(host.button(text,review_room.bind(room),70,18))
	admin_list.add_child(host.label("Показано до 50 результатов. Уточните поиск.",17))

func reason_field():
	admin_reason = LineEdit.new()
	admin_reason.placeholder_text = "Причина решения (от 10 символов)"
	admin_reason.max_length = 1000
	admin_reason.custom_minimum_size.y = 60
	results.add_child(admin_reason)

func review_report(report: Dictionary):
	if busy:
		return
	mode = "admin_decision"
	reset_results()
	note("Жалоба №"+str(report.report_id),str(report.reason)+"\n"+str(report.body))
	reason_field()
	add_button("Скрыть сообщение",submit_review.bind(int(report.report_id),true))
	add_button("Отклонить жалобу",submit_review.bind(int(report.report_id),false))
	add_button("Отмена",open_admin.bind("admin_reports"))

func submit_review(id: int, hide: bool):
	if not is_instance_valid(admin_reason) or not begin():
		return
	var reason = admin_reason.text.strip_edges()
	if reason.length() < 10:
		finish(api.failure("Укажите причину решения"))
		return
	var response = await api.call_rpc("game_owner_review_chat_report",{"p_report_id":id,"p_hide":hide,"p_reason":reason})
	if not alive():
		return
	finish(response)
	if response.ok:
		open_admin("admin_reports")

func review_room(room: Dictionary):
	if busy:
		return
	mode = "admin_decision"
	reset_results()
	note(str(room.title),"Тип: "+str(room.kind)+" • Сообщений: "+str(room.message_count))
	reason_field()
	var action = "disable_room" if room.enabled else "enable_room"
	add_button("Закрыть комнату" if room.enabled else "Открыть комнату",submit_room_action.bind(int(room.room_id),action))
	add_button("Отмена",open_admin.bind("admin_rooms"))

func submit_room_action(id: int, action: String):
	if not is_instance_valid(admin_reason) or not begin():
		return
	var reason = admin_reason.text.strip_edges()
	if reason.length() < 10:
		finish(api.failure("Укажите причину решения"))
		return
	var response = await api.call_rpc("game_owner_room_action",{"p_action":action,"p_room_id":id,"p_subject":"","p_reason":reason})
	if not alive():
		return
	finish(response)
	if response.ok:
		open_admin("admin_rooms")

