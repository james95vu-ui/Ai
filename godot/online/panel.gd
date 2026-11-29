extends VBoxContainer

const ChatArt = preload("res://ui/chat_art.gd")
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
var report_input: LineEdit
var project_filter: LineEdit
var project_rows: Array = []
var project_list: VBoxContainer
var admin_rows: Array = []
var admin_list: VBoxContainer
var admin_reason: LineEdit
var voice_bridge: Object
var voice_joined = false
var voice_pending = false
var voice_token_pending = false
var voice_generation = 0
var voice_mic = false
var voice_permission_asked = false
var voice_permission_label: Label
var voice_status: Label
var voice_mic_button: Button
var voice_join_button: Button
var voice_leave_button: Button
var voice_count_label: Label
var voice_permission_button: Button
var message_list: VBoxContainer
var message_scroll: ScrollContainer
var rendered_room = -1
var rendered_mode = ""
var message_signature = ""

func configure(client: Node, owner: Control, screen: String):
	api = client
	host = owner
	mode = screen
	if FileAccess.file_exists("user://chat_mutes.json"):
		var f = FileAccess.open("user://chat_mutes.json",FileAccess.READ)
		if f:
			var stored = JSON.parse_string(f.get_as_text())
			if stored is Array:
				muted_authors = stored
	add_theme_constant_override("separation",10)
	status = host.label("Подключение…",18)
	add_child(status)
	results = VBoxContainer.new()
	results.add_theme_constant_override("separation",7)
	if screen in ["chat","voice","chat_rooms"]:
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(results)
	timer = Timer.new()
	timer.wait_time = 12 if screen in ["chat","voice","chat_rooms"] else 30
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
	voice_status = null
	voice_mic_button = null
	voice_join_button = null
	voice_leave_button = null
	voice_count_label = null
	voice_permission_button = null
	voice_permission_label = null
	for child in results.get_children():
		results.remove_child(child)
		child.queue_free()

func alive() -> bool:
	return is_inside_tree() and not is_queued_for_deletion()

func begin() -> bool:
	if busy or not alive():
		return false
	busy = true
	if not (mode in ["cities","players","chat","voice"] and results.get_child_count() > 0):
		status.text = "Соединение с сервером…"
	return true

func finish(response: Dictionary):
	if not alive():
		return
	busy = false
	status.text = "● Онлайн" if response.ok else str(response.get("error","Ошибка"))
	status.add_theme_color_override("font_color",Color("#7bdca1") if response.ok else Color("#ffb9a2"))

func auto_refresh():
	if mode in ["cities","players","chat","voice"]:
		if mode in ["chat","voice"] and (voice_pending and not voice_joined):
			return
		refresh_page()

func refresh_page():
	if not begin():
		return
	if mode == "cities":
		var response = await api.call_rpc("city_leaderboard",{},false)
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
				rank_card(rank,str(row.city_name),"Этап %s • Игроков %s" % [str(row.city_level),str(row.member_count)],str(row.total_contribution),mine)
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
			add_refresh()
		return
	var session = await api.ensure_session()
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
		var response = await api.call_rpc("game_tap_ranking_v2",{"p_limit":50})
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
	var progress = await api.call_rpc("city_my_progress")
	if not alive():
		return
	if not progress.ok:
		finish(progress)
		return
	membership = {}
	if progress.data is Array and not progress.data.is_empty():
		membership = progress.data[0]
	if membership.is_empty():
		leave_voice()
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
		leave_voice()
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
		add_button("Открыть профиль",host.profile_page)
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
	if mode in ["chat","voice"]:
		room_id = active_room if active_room > 0 else int(ROOM_IDS.get(str(membership.city_id),0))
		if room_id == 0:
			finish(api.failure("Чат не найден"))
			return
		var response = await api.call_rpc("game_chat_messages_v2",{"p_room_id":room_id,"p_limit":30})
		if not alive():
			return
		finish(response)
		if response.ok and response.data is Array:
			render_chat(response.data)
		elif not is_instance_valid(message_list):
			reset_results()
			chat_heading()
			chat_tabs(mode == "voice")
			voice_card(false)
			note("Текстовый чат недоступен","Попробуйте обновить сообщения. Голосовая комната подключается отдельно.")
			add_refresh()
		return
	if mode == "mayor":
		var response = await api.call_rpc("city_mayor_overview",{"p_city_id":str(membership.city_id)})
		if not alive():
			return
		finish(response)
		reset_results()
		if response.ok and response.data is Array and not response.data.is_empty():
			var term: Dictionary = response.data[0]
			note("Срок полномочий","До "+str(term.term_ends_at)+" • Заместителей "+str(term.deputies))
			note("Вклад за прошлую неделю",str(term.points_last_week))
		elif response.ok:
			note("Мэр пока не назначен","Сервер не вернул действующего мэра.")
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
	leave_voice()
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
	chat_tabs(false)
	note("Комнаты строительства","Общайтесь с участниками своего города и отдельных объектов.")
	add_button("Общий чат города",open_city_chat)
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

