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
var email_field: LineEdit
var code_field: LineEdit
var last_tap = 0
var timer: Timer

func configure(client: Node, owner: Control, screen: String):
	api = client
	host = owner
	mode = screen
	status = host.label("Серверный режим • тестирование",20)
	add_child(status)
	results = VBoxContainer.new()
	add_child(results)
	timer = Timer.new()
	timer.wait_time = 30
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
	status.text = "Связь с сервером установлена" if response.ok else str(response.get("error","Ошибка"))

func auto_refresh():
	if mode == "cities" or mode == "chat":
		refresh_page()

func refresh_page():
	if not begin():
		return
	if mode == "cities":
		var response = await api.rpc("city_leaderboard",{},false)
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
		finish({"ok":true})
		reset_results()
		note("Отдельный онлайн-профиль","Локальные монеты и здания не переносятся на сервер. Гостевой аккаунт хранится на этом устройстве.")
		add_button("Войти / продолжить как гость",connect_guest)
		email_field = LineEdit.new()
		email_field.placeholder_text = "Email существующего аккаунта"
		email_field.custom_minimum_size.y = 58
		results.add_child(email_field)
		add_button("Отправить код",request_code)
		code_field = LineEdit.new()
		code_field.placeholder_text = "Код из письма"
		code_field.max_length = 8
		code_field.custom_minimum_size.y = 58
		results.add_child(code_field)
		add_button("Подтвердить код",confirm_code)
		return
	var session = await api.ensure_session()
	if not alive():
		return
	if not session.ok:
		finish(session)
		reset_results()
		add_button("Подключить аккаунт",host.online_page.bind("connect"))
		return
	var progress = await api.rpc("city_my_progress")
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
		var cities = await api.rpc("city_leaderboard",{},false)
		if not alive():
			return
		if cities.ok and cities.data is Array:
			for row in cities.data:
				add_button(str(row.city_name),join_city.bind(str(row.city_id)))
		else:
			status.text = str(cities.get("error","Ошибка"))
		return
	if mode == "account":
		var profile = await api.rpc("game_my_nickname")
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
		add_button("Сохранить имя",set_name)
		add_button("Серверная тапалка",host.online_page.bind("tap"))
		add_button("Чат города",host.online_page.bind("chat"))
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
	if mode == "chat":
		room_id = int(ROOM_IDS.get(str(membership.city_id),0))
		if room_id == 0:
			finish(api.failure("Чат не найден"))
			return
		var response = await api.rpc("game_chat_messages",{"p_room_id":room_id,"p_limit":30})
		if not alive():
			return
		finish(response)
		if response.ok and response.data is Array:
			var draft = input.text if is_instance_valid(input) else ""
			reset_results()
			note("Чат "+str(membership.city_name),"Сообщения доступны участникам города и уполномоченным модераторам.")
			var messages: Array = response.data.duplicate()
			messages.reverse()
			for msg in messages:
				note(str(msg.author_name),str(msg.body))
			input = LineEdit.new()
			input.placeholder_text = "Сообщение"
			input.max_length = 1000
			input.text = draft
			input.custom_minimum_size.y = 58
			results.add_child(input)
			add_button("Отправить",send_message)
		add_refresh()
		return
	if mode == "mayor":
		var response = await api.rpc("city_mayor_overview",{"p_city_id":str(membership.city_id)})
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
		var response = await api.rpc("tycoon_tap_ranking",{"p_limit":50})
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
	if mode == "admin":
		var rights = await api.rpc("game_is_owner")
		if not alive():
			return
		if not rights.ok or rights.data != true:
			finish(api.failure("Нет подтверждённых прав владельца"))
			reset_results()
			note("Доступ закрыт","Права проверяются на сервере. Гостевой аккаунт не является администратором.")
			return
		var response = await api.rpc("game_owner_dashboard")
		if not alive():
			return
		finish(response)
		reset_results()
		if response.ok and response.data is Dictionary:
			for item in [["users","Аккаунты"],["members","Участники"],["pending_complaints","Жалобы"],["pending_appeals","Апелляции"],["active_bans","Блокировки"],["mayors","Мэры"]]:
				note(item[1],str(response.data.get(item[0],0)))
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

func connect_guest():
	if not begin():
		return
	var result = await api.ensure_session(true)
	if not alive():
		return
	finish(result)
	if result.ok:
		host.online_page("account")

func request_code():
	if not is_instance_valid(email_field) or not begin():
		return
	var email = email_field.text.strip_edges()
	if not email.contains("@"):
		finish(api.failure("Введите email"))
		return
	var result = await api.send_code(email)
	if not alive():
		return
	finish(result)
	if result.ok:
		status.text = "Проверьте почту"

func confirm_code():
	if not is_instance_valid(email_field) or not is_instance_valid(code_field) or not begin():
		return
	var result = await api.verify_code(email_field.text.strip_edges(),code_field.text.strip_edges())
	if not alive():
		return
	finish(result)
	if result.ok:
		host.online_page("account")

func join_city(id: String):
	if not begin():
		return
	var result = await api.rpc("city_join",{"p_city_id":id})
	if not alive():
		return
	finish(result)
	if result.ok:
		refresh_page()

func set_name():
	if not is_instance_valid(input) or not begin():
		return
	var result = await api.rpc("game_set_nickname",{"p_nickname":input.text.strip_edges()})
	if not alive():
		return
	finish(result)
	if result.ok:
		refresh_page()

func record_tap():
	if Time.get_ticks_msec()-last_tap < 250 or not begin():
		return
	last_tap = Time.get_ticks_msec()
	var result = await api.rpc("tycoon_record_tap")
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
	var result = await api.rpc("game_public_send_message",{"p_room_id":room_id,"p_body":message})
	if not alive():
		return
	finish(result)
	if result.ok:
		input.text = ""
		refresh_page()
