extends VBoxContainer

const ART_SIZE := Vector2(852,1846)
const RATE_HINT_HEIGHT := 56.0
const REFERENCE_SIZE := ART_SIZE + Vector2(0,RATE_HINT_HEIGHT)
const LOCK_ROW_SHIFT := 64.0 + RATE_HINT_HEIGHT
const ART_PATH := "res://ui/city_exchange_plate.webp"
const PENDING_FILE := "user://city_super_exchange_pending.cfg"
const STATUS_RPC := "game_city_super_exchange_status_v1"
const EXCHANGE_RPC := "game_city_super_exchange_v2"
const LEGACY_EXCHANGE_RPC := "game_city_super_exchange_v1"
const OnlineClient = preload("res://online/client.gd")
const Appearance = preload("res://ui/game_appearance.gd")
const QUOTE_RETRY_MS := 6000
const INK := Color("#fff1cc")
const GOLD := Color("#ffdf71")
const CYAN := Color("#76efff")
const INSUFFICIENT_RED := Color("#ff263b")

var page: Node
var game: Node
var actor := ""
var quote: Dictionary = {}
var quote_current := false
var pending: Dictionary = {}
var busy := false
var feedback := ""
var rate_refresh_at := 0
var rate_retry_at := 0
var remaining_units := 0
var units := 1
var min_units := 1
var max_units := 0

var display: Control
var backdrop: ColorRect
var font: Font
var balance_super: Label
var balance_city: Label
var rate_label: Label
var time_label: Label
var debit_label: Label
var credit_label: Label
var units_label: Label
var fee_label: Label
var minimum_label: Label
var limit_label: Label
var quota_label: Label
var notice_label: Label
var minus_button: Button
var plus_button: Button
var buy_button: Button


func preview_mode() -> bool:
	return VisualPreview.active()


func setup(owner_page: Node) -> void:
	set_process(false)
	page = owner_page
	game = page.game
	actor = str(game.online_client.user_id)
	name = "CityCoinExchange"
	if not actor.is_empty() and not preview_mode():
		var saved := ConfigFile.new()
		if saved.load(PENDING_FILE) == OK:
			var entry: Variant = saved.get_value("pending",actor,{})
			if entry is Dictionary and entry.has("request") and int(entry.get("units",0)) > 0 and int(entry.get("rate",0)) > 0:
				pending = entry
	build_panel()
	draw()
	refresh()