func open_city_chat():
	if busy:
		return
	active_room = 0
	room_title = ""
	mode = "chat"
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

func chat_heading():
	var city_view = TextureRect.new()
	city_view.texture = ChatArt.panorama()
	city_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	city_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	city_view.custom_minimum_size.y = 105
	city_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	city_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	results.add_child(city_view)
	var banner = PanelContainer.new()
	banner.add_theme_stylebox_override("panel",host.ornate_style())
	results.add_child(banner)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation",0)
	banner.add_child(v)
	var title: Label = host.display_label("Чат города",32,Color("#f4d184"))
	title.add_theme_color_override("font_shadow_color",Color("#020e09"))
	title.add_theme_constant_override("shadow_offset_y",2)
	v.add_child(title)
	v.add_child(host.label(str(membership.get("city_name","")),22))

func chat_tabs(voice_selected: bool):
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation",6)
	results.add_child(tabs)
	var text_button = host.button("Текстовый чат",open_city_chat,62,20)
	var voice_button = host.button("Голосовой чат",open_voice_page,62,20)
	ChatArt.decorate(text_button,"dark" if voice_selected else "gold")
	ChatArt.decorate(voice_button,"gold" if voice_selected else "dark")
	ChatArt.button_icon(text_button,load("res://ui/icons/chat.svg"),28)
	ChatArt.button_icon(voice_button,load("res://ui/icons/mic.svg"),28)
	for tab in [text_button,voice_button]:
		tab.clip_text = true
		tabs.add_child(tab)

func open_voice_page():
	if busy:
		return
	mode = "voice"
	refresh_page()

