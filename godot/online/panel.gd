extends VBoxContainer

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
	results.add_theme_constant_override("separation",10)
	add_child(results)
	timer = Timer.new()
	timer.wait_time = 12 if screen == "chat" or screen == "chat_rooms" else 30
	timer.timeout.connect(auto_refresh)
	add_child(timer)
	timer.start()
	refresh_page()

func add_button(title: String, action: Callable):
	results.add_child(host.button(title,action,62,21))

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
	status.text = "Соединение с сервером…"
	return true

func finish(response: Dictionary):
	if not alive():
		return
	busy = false
	status.text = "● Онлайн" if response.ok else str(response.get("error","Ошибка"))
	status.add_theme_color_override("font_color",Color("#7bdca1") if response.ok else Color("#ffb9a2"))

func auto_refresh():
	if mode == "cities" or mode == "chat":
		if mode == "chat" and (voice_pending and not voice_joined):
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
				note("%d. %s" % [rank,row.city_name],"Этап %s • Вклад %s • Игроков %s" % [str(row.city_level),str(row.total_contribution),str(row.member_count)])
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
		finish(progress)
		reset_results()
		note("Выберите серверный город","Выбор постоянный. Локальный город не меняется.")
		var cities = await api.call_rpc("city_leaderboard",{},false)
		if not alive():
			return
		if cities.ok and cities.data is Array:
			for row in cities.data:
				add_button(str(row.city_name),join_city.bind(str(row.city_id)))
		else:
			status.text = str(cities.get("error","Ошибка"))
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
		input = LineEdit.new()
		input.placeholder_text = "Имя на сервере"
		input.max_length = 30
		input.custom_minimum_size.y = 58
		results.add_child(input)
		add_button("Сохранить имя",save_nickname)
		add_button("Серверная тапалка",host.online_page.bind("tap"))
		add_button("Текстовые комнаты",host.online_page.bind("chat_rooms"))
		add_button("Голосовая комната",host.online_page.bind("voice"))
		add_button("Мэр города",host.online_page.bind("mayor"))
		add_button("Рейтинг игроков",host.online_page.bind("players"))
		add_button("Администрирование",host.online_page.bind("admin"))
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
	if mode == "voice":
		finish(progress)
		reset_results()
		voice_screen()
		return
	if mode == "chat":
		room_id = active_room if active_room > 0 else int(ROOM_IDS.get(str(membership.city_id),0))
		if room_id == 0:
			finish(api.failure("Чат не найден"))
			return
		var response = await api.call_rpc("game_chat_messages",{"p_room_id":room_id,"p_limit":30})
		if not alive():
			return
		finish(response)
		if response.ok and response.data is Array:
			render_chat(response.data)
		elif not is_instance_valid(message_list):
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
	if mode == "players":
		var response = await api.call_rpc("tycoon_tap_ranking",{"p_limit":50})
		if not alive():
			return
		finish(response)
		reset_results()
		note("Рейтинг нажатий","Существующий сервер включает только подтверждённые аккаунты.")
		if response.ok and response.data is Array:
			for row in response.data:
				note("%s. %s" % [str(row.rank),str(row.nickname)],"Нажатий: "+str(row.taps))
		add_refresh()
		return
	finish(api.failure("Неизвестный раздел"))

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
	var city_view = host.texture_view("res://city.jpg",Vector2(0,115))
	city_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	results.add_child(city_view)
	var banner = PanelContainer.new()
	banner.add_theme_stylebox_override("panel",host.ornate_style())
	results.add_child(banner)
	var v = VBoxContainer.new()
	banner.add_child(v)
	v.add_child(host.label("ЧАТ ГОРОДА",32,Color("#eac477")))
	v.add_child(host.label(str(membership.get("city_name","")),22))