func build_panel() -> void:
	font = game.get_profile_bold_font()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	game.register_window_sound(layer)
	backdrop = ColorRect.new()
	backdrop.color = Color("#07151d")
	layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	display = Control.new()
	display.size = REFERENCE_SIZE
	backdrop.add_child(display)
	display.clip_contents = true
	var artwork := load(ART_PATH) as Texture2D
	add_art_strip(artwork,0,532,0,532)
	add_art_strip(artwork,533,36,532,LOCK_ROW_SHIFT)
	add_art_strip(artwork,532,ART_SIZE.y-532,532+LOCK_ROW_SHIFT,ART_SIZE.y-532)
	build_light_art(artwork)
	for y in [41,109]:
		preload("res://ui/tap_reference.gd").add_glass_region(display,Rect2(639,y,178,57),21)
	backdrop.resized.connect(fit_panel)
	fit_panel()
	var back := hit_button("ReturnFromProfileExchange","Назад",Rect2(18,30,260,96),go_back)
	back.accessibility_name = "Вернуться к предыдущему экрану"
	Appearance.wallet_action(back,"‹ Профиль",font,29)
	balance_super = text_field("ExchangeSuperBalance",Rect2(701,46,107,49),31)
	balance_city = text_field("ExchangeCityBalance",Rect2(701,114,107,49),31)
	for balance_label in [balance_super,balance_city]:
		balance_label.set_meta("keep_original_appearance",true)
	rate_label = text_field("ExchangeRate",Rect2(197,447,68,67),34)
	time_label = text_field("ExchangeTimer",Rect2(653,446,122,68),36,CYAN)
	var clean_rate_patch := AtlasTexture.new()
	clean_rate_patch.atlas = artwork
	clean_rate_patch.region = Rect2(459,445,87,76)
	clean_rate_patch.filter_clip = true
	var cover := TextureRect.new()
	cover.texture = clean_rate_patch
	cover.set_meta("appearance_plate","exchange")
	cover.set_meta("appearance_opaque_plate",true)
	cover.set_meta("wallet_dark_layer",true)
	cover.visible = game.appearance_mode != Appearance.WHITE
	cover.position = Vector2(321,445)
	cover.size = Vector2(87,76)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.add_child(cover)
	var hint_plate := Panel.new()
	hint_plate.position = Vector2(64,538)
	hint_plate.size = Vector2(724,48)
	hint_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint_style := StyleBoxFlat.new()
	hint_style.bg_color = Color("#132b24")
	hint_style.border_color = Color("#9a80545e")
	hint_style.set_border_width_all(1)
	hint_style.set_corner_radius_all(10)
	hint_plate.add_theme_stylebox_override("panel",hint_style)
	display.add_child(hint_plate)
	preload("res://ui/tap_reference.gd").add_live_reflection(hint_plate,hint_style.corner_radius_top_left,0.55)
	var rate_hint := text_field("ExchangeRateHint",Rect2(75,539,702,46),27,Color("#eedcb5"))
	rate_hint.text = "Чем меньше курс, тем выгоднее обмен"
	debit_label = text_field("ExchangeDebit",Rect2(51,620,349,115),104)
	debit_label.set_meta("keep_original_appearance",true)
	credit_label = text_field("ExchangeCredit",Rect2(460,620,335,115),104,GOLD)
	units_label = text_field("CityExchangeAmount",Rect2(235,1133,381,107),91)
	minus_button = hit_button("DecreaseCityExchange","Уменьшить сумму",Rect2(82,1124,126,126),change_amount.bind(-1))
	plus_button = hit_button("IncreaseCityExchange","Увеличить сумму",Rect2(646,1124,127,126),change_amount.bind(1))
	Appearance.wallet_action(minus_button,"−",font,57)
	Appearance.wallet_action(plus_button,"+",font,57)
	var hint_background := ColorRect.new()
	hint_background.position = Vector2(133,1264+LOCK_ROW_SHIFT)
	hint_background.size = Vector2(586,36)
	hint_background.color = Color("#171a1d")
	hint_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_background.set_meta("wallet_dark_layer",true)
	hint_background.visible = game.appearance_mode != Appearance.WHITE
	display.add_child(hint_background)
	minimum_label = text_field("ExchangeMinimum",Rect2(102,1258,648,48),26)

	fee_label = text_field("CityExchangeFeePreview",Rect2(73,1299,705,64),34)
	buy_button = hit_button("ConfirmCityExchange","Обменять",Rect2(51,1364,750,142),buy_or_retry)
	Appearance.wallet_action(buy_button,"Обменять",font,50,true)
	# Cover the old quota baked into the reference artwork; use the live rules instead.
	var quota_background := ColorRect.new()
	quota_background.color = backdrop.color
	quota_background.position = Vector2(51,1614+LOCK_ROW_SHIFT)
	quota_background.size = Vector2(750,95)
	quota_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.add_child(quota_background)
	quota_label = text_field("ExchangeQuota",Rect2(51,1617,750,39),30)
	quota_label.set_meta("keep_original_appearance",true)
	limit_label = text_field("ExchangeLimitRemaining",Rect2(51,1659,750,43),26)
	limit_label.set_meta("keep_original_appearance",true)
	notice_label = text_field("ExchangeMessage",Rect2(62,1510,728,86),30)
	notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# The notice is inside the card, on a dark plate in either appearance.
	var notice_plate := StyleBoxFlat.new()
	notice_plate.bg_color = Color("#18212a")
	notice_plate.set_corner_radius_all(13)
	notice_label.add_theme_stylebox_override("normal",notice_plate)
	notice_label.set_meta("keep_original_appearance",true)
	add_locked_links()


