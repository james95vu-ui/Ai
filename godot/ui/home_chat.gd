extends PanelContainer
signal messages_updated(messages: Array)

const Characters = preload("res://ui/character_avatars.gd")
const ROOMS := {"achkhoy_martan":1,"argun":2,"grozny":3,"gudermes":4,"kurchaloy":5,"oyskhara":6,"sernovodskoye":7,"shali":8,"shatoy":9,"urus_martan":10}
var game: Control
var input: LineEdit
var status: Label
var lines: Array[Label] = []
var busy := false
var pending_send: Dictionary = {}
var active_send: Dictionary = {}
var request_kind := ""
var reporting := false
var demo_messages: Array = []
var muted_authors: Array = []
var latest_messages: Array = []
var refresh_timer: Timer
var private_timer: Timer
var compact_peer: Node
var expanded := false
var private_view_active := false
var private_conversation_id := ""
var private_partner_id := ""
var private_partner_name := ""
var private_partner_avatar := ""
var private_draft := ""
var private_draft_conversation_id := ""
var private_blocked_by_me := false
var private_blocked_me := false
var private_busy := false
var private_sending := false
var common_content: VBoxContainer
var private_content: VBoxContainer
var common_tab_button: Button
var private_tab_button: Button
var private_status: Label
var private_search_input: LineEdit
var private_results: VBoxContainer
var private_inbox: VBoxContainer
var private_thread: VBoxContainer
var private_messages: VBoxContainer
var private_messages_scroll: ScrollContainer
var private_input: LineEdit
var private_block_button: Button
var private_partner_label: Label
var private_partner_portrait: TextureRect
var private_thread_message: Label
var private_login_button: Button
var private_start_panel: VBoxContainer
var private_search_results_panel: Control
var private_auth_gate: VBoxContainer
var private_authenticated_panel: VBoxContainer
var private_operation_serial := 0
var authors: Array[Label] = []
var stamps: Array[Label] = []
var portraits: Array[TextureRect] = []
var cards: Array[Control] = []
var card_messages: Array = [{}, {}, {}, {}, {}]

func setup(host: Control, large: bool = false):
	game = host
	expanded = large
	load_muted_authors()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#0a1a2deF")
	surface.border_color = Color("#437b9a")
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(14)
	surface.set_content_margin_all(18 if expanded else 5)
	add_theme_stylebox_override("panel", surface)
	if expanded:
		build_expanded()
		if private_view_active:
			enter_private_view()
		else:
			start_refresh_timer()
		return
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	var chat_icon := TextureRect.new()
	chat_icon.texture = load("res://assets/redesign/home-chat-icon.png")
	chat_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chat_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chat_icon.custom_minimum_size = Vector2(30, 24)
	header.add_child(chat_icon)
	var title := Label.new()
	title.text = "Чат города · " + game.city
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#f5d477"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	header.add_child(title)
	var private_tab := Button.new()
	private_tab.text = "Личные"
	private_tab.add_theme_font_size_override("font_size", 12)
	style_action(private_tab, false)
	private_tab.pressed.connect(open_expanded.bind(true))
	header.add_child(private_tab)
	var rules := Button.new()
	rules.text = "Правила"
	rules.add_theme_font_size_override("font_size", 13)
	style_action(rules, false)
	rules.pressed.connect(show_rules)
	header.add_child(rules)
	var expand := Button.new()
	expand.text = "Развернуть"
	expand.add_theme_font_size_override("font_size", 13)
	style_action(expand, false)
	expand.pressed.connect(open_expanded)
	header.add_child(expand)
	status = Label.new()
	status.text = "Загрузка сообщений…"
	status.add_theme_font_size_override("font_size", 12)
	status.add_theme_color_override("font_color", Color("#b9c9d4"))
	status.clip_text = true
	header.add_child(status)
	for i in range(5):
		var message := Label.new()
		message.custom_minimum_size.y = 19
		message.add_theme_font_size_override("font_size", 17)
		message.add_theme_color_override("font_color", Color("#e9f1f7"))
		message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		message.clip_text = true
		column.add_child(message)
		lines.append(message)
	var composer := HBoxContainer.new()
	composer.add_theme_constant_override("separation", 5)
	column.add_child(composer)
	input = LineEdit.new()
	input.placeholder_text = "Написать сообщение…"
	input.max_length = 1000
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.custom_minimum_size.y = 27
	input.add_theme_font_size_override("font_size", 14)
	input.text_submitted.connect(func(_value): send_message())
	composer.add_child(input)
	var smile := Button.new()
	smile.text = "☺"
	smile.tooltip_text = "Смайлики"
	smile.add_theme_font_size_override("font_size", 17)
	style_action(smile, false)
	smile.pressed.connect(show_smiles)
	composer.add_child(smile)
	var send := Button.new()
	send.text = "Отправить"
	send.add_theme_font_size_override("font_size", 13)
	style_action(send, true)
	send.pressed.connect(send_message)
	composer.add_child(send)
	start_refresh_timer()

func start_refresh_timer():
	if is_instance_valid(refresh_timer):
		refresh_timer.start()
		return
	refresh_timer = Timer.new()
	refresh_timer.wait_time = 12.0
	refresh_timer.timeout.connect(refresh_messages)
	add_child(refresh_timer)
	refresh_timer.start()
	var compact_request_in_flight := is_instance_valid(compact_peer) and bool(compact_peer.get("busy"))
	if not expanded or (latest_messages.is_empty() and not compact_request_in_flight):
		refresh_messages.call_deferred()

