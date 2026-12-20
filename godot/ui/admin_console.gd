extends "res://ui/admin_console_style.gd"

const Inspect := "game_owner_console_read_v1"
const PlayerRanks = preload("res://ui/player_ranks.gd")
const Characters = preload("res://ui/character_avatars.gd")
const OnlineClient = preload("res://online/client.gd")
const PAGES := {
	"overview":["Управление игрой","income"],"players":["Игроки","profile"],
	"player":["Карточка игрока","profile"],"reports":["Жалобы","text-chat"],
	"economy":["Экономика","coin"],"rate":["Курс обмена","income"],
	"limits":["Лимиты","settings"],"rewards":["Награды","gift"],
	"cities":["Города","cities"],"workshops":["Мастерские","build"],
	"events":["События","calendar"],"notices":["Уведомления","bell"],
	"notice_compose":["Новое уведомление","bell"],
	"server":["Сервер","settings"],"audit":["Журнал действий","tasks"],
	"decision":["Решение по жалобе","text-chat"],"confirm":["Проверить изменения","tasks"]
}
const SECTIONS := ["players","reports","economy","cities","events","notices","server","audit"]
var client: Node
var game: Control
var account := ""
var allowed := false
var page := "overview"
var serial := 0
var write_busy := false
var selected_player: Dictionary = {}
var selected_report: Dictionary = {}
var selected_city: Dictionary = {}
var workshop_editor := ""
var selected_player_tab := 0
var selected_report_scope := "new"
var search_value := ""
var city_filter := "Все города"
var rank_filter := "Все звания"
var query_result: Array = []
var audit_category := 0
var overview_data: Dictionary = {}
var report_rows: Array = []
var audit_rows: Array = []
var exchange: Dictionary = {}
var latency: Array = []
var last_reply_ok := false
var public_settings: Dictionary = {}
var drafts: Dictionary = {}
var change: Dictionary = {}
var confirmation_return := "economy"
var rule_states: Dictionary = {}
var owner_publications: Dictionary = {}
const NOTICE_AUDIENCES := ["test","all","city"]
const NOTICE_TITLE := "Возрождение ЧР"
var notice_draft: Dictionary = {}
var notice_last_payload: Dictionary = {}
var notice_request := ""

func setup(host: Control, api: Node) -> void:
	name = "OwnerConsole"
	game = host
	client = api
	account = str(client.get("user_id"))
	build_frame()
	title_label.text = "Управление игрой"
	owner_tag.hide()
	caption("Проверяем права владельца…",body,24)
	_authorize()

func close_console() -> void:
	queue_free()

func _input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	navigate_back()

func navigate_back() -> void:
	if is_instance_valid(overlay):
		_close_popup()
		return
	if not allowed or page == "overview":
		close_console()
	else:
		go_back()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT

func _process(_delta: float) -> void:
	if is_instance_valid(client) and account != str(client.get("user_id")):
		close_console()

func _authorize() -> void:
	var reply := await _rpc("game_is_owner")
	if not _current_account():
		return
	if not reply.get("ok",false) or reply.get("data") != true:
		erase(body)
		caption("Доступ не подтверждён",body,29,RED)
		entry(body,"Управление доступно только владельцу","Проверь подключение и войди через свой Google-аккаунт.")
		push("Закрыть",body,close_console,60,"active")
		return
	allowed = true
	owner_tag.show()
	open("overview")

func _current_account() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(client) and account == str(client.get("user_id"))

func _rpc(method: String, data: Dictionary = {}) -> Dictionary:
	if not _current_account():
		return {"ok":false}
	return await OnlineClient.request_rpc(client,method,data,true,true)

func _dict(response: Dictionary) -> Dictionary:
	return response.get("data") if response.get("ok",false) and response.get("data") is Dictionary else {}

func _array(response: Dictionary) -> Array:
	return response.get("data") if response.get("ok",false) and response.get("data") is Array else []

func num(value: Variant) -> String:
	if value == null:
		return "—"
	var raw := str(value)
	return game.format_number(raw.to_int()) if raw.is_valid_int() else raw

func note(value: String, bad := false) -> void:
	toast.text = value
	toast.add_theme_color_override("font_color",RED if bad else GOLD)
	toast.visible = not value.is_empty()

func open(next: String) -> void:
	if not allowed or not _current_account() or not PAGES.has(next) or write_busy:
		return
	serial += 1
	page = next
	note("")
	_render()
	_load(serial,next)

func _redraw(ticket: int) -> void:
	if _current_account() and ticket == serial:
		_render(false)

func go_back() -> void:
	var parents := {"player":"players","decision":"reports","rate":"economy","limits":"economy","rewards":"economy","workshops":"economy","confirm":confirmation_return,"notice_compose":"notices"}
	open(parents.get(page,"overview"))

func _tabs() -> void:
	erase(tabs_row)
	tabs_row.visible = not page in ["player","reports","audit","workshops","decision","confirm"]
	if not tabs_row.visible:
		return
	var tabs: Array = ["overview","players","economy","events"]
	if page in ["rate","limits","rewards"]:
		tabs = ["rate","limits","rewards"]
	elif page == "server":
		tabs = ["server","audit","overview"]
	elif page == "cities":
		tabs = ["cities","economic_budget","audit"]
	elif page in ["events","notices","notice_compose"]:
		tabs = ["overview","events","notices"]
	for key in tabs:
		var tags := {"overview":"Обзор","rate":"Курсы"}
		if key == "economic_budget":
			push("Экономика",tabs_row,open.bind("economy"),54,"quiet",18,"coin")
			continue
		push(tags.get(key,PAGES[key][0]),tabs_row,open.bind(key),54,"active" if key == page else "quiet",18,PAGES[key][1])

func _render(reset_scroll := true) -> void:
	title_label.text = PAGES[page][0]
	_tabs()
	erase(body)
	body.size_flags_vertical = Control.SIZE_FILL
	if reset_scroll:
		scroll.scroll_vertical = 0
	match page:
		"overview": _overview()
		"players": _players()
		"player": _player()
		"reports": _reports()
		"economy": _economy()
		"rate": _rate()
		"limits": _limits()
		"rewards": _rewards()
		"cities": _cities()
		"workshops": _workshops()
		"events": _events()
		"notices": _notices()
		"notice_compose": _notice_compose()
		"server": _server()
		"audit": _audit()
		"decision": _decision()
		"confirm": _confirm()
	if not page in ["overview","confirm"]:
		push("‹  Назад",body,go_back,48,"quiet",19)