func build_light_art(artwork: Texture2D) -> void:
	var light := Appearance.wallet_light_surface(display,Rect2(35,442,782,1225),game.appearance_mode == Appearance.WHITE)
	Appearance.wallet_light_caption(light,"Курс:",Rect2(50,8,123,58),font,35)
	Appearance.wallet_light_detail(light,Rect2(567,20,37,37),true)
	Appearance.wallet_light_caption(light,"Спишется",Rect2(66,233,299,55),font,45)
	Appearance.wallet_light_caption(light,"Получишь",Rect2(414,233,300,55),font,45)
	Appearance.wallet_light_caption(light,"супермонет",Rect2(57,411,318,50),font,36)
	Appearance.wallet_light_caption(light,"городских монет",Rect2(409,411,321,50),font,34)
	Appearance.wallet_light_caption(light,"→",Rect2(335,357,109,91),font,56)
	Appearance.wallet_light_coin(light,artwork,Rect2i(142,798,167,167),Rect2(108,475,168,168))
	Appearance.wallet_light_coin(light,artwork,Rect2i(539,794,172,172),Rect2(499,474,172,172))
	Appearance.wallet_light_coin(light,artwork,Rect2i(267,455,55,55),Rect2(232,12,54,54))
	Appearance.wallet_light_caption(light,"Сумма покупки",Rect2(106,713,570,67),font,45)
	Appearance.wallet_light_detail(light,Rect2(40,675,702,22))
	Appearance.wallet_light_field(light,Rect2(189,796,410,117))


func add_art_strip(atlas: Texture2D, source_y: float, source_height: float, target_y: float, target_height: float) -> void:
	var crop := AtlasTexture.new()
	crop.atlas = atlas
	crop.region = Rect2(0,source_y,REFERENCE_SIZE.x,source_height)
	crop.filter_clip = true
	var strip := TextureRect.new()
	strip.texture = crop
	strip.set_meta("appearance_plate","exchange")
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip.position.y = target_y
	strip.size = Vector2(REFERENCE_SIZE.x,target_height)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.add_child(strip)


func panel_region(region: Rect2) -> Rect2:
	if region.position.y >= 565:
		region.position.y += LOCK_ROW_SHIFT
	return region


func add_locked_links() -> void:
	var icon_image := Image.new()
	icon_image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="30" height="30" viewBox="0 0 24 24"><g fill="none" stroke="#d4b37a" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M7 10V7a5 5 0 0 1 10 0v3"/><rect x="4" y="10" width="16" height="11" rx="2"/><path d="M12 14v3"/></g></svg>')
	var icon := ImageTexture.create_from_image(icon_image)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#23392f")
	frame.border_color = Color("#b69866")
	frame.set_border_width_all(2)
	frame.set_border_width(SIDE_BOTTOM,5)
	frame.set_corner_radius_all(13)
	frame.shadow_color = Color("#010a08b5")
	frame.shadow_size = 6
	frame.shadow_offset = Vector2(0,4)
	frame.set_content_margin(SIDE_LEFT,20)
	frame.set_content_margin(SIDE_RIGHT,15)
	const LINKS := [
		["PurchaseHistoryLocked","История покупок","История покупок: закрыто"],
		["PlayerExchangeLocked","Обменник","Обменник объявлений игроков: закрыто"]
	]
	for index in range(LINKS.size()):
		var entry := Button.new()
		entry.name = LINKS[index][0]
		entry.text = LINKS[index][1]
		entry.accessibility_name = LINKS[index][2]
		entry.icon = icon
		entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
		entry.set_meta("locked_ui_sound",true)
		entry.add_theme_stylebox_override("normal",frame)
		var hover := frame.duplicate() as StyleBoxFlat
		hover.bg_color = Color("#304138")
		entry.add_theme_stylebox_override("hover",hover)
		entry.add_theme_stylebox_override("focus",hover)
		var pressed := frame.duplicate() as StyleBoxFlat
		pressed.bg_color = Color("#192b22")
		pressed.shadow_size = 1
		entry.add_theme_stylebox_override("pressed",pressed)
		entry.add_theme_font_override("font",font)
		entry.add_theme_font_size_override("font_size",29)
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			entry.add_theme_color_override(state,Color("#dec9a3"))
		entry.position = Vector2(62+index*372,544+RATE_HINT_HEIGHT)
		entry.size = Vector2(356,60)
		display.add_child(entry)
		var sheen := ColorRect.new()
		sheen.color = Color("#f1d59f65")
		sheen.position = Vector2(16,6)
		sheen.size = Vector2(324,2)
		sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(sheen)