func build_expanded():
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var icon := TextureRect.new()
	icon.texture = load("res://assets/redesign/home-chat-icon.png")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(62, 46)
	header.add_child(icon)
	var title := Label.new()
	title.text = "Чат города"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("#f5f4fa"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "✕"
	close.tooltip_text = "Закрыть чат"
	close.custom_minimum_size = Vector2(55, 52)
	close.add_theme_font_size_override("font_size", 26)
	style_action(close, false)
	close.pressed.connect(close_expanded)
	header.add_child(close)
	var city := Label.new()
	city.text = game.city
	city.add_theme_font_size_override("font_size", 21)
	city.add_theme_color_override("font_color", Color("#f5d477"))
	column.add_child(city)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	column.add_child(tabs)
	var common := Button.new()
	common_tab_button = common
	common.text = "Общий"
	common.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	common.custom_minimum_size.y = 48
	common.add_theme_font_size_override("font_size", 22)
	style_action(common, false)
	common.add_theme_color_override("font_color", Color("#67edff"))
	common.pressed.connect(show_common_view)
	tabs.add_child(common)
	var private_tab := Button.new()
	private_tab_button = private_tab
	private_tab.text = "Личные"
	private_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	private_tab.custom_minimum_size.y = 48
	private_tab.add_theme_font_size_override("font_size", 20)
	style_action(private_tab, false)
	private_tab.pressed.connect(enter_private_view)
	tabs.add_child(private_tab)
	common_content = VBoxContainer.new()
	common_content.add_theme_constant_override("separation", 8)
	common_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(common_content)
	if private_view_active:
		common_content.hide()
	status = Label.new()
	status.text = "Загрузка сообщений…"
	status.add_theme_font_size_override("font_size", 16)
	status.add_theme_color_override("font_color", Color("#adbfcd"))
	status.clip_text = true
	common_content.add_child(status)
	for i in range(5):
		var card := PanelContainer.new()
		card.custom_minimum_size.y = 92
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color("#17334a")
		bg.border_color = Color("#527b99")
		bg.set_border_width_all(1)
		bg.set_corner_radius_all(12)
		bg.set_content_margin_all(6)
		card.add_theme_stylebox_override("panel", bg)
		common_content.add_child(card)
		cards.append(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var portrait := Characters.view("", "", 64)
		Characters.add_gold_ring(portrait)
		row.add_child(portrait)
		portraits.append(portrait)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		var top := HBoxContainer.new()
		details.add_child(top)
		var author := Label.new()
		author.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		author.add_theme_font_size_override("font_size", 20)
		author.add_theme_color_override("font_color", Color("#70eaf4"))
		author.clip_text = true
		top.add_child(author)
		authors.append(author)
		var stamp := Label.new()
		stamp.add_theme_font_size_override("font_size", 15)
		stamp.add_theme_color_override("font_color", Color("#adbfcd"))
		top.add_child(stamp)
		stamps.append(stamp)
		var menu := Button.new()
		menu.text = "⋮"
		menu.tooltip_text = "Действия с сообщением"
		menu.custom_minimum_size = Vector2(44, 38)
		menu.add_theme_font_size_override("font_size", 22)
		style_action(menu, false)
		menu.pressed.connect(show_message_actions.bind(i))
		top.add_child(menu)
		var message := Label.new()
		message.add_theme_font_size_override("font_size", 20)
		message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		message.clip_text = true
		details.add_child(message)
		lines.append(message)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	common_content.add_child(actions)
	for entry in [["Правила", show_rules], ["Жалоба", show_report_hint], ["☺", show_smiles]]:
		var action := Button.new()
		action.text = entry[0]
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.custom_minimum_size.y = 46
		action.add_theme_font_size_override("font_size", 19)
		style_action(action, false)
		action.pressed.connect(entry[1])
		actions.add_child(action)
	var composer := HBoxContainer.new()
	composer.add_theme_constant_override("separation", 8)
	common_content.add_child(composer)
	input = LineEdit.new()
	input.placeholder_text = "Написать сообщение…"
	input.max_length = 1000
	input.custom_minimum_size.y = 56
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.add_theme_font_size_override("font_size", 20)
	input.text_submitted.connect(func(_value): send_message())
	composer.add_child(input)
	var send := Button.new()
	send.text = "Отправить"
	send.custom_minimum_size = Vector2(140, 56)
	send.add_theme_font_size_override("font_size", 19)
	style_action(send, true)
	send.pressed.connect(send_message)
	composer.add_child(send)
	build_private_view(column)

func build_private_view(column: VBoxContainer):
	private_content = VBoxContainer.new()
	private_content.add_theme_constant_override("separation", 8)
	private_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	private_content.hide()
	column.add_child(private_content)
	private_status = Label.new()
	private_status.text = "Личные сообщения доступны после входа через Google"
	private_status.add_theme_font_size_override("font_size", 16)
	private_status.add_theme_color_override("font_color", Color("#d7c58d"))
	private_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	private_content.add_child(private_status)
	private_start_panel = VBoxContainer.new()
	private_start_panel.add_theme_constant_override("separation", 7)
	private_content.add_child(private_start_panel)
	private_auth_gate = VBoxContainer.new()
	private_auth_gate.add_theme_constant_override("separation", 10)
	private_auth_gate.add_child(private_note("Личные сообщения", "Подключите Google, чтобы искать игроков и вести личные переписки."))
	private_login_button = Button.new()
	private_login_button.text = "Подключить Google"
	private_login_button.custom_minimum_size.y = 52
	private_login_button.add_theme_font_size_override("font_size", 19)
	style_action(private_login_button, true)
	private_login_button.pressed.connect(open_google_login)
	private_auth_gate.add_child(private_login_button)
	private_start_panel.add_child(private_auth_gate)
	private_authenticated_panel = VBoxContainer.new()
	private_authenticated_panel.add_theme_constant_override("separation", 7)
	private_start_panel.add_child(private_authenticated_panel)
	var search_title := Label.new()
	search_title.text = "Найти игрока по нику"
	search_title.add_theme_font_size_override("font_size", 19)
	search_title.add_theme_color_override("font_color", Color("#f5d477"))
	private_authenticated_panel.add_child(search_title)
	var search_row := HBoxContainer.new()
	search_row.add_theme_constant_override("separation", 8)
	private_authenticated_panel.add_child(search_row)
	private_search_input = LineEdit.new()
	private_search_input.placeholder_text = "Введите минимум 2 буквы ника"
	private_search_input.max_length = 30
	private_search_input.custom_minimum_size.y = 48
	private_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	private_search_input.add_theme_font_size_override("font_size", 18)
	private_search_input.text_submitted.connect(func(_value): search_private_players())
	search_row.add_child(private_search_input)
	var search_button := Button.new()
	search_button.text = "Найти"
	search_button.custom_minimum_size = Vector2(100, 48)
	search_button.add_theme_font_size_override("font_size", 18)
	style_action(search_button, true)
	search_button.pressed.connect(search_private_players)
	search_row.add_child(search_button)
	private_search_results_panel = ScrollContainer.new()
	private_search_results_panel.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	private_search_results_panel.custom_minimum_size.y = 135
	private_search_results_panel.hide()
	private_authenticated_panel.add_child(private_search_results_panel)
	private_results = VBoxContainer.new()
	private_results.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	private_results.add_theme_constant_override("separation", 6)
	private_search_results_panel.add_child(private_results)
	var inbox_heading := Label.new()
	inbox_heading.text = "Последние диалоги"
	inbox_heading.add_theme_font_size_override("font_size", 19)
	inbox_heading.add_theme_color_override("font_color", Color("#f5d477"))
	private_authenticated_panel.add_child(inbox_heading)
	var inbox_scroll := ScrollContainer.new()
	inbox_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inbox_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inbox_scroll.custom_minimum_size.y = 280
	private_authenticated_panel.add_child(inbox_scroll)
	private_inbox = VBoxContainer.new()
	private_inbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	private_inbox.add_theme_constant_override("separation", 7)
	inbox_scroll.add_child(private_inbox)
	private_auth_gate.visible = str(game.online_client.user_id).is_empty()
	private_authenticated_panel.visible = not private_auth_gate.visible
	private_thread = VBoxContainer.new()
	private_thread.add_theme_constant_override("separation", 6)
	private_thread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	private_thread.hide()
	private_content.add_child(private_thread)
	var thread_header := HBoxContainer.new()
	thread_header.add_theme_constant_override("separation", 8)
	private_thread.add_child(thread_header)
	var thread_back := Button.new()
	thread_back.text = "‹ Диалоги"
	thread_back.custom_minimum_size = Vector2(130, 44)
	thread_back.add_theme_font_size_override("font_size", 17)
	style_action(thread_back, false)
	thread_back.pressed.connect(return_to_private_inbox)
	thread_header.add_child(thread_back)
	private_partner_portrait = Characters.view("", "", 42)
	thread_header.add_child(private_partner_portrait)
	private_partner_label = Label.new()
	private_partner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	private_partner_label.add_theme_font_size_override("font_size", 20)
	private_partner_label.add_theme_color_override("font_color", Color("#70eaf4"))
	private_partner_label.clip_text = true
	thread_header.add_child(private_partner_label)
	private_block_button = Button.new()
	private_block_button.custom_minimum_size = Vector2(112, 44)
	private_block_button.add_theme_font_size_override("font_size", 15)
	style_action(private_block_button, false)
	private_block_button.pressed.connect(toggle_private_block)
	thread_header.add_child(private_block_button)
	private_thread_message = Label.new()
	private_thread_message.add_theme_font_size_override("font_size", 14)
	private_thread_message.add_theme_color_override("font_color", Color("#c8d6df"))
	private_thread_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	private_thread.add_child(private_thread_message)
	private_messages_scroll = ScrollContainer.new()
	private_messages_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	private_messages_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	private_messages_scroll.custom_minimum_size.y = 260
	private_thread.add_child(private_messages_scroll)
	private_messages = VBoxContainer.new()
	private_messages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	private_messages.add_theme_constant_override("separation", 6)
	private_messages_scroll.add_child(private_messages)
	var private_composer := HBoxContainer.new()
	private_composer.add_theme_constant_override("separation", 8)
	private_thread.add_child(private_composer)
	private_input = LineEdit.new()
	private_input.placeholder_text = "Сообщение лично…"
	private_input.max_length = 1000
	private_input.custom_minimum_size.y = 52
	private_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	private_input.add_theme_font_size_override("font_size", 18)
	private_input.text_submitted.connect(func(_value): send_private_message())
	private_composer.add_child(private_input)
	var smile := Button.new()
	smile.text = "☺"
	smile.custom_minimum_size = Vector2(48, 52)
	smile.add_theme_font_size_override("font_size", 20)
	style_action(smile, false)
	smile.pressed.connect(show_smiles)
	private_composer.add_child(smile)
	var private_send := Button.new()
	private_send.text = "Отправить"
	private_send.custom_minimum_size = Vector2(126, 52)
	private_send.add_theme_font_size_override("font_size", 17)
	style_action(private_send, true)
	private_send.pressed.connect(send_private_message)
	private_composer.add_child(private_send)
	if not private_draft.is_empty():
		private_input.text = private_draft
	if private_view_active:
		common_content.hide()
		private_content.show()
		style_action(common_tab_button, false)
		style_action(private_tab_button, true)

func enter_private_view():
	if not expanded:
		open_expanded(true)
		return
	private_view_active = true
	common_content.hide()
	private_content.show()
	style_action(common_tab_button, false)
	style_action(private_tab_button, true)
	if is_instance_valid(refresh_timer):
		refresh_timer.stop()
	if not is_instance_valid(private_timer):
		private_timer = Timer.new()
		private_timer.wait_time = 12.0
		private_timer.timeout.connect(refresh_private_view)
		add_child(private_timer)
	private_timer.start()
	if not require_private_account():
		return
	if not private_conversation_id.is_empty():
		show_private_thread()
	else:
		show_private_inbox()
	refresh_private_view.call_deferred()

func show_common_view():
	private_view_active = false
	if is_instance_valid(private_timer):
		private_timer.stop()
	private_content.hide()
	common_content.show()
	style_action(common_tab_button, true)
	style_action(private_tab_button, false)
	start_refresh_timer()
	refresh_messages.call_deferred()

func show_private_inbox():
	private_conversation_id = ""
	private_partner_id = ""
	private_partner_name = ""
	private_partner_avatar = ""
	private_thread.hide()
	private_start_panel.show()
	if is_instance_valid(private_input):
		private_input.clear()

func show_private_thread():
	private_start_panel.hide()
	private_thread.show()
	private_partner_label.text = private_partner_name
	private_partner_portrait.texture = Characters.texture(private_partner_avatar, private_partner_id)
	private_partner_portrait.tooltip_text = private_partner_name
	update_private_block_controls()
	private_input.text = private_draft

func return_to_private_inbox():
	if not private_conversation_id.is_empty():
		private_draft_conversation_id = private_conversation_id
		if is_instance_valid(private_input):
			private_draft = private_input.text
	private_view_active = true
	show_private_inbox()
	refresh_private_view.call_deferred()

func build_private_row(title: String, detail: String, icon_id: String, player_id: String, action: Callable, unread: bool = false) -> Button:
	var row := Button.new()
	row.custom_minimum_size.y = 76
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_theme_font_size_override("font_size", 18)
	row.text = ("● " if unread else "") + title + "\n" + detail
	row.clip_text = true
	var avatar := Characters.texture(icon_id, player_id)
	if avatar != null:
		row.icon = avatar
		row.expand_icon = false
		row.add_theme_constant_override("icon_max_width", 44)
	style_action(row, false)
	if unread:
		var unread_style := row.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
		unread_style.bg_color = Color("#173044")
		unread_style.border_color = Color("#d6aa42")
		for state in ["normal", "hover"]:
			row.add_theme_stylebox_override(state, unread_style)
		row.add_theme_color_override("font_color", Color("#f5d477"))
	row.pressed.connect(action)
	return row

func refresh_private_view():
	if not expanded or not private_view_active or private_busy or not is_inside_tree():
		return
	if not private_conversation_id.is_empty():
		load_private_messages()
	else:
		load_private_inbox()

func load_private_inbox():
	if private_busy:
		return
	if not require_private_account():
		return
	private_busy = true
	private_status.text = "Загружаю диалоги…"
	var response: Dictionary = await game.online_client.call_rpc("game_private_conversations_v1")
	if not is_inside_tree():
		return
	private_busy = false
	if not response.ok:
		private_status.text = str(response.get("error", "Не удалось загрузить личные сообщения"))
		return
	private_status.text = "Только вы и собеседник видите эти диалоги"
	for child in private_inbox.get_children():
		private_inbox.remove_child(child)
		child.queue_free()
	var conversations: Array = response.data if response.data is Array else []
	if conversations.is_empty():
		private_inbox.add_child(private_note("Пока нет диалогов", "Найдите игрока по нику, чтобы написать первым."))
		return
	for entry in conversations:
		if not entry is Dictionary:
			continue
		var peer_id := str(entry.get("partner_id", ""))
		var peer_name := str(entry.get("partner_name", "Игрок"))
		var body := str(entry.get("last_body", ""))
		var unread := int(entry.get("unread_count", 0)) > 0
		var blocked := bool(entry.get("blocked_by_me", false)) or bool(entry.get("blocked_me", false))
		if blocked:
			body = "Переписка ограничена блокировкой"
		if body.is_empty():
			body = "Диалог создан · напишите первым"
		var button := build_private_row(peer_name, body, str(entry.get("partner_avatar_id", "")), peer_id, open_private_thread.bind(str(entry.get("conversation_id", "")), peer_id, peer_name, str(entry.get("partner_avatar_id", "")), bool(entry.get("blocked_by_me", false)), bool(entry.get("blocked_me", false))), unread)
		private_inbox.add_child(button)

func private_note(title: String, detail: String) -> Control:
	var panel := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#102738")
	bg.border_color = Color("#3d6478")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(10)
	bg.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", bg)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	panel.add_child(content)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", Color("#f5d477"))
	content.add_child(heading)
	var caption := Label.new()
	caption.text = detail
	caption.add_theme_font_size_override("font_size", 15)
	caption.add_theme_color_override("font_color", Color("#d7e3e9"))
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(caption)
	return panel

func search_private_players():
	if not require_private_account():
		return
	var query := private_search_input.text.strip_edges()
	if query.length() < 2:
		private_status.text = "Введите минимум 2 буквы ника"
		return
	if private_busy:
		private_status.text = "Подождите завершения текущего запроса"
		return
	private_busy = true
	private_status.text = "Ищу игроков…"
	var response: Dictionary = await game.online_client.call_rpc("game_private_search_players", {"p_query":query})
	if not is_inside_tree():
		return
	private_busy = false
	if not response.ok:
		private_status.text = str(response.get("error", "Не удалось найти игрока"))
		return
	for child in private_results.get_children():
		private_results.remove_child(child)
		child.queue_free()
	private_search_results_panel.show()
	var players: Array = response.data if response.data is Array else []
	if players.is_empty():
		private_results.add_child(private_note("Игрок не найден", "Проверьте написание ника и попробуйте снова."))
		private_status.text = "Результаты поиска"
		return
	private_status.text = "Выберите игрока, чтобы открыть личный диалог"
	for player in players:
		if not player is Dictionary:
			continue
		var player_id := str(player.get("player_id", ""))
		var nickname := str(player.get("nickname", "Игрок"))
		var avatar := str(player.get("avatar_id", ""))
		var row := build_private_row(nickname, "Начать личный диалог", avatar, player_id, open_private_conversation.bind(player_id, nickname, avatar))
		private_results.add_child(row)

func open_private_conversation(player_id: String, nickname: String, avatar: String):
	if not require_private_account():
		return
	if private_busy:
		return
	private_busy = true
	private_status.text = "Открываю диалог…"
	var response: Dictionary = await game.online_client.call_rpc("game_private_open_conversation", {"p_player_id":player_id})
	if not is_inside_tree():
		return
	private_busy = false
	if not response.ok:
		private_status.text = str(response.get("error", "Не удалось открыть диалог"))
		return
	private_conversation_id = str(response.data)
	if private_draft_conversation_id != private_conversation_id:
		private_draft = ""
	private_draft_conversation_id = private_conversation_id
	private_partner_id = player_id
	private_partner_name = nickname
	private_partner_avatar = avatar
	private_blocked_by_me = false
	private_blocked_me = false
	show_private_thread()
	load_private_messages()

func open_private_thread(conversation_id: String, player_id: String, nickname: String, avatar: String, blocked_by_me: bool, blocked_me: bool):
	if private_draft_conversation_id != conversation_id:
		private_draft = ""
	private_draft_conversation_id = conversation_id
	private_conversation_id = conversation_id
	private_partner_id = player_id
	private_partner_name = nickname
	private_partner_avatar = avatar
	private_blocked_by_me = blocked_by_me
	private_blocked_me = blocked_me
	show_private_thread()
	load_private_messages()

func load_private_messages():
	if private_busy or private_conversation_id.is_empty():
		return
	private_busy = true
	var requested_id := private_conversation_id
	private_status.text = "Загружаю переписку…"
	var response: Dictionary = await game.online_client.call_rpc("game_private_messages_v1", {"p_conversation_id":requested_id, "p_limit":50})
	if not is_inside_tree():
		return
	private_busy = false
	if requested_id != private_conversation_id:
		return
	if not response.ok:
		private_status.text = str(response.get("error", "Не удалось загрузить переписку"))
		return
	private_status.text = "Сообщения видны только участникам диалога"
	render_private_messages(response.data if response.data is Array else [])
	update_private_block_controls()

func render_private_messages(messages: Array):
	for child in private_messages.get_children():
		private_messages.remove_child(child)
		child.queue_free()
	var ordered := messages.duplicate()
	ordered.reverse()
	for message in ordered:
		if not message is Dictionary:
			continue
		var own := str(message.get("author", "")) == str(game.online_client.user_id)
		var card := PanelContainer.new()
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color("#25432f" if own else "#17334a")
		bg.border_color = Color("#d6b554" if own else "#527b99")
		bg.set_border_width_all(1)
		bg.set_corner_radius_all(10)
		bg.set_content_margin_all(9)
		card.add_theme_stylebox_override("panel", bg)
		private_messages.add_child(card)
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 3)
		card.add_child(content)
		var top := HBoxContainer.new()
		content.add_child(top)
		var name := Label.new()
		name.text = "Вы" if own else str(message.get("author_name", private_partner_name))
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.add_theme_font_size_override("font_size", 16)
		name.add_theme_color_override("font_color", Color("#f5d477" if own else "#70eaf4"))
		top.add_child(name)
		var time := str(message.get("created_at", ""))
		var stamp := Label.new()
		stamp.text = time.replace("T", " ").substr(11, 5) if time.length() >= 16 else ""
		stamp.add_theme_font_size_override("font_size", 13)
		stamp.add_theme_color_override("font_color", Color("#adbfcd"))
		top.add_child(stamp)
		var body := Label.new()
		body.text = str(message.get("body", "")).replace("\r", "")
		body.add_theme_font_size_override("font_size", 18)
		body.add_theme_color_override("font_color", Color("#eff4f7"))
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(body)
	await get_tree().process_frame
	if is_instance_valid(private_messages_scroll):
		private_messages_scroll.scroll_vertical = int(private_messages_scroll.get_v_scroll_bar().max_value)