func _load(ticket: int, screen: String) -> void:
	match screen:
		"limits","rewards","workshops":
			var key := screen if screen != "workshops" else _workshop_rule()
			if not key.is_empty():
				await _fetch_rule(key,ticket)
				if _current_account() and ticket == serial:
					_redraw(ticket)
					if screen == "workshops":
						scroll.set_deferred("scroll_vertical",100000)
		"overview","cities","economy","server":
			var started := Time.get_ticks_msec()
			var rich := await _rpc(Inspect,{"p_view":"overview"})
			if not _current_account() or ticket != serial:
				return
			var data := _dict(rich)
			if not rich.get("ok",false):
				var simple := await _rpc("game_owner_dashboard")
				last_reply_ok = simple.get("ok",false)
				data = _dict(simple)
			else:
				last_reply_ok = true
			if not _current_account() or ticket != serial:
				return
			if last_reply_ok:
				overview_data = data
				latency.append(Time.get_ticks_msec()-started)
				if latency.size() > 24:
					latency.pop_front()
			else:
				note("Нет ответа от сервера",true)
			_redraw(ticket)
		"reports":
			var response := await _rpc("game_owner_chat_reports")
			if not _current_account() or ticket != serial:
				return
			if response.get("ok",false):
				report_rows = _array(response)
			else:
				note("Не удалось получить очередь жалоб",true)
			_redraw(ticket)
		"audit":
			var response := await _rpc("game_owner_audit",{"p_limit":50})
			if not _current_account() or ticket != serial:
				return
			if response.get("ok",false):
				audit_rows = _array(response)
			else:
				note("Не удалось получить журнал",true)
			_redraw(ticket)
		"rate":
			var response := await _rpc("game_city_super_exchange_status_v1")
			if not _current_account() or ticket != serial:
				return
			exchange = _dict(response)
			await _fetch_rule("rate",ticket)
			_redraw(ticket)
		"events","notices":
			var response := await _rpc("game_public_settings")
			if not _current_account() or ticket != serial:
				return
			public_settings = _dict(response)
			var kind := "event" if screen == "events" else "notice"
			var publications := await _rpc("game_owner_publications_v1",{"p_kind":kind})
			if not _current_account() or ticket != serial:
				return
			owner_publications[kind] = _array(publications)
			_redraw(ticket)
		"player":
			if not selected_player.has("player_id"):
				return
			var response := await _rpc(Inspect,{"p_view":"player","p_player":str(selected_player["player_id"])})
			if not _current_account() or ticket != serial:
				return
			selected_player.merge(_dict(response),true)
			_redraw(ticket)

func _overview() -> void:
	var l := pair(body)
	metric(l,"Игроки",num(overview_data.get("users")),"friends",INK)
	metric(l,"Онлайн",num(overview_data.get("online")),"boost",GREEN)
	var r := pair(body)
	metric(r,"Жалобы",num(overview_data.get("chat_reports",overview_data.get("pending_complaints"))),"text-chat",GOLD)
	metric(r,"Сервер","Отвечает" if last_reply_ok else "—","settings",GREEN)
	var activity: Array = overview_data.get("activity",[])
	graph(body,"Активность за 24 часа","Регистрации · обмены",activity)
	section("Разделы",body,"tasks")
	for i in range(0,SECTIONS.size(),2):
		var row := pair(body)
		for index in range(i,i+2):
			var key: String = SECTIONS[index]
			tile(row,"Модерация" if key == "reports" else ("Журнал" if key == "audit" else PAGES[key][0]),open.bind(key),PAGES[key][1])
	if int(overview_data.get("chat_reports",0)) > 0:
		entry(body,"Есть жалобы на рассмотрении","В очереди: "+str(overview_data["chat_reports"]),open.bind("reports"),"bell",GOLD)

func _players() -> void:
	var row := pair(body)
	var find := field(row,"Поиск по нику",search_value,40)
	find.name = "AdminPlayerQuery"
	var go := push("Найти",row,func(): _search(find.text),58,"active",19)
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	go.custom_minimum_size.x = 113
	find.text_submitted.connect(_search)
	var filters := pair(body)
	var cities: Array = ["Все города"]
	for city in overview_data.get("cities",[]):
		cities.append(str(city.get("name","")))
	var city_picker := pick(filters,cities)
	city_picker.select(maxi(0,cities.find(city_filter)))
	city_picker.item_selected.connect(func(i: int):
		city_filter = str(cities[i])
		_render(false))
	var ranks := ["Все звания"]
	ranks.append_array(PlayerRanks.NAMES)
	var rank_picker := pick(filters,ranks)
	rank_picker.select(maxi(0,ranks.find(rank_filter)))
	rank_picker.item_selected.connect(func(i: int):
		rank_filter = str(ranks[i])
		_render(false))
	var shown := 0
	for player in query_result:
		if city_filter != "Все города" and str(player.get("city","")) != city_filter:
			continue
		if rank_filter != "Все звания" and _rank_name(player.get("rank")) != rank_filter:
			continue
		shown += 1
		entry(body,str(player.get("nickname","Игрок")),str(player.get("city","—"))+"  ·  "+_rank_name(player.get("rank")),_pick_player.bind(player),"profile")
	if shown == 0:
		entry(body,"Поиск игроков","Введи не меньше 2 символов ника." if search_value.is_empty() else "Нет результатов по текущим фильтрам.")

func _search(query: String) -> void:
	var clean := query.strip_edges()
	if clean.length() < 2:
		note("Введите не меньше двух символов ника",true)
		return
	serial += 1
	var ticket := serial
	search_value = clean
	note("Ищем игроков…")
	var response := await _rpc(Inspect,{"p_view":"search","p_query":clean})
	if not _current_account() or ticket != serial:
		return
	query_result = _array(response)
	note("" if response.get("ok",false) else "Поиск по нику недоступен. Проверь подключение.",not response.get("ok",false))
	_render(false)

func _rank_name(value: Variant) -> String:
	if value == null:
		return "—"
	var index := int(value)
	if index < 0:
		return "—"
	return PlayerRanks.NAMES[index] if index < PlayerRanks.NAMES.size() else "—"

func _pick_player(player: Dictionary) -> void:
	selected_player = player.duplicate(true)
	selected_player_tab = 0
	open("player")

