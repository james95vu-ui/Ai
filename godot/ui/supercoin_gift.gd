extends Control

const SIZE := Vector2(852,1846)
const ART_PATH := "res://ui/supercoin_gift_plate.webp"
const CONFIG := "user://supercoin_gift_pending.cfg"
const VERIFY := "game_super_gift_verify_v1"
const SEND := "game_super_gift_send_v1"
const MIN_AMOUNT := 100
const CREAM := Color("#fff1d2")
const GOLD := Color("#ffcd4e")
const RANKS := preload("res://ui/player_ranks.gd")
const CHARACTERS := preload("res://ui/character_avatars.gd")
const COSMETICS := preload("res://ui/cosmetics.gd")
const Appearance := preload("res://ui/game_appearance.gd")

var game: Node
var actor := ""
var panel: Control
var area: ColorRect
var font: Font
var nickname: LineEdit
var balance_text: Label
var amount_text: LineEdit
var feedback: Label
var minimum_hint: Label
var quota_text: Label
var player_name: Label
var player_level: Label
var player_details: Label
var player_rank: Label
var player_found: Label
var portrait: Control
var verify_button: Button
var send_button: Button
var action_hint: Label
var plus: Button
var minus: Button
var busy := false
var ticket := ""
var pending := {}
var recipient := {}
var balance := -1
var remaining := -1
var operation_revision := 0
var minimum_amount := MIN_AMOUNT
var daily_limit := 1000
var wallet_current := false
var wallet_loading := false
var wallet_issue := ""
var wallet_retry := Timer.new()
var retry_delay := 3.0
var wallet_bootstrap_attempted := false
var quota_style := StyleBoxFlat.new()

func setup(owner_game: Node) -> void:
	game = owner_game
	actor = str(game.online_client.user_id)
	if not actor.is_empty() and actor == game.personal_wallet_account_id and game.server_super_ready:
		balance = game.server_super_balance
	wallet_retry.one_shot = true
	wallet_retry.timeout.connect(refresh_balance)
	add_child(wallet_retry)
	name = "SupercoinGift"
	font = game.get_profile_bold_font()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	game.register_window_sound(layer)
	area = ColorRect.new()
	area.color = Color("#031019")
	layer.add_child(area)
	area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = Control.new()
	panel.size = SIZE
	area.add_child(panel)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.texture = load(ART_PATH) as Texture2D
	art.set_meta("appearance_plate","gift")
	art.size = SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(art)
	build_light_art(art.texture)
	preload("res://ui/tap_reference.gd").add_glass_region(panel,Rect2(622,55,201,59),23)
	area.resized.connect(fit)
	fit()
	var back := hit("GiftBack","Назад в профиль",Rect2(18,30,248,96),game.profile_page)
	Appearance.wallet_action(back,"‹ Профиль",font,29)
	balance_text = caption("GiftSuperBalance",Rect2(689,48,128,64),30)
	balance_text.set_meta("keep_original_appearance",true)
	nickname = input("GiftNickname",Rect2(88,550,458,68),42)
	nickname.placeholder_text = "Ник игрока"
	nickname.max_length = 32
	nickname.text_changed.connect(_nick_changed)
	nickname.text_submitted.connect(func(_value: String): verify_recipient())
	verify_button = hit("GiftVerify","Проверить ник",Rect2(585,538,208,88),verify_recipient)
	Appearance.wallet_action(verify_button,"Проверить",font,29)
	player_found = caption("GiftPlayerFound",Rect2(263,662,470,40),29,GOLD,false)
	player_name = caption("GiftPlayerName",Rect2(263,705,265,50),39,CREAM,false)
	player_level = caption("GiftPlayerLevel",Rect2(548,706,214,47),27)
	player_level.set_meta("keep_original_appearance",true)
	player_details = caption("GiftPlayerDetails",Rect2(263,749,498,31),24,CREAM,false)
	player_rank = caption("GiftPlayerRank",Rect2(263,780,498,34),24,CREAM,false)
	amount_text = input("GiftAmount",Rect2(388,974,216,94),77)
	amount_text.alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount_text.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	amount_text.max_length = 6
	amount_text.set_meta("keep_original_appearance",true)
	amount_text.text = str(MIN_AMOUNT)
	amount_text.text_changed.connect(func(_value: String): render_buttons())
	minus = hit("GiftLess","Уменьшить сумму",Rect2(81,955,125,124),change_amount.bind(-1))
	plus = hit("GiftMore","Увеличить сумму",Rect2(646,955,125,124),change_amount.bind(1))
	Appearance.wallet_action(minus,"−",font,57)
	Appearance.wallet_action(plus,"+",font,57)
	# The daily quota on the illustration is not a source of truth.
	var quota_background := Panel.new()
	quota_background.position = Vector2(150,1089)
	quota_background.size = Vector2(552,44)
	quota_background.mouse_filter = Control.MOUSE_FILTER_IGNORE

	quota_style.bg_color = Color("#171a1d")
	quota_style.set_corner_radius_all(8)
	quota_background.add_theme_stylebox_override("panel",quota_style)
	quota_background.set_meta("keep_original_appearance",true)
	panel.add_child(quota_background)
	quota_text = caption("GiftDailyLimit",Rect2(150,1089,552,44),27)
	quota_text.set_meta("keep_original_appearance",true)
	send_button = hit("GiftSend","Отправить подарок",Rect2(51,1150,751,160),send_gift)
	Appearance.wallet_action(send_button,"Перевести",font,48,true)
	action_hint = caption("GiftActionHint",Rect2(76,658,700,140),32)
	action_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback = caption("GiftFeedback",Rect2(58,1375,736,112),30)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.set_meta("keep_original_appearance",true)
	minimum_hint = caption("GiftMinimum",Rect2(58,1375,736,112),30,GOLD)
	minimum_hint.set_meta("keep_original_appearance",true)
	minimum_hint.text = "Минимальная сумма — 100 супермонет"
	var config := ConfigFile.new()
	if not actor.is_empty() and not VisualPreview.active() and config.load(CONFIG) == OK:
		var stored: Variant = config.get_value("pending",actor,{})
		if stored is Dictionary and stored.has("request") and stored.has("ticket") and stored.get("recipient") is Dictionary:
			pending = stored
			recipient = pending.recipient
			ticket = str(pending.ticket)
			nickname.text = str(recipient.get("nickname",""))
			amount_text.text = str(pending.amount)
			feedback.text = "Повторите запрос, чтобы узнать результат перевода. Списание не повторится."
	if VisualPreview.active():
		recipient = {"nickname":"Горец","avatar_id":"m_18_21_1","city":"Грозный","rank_index":3,"level":12}
		nickname.text = "Горец"
		ticket = "preview"
		balance = 12450
		remaining = 1000
		wallet_current = true
	render()
	if not VisualPreview.active():
		refresh_balance()