func send_private_message():
	if private_conversation_id.is_empty() or private_blocked_by_me or private_blocked_me:
		private_status.text = "Отправка в этот диалог недоступна"
		return
	var draft := private_input.text
	var message := draft.strip_edges()
	if message.is_empty():
		return
	if private_busy:
		private_status.text = "Дождитесь обновления переписки; текст сохранён"
		return
	private_busy = true
	private_sending = true
	private_status.text = "Отправка…"
	var response: Dictionary = await game.online_client.call_rpc("game_private_send_message", {"p_conversation_id":private_conversation_id, "p_body":message})
	if not is_inside_tree():
		return
	private_busy = false
	private_sending = false
	if not response.ok:
		private_status.text = str(response.get("error", "Не удалось отправить сообщение"))
		return
	if private_input.text == draft:
		private_input.clear()
	private_draft = private_input.text
	private_status.text = "Сообщение отправлено"
	load_private_messages()

func toggle_private_block():
	if private_busy or private_partner_id.is_empty() or private_blocked_me:
		return
	private_busy = true
	var block := not private_blocked_by_me
	private_status.text = "Обновляю блокировку…"
	var response: Dictionary = await game.online_client.call_rpc("game_private_set_block", {"p_player_id":private_partner_id, "p_block":block})
	if not is_inside_tree():
		return
	private_busy = false
	if not response.ok:
		private_status.text = str(response.get("error", "Не удалось изменить блокировку"))
		return
	private_blocked_by_me = block
	update_private_block_controls()
	private_status.text = "Игрок заблокирован" if block else "Блокировка снята"