func fit_panel() -> void:
	var factor := minf(backdrop.size.x/REFERENCE_SIZE.x,backdrop.size.y/REFERENCE_SIZE.y)
	display.scale = Vector2.ONE * factor
	display.position = (backdrop.size - REFERENCE_SIZE * factor) / 2.0


func text_field(node_name: String, region: Rect2, font_size: int, color: Color = INK) -> Label:
	region = panel_region(region)
	var field := Label.new()
	field.name = node_name
	field.position = region.position
	field.size = region.size
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	field.clip_text = true
	field.add_theme_font_override("font",font)
	field.add_theme_font_size_override("font_size",font_size)
	field.add_theme_color_override("font_color",color)
	field.set_meta("font_size",font_size)
	display.add_child(field)
	return field


func set_value(field: Label, value: String) -> void:
	if field.text == value:
		return
	field.text = value
	var px := int(field.get_meta("font_size"))
	if field.autowrap_mode == TextServer.AUTOWRAP_OFF:
		while px > 15 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_CENTER,-1,px).x > field.size.x - 4.0:
			px -= 1
	field.add_theme_font_size_override("font_size",px)


func hit_button(node_name: String, accessible: String, region: Rect2, handler: Callable) -> Button:
	region = panel_region(region)
	var hit := Button.new()
	hit.name = node_name
	hit.accessibility_name = accessible
	hit.position = region.position
	hit.size = region.size
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color("#fff1bf1d")
	hover.set_corner_radius_all(20)
	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#00000040")
	var disabled := hover.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("#00000047")
	hit.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover",hover)
	hit.add_theme_stylebox_override("pressed",pressed)
	hit.add_theme_stylebox_override("focus",hover)
	hit.add_theme_stylebox_override("disabled",disabled)
	hit.pressed.connect(handler)
	display.add_child(hit)
	return hit


func go_back() -> void:
	if is_instance_valid(page) and page.return_to.is_valid():
		page.return_to.call()
	elif is_instance_valid(page):
		page.back_to_plan()


func _process(_delta: float) -> void:
	if not still_current():
		set_process(false)
		return
	var now := Time.get_ticks_msec()
	if not busy and ((rate_refresh_at > 0 and rate_refresh_at <= now) or (rate_retry_at > 0 and rate_retry_at <= now)):
		refresh(false,true)
	elif rate_refresh_at > 0:
		var seconds := maxi(0,ceili((rate_refresh_at-now)/1000.0))
		@warning_ignore("integer_division")
		set_value(time_label,"%02d:%02d" % [seconds/60,seconds%60])


func still_current() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(game) and str(game.online_client.user_id) == actor


func remember(entry: Dictionary) -> bool:
	if not still_current():
		return false
	var config := ConfigFile.new()
	var result := config.load(PENDING_FILE)
	if result != OK and result != ERR_FILE_NOT_FOUND:
		return false
	if entry.is_empty():
		if config.has_section_key("pending",actor):
			config.erase_section_key("pending",actor)
	else:
		config.set_value("pending",actor,entry)
	var temp := PENDING_FILE + ".tmp"
	if config.save(temp) != OK:
		return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(PENDING_FILE)) != OK:
		return false
	pending = entry
	return true


func change_amount(direction: int) -> void:
	if not busy and pending.is_empty() and max_units >= min_units:
		units = clampi(units+direction*min_units,min_units,max_units)
		draw()