func build_light_art(artwork: Texture2D) -> void:
	var light := Appearance.wallet_light_surface(panel,Rect2(31,428,790,924),game.appearance_mode == Appearance.WHITE,Vector2(15,19))
	Appearance.wallet_light_caption(light,"Получатель",Rect2(39,44,292,60),font,44)
	Appearance.wallet_light_caption(light,"Сумма перевода",Rect2(95,447,600,70),font,48)
	Appearance.wallet_light_detail(light,Rect2(36,404,718,23))
	Appearance.wallet_light_field(light,Rect2(26,110,517,99))
	Appearance.wallet_light_field(light,Rect2(189,529,411,124))
	Appearance.wallet_light_coin(light,artwork,Rect2i(295,980,80,80),Rect2(266,554,78,78))

func fit() -> void:
	var ratio := minf(area.size.x / SIZE.x,area.size.y / SIZE.y)
	panel.scale = Vector2.ONE * ratio
	panel.position = (area.size-SIZE*ratio)*0.5

func caption(id: String, region: Rect2, px: int, color: Color = CREAM, centered: bool = true) -> Label:
	var field := Label.new()
	field.name = id
	field.position = region.position
	field.size = region.size
	field.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	field.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	field.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.add_theme_font_override("font",font)
	field.add_theme_font_size_override("font_size",px)
	field.add_theme_color_override("font_color",color)
	panel.add_child(field)
	return field

func input(id: String, region: Rect2, px: int) -> LineEdit:
	var field := LineEdit.new()
	field.name = id
	field.position = region.position
	field.size = region.size
	field.add_theme_font_override("font",font)
	field.add_theme_font_size_override("font_size",px)
	field.add_theme_constant_override("minimum_character_width",0)
	field.add_theme_color_override("font_color",CREAM)
	field.add_theme_color_override("font_placeholder_color",Color("#cfbf93"))
	for state in ["normal","focus","read_only"]:
		field.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	panel.add_child(field)
	return field