func update_private_block_controls():
	if not is_instance_valid(private_block_button):
		return
	private_block_button.text = "Разблокировать" if private_blocked_by_me else "Вы заблокированы" if private_blocked_me else "Заблокировать"
	private_block_button.disabled = private_blocked_me and not private_blocked_by_me
	var restricted := private_blocked_by_me or private_blocked_me
	private_input.editable = not restricted
	private_input.placeholder_text = "Диалог заблокирован" if restricted else "Сообщение лично…"
	if private_blocked_by_me:
		private_thread_message.text = "Вы заблокировали этого игрока. Снимите блокировку, чтобы продолжить переписку."
	elif private_blocked_me:
		private_thread_message.text = "Собеседник ограничил переписку. Новые сообщения пока недоступны."
	else:
		private_thread_message.text = "Только участники видят эту переписку. При необходимости можно заблокировать собеседника."

func open_google_login():
	close_expanded()
	game.call_deferred("online_page", "connect")

func require_private_account() -> bool:
	var connected := not str(game.online_client.user_id).is_empty()
	if is_instance_valid(private_auth_gate):
		private_auth_gate.visible = not connected
	if is_instance_valid(private_authenticated_panel):
		private_authenticated_panel.visible = connected
	if connected:
		return true
	private_status.text = "Личные сообщения доступны после входа через Google"
	return false