func draw() -> void:
	remaining_units = int(quote.get("remaining",0))
	var rate := int(quote.get("rate",0))
	var has_quote := bool(quote.get("enabled",false)) and rate > 0
	min_units = maxi(1,int(quote.get("lot",1)))
	var personal := str(quote.get("super_balance","0")).to_int()
	# Quantity selection is independent of payment and quota checks.
	max_units = maxi(min_units,int(quote.get("daily_limit",1000)))
	max_units -= posmod(max_units,min_units)
	units = clampi(units,min_units,maxi(min_units,max_units))
	var replay := not pending.is_empty()
	var display_units := int(pending.get("units",units))
	var display_rate := int(pending.get("rate",rate))
	var display_fee := int(pending.get("fee_percent",0) if replay else quote.get("fee_percent",0))
	var fee := display_units * display_fee / 100.0
	set_value(balance_super,game.format_number(personal) if has_quote else "—")
	set_value(balance_city,game.city_wallet_text(quote) if has_quote else "—")
	set_value(rate_label,str(rate) if has_quote and quote_current else "—")
	var shown := (has_quote and quote_current) or replay
	set_value(debit_label,game.format_number(display_units*display_rate) if shown else "—")
	var debit_ink := Color("#172327") if game.appearance_mode == 1 else INK
	debit_label.add_theme_color_override("font_color",INSUFFICIENT_RED if has_quote and not replay and personal < display_units*display_rate else debit_ink)
	set_value(credit_label,decimal_text("%.2f" % (display_units-fee)) if shown else "—")
	set_value(units_label,game.format_number(display_units))
	set_value(minimum_label,"Минимум для обмена: 1 городская монета" if min_units == 1 else "Минимум для обмена: %d городских монет" % min_units)
	set_value(fee_label,"%s из %s в бюджет города (%s%%)" % [decimal_text("%.2f" % fee),game.format_number(display_units),display_fee] if shown and display_fee > 0 else "")
	var window_seconds := int(quote.get("limit_window_seconds",18000))
	var hours := floori(window_seconds / 3600.0)
	set_value(quota_label,"Лимит: %s монет за %d ч" % [game.format_number(int(quote.get("daily_limit",1000))),hours] if has_quote else "")
	set_value(limit_label,"Осталось: %s монет" % game.format_number(remaining_units) if has_quote else "")
	if rate_refresh_at <= 0:
		set_value(time_label,"—")
	else:
		var seconds := maxi(0,ceili((rate_refresh_at-Time.get_ticks_msec())/1000.0))
		@warning_ignore("integer_division")
		set_value(time_label,"%02d:%02d" % [seconds/60,seconds%60])
	var reason := feedback
	if reason.is_empty():
		if actor.is_empty() or preview_mode():
			reason = "Для обмена войди через Google."
		elif has_quote and not quote_current:
			reason = "Обновляем курс. Обмен временно недоступен."
		elif has_quote and units > remaining_units:
			reason = "Недостаточно городских монет по текущему лимиту."
		elif has_quote and personal < units*rate:
			reason = "Недостаточно супермонет для этой суммы."
	notice_label.visible = not reason.is_empty()
	set_value(notice_label,reason)
	minus_button.disabled = busy or replay or units <= min_units or max_units < min_units
	plus_button.disabled = busy or replay or units >= max_units
	buy_button.disabled = busy or (not replay and not can_buy_selected())
	buy_button.text = "Проверить обмен" if replay else "Обменять"
	if busy:
		buy_button.text = "Проводим обмен…" if replay else "Обновляем курс…"


func decimal_text(value: Variant) -> String:
	return str(value).replace(".",",")


func can_buy_selected() -> bool:
	var rate := int(quote.get("rate",0))
	return quote_current and quote.get("enabled",false) and rate > 0 and int(quote.get("fee_percent",-1)) in range(100) \
		and units >= min_units and units <= max_units and units <= remaining_units \
		and str(quote.get("super_balance","0")).to_int() >= units*rate


func buy_or_retry() -> void:
	if busy or not still_current() or preview_mode():
		return
	if not pending.is_empty():
		submit(pending.duplicate(true))
		return
	if rate_refresh_at > 0 and rate_refresh_at <= Time.get_ticks_msec():
		feedback = "Курс обновился. Проверь сумму перед обменом."
		refresh(true)
		return
	var rate := int(quote.get("rate",0))
	var fee_percent := int(quote.get("fee_percent",0))
	if not can_buy_selected():
		return
	var request := {"units":units,"rate":rate,"fee_percent":fee_percent,"request":page.request_id()}
	if not remember(request):
		feedback = "Не удалось сохранить запрос. Монеты не списаны."
		draw()
		return
	submit(request)