func _player() -> void:
	var p := card(body)
	var head := pair(p)
	var avatar := Characters.view(str(selected_player.get("avatar_id","")),str(selected_player.get("player_id","")),88)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(avatar)
	var names := column(head,3)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption(str(selected_player.get("nickname","Игрок")),names,32)
	caption(str(selected_player.get("city","—"))+"   ·   "+_rank_name(selected_player.get("rank")),names,20,MUTED)
	var tabs := pair(body)
	for i in range(4):
		var key: String = ["Профиль","Балансы","История","Переводы"][i]
		push(key,tabs,_pick_player_tab.bind(i),48,"active" if i == selected_player_tab else "quiet",18)
	if selected_player_tab in [0,1]:
		section("Балансы игрока",body,"coin")
		var balances := pair(body)
		metric(balances,"Монеты",num(selected_player.get("coins")),"coin",GOLD,true)
		metric(balances,"Супермонеты",num(selected_player.get("super")),"boost",Color("#cfadff"),true)
		metric(balances,"Городские",num(selected_player.get("city_coins")),"cities",CYAN,true)
	if selected_player_tab == 0 and selected_player.get("rank") != null and selected_player.get("coins") != null:
		var rank := clampi(int(selected_player["rank"]),0,PlayerRanks.NAMES.size()-1)
		var c := card(body)
		section("Звание и прогресс",c,"profile/trophy")
		caption(PlayerRanks.NAMES[rank],c,24,PlayerRanks.COLORS[rank],true)
		if rank+1 < PlayerRanks.THRESHOLDS.size():
			var next: int = PlayerRanks.THRESHOLDS[rank+1]
			var current_balance := str(selected_player["coins"]).to_int()
			var meter := ProgressBar.new()
			meter.show_percentage = false
			meter.custom_minimum_size.y = 16
			meter.max_value = maxf(1.0,float(next))
			meter.value = clampf(float(current_balance),0,meter.max_value)
			meter.add_theme_stylebox_override("background",plate(Color("#0d171f"),Color("#3d515d"),8,0))
			meter.add_theme_stylebox_override("fill",plate(Color("#18a8cd"),CYAN,8,0))
			c.add_child(meter)
			caption("До следующего звания: "+num(maxi(0,next-current_balance))+" монет",c,18,MUTED,true)
	if selected_player_tab in [0,2]:
		section("Последние операции",body,"tasks")
		_player_history(selected_player.get("history",[]))
	if selected_player_tab == 3:
		section("Переводы супермонет",body,"gift")
		_player_history(selected_player.get("transfers",[]))

func _player_history(rows: Array) -> void:
	if rows.is_empty():
		entry(body,"Нет записей","Сервер не вернул операций для этого окна.")
	for data in rows:
		var action := str(data.get("kind","Операция"))
		entry(body,_action_title(action),num(data.get("amount"))+"  ·  "+_date(str(data.get("at",""))),Callable(),"coin")

func _pick_player_tab(index: int) -> void:
	selected_player_tab = index
	_render(false)


func _date(value: String) -> String:
	return value.left(16).replace("T"," ") + " UTC" if value.length() >= 16 else "—"

func _action_title(value: String) -> String:
	return {"owner_rule_changed":"Правило изменено","owner_event_published":"Событие запланировано","owner_notice_published":"Объявление опубликовано","owner_publication_cancelled":"Публикация отменена","sanction_created":"Санкция применена","chat_report_hidden":"Сообщение скрыто","chat_report_rejected":"Жалоба отклонена","setting_changed":"Настройка изменена","super_sent":"Отправлено","super_received":"Получено","tap":"Тапалка","workshop":"Мастерская"}.get(value,value.replace("_"," "))

func _reports() -> void:
	var row := pair(body)
	for entry_data in [["new","Новые"],["review","На проверке"],["closed","Закрытые"]]:
		push(entry_data[1],row,_set_report_scope.bind(entry_data[0]),51,"active" if selected_report_scope == entry_data[0] else "quiet",18)
	if selected_report_scope == "closed":
		entry(body,"Журнал решений","История рассмотренных жалоб хранится в журнале действий.",open.bind("audit"),"tasks")
		return
	if selected_report_scope == "review":
		if selected_report.is_empty():
			entry(body,"Не выбрана жалоба","Выберите жалобу из очереди, чтобы открыть решение.")
		else:
			entry(body,"Жалоба №"+str(selected_report.get("report_id","—")),str(selected_report.get("reason","")),_open_report.bind(selected_report),"text-chat")
		return
	if report_rows.is_empty():
		entry(body,"Нет новых жалоб","Новые сообщения появятся здесь после следующей проверки.")
	for report in report_rows:
		entry(body,"Жалоба №"+str(report.get("report_id","—")),str(report.get("reason",""))+"  ·  "+_date(str(report.get("created_at",""))),_inspect_report.bind(report),"text-chat")
	if not report_rows.is_empty():
		var report: Dictionary = selected_report if not selected_report.is_empty() else report_rows[0]
		var detail := card(body)
		section("Жалоба №"+str(report.get("report_id","—")),detail,"text-chat")
		caption(str(report.get("reason","")),detail,22,GOLD,true)
		caption("Доказательства",detail,21)
		caption(str(report.get("body","")).left(280),detail,20,MUTED,true)
		push("Открыть решение",detail,_open_report.bind(report),57,"active",22)
	push("Обновить очередь",body,open.bind("reports"),49,"quiet",20)

func _inspect_report(report: Dictionary) -> void:
	selected_report = report
	_render(false)

func _set_report_scope(key: String) -> void:
	selected_report_scope = key
	_render(false)

func _open_report(report: Dictionary) -> void:
	selected_report = report
	open("decision")