func open_expanded(open_private: bool = false):
	if is_instance_valid(game.home_chat_overlay):
		return
	if is_instance_valid(refresh_timer):
		refresh_timer.stop()
	var overlay := CanvasLayer.new()
	overlay.layer = 90
	game.home_chat_overlay = overlay
	game.add_child(overlay)
	var shade := ColorRect.new()
	shade.color = Color("#020a13c9")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(shade)
	var big_chat = load("res://ui/home_chat.gd").new()
	big_chat.name = "ExpandedHomeChat"
	big_chat.size = Vector2(760, 840)
	big_chat.latest_messages = latest_messages.duplicate(true)
	big_chat.demo_messages = demo_messages.duplicate(true)
	big_chat.compact_peer = self
	big_chat.private_view_active = open_private or private_view_active
	big_chat.private_conversation_id = private_conversation_id
	big_chat.private_partner_id = private_partner_id
	big_chat.private_partner_name = private_partner_name
	big_chat.private_partner_avatar = private_partner_avatar
	big_chat.private_draft = private_draft
	big_chat.private_draft_conversation_id = private_draft_conversation_id
	big_chat.private_blocked_by_me = private_blocked_by_me
	big_chat.private_blocked_me = private_blocked_me
	messages_updated.connect(big_chat.show_messages)
	overlay.add_child(big_chat)
	big_chat.setup(game, true)
	if big_chat.private_view_active:
		pass
	elif VisualPreview.active():
		big_chat.show_messages(big_chat.demo_messages)
	elif not big_chat.latest_messages.is_empty():
		big_chat.show_messages(big_chat.latest_messages)
	if not pending_send.is_empty():
		big_chat.pending_send = pending_send.duplicate(true)
		pending_send.clear()
		big_chat.status.text = "Сообщение ожидает отправки"
	var viewport := get_viewport()
	var layout := func():
		if not is_instance_valid(big_chat):
			return
		var view: Vector2 = viewport.get_visible_rect().size
		big_chat.scale = Vector2.ONE
		var compact_account_gate: bool = big_chat.private_view_active and str(big_chat.game.online_client.user_id).is_empty() and big_chat.private_conversation_id.is_empty()
		var private_inbox_view: bool = big_chat.private_view_active and big_chat.private_conversation_id.is_empty() and not compact_account_gate
		var panel_height := 420.0 if compact_account_gate else 780.0 if private_inbox_view else 1120.0
		big_chat.size = Vector2(minf(760.0, maxf(300.0, view.x - 24.0)), minf(panel_height, maxf(353.0, view.y - 24.0)))
		big_chat.position = (view - big_chat.size) * 0.5
	layout.call()
	viewport.size_changed.connect(layout)
	call_deferred("settle_expanded_layout", layout)
	overlay.tree_exiting.connect(func():
		if is_instance_valid(viewport) and viewport.size_changed.is_connected(layout):
			viewport.size_changed.disconnect(layout)
	)