func refresh(keep_result := false, background := false) -> void:
	if busy or actor.is_empty() or preview_mode() or not still_current():
		return
	busy = true
	rate_retry_at = 0
	if not keep_result or feedback.is_empty():
		feedback = "" if background else "Обновляем курс…"
	draw()
	var start := Time.get_ticks_msec()
	var response := await OnlineClient.request_rpc(game.online_client,STATUS_RPC,{},true,background)
	if not still_current():
		return
	busy = false
	var latest: Dictionary = response.data if response.get("ok",false) and response.get("data") is Dictionary else {}
	quote_current = bool(latest.get("enabled",false)) and int(latest.get("rate",0)) > 0
	var seconds := int(latest.get("rate_seconds",0))
	rate_refresh_at = start + seconds*1000 if quote_current and seconds > 0 else 0
	if quote_current:
		quote = latest
		if rate_refresh_at <= 0:
			rate_retry_at = Time.get_ticks_msec() + QUOTE_RETRY_MS
		game.apply_server_super_coins(quote,actor)
		if feedback in ["Обновляем курс…","Курс временно недоступен. Обновим автоматически."]:
			feedback = ""
	else:
		var status := str(latest.get("error",response.get("error_code","")))
		if status not in ["PGRST202","42883","exchange_not_enabled","personal_wallet_required","city_membership_required"]:
			rate_retry_at = Time.get_ticks_msec() + QUOTE_RETRY_MS
		if not pending.is_empty() or (keep_result and not feedback.is_empty() and feedback != "Обновляем курс…"):
			set_process(rate_retry_at > 0)
			draw()
			return
		match status:
			"PGRST202", "42883", "exchange_not_enabled":
				feedback = "Обмен пока недоступен. Монеты не списываются."
			"personal_wallet_required":
				feedback = "Для обмена нужен активный серверный кошелёк."
			"city_membership_required":
				feedback = "Сначала вступи в город."
			_:
				feedback = "Курс временно недоступен. Обновим автоматически."
	set_process(rate_refresh_at > 0 or rate_retry_at > 0)
	draw()


func submit(request: Dictionary) -> void:
	if busy or not still_current() or pending != request:
		return
	busy = true
	feedback = "Проводим обмен…"
	draw()
	var payload := {"p_city_units":int(request.units),"p_rate":int(request.rate),"p_request":str(request.request)}
	var method := LEGACY_EXCHANGE_RPC
	if request.has("fee_percent"):
		method = EXCHANGE_RPC
		payload.p_fee_percent = int(request.fee_percent)
	var response: Dictionary = await game.online_client.call_rpc(method,payload)
	if not still_current():
		return
	busy = false
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		feedback = "Ответ не получен. Нажми «Проверить обмен», чтобы не списать монеты дважды."
		draw()
		return
	var result: Dictionary = response.data
	var valid := result.get("ok") is bool
	if valid and result.ok:
		valid = int(result.get("city_units",0)) == int(request.units)
		for key in ["super_balance","city_balance"]:
			valid = valid and str(result.get(key,"")).is_valid_int() and int(result[key]) >= 0
		for key in ["city_fraction","credited_city_units","treasury_fee"]:
			valid = valid and str(result.get(key,"")).is_valid_float()
	elif valid:
		valid = not str(result.get("error","")).is_empty()
	if not valid:
		feedback = "Результат не подтверждён. Нажми «Проверить обмен»."
		draw()
		return
	if not remember({}):
		feedback = "Проверь этот обмен ещё раз. Двойного списания не будет."
		draw()
		return
	if result.get("ok",false):
		feedback = "Зачислено %s. В бюджет города: %s." % [decimal_text(result.get("credited_city_units",result.get("city_units",0))),decimal_text(result.get("treasury_fee","0"))]
		game.clear_city_snapshots()
		if not result.get("replayed",false):
			for key in ["super_balance","city_balance","city_fraction"]:
				quote[key] = result[key]
			quote["remaining"] = maxi(0,remaining_units-int(request.units))
			game.read_confirmed_super_balance(result.super_balance,actor)
	else:
		match str(result.get("error","")):
			"rate_changed", "fee_changed":
				feedback = "Курс изменился. Проверь новую сумму и нажми «Обменять»."
			"client_update_required":
				feedback = "Старый запрос не проведён. Можно начать новый обмен."
			"daily_limit":
				feedback = "Текущий лимит исчерпан. Монеты не списаны."
			"insufficient_super_balance":
				feedback = "Недостаточно супермонет. Списания не было."
			_:
				feedback = "Обмен отклонён. Списания не было."
	quote_current = false
	refresh(true)