func hit(id: String, accessible: String, region: Rect2, callback: Callable) -> Button:
	var field := Button.new()
	field.name = id
	field.accessibility_name = accessible
	field.position = region.position
	field.size = region.size
	for state in ["normal","focus","hover","pressed","disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"hover":Color("#fff6c724"),"pressed":Color("#fff6c736"),"disabled":Color("#00000059"),"focus":Color("#fff6c726")}.get(state,Color.TRANSPARENT)
		style.set_corner_radius_all(23)
		field.add_theme_stylebox_override(state,style)
	field.pressed.connect(callback)
	panel.add_child(field)
	return field

func _nick_changed(_value: String) -> void:
	ticket = ""
	recipient = {}
	feedback.text = ""
	render()

func change_amount(step: int) -> void:
	amount_text.text = str(clampi(amount_text.text.to_int()+step,minimum_amount,daily_limit))
	render_buttons()

func render() -> void:
	if is_instance_valid(portrait):
		portrait.queue_free()
	player_found.text = "" if recipient.is_empty() else ("Это вы" if recipient.get("is_self",false) else "Игрок найден")
	player_name.text = str(recipient.get("nickname",""))
	var name_width := font.get_string_size(player_name.text,HORIZONTAL_ALIGNMENT_LEFT,-1,39).x
	player_level.position.x = 263.0 + clampf(name_width + 26.0,145.0,295.0)
	player_level.text = "" if recipient.is_empty() else "Уровень %d" % int(recipient.get("level",1))
	player_level.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	if not recipient.is_empty():
		var badge := StyleBoxFlat.new()
		badge.bg_color = Color("#071a18")
		badge.border_color = GOLD
		badge.set_border_width_all(3)
		badge.set_corner_radius_all(24)
		player_level.add_theme_stylebox_override("normal",badge)
		var rank := clampi(int(recipient.get("rank_index",0)),0,RANKS.NAMES.size()-1)
		var city := str(recipient.get("city",""))
		player_details.text = city
		player_rank.text = "Звание: " + RANKS.NAMES[rank]
		var rank_px := 24
		while rank_px > 16 and font.get_string_size(player_rank.text,HORIZONTAL_ALIGNMENT_LEFT,-1,rank_px).x > player_rank.size.x - 4.0:
			rank_px -= 1
		player_rank.add_theme_font_size_override("font_size",rank_px)
		if recipient.get("is_self",false):
			portrait = game.cosmetic_portrait(156)
		else:
			var recipient_avatar := str(recipient.get("avatar_id",""))
			portrait = COSMETICS.portrait(CHARACTERS.view(recipient_avatar,"",156),156,"tower_keeper" if CHARACTERS.valid(recipient_avatar) else "",false)
		portrait.position = Vector2(67,661)
		panel.add_child(portrait)
	else:
		player_details.text = ""
		player_rank.text = ""
	var exact: String = "—" if balance < 0 else game.format_number(balance)
	balance_text.text = game.compact_balance(exact)
	balance_text.accessibility_name = exact
	var px := 30
	while px > 16 and font.get_string_size(balance_text.text,HORIZONTAL_ALIGNMENT_CENTER,-1,px).x > 124:
		px -= 1
	balance_text.add_theme_font_size_override("font_size",px)
	render_buttons()

func render_buttons() -> void:
	var amount := amount_text.text.to_int() if amount_text.text.is_valid_int() else 0
	var retry := not pending.is_empty()
	send_button.text = ("Проверяем перевод…" if busy else "Проверить перевод") if retry else "Перевести"
	send_button.accessibility_name = send_button.text
	action_hint.visible = recipient.is_empty() and not retry
	action_hint.text = "Введите ник игрока и нажмите «Проверить»." if nickname.text.strip_edges().is_empty() else "Нажмите «Проверить», чтобы подтвердить получателя."
	nickname.editable = not busy and not retry
	amount_text.editable = not busy and not retry
	verify_button.disabled = busy or retry or wallet_loading or not wallet_current or nickname.text.strip_edges().is_empty()
	minus.disabled = busy or retry or amount <= minimum_amount
	plus.disabled = busy or retry or amount >= daily_limit
	var below_minimum := amount_text.text.is_valid_int() and amount < minimum_amount
	minimum_hint.text = "Минимальная сумма — %s супермонет" % game.format_number(minimum_amount)
	minimum_hint.visible = below_minimum and not retry
	feedback.visible = not minimum_hint.visible
	var short_balance := balance >= 0 and amount > balance
	var over_limit := remaining >= 0 and amount > remaining
	var light: bool = game.appearance_mode == Appearance.WHITE
	quota_style.bg_color = Color("#dce4ef") if light else Color("#171a1d")
	quota_text.add_theme_color_override("font_color", (Color("#172327") if light else CREAM) if wallet_current else (Color("#694215") if light else GOLD))
	if retry:
		quota_text.text = "Перевод ждёт подтверждения"
	elif wallet_current:
		quota_text.text = "Лимит: %s супермонет в день" % game.format_number(daily_limit)
	elif actor.is_empty():
		quota_text.text = "Войдите в аккаунт"
	elif wallet_loading:
		quota_text.text = "Проверяем кошелёк…"
	elif wallet_issue == "wallet_unavailable":
		quota_text.text = "Подключаем кошелёк…"
	elif not wallet_retry.is_stopped():
		quota_text.text = "Нет связи · повторяем проверку"
	else:
		quota_text.text = "Кошелёк недоступен"
	var px := 77
	while px > 35 and font.get_string_size(amount_text.text,HORIZONTAL_ALIGNMENT_CENTER,-1,px).x > amount_text.size.x - 6.0:
		px -= 1
	amount_text.add_theme_font_size_override("font_size",px)
	var amount_ink := Color("#172327") if game.appearance_mode == 1 else CREAM
	amount_text.add_theme_color_override("font_color",Color("#ff263b") if below_minimum or short_balance or over_limit else amount_ink)
	var blocked := ""
	if not retry and not busy and not ticket.is_empty():
		if short_balance:
			blocked = "Недостаточно супермонет для этой суммы."
		elif over_limit:
			blocked = "Доступно сегодня: %s супермонет." % game.format_number(remaining)
	feedback.visible = not minimum_hint.visible
	if not blocked.is_empty():
		minimum_hint.text = blocked
		minimum_hint.show()
		feedback.hide()
	send_button.disabled = busy or (not retry and (wallet_loading or not wallet_current or ticket.is_empty() or recipient.get("is_self",false) or amount < minimum_amount or amount > daily_limit or balance < 0 or remaining < 0 or short_balance or over_limit))

func live() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and actor == str(game.online_client.user_id)

func refresh_balance() -> void:
	if not live() or actor.is_empty() or busy or wallet_loading or not pending.is_empty():
		return
	wallet_loading = true
	var revision := operation_revision
	render_buttons()
	var response: Dictionary = await game.online_client.call_rpc(VERIFY)
	if not live():
		return
	wallet_loading = false
	if revision != operation_revision or busy:
		return
	var result: Variant = response.get("data",{})
	if response.get("ok",false) and result is Dictionary and result.get("ok") == true and accept_wallet_status(result):
		wallet_retry.stop()
		retry_delay = 3.0
	else:
		mark_wallet_unavailable(response,result)
	render()

func valid_wallet_status(data: Dictionary) -> bool:
	var confirmed := str(data.get("super_balance",""))
	var quota: Variant = data.get("remaining")
	return confirmed.is_valid_int() and confirmed.to_int() >= 0 \
		and (quota is int or quota is float) and quota >= 0 and quota <= 100000 and quota == floor(quota)

func accept_wallet_status(data: Dictionary) -> bool:
	if not valid_wallet_status(data):
		return false
	apply_status(data)
	game.read_confirmed_super_balance(data.super_balance,actor)
	wallet_current = true
	wallet_issue = ""
	return true

func mark_wallet_unavailable(response: Dictionary, result: Variant) -> void:
	wallet_current = false
	ticket = ""
	recipient = {}
	wallet_issue = str(result.get("error","network")) if result is Dictionary else "network"
	var http := int(response.get("http_status",0))
	if wallet_issue == "wallet_unavailable" and not wallet_bootstrap_attempted:
		wallet_bootstrap_attempted = true
		game.ensure_server_wallet.call_deferred(actor,true)
	# Retry the status read only. Sending or checking an uncertain transfer stays manual.
	if wallet_issue == "wallet_unavailable" or http in [0,401,408,429] or http >= 500:
		wallet_retry.start(retry_delay)
		retry_delay = minf(retry_delay * 2.0,30.0)
	else:
		wallet_retry.stop()
		feedback.text = error_text(wallet_issue)


func apply_status(data: Dictionary) -> void:
	var previous_min := minimum_amount
	daily_limit = clampi(int(data.get("daily_limit",daily_limit)),1,100000)
	minimum_amount = clampi(int(data.get("minimum",minimum_amount)),1,daily_limit)
	if not amount_text.has_focus() and amount_text.text.to_int()==previous_min and pending.is_empty():
		amount_text.text = str(minimum_amount)
	if data.has("super_balance"):
		balance = int(data.super_balance)
	if data.has("remaining"):
		remaining = int(data.remaining)

func verify_recipient() -> void:
	var query := nickname.text.strip_edges()
	if query.is_empty() or busy or not wallet_current or wallet_loading or not pending.is_empty() or VisualPreview.active() or actor.is_empty():
		return
	operation_revision += 1
	busy = true
	ticket = ""
	recipient = {}
	feedback.text = "Проверяем ник…"
	render()
	var response: Dictionary = await game.online_client.call_rpc(VERIFY,{"p_nickname":query})
	if not live():
		return
	busy = false
	var result: Variant = response.get("data",{})
	if response.get("ok",false) and result is Dictionary and result.get("ok",false) and result.get("recipient") is Dictionary and accept_wallet_status(result):
		recipient = result.recipient
		ticket = "" if recipient.get("is_self",false) else str(result.get("ticket",""))
		feedback.text = "Себе переводить нельзя." if recipient.get("is_self",false) else "Сегодня доступно: %s из %s" % [game.format_number(remaining),game.format_number(daily_limit)]
	else:
		var reason := str(result.get("error","network")) if result is Dictionary else "network"
		if reason in ["network","wallet_unavailable"]:
			mark_wallet_unavailable(response,result)
		else:
			feedback.text = error_text(reason)
	render()

func save_pending(entry: Dictionary) -> bool:
	var config := ConfigFile.new()
	var loaded := config.load(CONFIG)
	if loaded != OK and loaded != ERR_FILE_NOT_FOUND:
		return false
	if entry.is_empty():
		if config.has_section_key("pending",actor):
			config.erase_section_key("pending",actor)
	else:
		config.set_value("pending",actor,entry)
	var temp := CONFIG + ".tmp"
	if config.save(temp) != OK or DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(CONFIG)) != OK:
		return false
	pending = entry
	return true