func settle_expanded_layout(layout: Callable):
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		layout.call()

func close_expanded():
	if private_sending:
		private_status.text = "Дождитесь отправки личного сообщения"
		return
	if busy and request_kind == "send":
		status.text = "Дождитесь завершения отправки сообщения"
		return
	if is_instance_valid(compact_peer):
		var peer_input := compact_peer.get("input") as LineEdit
		if is_instance_valid(input) and is_instance_valid(peer_input):
			peer_input.text = input.text
		compact_peer.set("private_view_active", private_view_active)
		compact_peer.set("private_conversation_id", private_conversation_id)
		compact_peer.set("private_partner_id", private_partner_id)
		compact_peer.set("private_partner_name", private_partner_name)
		compact_peer.set("private_partner_avatar", private_partner_avatar)
		compact_peer.set("private_draft", private_input.text if is_instance_valid(private_input) else private_draft)
		compact_peer.set("private_draft_conversation_id", private_draft_conversation_id)
		compact_peer.set("private_blocked_by_me", private_blocked_by_me)
		compact_peer.set("private_blocked_me", private_blocked_me)
		if not pending_send.is_empty():
			compact_peer.call("accept_pending_send", pending_send)
			pending_send.clear()
	if is_instance_valid(game.home_chat_overlay):
		game.home_chat_overlay.queue_free()
		game.home_chat_overlay = null
	if is_instance_valid(compact_peer):
		compact_peer.call("start_refresh_timer")
		if VisualPreview.active():
			compact_peer.call("show_messages", demo_messages)
		else:
			compact_peer.call_deferred("refresh_messages")