func _decision() -> void:
	var context := card(body,Color("#0d171f"),Color("#263540"))
	section("Жалобы · очередь",context,"text-chat")
	caption("Открыта жалоба №"+str(selected_report.get("report_id","—")),context,20,MUTED,true)
	for other in report_rows.slice(0,2):
		if other.get("report_id") != selected_report.get("report_id"):
			caption("№ %s  ·  %s" % [other.get("report_id","—"),other.get("reason","")],context,18,MUTED,true)
	_review_space()
	var sheet := card(body,Color("#17242efc"),Color("#607e90"),20)
	sheet.add_theme_constant_override("separation",13)
	section("Решение по жалобе",sheet,"tasks")
	var summary := card(sheet,Color("#213440"),Color("#4a6575"))
	caption("Жалоба №"+str(selected_report.get("report_id","—")),summary,24,INK)
	caption(str(selected_report.get("reason","Причина не указана")),summary,21,MUTED,true)
	caption(_date(str(selected_report.get("created_at",""))),summary,17,MUTED)
	var evidence := card(sheet,Color("#101820"))
	section("Доказательства",evidence,"tasks")
	caption(str(selected_report.get("body","Сообщение недоступно")).left(1000),evidence,21,INK,true)
	section("Мера и срок",sheet,"settings")
	var actions := ["Скрыть сообщение","Отклонить жалобу","Мут","Ограничить игру"]
	var active_choice := [0]
	var actions_row := pair(sheet,8)
	var sanctions_row := pair(sheet,8)
	var controls: Array[Button] = []
	var hours_row := pair(sheet)
	caption("Срок, часов",hours_row,22).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hours := count_field(hours_row,1,8760,1)
	hours_row.hide()
	for i in range(actions.size()):
		var button := push(actions[i],actions_row if i < 2 else sanctions_row,func():
			active_choice[0] = i
			for b in controls:
				b.set_pressed_no_signal(b == controls[i])
			hours_row.visible = i >= 2
		,57,"active" if i == 0 else ("danger" if i == 3 else "quiet"),19)
		button.toggle_mode = true
		button.set_pressed_no_signal(i == 0)
		controls.append(button)
	caption("Причина (обязательно)",sheet,20,MUTED)
	var why := field(sheet,"Минимум 10 символов")
	why.name = "AdminDecisionReason"
	caption("Мут и ограничение игры не закрывают жалобу автоматически.",sheet,18,MUTED,true)
	push("Проверить решение",sheet,func():
		if why.text.strip_edges().length() < 10:
			note("Укажи причину решения, минимум 10 символов",true)
			return
		var index: int = active_choice[0]
		var duration := int(hours.value)
		var args := {"p_report_id":int(selected_report.get("report_id",0)),"p_hide":index == 0,"p_reason":why.text.strip_edges()}
		var method := "game_owner_review_chat_report"
		if index >= 2:
			var id := str(selected_report.get("author",""))
			if id == account or not OnlineClient.valid_account_id(id):
				note("Для этого аккаунта санкция недоступна",true)
				return
			method = "game_owner_sanction"
			args = {"p_player":id,"p_scope":"public_chat" if index == 2 else "gameplay","p_hours":duration,"p_reason":why.text.strip_edges()}
		_preview_change({"label":"Жалоба №"+str(selected_report.get("report_id","—")),"before":"Ждёт решения","after":actions[index]+(" · %d ч" % duration if index >= 2 else ""),"reason":why.text.strip_edges(),"audience":"Указанная жалоба и её участники","method":method,"args":args},"decision")
	,62,"active",22)

func _economy() -> void:
	var totals := [
		["Монеты",overview_data.get("coin_total"),"coin",GOLD],
		["Супермонеты",overview_data.get("super_total"),"boost",Color("#cfadff")],
		["Городские",overview_data.get("city_total"),"cities",CYAN],
	]
	for item in totals:
		var c := card(body)
		var row := pair(c,16)
		glyph(item[2],row,44,item[3])
		var text := column(row,1)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption(item[0],text,20,MUTED)
		caption(num(item[1]),text,32,item[3])
	for a in [["rate","limits"],["rewards","workshops"]]:
		var row := pair(body)
		for key in a:
			tile(row,PAGES[key][0],open.bind(key),PAGES[key][1])
	var activity: Array = overview_data.get("activity",[])
	graph(body,"Обмены за сутки","Количество подтверждённых обменов",([activity[1]] if activity.size() > 1 else []))
	var row := pair(body)
	push("Черновики",row,_show_drafts,55,"quiet",20,"tasks")
	push("Открыть журнал",row,open.bind("audit"),55,"active",20,"tasks")

func _show_drafts() -> void:
	var card_body := _popup("Черновики")
	if drafts.is_empty():
		caption("Нет черновиков в этой сессии",card_body,21,MUTED,true)
	for key in drafts:
		caption(PAGES[key][0]+"  ·  "+str(drafts[key].get("after","")),card_body,20,INK,true)
	push("Закрыть",card_body,_close_popup,58,"active")

func _rate() -> void:
	var direction := card(body)
	section("Супермонеты  →  Городские",direction,"cities")
	caption("Текущий курс: "+num(exchange.get("rate"))+" супермонет за 1 городскую.",direction,19,MUTED,true)
	var current := _rule_values("rate")
	if current.is_empty():
		_unavailable_editor("rate")
		return
	var low := _number_row(card(body),"Минимальный курс",int(current["min"]),10000,1)
	var high := _number_row(card(body),"Максимальный курс",int(current["max"]),10000,1)
	var interval := _number_row(card(body),"Обновление, мин",int(current["minutes"]),1440,1)
	var commission := _number_row(card(body),"Комиссия в бюджет города, %",int(current["fee"]),99)
	var quote := card(body,Color("#2b2519"),Color("#ad8950"))
	section("Итоговый курс",quote,"income")
	var example := caption("",quote,21,INK,true)
	var update_example := func(_value: float):
		var base_rate := clampi(int(exchange.get("rate",81)),int(low.value),maxi(int(low.value),int(high.value)))
		example.text = "Пример: за 100 городских спишется "+num(100*base_rate)+" супермонет. Игроку — "+num(100-int(commission.value))+", в бюджет города — "+num(int(commission.value))+"."
	for control in [low,high,commission]:
		control.value_changed.connect(update_example)
	update_example.call(0.0)
	push("Предпросмотр",body,func():
		if low.value > high.value:
			note("Минимальный курс не может быть выше максимального",true)
			return
		var after := {"min":int(low.value),"max":int(high.value),"minutes":int(interval.value),"fee":int(commission.value)}
		_rule_preview("rate","Курс обмена",after,_rate_description(current),_rate_description(after),"rate")
	,62,"active")

func _rate_description(rule: Dictionary) -> String:
	return "%d–%d · %d мин · %d%%" % [rule["min"],rule["max"],rule["minutes"],rule["fee"]]