func chat_tabs(voice_selected: bool):
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation",8)
	results.add_child(tabs)
	var text_button = host.icon_button("Текстовый чат","chat",open_city_chat,76,19)
	var voice_button = host.icon_button("Голосовой чат","mic",open_voice_page,76,19)
	for tab in [text_button,voice_button]:
		tab.clip_text = true
		tabs.add_child(tab)
	var active = voice_button if voice_selected else text_button
	active.add_theme_stylebox_override("normal",host.style(Color("#216747"),18,2))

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
	var first = not is_instance_valid(message_list) or rendered_room != room_id
	if first:
		reset_results()
		rendered_room = room_id
		chat_heading()
		chat_tabs(false)
		voice_card(false)
		var bar = HBoxContainer.new()
		bar.add_theme_constant_override("separation",8)
		results.add_child(bar)
		bar.add_child(host.button("Комнаты",open_room_list,48,18))
		bar.add_child(host.button("Скрытые участники",show_muted,48,16))
		var title = room_title if room_title != "" else "Общий чат"
		results.add_child(chat_left_label(title,23,Color("#eac477")))
		message_scroll = ScrollContainer.new()
		message_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		message_scroll.custom_minimum_size.y = clampf(get_viewport_rect().size.y*0.32,300.0,520.0)
		message_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		results.add_child(message_scroll)
		message_list = VBoxContainer.new()
		message_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		message_list.add_theme_constant_override("separation",10)
		message_scroll.add_child(message_list)
		var composer = PanelContainer.new()
		composer.add_theme_stylebox_override("panel",host.style(Color("#091f20"),18,2))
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
		input.add_theme_stylebox_override("normal",host.style(Color("#102e2a"),14,1))
		input.text_submitted.connect(func(_value): send_message())
		line.add_child(input)
		var send = host.button("➤",send_message,64,32)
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
	var avatar = PanelContainer.new()
	avatar.custom_minimum_size = Vector2(56,56)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	avatar.add_theme_stylebox_override("panel",host.style(Color("#16433a"),30,2))
	var author_name = str(msg.get("author_name","Игрок"))
	avatar.add_child(host.label(author_name.left(1).to_upper(),25,Color("#eac477")))
	if not own:
		row.add_child(avatar)
	var column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	var heading = HBoxContainer.new()
	column.add_child(heading)
	var sender = chat_left_label(author_name,21,Color("#eac477"))
	sender.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(sender)
	var stamp = host.label(str(msg.get("created_at","")).replace("T"," ").left(16).right(5)+" UTC",14,Color("#a8bfb6"))
	heading.add_child(stamp)
	var bubble = PanelContainer.new()
	bubble.add_theme_stylebox_override("panel",host.style(Color("#1a4c38") if own else Color("#102e2a"),16,1))
	column.add_child(bubble)
	bubble.add_child(chat_left_label(str(msg.get("body","")),22))
	if own:
		row.add_child(avatar)
	else:
		var actions = HBoxContainer.new()
		column.add_child(actions)
		var menu = host.button("•••",func(): show_message_actions(msg),34,18)
		menu.size_flags_horizontal = Control.SIZE_SHRINK_END
		menu.custom_minimum_size.x = 60
		actions.add_child(menu)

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
	shell.add_theme_stylebox_override("panel",host.style(Color("#0c2e28"),20,2))
	results.add_child(shell)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation",8)
	shell.add_child(v)
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation",12)
	v.add_child(top)
	top.add_child(host.texture_view("res://ui/icons/mic.svg",Vector2(54,54)))
	var names = VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	names.add_child(chat_left_label("Голосовая комната",23,Color("#eac477")))
	voice_status = chat_left_label("Не подключён",18,Color("#a8bfb6"))
	names.add_child(voice_status)
	voice_count_label = host.label("0",23,Color("#eac477"))
	voice_count_label.tooltip_text = "Участники в комнате после подключения"
	top.add_child(voice_count_label)
	if not Engine.has_singleton("CityVoice"):
		v.add_child(host.label("Голос недоступен в текущей сборке.",18))
		return
	voice_bridge = Engine.get_singleton("CityVoice")
	var controls = HBoxContainer.new()
	controls.add_theme_constant_override("separation",8)
	v.add_child(controls)
	voice_join_button = host.button("Войти",join_voice,58,21)
	voice_join_button.add_theme_stylebox_override("normal",host.style(Color("#216747"),15,2))
	controls.add_child(voice_join_button)
	voice_mic_button = host.button("Микрофон",toggle_voice_mic,58,18)
	voice_mic_button.disabled = true
	controls.add_child(voice_mic_button)
	voice_leave_button = host.button("Выйти",leave_voice,58,20)
	voice_leave_button.add_theme_stylebox_override("normal",host.style(Color("#452d29"),15,1))
	voice_leave_button.disabled = true
	controls.add_child(voice_leave_button)
	voice_permission_label = host.label("Микрофон выключен при входе.",17,Color("#b9c9c0"))
	v.add_child(voice_permission_label)
	voice_permission_button = host.button("Разрешить микрофон",request_voice_permission,48,17)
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
		voice_mic_button.text = "Выкл. микр." if voice_mic else "Вкл. микр."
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