func handle_back_action() -> bool:
	if private_view_active and is_instance_valid(private_thread) and private_thread.visible:
		return_to_private_inbox()
		return true
	return false

func style_action(action: Button, gold: bool):
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#d9aa3b") if gold else Color("#122b3b")
	box.border_color = Color("#f5d477") if gold else Color("#416884")
	box.set_border_width_all(1)
	box.set_corner_radius_all(7)
	box.set_content_margin_all(4)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		action.add_theme_stylebox_override(state, box)
	action.add_theme_color_override("font_color", Color("#211908") if gold else Color("#d9e8ef"))
	action.add_theme_color_override("font_disabled_color", Color("#82919d"))

func open_full_chat():
	if expanded:
		close_expanded()
	game.online_page("chat")

func show_report_hint():
	status.text = "Нажмите ⋮ рядом с сообщением и выберите «Пожаловаться»"

func show_rules():
	var dialog := AcceptDialog.new()
	dialog.title = "Правила чата"
	dialog.dialog_text = "Общайтесь уважительно. Не отправляйте спам и оскорбления. На неподходящее сообщение можно пожаловаться в полном чате."
	dialog.ok_button_text = "Понятно"
	add_child(dialog)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(420, 200))

func show_smiles():
	var menu := PopupMenu.new()
	var smiles := ["😀", "😊", "👍", "❤️", "🎉"]
	for i in range(smiles.size()):
		menu.add_item(smiles[i], i)
	menu.id_pressed.connect(func(id: int):
		if id >= 0 and id < smiles.size():
			var target := private_input if expanded and private_view_active and is_instance_valid(private_input) and is_instance_valid(private_thread) and private_thread.visible else input
			target.insert_text_at_caret(smiles[id])
			target.grab_focus()
	)
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup_centered()

func show_message_actions(index: int):
	if index < 0 or index >= card_messages.size() or card_messages[index].is_empty():
		return
	var message: Dictionary = card_messages[index]
	var author := str(message.get("author", ""))
	if author.is_empty() or author == str(game.online_client.user_id) or (VisualPreview.active() and author == "preview-self"):
		return
	var menu := PopupMenu.new()
	add_child(menu)
	menu.add_item("Скрыть участника", 0)
	menu.add_item("Написать лично", 2)
	if int(message.get("message_id", 0)) > 0:
		menu.add_item("Пожаловаться", 1)
	menu.id_pressed.connect(func(id: int):
		if id == 0:
			mute_author(author)
		elif id == 1:
			open_report(int(message.get("message_id", 0)))
		elif id == 2:
			start_private_from_public(author, str(message.get("author_name", "Игрок")), str(message.get("avatar_id", "")))
	)
	menu.popup_hide.connect(menu.queue_free)
	menu.popup_centered()

func start_private_from_public(player_id: String, nickname: String, avatar: String):
	if player_id.is_empty() or player_id == str(game.online_client.user_id):
		return
	if not expanded:
		open_expanded(true)
		if is_instance_valid(game.home_chat_overlay):
			var chat: Node = game.home_chat_overlay.get_node_or_null("ExpandedHomeChat")
			if is_instance_valid(chat):
				chat.call("open_private_conversation", player_id, nickname, avatar)
		return
	enter_private_view()
	open_private_conversation(player_id, nickname, avatar)

func mute_author(author: String):
	if author.is_empty() or author in muted_authors:
		return
	var updated := read_muted_authors()
	if author in updated:
		muted_authors = updated
		return
	updated.append(author)
	var file := FileAccess.open("user://chat_mutes.json", FileAccess.WRITE)
	if file == null:
		status.text = "Не удалось сохранить список скрытых участников"
		return
	file.store_string(JSON.stringify(updated))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		status.text = "Не удалось сохранить список скрытых участников"
		return
	muted_authors = updated
	if VisualPreview.active():
		show_messages(demo_messages)
	else:
		refresh_messages()

func read_muted_authors() -> Array:
	if not FileAccess.file_exists("user://chat_mutes.json"):
		return []
	var mute_file := FileAccess.open("user://chat_mutes.json", FileAccess.READ)
	if mute_file == null:
		return []
	var stored: Variant = JSON.parse_string(mute_file.get_as_text())
	mute_file.close()
	if not stored is Array:
		return []
	var result: Array = []
	for author in stored:
		if author is String and not author.is_empty() and author not in result:
			result.append(author)
	return result

func load_muted_authors():
	muted_authors = read_muted_authors()

func accept_pending_send(message_data: Dictionary):
	if pending_send.is_empty():
		pending_send = message_data.duplicate(true)
		if is_instance_valid(status):
			status.text = "Сообщение ожидает отправки"
	else:
		if is_instance_valid(status):
			status.text = "Сначала отправится предыдущее сообщение"

func open_report(message_id: int):
	if message_id <= 0 or reporting:
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Жалоба на сообщение"
	dialog.dialog_text = "Опишите причину от 15 до 1000 символов."
	dialog.ok_button_text = "Отправить"
	dialog.cancel_button_text = "Отмена"
	var reason := LineEdit.new()
	reason.placeholder_text = "Причина жалобы"
	reason.max_length = 1000
	reason.custom_minimum_size = Vector2(300, 50)
	dialog.add_child(reason)
	add_child(dialog)
	dialog.get_ok_button().disabled = true
	reason.text_changed.connect(func(value: String):
		dialog.get_ok_button().disabled = value.strip_edges().length() < 15
	)
	dialog.confirmed.connect(func():
		var value := reason.text.strip_edges()
		if value.length() < 15:
			status.text = "Причина жалобы: не менее 15 символов"
		else:
			submit_report(message_id, value)
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(420, 230))