func _number_row(parent: Node, name: String, current: int, maximum: int, minimum: int = 0) -> SpinBox:
	var line := pair(parent)
	var label := caption(name,line,20,INK,true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_stretch_ratio = 2.2
	var control := count_field(line,current,maximum,minimum)
	control.get_line_edit().accessibility_name = name
	return control

func _limits() -> void:
	var current := _rule_values("limits")
	if current.is_empty():
		_unavailable_editor("limits")
		return
	var a := card(body)
	section("Обмен",a,"income")
	var exchange_count := _number_row(a,"Лимит городских монет",int(current["city_limit"]),9000,1)
	var period := _number_row(a,"Период, часов",int(current["city_hours"]),168,1)
	var b := card(body)
	section("Переводы",b,"gift")
	var gift := _number_row(b,"Супермонет в сутки",int(current["gift_limit"]),100000,1)
	var minimum := _number_row(b,"Минимум перевода",int(current["gift_min"]),100000,1)
	entry(body,"Изменения не применены","Перед записью сравни параметры с текущими.",Callable(),"tasks",GOLD)
	push("Проверить изменения",body,func():
		if minimum.value > gift.value:
			note("Минимум перевода не может быть больше суточного лимита",true)
			return
		var after := {"city_limit":int(exchange_count.value),"city_hours":int(period.value),"gift_limit":int(gift.value),"gift_min":int(minimum.value)}
		_rule_preview("limits","Лимиты",after,_limits_description(current),_limits_description(after),"limits")
	,62,"active")

func _limits_description(rule: Dictionary) -> String:
	return "%d / %d ч · переводы %d–%d за сутки"%[rule["city_limit"],rule["city_hours"],rule["gift_min"],rule["gift_limit"]]

func _rewards() -> void:
	var current := _rule_values("rewards")
	if current.is_empty():
		_unavailable_editor("rewards")
		return
	var keys := ["daily_login","daily_taps","daily_boost","weekly_taps","gift"]
	var names := ["Ежедневный вход","1 000 тапов за день","Дневной буст","15 000 тапов за неделю","Перевод другу"]
	var c := card(body)
	section("Редактирование награды",c,"gift")
	var pick_task := pick(c,names)
	var amount := _number_row(c,"Базовая награда, монет",int(current[keys[0]]),10000000,1)
	pick_task.item_selected.connect(func(i: int): amount.value = int(current[keys[i]]))
	caption("Множитель звания и условия получения не меняются. Уже полученные награды не пересчитываются.",c,19,MUTED,true)
	push("Проверить награду",body,func():
		var selection := pick_task.selected
		var key: String = keys[selection]
		var after := current.duplicate(true)
		after[key] = int(amount.value)
		_rule_preview("rewards",names[selection],after,num(current[key])+" монет",num(after[key])+" монет","rewards")
	,62,"active")

func _cities() -> void:
	var find := field(body,"Поиск по городу","",30)
	var rows := column(body)
	var city_data: Array = overview_data.get("cities",[])
	_city_list("",rows,city_data)
	if selected_city.is_empty() and not city_data.is_empty():
		selected_city = city_data[0]
	find.text_changed.connect(func(value: String): _city_list(value,rows,city_data))
	if city_data.is_empty():
		entry(body,"Нет списка городов","Данные появятся после ответа сервера.")
	if not selected_city.is_empty():
		var c := card(body)
		section(str(selected_city.get("name","Город")),c,"cities")
		var stats := pair(c)
		metric(stats,"Бюджет строительства",num(selected_city.get("budget")),"coin",GOLD,true)
		metric(stats,"Вклад",num(selected_city.get("points")),"build",CYAN,true)
		caption("Сумма строительных балансов жителей. Коллективная казна не подменяется этой суммой.",c,18,MUTED,true)
		var nav := pair(c)
		push("Журнал действий",nav,open.bind("audit"),53,"quiet",18)
		push("Мастерские",nav,open.bind("workshops"),53,"quiet",18)

func _city_list(query: String, rows: VBoxContainer, cities: Array) -> void:
	erase(rows)
	for city in cities:
		if not query.strip_edges().is_empty() and not str(city.get("name","")).to_lower().contains(query.to_lower()):
			continue
		var budget: Variant = city.get("budget")
		var detail := "Вклад: "+num(city.get("points"))
		if budget != null:
			detail = "Бюджет: "+num(budget)+"  ·  "+detail
		entry(rows,str(city.get("name","Город")),detail,_select_city.bind(city),"cities")

func _select_city(city: Dictionary) -> void:
	selected_city = city
	_render(false)
	scroll.set_deferred("scroll_vertical",100000)

func _workshops() -> void:
	var stats := pair(body)
	metric(stats,"Мастерских","12","build",CYAN,true)
	metric(stats,"Уровней","5","income",CYAN,true)
	metric(stats,"Цикл","24 ч","calendar",CYAN,true)
	var cap := card(body,Color("#302c21"),Color("#786542"))
	section("Максимальный доход",cap,"coin")
	caption("5 800 супермонет за цикл",cap,27,GOLD,true)
	var find := field(body,"Поиск по мастерской","",30)
	var columns := pair(body)
	caption("Мастерская",columns,19,MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption("Параметры",columns,19,MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rows := column(body)
	_workshop_list("",rows)
	find.text_changed.connect(func(value: String): _workshop_list(value,rows))
	if not workshop_editor.is_empty():
		section("Редактирование: "+workshop_editor,body,"build")
		var c := card(body)
		var key := _workshop_rule()
		var current := _rule_values(key)
		if current.is_empty():
			_unavailable_editor("workshops")
			return
		var opening := _number_row(c,"Базовая цена открытия",int(current["open_price"]),100000000,1)
		var levels: Array[SpinBox] = []
		for i in range(4):
			levels.append(_number_row(c,"Цена ур. %d → %d" % [i+1,i+2],int(current["upgrades"][i]),100000000,1))
		var daily := _number_row(c,"Доход ур. 1 за 24 ч",int(ceil(float(current["daily_numerator"])/60.0)),29000,1)
		var income_edited := [false]
		daily.value_changed.connect(func(_value: float): income_edited[0] = true)
		caption("Цена умножается на звание. Новая доходность действует только с момента подтверждения.",c,18,MUTED,true)
		push("Предпросмотр",c,func():
			var after := {"open_price":int(opening.value),"upgrades":levels.map(func(level: SpinBox):return int(level.value)),"daily_numerator":int(daily.value)*60 if income_edited[0] else int(current["daily_numerator"])}
			_rule_preview(key,workshop_editor,after,_workshop_description(current),_workshop_description(after),"workshops")
		,60,"active")

func _workshop_list(query: String, rows: VBoxContainer) -> void:
	erase(rows)
	for title in game.WORKSHOP_NAMES:
		if query.strip_edges().is_empty() or str(title).to_lower().contains(query.to_lower()):
			tile(rows,str(title),_edit_workshop.bind(str(title)),"build","active" if str(title) == workshop_editor else "quiet")
	if rows.get_child_count() == 0:
		entry(rows,"Ничего не найдено","Уточни название мастерской.")

func _edit_workshop(title: String) -> void:
	workshop_editor = title
	open("workshops")
	scroll.set_deferred("scroll_vertical",100000)

func _events() -> void:
	var status := "Включены" if public_settings.get("events_enabled",true) == true else "Выключены"
	entry(body,"События на сервере",status,Callable(),"calendar")
	_publication_list("event")
	var c := card(body)
	section("Редактор события",c,"calendar")
	var title := field(c,"Название события","",120)
	var message := field(c,"Описание для игроков","",1000)
	var start := field(c,"Начало UTC · ГГГГ-ММ-ДД ЧЧ:ММ","",32)
	var end := field(c,"Конец UTC · ГГГГ-ММ-ДД ЧЧ:ММ","",32)
	var audience := pick(c,["Все игроки","Выбранный город","Только я (тест)"])
	var city := _publication_city_picker(c,audience)
	var reward := _number_row(c,"Монет за участие (0 — без награды)",0,10000000)
	push("Проверить событие",c,func():
		if title.text.strip_edges().length()<3 or start.text.strip_edges().is_empty() or end.text.strip_edges().is_empty():
			note("Заполни название, начало и конец события",true)
			return
		_publication_preview("event",title.text,message.text,start.text,end.text,audience,city,int(reward.value),"events")
	,60,"active")
	push("Изменить состояние событий",body,func():
		var after := not bool(public_settings.get("events_enabled",true))
		_preview_change({"label":"Состояние событий","before":status,"after":"Включены" if after else "Выключены","audience":"Все игроки","method":"game_owner_set_setting","args":{"p_key":"events_enabled","p_value":after}},"events")
	,57,"quiet")

func _notices() -> void:
	var compose := push("Написать уведомление",body,open.bind("notice_compose"),61,"active",22,"bell")
	compose.name = "AdminComposeNotice"
	_publication_list("notice")

func _notice_compose() -> void:
	var form := card(body)
	section("Сообщение игрокам",form,"bell")
	caption("Уведомление появится внутри игры, в разделе с колокольчиком.",form,18,MUTED,true)
	caption("Заголовок",form,20,MUTED)
	var title := field(form,"Заголовок",str(notice_draft.get("title",NOTICE_TITLE)),120)
	title.name = "AdminNoticeTitle"
	var content := TextEdit.new()
	content.name = "AdminNoticeBody"
	content.placeholder_text = "Напиши текст уведомления…"
	content.text = str(notice_draft.get("body",""))
	content.custom_minimum_size.y = 144
	content.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	content.add_theme_font_override("font",FONT)
	content.add_theme_font_size_override("font_size",21)
	content.add_theme_color_override("font_color",INK)
	content.add_theme_stylebox_override("normal",plate(Color("#0c151d"),Color("#3d505e")))
	form.add_child(content)
	var count := caption("",form,18,MUTED)
	caption("Получатели",form,20,MUTED)
	var audience := pick(form,["Только я (тест)","Все игроки","Выбранный город"])
	audience.name = "AdminNoticeAudience"
	var towns: Array = ["Выбрать город"]
	for data in overview_data.get("cities",[]):
		towns.append(str(data.get("name","")))
	var city := pick(form,towns)
	city.name = "AdminNoticeCity"
	var date := field(form,"Время UTC · пусто: сразу",str(notice_draft.get("time","")),32)
	audience.select(clampi(int(notice_draft.get("audience",0)),0,2))
	city.select(clampi(int(notice_draft.get("city",0)),0,towns.size()-1))
	var review := push("Предпросмотр",body,func():
		var starts := _utc_field(date.text)
		if starts == "invalid":
			note("Укажи дату и время UTC в формате ГГГГ-ММ-ДД ЧЧ:ММ или оставь поле пустым.",true)
			return
		var mode: String = NOTICE_AUDIENCES[audience.selected]
		var payload := {"title":title.text.strip_edges(),"body":content.text.strip_edges(),"starts_at":starts,"ends_at":"","audience":mode,"channel":"in_game","reward_coins":0}
		if mode == "city":
			var rows: Array = overview_data.get("cities",[])
			if city.selected < 1 or city.selected > rows.size():
				note("Выбери город.",true)
				return
			payload["city_id"] = str(rows[city.selected-1]["id"])
		if notice_request.is_empty() or notice_last_payload != payload:
			notice_request = game.new_personal_request_uuid()
			notice_last_payload = payload.duplicate(true)
		var recipient := city.get_item_text(city.selected) if mode == "city" else audience.get_item_text(audience.selected)
		_preview_change({"label":payload["title"],"audience":recipient,"reason":"Отправка уведомления из админ-панели","method":"game_owner_publish_v1","args":{"p_kind":"notice","p_data":payload,"p_request":notice_request}},"notice_compose")
	,61,"active")
	review.name = "AdminNoticePreview"
	var update := func():
		notice_draft = {"title":title.text,"body":content.text,"audience":audience.selected,"city":city.selected,"time":date.text}
		city.visible = audience.selected == 2
		var length := content.text.length()
		count.text = "%d / 2 000" % length
		count.add_theme_color_override("font_color",RED if length > 2000 else MUTED)
		review.disabled = title.text.strip_edges().length() < 3 or content.text.strip_edges().length() < 3 or length > 2000 or (city.visible and city.selected == 0)
	content.text_changed.connect(update)
	title.text_changed.connect(func(_value: String): update.call())
	date.text_changed.connect(func(_value: String): update.call())
	audience.item_selected.connect(func(_index: int): update.call())
	city.item_selected.connect(func(_index: int): update.call())
	update.call()

func _publication_city_picker(parent: Node,audience: OptionButton) -> OptionButton:
	var towns: Array = ["Выбери город"]
	for data in overview_data.get("cities",[]):
		towns.append(str(data.get("name","")))
	var city := pick(parent,towns)
	city.hide()
	audience.item_selected.connect(func(i: int): city.visible = i==1)
	return city

func _publication_list(kind: String) -> void:
	var entries: Array = owner_publications.get(kind,[])
	if entries.is_empty():
		entry(body,"Публикации","Запланированных или активных записей пока нет.")
		return
	for p in entries.slice(0,8):
		var state := "Отменено" if p.get("cancelled_at") != null else ("Активно" if _time_from_api(str(p.get("starts_at",""))) <= Time.get_unix_time_from_system() and _time_from_api(str(p.get("ends_at",""))) > Time.get_unix_time_from_system() else ("Завершено" if _time_from_api(str(p.get("ends_at",""))) <= Time.get_unix_time_from_system() else "Запланировано"))
		entry(body,str(p.get("title","")),state+" · "+_date(str(p.get("starts_at",""))),Callable(),"calendar")
		if state in ["Активно","Запланировано"]:
			push("Отменить публикацию № "+str(p["id"]),body,_cancel_publication.bind(p),48,"quiet",18)

func _time_from_api(value: String) -> int:
	if value.length()<19:
		return 0
	return Time.get_unix_time_from_datetime_string(value.left(19))

func _cancel_publication(item: Dictionary) -> void:
	_preview_change({"label":str(item["title"]),"before":"Публикация активна или запланирована","after":"Публикация больше не показывается. Уже полученные награды сохранятся.","audience":"Получатели публикации","method":"game_owner_cancel_publication_v1","args":{"p_id":int(item["id"])}},page)

func _utc_field(value: String) -> String:
	var raw := value.strip_edges().replace(" ","T")
	if raw.is_empty():
		return ""
	if raw.length()==16:
		raw += ":00"
	if raw.length()==20 and raw.ends_with("Z"):
		raw = raw.left(19)
	var format := RegEx.new()
	format.compile("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}$")
	return raw+"Z" if format.search(raw)!=null else "invalid"

func _publication_preview(kind: String,title: String,message: String,start: String,end: String,audience: OptionButton,city: OptionButton,reward: int,back: String) -> void:
	var begins := _utc_field(start)
	var ends := _utc_field(end)
	if begins=="invalid" or ends=="invalid" or (not ends.is_empty() and _time_from_api(ends)<=_time_from_api(begins)):
		note("Укажи даты в UTC: ГГГГ-ММ-ДД ЧЧ:ММ; конец позже начала",true)
		return
	var town := ""
	if audience.selected==1:
		var list: Array = overview_data.get("cities",[])
		if city.selected<1 or city.selected>list.size():
			note("Выбери город для публикации",true)
			return
		town = str(list[city.selected-1]["id"])
	var payload := {"title":title.strip_edges(),"body":message.strip_edges(),"starts_at":begins,"ends_at":ends,"audience":["all","city","test"][audience.selected],"channel":"in_game","reward_coins":reward}
	if not town.is_empty():
		payload["city_id"] = town
	var summary := ("Сразу" if begins.is_empty() else begins.replace("T"," ").replace("Z"," UTC"))
	if reward>0: summary += " · награда "+num(reward)+" базовых монет"
	if not message.strip_edges().is_empty(): summary += "\n"+message.strip_edges()
	_preview_change({"label":title,"before":"Не опубликовано","after":summary,"audience":audience.get_item_text(audience.selected),"method":"game_owner_publish_v1","args":{"p_kind":kind,"p_data":payload,"p_request":game.new_personal_request_uuid()}},back)

func _server() -> void:
	var row := pair(body)
	metric(row,"Статус","Отвечает" if last_reply_ok else "—","settings",GREEN)
	metric(row,"Последний ответ",str(latency[-1])+" мс" if not latency.is_empty() else "—","boost",CYAN)
	graph(body,"Время ответа","Последние замеры в этой сессии, мс",[latency] if latency.size() > 1 else [],true)
	section("Состояние сервисов",body,"settings")
	var status := pair(body)
	metric(status,"Данные","Отвечает" if last_reply_ok else "—","settings",GREEN,true)
	metric(status,"Вход Google","Нет метрики","profile",MUTED,true)
	var more := pair(body)
	metric(more,"Чат","Нет метрики","text-chat",MUTED,true)
	metric(more,"Задания","Нет метрики","tasks",MUTED,true)
	push("Проверить соединение",body,_load.bind(serial,"server"),57,"active")

func _audit() -> void:
	var row := pair(body)
	for i in range(4):
		push(["Все","Экономика","Модерация","События"][i],row,_set_audit_category.bind(i),48,"active" if i == audit_category else "quiet",18)
	var search := field(body,"Поиск по журналу","",80)
	var rows := column(body)
	_fill_audit("",rows)
	search.text_changed.connect(func(value: String): _fill_audit(value,rows))

func _set_audit_category(value: int) -> void:
	audit_category = value
	_render(false)

func _fill_audit(query: String, rows: VBoxContainer) -> void:
	erase(rows)
	var shown := 0
	for data in audit_rows:
		var action := str(data.get("action",""))
		var category := 1
		if action.begins_with("chat") or action.contains("sanction") or action.contains("complaint"):
			category = 2
		elif action.contains("announce") or action.contains("event"):
			category = 3
		var detail := str(data.get("note",""))
		if (audit_category > 0 and audit_category != category) or (not query.strip_edges().is_empty() and not (_action_title(action)+" "+detail).to_lower().contains(query.to_lower())):
			continue
		shown += 1
		entry(rows,_action_title(action),_date(str(data.get("created_at",""))),_audit_details.bind(data),"tasks")
	if shown == 0:
		entry(rows,"Нет записей","В текущем фильтре нет событий.")

func _audit_details(data: Dictionary) -> void:
	var c := _popup(_action_title(str(data.get("action","Запись"))))
	caption(_date(str(data.get("created_at",""))),c,18,MUTED)
	var raw := str(data.get("note","Нет подробностей"))
	var details: Variant = JSON.parse_string(raw) if raw.begins_with("{") else null
	if details is Dictionary and details.has("before") and details.has("after"):
		entry(c,"До",JSON.stringify(details["before"],"  "))
		entry(c,"После",JSON.stringify(details["after"],"  "),Callable(),"tasks",GREEN)
		entry(c,"Причина",str(details.get("reason","")))
	else:
		caption(raw.left(1200),c,20,INK,true)
	push("Закрыть",c,_close_popup,58,"active")

func _popup(heading: String) -> VBoxContainer:
	_close_popup()
	overlay = PanelContainer.new()
	overlay.z_index = 4
	overlay.add_theme_stylebox_override("panel",plate(Color("#070d12eb"),Color("#425968"),10,20))
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,20)
	var inner := ScrollContainer.new()
	inner.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay.add_child(inner)
	var c := column(inner)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section(heading,c,"tasks")
	return c

func _close_popup() -> void:
	if is_instance_valid(overlay):
		overlay.queue_free()
		overlay = null

func _review_space() -> void:
	var space := Control.new()
	space.name = "AdminSheetSpacer"
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.custom_minimum_size.y = 145
	body.add_child(space)

func _fetch_rule(key: String,ticket: int) -> void:
	var response := await _rpc("game_owner_rule_state_v1",{"p_key":key})
	if _current_account() and ticket == serial:
		rule_states[key] = _dict(response)

func _rule_values(key: String) -> Dictionary:
	return rule_states.get(key,{}).get("value",{})

func _unavailable_editor(screen: String) -> void:
	entry(body,"Правила пока недоступны","Нужны подтверждённые сервером параметры. Изменения не записываются.",Callable(),"settings")
	push("Обновить",body,open.bind(screen),52,"active",20)

func _workshop_rule() -> String:
	var index: int = game.WORKSHOP_NAMES.find(workshop_editor)
	return "workshop_"+str(index+1) if index>=0 else ""

func _workshop_description(rule: Dictionary) -> String:
	return "Открытие: %s · уровни: %s · %s за сутки на ур. 1" % [num(rule["open_price"]),str(rule["upgrades"]),str(float(rule["daily_numerator"])/60.0)]

func _rule_preview(key: String,label_text: String,after: Dictionary,before_text: String,after_text: String,back: String) -> void:
	var state: Dictionary = rule_states.get(key,{})
	if state.is_empty():
		note("Серверные параметры не подтверждены",true)
		return
	_preview_change({"label":label_text,"before":before_text,"after":after_text,"audience":"Игроки и последующие операции","method":"game_owner_apply_rule_v1","args":{"p_key":key,"p_expected":int(state["revision"]),"p_value":after}},back)

func _preview_change(payload: Dictionary, back: String) -> void:
	change = payload
	confirmation_return = back
	open("confirm")

func _confirm_notice() -> void:
	var payload: Dictionary = change["args"]["p_data"]
	var sheet := card(body,Color("#17242efc"),Color("#607e90"),20)
	section("Так увидят уведомление",sheet,"bell")
	caption(str(payload["title"]),sheet,28,INK,true)
	caption(str(payload["body"]),sheet,21,INK,true)
	entry(sheet,"Получатели",str(change["audience"]),Callable(),"friends")
	var starts := str(payload["starts_at"])
	entry(sheet,"Когда","Сразу" if starts.is_empty() else starts.replace("T"," ").replace("Z"," UTC"),Callable(),"calendar")
	var reason := field(sheet,"Запись в журнале",str(change["reason"]))
	reason.name = "AdminConfirmReason"
	var send_text := "Отправить себе тест" if payload["audience"] == "test" else ("Отправить всем" if payload["audience"] == "all" else "Отправить в город")
	if not starts.is_empty():
		send_text = "Запланировать"
	var apply := push(send_text,sheet,_submit_change.bind(reason),60,"active",22)
	apply.name = "AdminApply"
	push("Вернуться к тексту",sheet,go_back,52,"quiet",20)

func _confirm() -> void:
	if confirmation_return == "notice_compose":
		_confirm_notice()
		return
	var context := card(body,Color("#101920"),Color("#263641"))
	section(PAGES.get(confirmation_return,["Управление игрой"])[0],context,"tasks")
	caption(str(change.get("label","Изменение")),context,20,MUTED,true)
	_review_space()
	var sheet := card(body,Color("#17242efc"),Color("#607e90"),20)
	sheet.add_theme_constant_override("separation",13)
	section("Проверить изменения",sheet,"tasks")
	caption("Сверь параметры перед подтверждением.",sheet,21,MUTED,true)
	var cells := pair(sheet)
	var left := card(cells,Color("#22323f"),Color("#506677"))
	caption("До",left,26,INK)
	caption(str(change.get("before","—")),left,20,MUTED,true)
	var right := card(cells,Color("#18382e"),Color("#4d856f"))
	caption("После",right,26,GREEN)
	caption(str(change.get("after","—")),right,20,INK,true)
	entry(sheet,"Кого затронет",str(change.get("audience","—")),Callable(),"friends")
	var live := change.has("method")
	entry(sheet,"Когда вступит в силу","После подтверждения сервера" if live else "Это черновик. Правила игры не изменятся.",Callable(),"calendar")
	caption("Причина изменения",sheet,22,MUTED)
	var reason := field(sheet,"Причина изменения (от 10 символов)",str(change.get("reason","")))
	reason.name = "AdminConfirmReason"
	var actions := pair(sheet)
	push("Назад",actions,go_back,63,"quiet")
	var apply := push("Применить" if live else "Сохранить черновик",actions,_submit_change.bind(reason),63,"active",20)
	apply.name = "AdminApply"

func _submit_change(reason: LineEdit) -> void:
	if write_busy:
		return
	if not change.has("method"):
		drafts[confirmation_return] = change.duplicate(true)
		var page_before := confirmation_return
		open(page_before)
		note("Черновик сохранён. Серверные правила не менялись.")
		return
	var why := reason.text.strip_edges()
	if why.length() < 10:
		note("Укажи причину изменения, минимум 10 символов",true)
		return
	var method := str(change["method"])
	if method not in ["game_owner_review_chat_report","game_owner_sanction","game_owner_set_setting","game_owner_action","game_owner_apply_rule_v1","game_owner_publish_v1","game_owner_cancel_publication_v1"]:
		return
	var args: Dictionary = change["args"].duplicate(true)
	args["p_reason"] = why
	write_busy = true
	note("Сервер проверяет действие…")
	var reply := await _rpc(method,args)
	if not _current_account():
		return
	write_busy = false
	var data: Variant = reply.get("data")
	if data is Dictionary and data.get("error") == "revision_changed":
		open(confirmation_return)
		note("Правила уже изменились. Проверь свежие значения и подтверди заново.",true)
		return
	if not reply.get("ok",false) or (data is Dictionary and data.get("ok",true) == false):
		note("Сервер не подтвердил действие. "+str(reply.get("error","Проверь состояние в журнале перед повтором.")).left(210),true)
		return
	if confirmation_return == "notice_compose":
		notice_draft.clear()
		notice_last_payload.clear()
		notice_request = ""
		var scheduled := not str(args.get("p_data",{}).get("starts_at","")).is_empty()
		open("notices")
		note("Уведомление запланировано." if scheduled else "Уведомление отправлено.")
		return
	var dest := "reports" if confirmation_return == "decision" else confirmation_return
	if dest == "reports":
		selected_report = {}
	open(dest)
	note("Действие подтверждено сервером.")