func send_gift() -> void:
	if busy or send_button.disabled or VisualPreview.active() or actor.is_empty():
		return
	if pending.is_empty():
		var entry := {"request":game.new_personal_request_uuid(),"ticket":ticket,
			"recipient":recipient.duplicate(),"amount":amount_text.text.to_int()}
		if not save_pending(entry):
			feedback.text = "Не удалось сохранить запрос. Перевод не отправлен."
			return
	operation_revision += 1
	var request := pending.duplicate()
	busy = true
	feedback.text = "Отправляем перевод…"
	render_buttons()
	var response: Dictionary = await game.online_client.call_rpc(SEND,{"p_ticket":request.ticket,
		"p_amount":request.amount,"p_request":request.request})
	if not live():
		return
	busy = false
	var result: Variant = response.get("data",{})
	if not response.get("ok",false) or not result is Dictionary or not result.get("ok") is bool:
		feedback.text = "Повторите запрос, чтобы узнать результат перевода. Списание не повторится."
		render()
		return
	if result.ok and (int(result.get("amount",-1)) != int(request.amount) or not valid_wallet_status(result)):
		feedback.text = "Результат не подтверждён. Повторите запрос."
		render()
		return
	if not save_pending({}):
		feedback.text = "Не удалось сохранить результат. Нажми «Проверить перевод»."
		render()
		return
	if result.ok:
		ticket = ""
		accept_wallet_status(result)
		game.load_periodic_tasks_status.call_deferred(actor,game.personal_wallet_request_generation)
		feedback.text = "Отправлено: %s. Осталось сегодня: %s." % [game.format_number(int(request.amount)),game.format_number(remaining)]
	else:
		if result.get("error") in ["verify_again","request_conflict","insufficient_balance","wallet_unavailable"]:
			ticket = ""
			recipient = {}
		feedback.text = error_text(str(result.get("error","network")))
		if result.get("error") == "wallet_unavailable":
			mark_wallet_unavailable(response,result)
		elif result.get("error") == "insufficient_balance":
			refresh_balance()
	render()

func error_text(code: String) -> String:
	match code:
		"not_found": return "Игрок с таким ником не найден."
		"self": return "Нельзя отправить перевод самому себе."
		"wallet_unavailable": return "Серверный кошелёк недоступен."
		"insufficient_balance": return "Недостаточно супермонет."
		"daily_limit": return "Достигнут дневной лимит. Доступно: %d." % remaining
		"verify_again","request_conflict": return "Проверьте ник заново."
		"minimum_amount": return "Минимум: %s супермонет." % game.format_number(minimum_amount)
		"invalid_nickname": return "Проверьте написание ника."
		_: return "Сервер не ответил. Попробуйте ещё раз."