func submit_report(message_id: int, reason: String):
	if reporting or message_id <= 0 or reason.length() < 15:
		return
	if VisualPreview.active():
		status.text = "Жалоба недоступна в предпросмотре"
		return
	reporting = true
	status.text = "Отправка жалобы…"
	var response: Dictionary = await game.online_client.call_rpc("game_report_public_message", {"p_message_id": message_id, "p_reason": reason})
	if not is_inside_tree():
		return
	reporting = false
	status.text = "Жалоба отправлена" if response.ok else str(response.get("error", "Не удалось отправить жалобу"))

func refresh_messages():
	if busy or not is_inside_tree():
		return
	if not expanded and is_instance_valid(game.home_chat_overlay):
		return
	if not game.text_chat_enabled:
		status.text = "Текстовый чат выключен в настройках"
		return
	if VisualPreview.active():
		show_messages(demo_messages)
		return
	var room_id := int(ROOMS.get(game.city_server_id(game.city), 0))
	if room_id == 0:
		status.text = "Чат города недоступен"
		return
	busy = true
	request_kind = "refresh"
	var response: Dictionary = await game.online_client.call_rpc("game_chat_messages_v2", {"p_room_id":room_id, "p_limit":30})
	if not is_inside_tree():
		return
	busy = false
	request_kind = ""
	if room_id != int(ROOMS.get(game.city_server_id(game.city), 0)):
		status.text = "Город изменился, обновляю чат"
		refresh_messages.call_deferred()
		return
	if not response.ok or not response.data is Array:
		status.text = str(response.get("error", "Не удалось загрузить чат"))
		dispatch_pending_send.call_deferred()
		return
	show_messages(response.data)
	dispatch_pending_send.call_deferred()

func show_messages(messages: Array):
	latest_messages = messages.duplicate(true)
	load_muted_authors()
	for i in range(lines.size()):
		lines[i].text = ""
		if expanded:
			authors[i].text = ""
			stamps[i].text = ""
			card_messages[i] = {}
			cards[i].hide()
	var ordered: Array = []
	for message in messages:
		if message is Dictionary and str(message.get("author", "")) not in muted_authors:
			ordered.append(message)
	ordered.reverse()
	var start := maxi(0, ordered.size() - 5)
	for i in range(start, ordered.size()):
		var message: Variant = ordered[i]
		if message is Dictionary:
			var content := str(message.get("body", "")).replace("\n", " ").replace("\r", " ")
			var index := i - start
			if expanded:
				card_messages[index] = message.duplicate(true)
				cards[index].show()
				authors[index].text = str(message.get("author_name", "Игрок"))
				stamps[index].text = str(message.get("created_at", "")).replace("T", " ").substr(11, 5)
				portraits[index].texture = Characters.texture(str(message.get("avatar_id", "")), str(message.get("author", "")))
				lines[index].text = content
			else:
				lines[index].text = "%s: %s" % [str(message.get("author_name", "Игрок")), content]
	status.text = "Общий чат" if not ordered.is_empty() else "Пока нет сообщений"
	messages_updated.emit(messages)

func send_message():
	if not is_inside_tree() or not game.text_chat_enabled:
		return
	var original_text := input.text
	var message := input.text.strip_edges()
	if message.is_empty():
		return
	if VisualPreview.active():
		var author := str(game.online_client.user_id)
		if author.is_empty():
			author = "preview-self"
		demo_messages.push_front({"author":author, "author_name":game.nickname, "avatar_id":game.avatar_id, "body":message})
		input.clear()
		show_messages(demo_messages)
		return
	var room_id := int(ROOMS.get(game.city_server_id(game.city), 0))
	if room_id == 0:
		status.text = "Чат города недоступен"
		return
	var request := {"message":message, "room_id":room_id, "draft":original_text}
	if busy:
		if request_kind != "refresh":
			status.text = "Сообщение уже отправляется"
			return
		if not active_send.is_empty() and active_send == request:
			status.text = "Сообщение уже отправляется"
			return
		if not pending_send.is_empty():
			status.text = "Дождитесь отправки ожидающего сообщения"
			return
		pending_send = request
		status.text = "Сообщение отправится после обновления"
		return
	await send_message_snapshot(request)

func send_message_snapshot(request: Dictionary):
	if not is_inside_tree() or busy or request.is_empty():
		return
	var room_id := int(request.get("room_id", 0))
	if room_id == 0 or room_id != int(ROOMS.get(game.city_server_id(game.city), 0)):
		status.text = "Сообщение не отправлено: город изменился"
		return
	active_send = request.duplicate(true)
	busy = true
	request_kind = "send"
	var response: Dictionary = await game.online_client.call_rpc("game_public_send_message", {"p_room_id":room_id, "p_body":str(request.get("message", ""))})
	if not is_inside_tree():
		return
	busy = false
	request_kind = ""
	active_send.clear()
	if not response.ok:
		status.text = str(response.get("error", "Не удалось отправить сообщение"))
	else:
		status.text = "Сообщение отправлено"
	if response.ok and input.text == str(request.get("draft", "")):
		input.clear()
	if not pending_send.is_empty():
		dispatch_pending_send.call_deferred()
	elif response.ok:
		refresh_messages.call_deferred()

func dispatch_pending_send():
	if busy or pending_send.is_empty() or not is_inside_tree():
		return
	var request := pending_send.duplicate(true)
	pending_send.clear()
	if int(request.get("room_id", 0)) != int(ROOMS.get(game.city_server_id(game.city), 0)):
		status.text = "Сообщение не отправлено: город изменился"
		return
	send_message_snapshot(request)