func chat_left_label(value: String, size: int, color: Color = Color.WHITE) -> Label:
	var l: Label = host.label(value,size,color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l

func render_chat(messages: Array):
	var first = not is_instance_valid(message_list) or rendered_room != room_id or rendered_mode != mode
	if first:
		reset_results()
		rendered_room = room_id
		rendered_mode = mode
		chat_heading()
		chat_tabs(mode == "voice")
		voice_card(false)
		var bar = HBoxContainer.new()
		bar.add_theme_constant_override("separation",8)
		results.add_child(bar)
		var title = room_title if room_title != "" else "Общий чат"
		var title_label = chat_left_label(title,20,Color("#eac477"))
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(title_label)
		var rooms = host.button("",open_room_list,42,18)
		rooms.custom_minimum_size.x = 52
		rooms.size_flags_horizontal = Control.SIZE_SHRINK_END
		rooms.tooltip_text = "Комнаты строительства"
		ChatArt.decorate(rooms)
		ChatArt.button_icon(rooms,ChatArt.icon("rooms"),27)
		bar.add_child(rooms)
		var hidden = host.button("•••",show_muted,42,18)
		hidden.custom_minimum_size.x = 50
		hidden.size_flags_horizontal = Control.SIZE_SHRINK_END
		ChatArt.decorate(hidden)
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
		ChatArt.decorate(send,"gold")
		ChatArt.button_icon(send,ChatArt.icon("send"),38)
		send.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		send.custom_minimum_size.x = 72
		send.size_flags_horizontal = Control.SIZE_SHRINK_END
		send.tooltip_text = "Отправить сообщение"
		line.add_child(send)
	var signature = JSON.stringify([messages,muted_authors])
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
	var ordered = messages.duplicate()
	ordered.reverse()
	for msg in ordered:
		if str(msg.get("author","")) in muted_authors:
			continue
		message_card(msg)
		shown += 1
	if shown == 0:
		message_list.add_child(host.label("Пока нет сообщений. Начните общение!",20,Color("#a8bfb6")))
	await get_tree().process_frame
	if is_instance_valid(message_scroll):
		message_scroll.scroll_vertical = int(message_scroll.get_v_scroll_bar().max_value) if follow else old_scroll

func message_card(msg: Dictionary):
	var own = str(msg.get("author","")) == str(api.user_id)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	message_list.add_child(row)
	var avatar = Characters.view(str(msg.get("avatar_id","")),str(msg.get("author","")),56)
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
		ChatArt.decorate(menu)
		heading.add_child(menu)
	var bubble = PanelContainer.new()
	bubble.add_theme_stylebox_override("panel",ChatArt.surface("own" if own else "bubble"))
	column.add_child(bubble)
	var content = chat_left_label(str(msg.get("body","")),21)
	bubble.add_child(content)
	if own:
		row.add_child(avatar)

func show_message_actions(msg: Dictionary):
	if busy:
		return
	var menu = PopupMenu.new()
	add_child(menu)
	menu.add_item("Скрыть участника",0)
	menu.add_item("Пожаловаться",1)
	menu.id_pressed.connect(func(id):
		if id == 0:
			mute_author(str(msg.author))
		elif id == 1:
			open_report(int(msg.message_id))
	)
	menu.popup_hide.connect(menu.queue_free)
	menu.popup_centered()

func save_mutes():
	var f = FileAccess.open("user://chat_mutes.json",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(muted_authors))

func mute_author(author: String):
	if busy:
		return
	if author not in muted_authors:
		muted_authors.append(author)
		save_mutes()
	refresh_page()

func show_muted():
	if busy:
		return
	leave_voice()
	mode = "muted"
	reset_results()
	note("Скрытые участники","Сообщения этих участников скрываются только на вашем устройстве.")
	for author in muted_authors.duplicate():
		add_button("Показать снова • "+str(author).left(8),unmute_author.bind(str(author)))
	add_button("Назад в чат",return_to_chat)

func unmute_author(author: String):
	muted_authors.erase(author)
	save_mutes()
	show_muted()

func return_to_chat():
	mode = "chat"
	refresh_page()

func open_report(id: int):
	if busy:
		return
	leave_voice()
	mode = "report"
	reset_results()
	note("Жалоба на сообщение","Укажите причину от 15 до 1000 символов. Жалоба поступит модераторам.")
	report_input = LineEdit.new()
	report_input.max_length = 1000
	report_input.placeholder_text = "Причина жалобы"
	report_input.custom_minimum_size.y = 60
	results.add_child(report_input)
	add_button("Отправить жалобу",submit_report.bind(id))
	add_button("Отмена",return_to_chat)

func submit_report(id: int):
	if not is_instance_valid(report_input) or not begin():
		return
	var reason = report_input.text.strip_edges()
	if reason.length() < 15:
		finish(api.failure("Укажите причину подробнее"))
		return
	var response = await api.call_rpc("game_report_public_message",{"p_message_id":id,"p_reason":reason})
	if not alive():
		return
	finish(response)
	if response.ok:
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
				for item in [["users","Аккаунты"],["members","Участники"],["pending_complaints","Жалобы"],["pending_appeals","Апелляции"],["active_bans","Блокировки"],["mayors","Мэры"]]:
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
			add_button("Назад",open_admin.bind("admin"))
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
			add_button("Назад",open_admin.bind("admin"))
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

func voice_screen():
	chat_heading()
	chat_tabs(true)
	voice_card(true)
	add_button("Комнаты строительства",open_room_list)

func voice_card(expanded: bool):
	var shell = PanelContainer.new()
	shell.add_theme_stylebox_override("panel",ChatArt.surface("frame"))
	results.add_child(shell)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation",8)
	shell.add_child(v)
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation",12)
	v.add_child(top)
	var city_badge = PanelContainer.new()
	city_badge.custom_minimum_size = Vector2(96,82)
	city_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	city_badge.add_theme_stylebox_override("panel",ChatArt.surface("frame"))
	top.add_child(city_badge)
	var emblem = TextureRect.new()
	var atlas = AtlasTexture.new()
	atlas.atlas = ChatArt.panorama()
	atlas.region = Rect2(162,0,65,47)
	emblem.texture = atlas
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	emblem.custom_minimum_size = Vector2(76,60)
	city_badge.add_child(emblem)
	var names = VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	names.add_child(chat_left_label("Голосовой чат "+str(membership.get("city_name","")),23,Color("#f0ce7d")))
	voice_status = chat_left_label("Не подключён",18,Color("#a8bfb6"))
	names.add_child(voice_status)
	var count_box = PanelContainer.new()
	count_box.add_theme_stylebox_override("panel",ChatArt.surface("dark"))
	count_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	count_box.size_flags_horizontal = Control.SIZE_SHRINK_END
	count_box.custom_minimum_size.x = 100
	top.add_child(count_box)
	var count_row = HBoxContainer.new()
	count_box.add_child(count_row)
	var count_icon = TextureRect.new()
	count_icon.texture = ChatArt.icon("people")
	count_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	count_icon.custom_minimum_size = Vector2(24,24)
	count_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	count_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count_row.add_child(count_icon)
	voice_count_label = host.label("—",18,Color("#eac477"))
	voice_count_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	voice_count_label.custom_minimum_size.x = 50
	voice_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	voice_count_label.tooltip_text = "Участники в комнате после подключения"
	count_row.add_child(voice_count_label)
	if not Engine.has_singleton("CityVoice"):
		v.add_child(host.label("Голос недоступен в текущей сборке.",18))
		return
	voice_bridge = Engine.get_singleton("CityVoice")
	var controls = HBoxContainer.new()
	controls.add_theme_constant_override("separation",8)
	v.add_child(controls)
	voice_join_button = host.button("Войти",join_voice,58,21)
	ChatArt.decorate(voice_join_button,"gold")
	ChatArt.button_icon(voice_join_button,ChatArt.icon("headphones"),27)
	controls.add_child(voice_join_button)
	voice_mic_button = host.button("Микрофон",toggle_voice_mic,58,18)
	voice_mic_button.disabled = true
	ChatArt.decorate(voice_mic_button)
	ChatArt.button_icon(voice_mic_button,load("res://ui/icons/mic.svg"),26)
	controls.add_child(voice_mic_button)
	voice_leave_button = host.button("Выйти",leave_voice,58,20)
	ChatArt.decorate(voice_leave_button,"red")
	ChatArt.button_icon(voice_leave_button,ChatArt.icon("leave"),27)
	voice_leave_button.disabled = true
	controls.add_child(voice_leave_button)
	voice_permission_label = host.label("Микрофон выключен при входе.",17,Color("#b9c9c0"))
	v.add_child(voice_permission_label)
	voice_permission_button = host.button("Разрешить микрофон",request_voice_permission,44,17)
	ChatArt.decorate(voice_permission_button)
	v.add_child(voice_permission_button)
	if expanded:
		v.add_child(host.label("Общайтесь с жителями в реальном времени. Для прослушивания доступ к микрофону не требуется.",20))
	_update_voice_controls()

func request_voice_permission():
	if is_instance_valid(voice_bridge):
		voice_permission_asked = true
		voice_bridge.requestMicPermission()

func join_voice():
	if voice_joined or voice_pending or busy or not is_instance_valid(voice_bridge):
		return
	if not voice_permission_asked and not bool(voice_bridge.hasMicPermission()):
		request_voice_permission()
		status.text = "После выбора разрешения нажмите «Войти» ещё раз."
		return
	if not begin():
		return
	voice_pending = true
	voice_token_pending = true
	voice_generation += 1
	var generation = voice_generation
	var voice_room_id = int(ROOM_IDS.get(str(membership.city_id),0)) + 10
	if voice_room_id <= 10:
		voice_pending = false
		voice_token_pending = false
		finish(api.failure("Голосовая комната города не найдена"))
		return
	var response = await api.voice_token(voice_room_id)
	if not alive():
		return
	voice_token_pending = false
	if generation != voice_generation:
		busy = false
		return
	finish(response)
	if not response.ok or not response.data is Dictionary:
		voice_pending = false
		return
	var url = str(response.data.get("url",""))
	var token = str(response.data.get("token",""))
	if not url.begins_with("wss://") or token.is_empty():
		voice_pending = false
		finish(api.failure("Неверные параметры голосового сервера"))
		return
	voice_bridge.joinRoom(url,token)

func _process(_delta):
	if mode in ["voice","chat"]:
		_update_voice_controls()

func _update_voice_controls():
	if not is_instance_valid(voice_bridge) or not is_instance_valid(voice_status):
		return
	var state = str(voice_bridge.getVoiceState())
	voice_pending = voice_token_pending or state == "connecting"
	voice_joined = state == "connected"
	voice_mic = voice_joined and bool(voice_bridge.isMicEnabled())
	voice_status.text = "● Подключено" if voice_joined else ("Подключение…" if voice_pending else ("Ошибка подключения" if state == "error" else "○ Не подключён"))
	voice_status.add_theme_color_override("font_color",Color("#7bdca1") if voice_joined else Color("#a8bfb6"))
	if is_instance_valid(voice_count_label):
		voice_count_label.text = str(voice_bridge.getParticipantCount())+" чел." if voice_joined else "—"
	if is_instance_valid(voice_permission_label):
		var allowed = bool(voice_bridge.hasMicPermission())
		voice_permission_label.text = ("Микрофон включён" if voice_mic else "Микрофон выключен") if allowed else "Разрешите микрофон для разговора."
		if is_instance_valid(voice_permission_button):
			voice_permission_button.visible = not allowed
	if is_instance_valid(voice_join_button):
		voice_join_button.disabled = voice_joined or voice_pending or busy
	if is_instance_valid(voice_leave_button):
		voice_leave_button.disabled = not voice_joined and not voice_pending
	if is_instance_valid(voice_mic_button):
		voice_mic_button.disabled = not voice_joined
		voice_mic_button.text = "Выкл." if voice_mic else "Микрофон"
		voice_mic_button.add_theme_color_override("font_color",Color("#7bdca1") if voice_mic else Color("#eac477"))

func toggle_voice_mic():
	if voice_joined and is_instance_valid(voice_bridge):
		voice_bridge.setMicEnabled(not voice_mic)

func leave_voice():
	voice_generation += 1
	voice_token_pending = false
	if is_instance_valid(voice_bridge):
		voice_bridge.leaveRoom()
	voice_joined = false
	voice_pending = false
	voice_mic = false

func _exit_tree():
	leave_voice()

func _notification(what):
	if what == NOTIFICATION_APPLICATION_PAUSED:
		leave_voice()
