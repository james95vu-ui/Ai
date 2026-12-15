extends VBoxContainer

const CitySkin := preload("res://ui/city_screen_skin.gd")
const PENDING_FILE := "user://city_super_exchange_pending.cfg"
const STATUS_RPC := "game_city_super_exchange_status_v1"
const EXCHANGE_RPC := "game_city_super_exchange_v1"

var page: Node
var game: Node
var actor := ""
var display: VBoxContainer
var banner: Label
var quote: Dictionary = {}
var pending: Dictionary = {}
var busy := false
var feedback := ""

func preview_mode() -> bool:
	return VisualPreview.active()

func setup(owner_page: Node) -> void:
	page = owner_page
	game = page.game
	actor = str(game.online_client.user_id)
	name = "CityCoinExchange"
	display = CitySkin.panel(self, CitySkin.WHITE, CitySkin.LINE, 1, 12)
	display.name = "ExchangeCard"
	if not actor.is_empty() and not preview_mode():
		var saved := ConfigFile.new()
		if saved.load(PENDING_FILE) == OK:
			var entry: Variant = saved.get_value("pending", actor, {})
			if entry is Dictionary and entry.has("request") and int(entry.get("units", 0)) > 0 and int(entry.get("rate", 0)) > 0:
				pending = entry
	draw()
	refresh()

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
		if config.has_section_key("pending", actor):
			config.erase_section_key("pending", actor)
	else:
		config.set_value("pending", actor, entry)
	var temp := PENDING_FILE + ".tmp"
	if config.save(temp) != OK:
		return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(PENDING_FILE)) != OK:
		return false
	pending = entry
	return true

func draw() -> void:
	for child in display.get_children():
		display.remove_child(child)
		child.queue_free()
	page.caption(display,"Супермонеты → городской баланс",24,CitySkin.INK)
	page.caption(display,"100 супермонет за 10 городских. Засчитываются только супермонеты за подтверждённые сервером нажатия.",16)
	banner = page.caption(display,feedback,16,CitySkin.MUTED)
	banner.visible = not feedback.is_empty()
	if actor.is_empty() or preview_mode():
		banner.text = "Для обмена нужен вход через Google и серверный личный кошелёк."
		banner.show()
		return
	if not pending.is_empty():
		page.caption(display,"Незавершённый запрос: %s супермонет → %s городских." % [
			game.format_number(int(pending.units)*int(pending.rate)),game.format_number(int(pending.units))],18)
		var retry: Button = page.action(display,"Проверить этот обмен",submit.bind(pending.duplicate(true)),true)
		retry.name = "RetryCityExchange"
		retry.disabled = busy
		return
	if not quote.get("enabled",false):
		var retry: Button = page.action(display,"Проверить доступность",refresh,false)
		retry.disabled = busy
		return
	var rate := int(quote.rate)
	var available := int(quote.remaining)
	var lot := maxi(1,int(quote.get("lot",10)))
	var personal := str(quote.super_balance).to_int()
	var maximum := mini(available,int(floori(float(personal) / float(rate)))) if personal <= 10000000000 else available
	page.caption(display,"Курс: %s супермонет монет = 1 городская." % game.format_number(rate),21,CitySkin.INK)
	page.caption(display,"Супермонеты: %s   ·   Городские: %s" % [
		game.format_number(personal),game.format_number(str(quote.city_balance).to_int())],18)
	page.caption(display,"Доступно сегодня: %s из %s городских. Лимит обновляется в 00:00 UTC." % [
		game.format_number(available),game.format_number(int(quote.daily_limit))],16)
	maximum -= maximum % lot
	if maximum < lot:
		page.caption(display,"На сегодня лимит исчерпан." if available < 1 else "Недостаточно супермонет.",18)
		page.action(display,"Обновить",refresh)
		return
	var amount: SpinBox = page.server_number(display,"Сколько городских монет получить",lot,maximum)
	amount.name = "CityExchangeAmount"
	amount.step = lot
	amount.update_on_text_changed = true
	var confirm: Button = page.action(display,quote_text(lot,rate),func(): preview(int(amount.value),rate),true)
	confirm.name = "PreviewCityExchange"
	confirm.disabled = busy
	amount.value_changed.connect(func(value: float): confirm.text = quote_text(int(value),rate))

func quote_text(units: int, rate: int) -> String:
	return "Обменять %s супермонет → %s городских" % [game.format_number(units*rate),game.format_number(units)]

func preview(units: int, rate: int) -> void:
	if busy or not still_current() or not pending.is_empty() or not quote.get("enabled",false) or rate <= 0:
		return
	if is_instance_valid(display.find_child("ConfirmCityExchange",true,false)):
		return
	var confirm := CitySkin.panel(display,CitySkin.PAGE,CitySkin.LINE,1,10)
	page.caption(confirm,"После подтверждения обмен нельзя отменить.",18,CitySkin.INK)
	page.caption(confirm,quote_text(units,rate),18,CitySkin.INK)
	var action: Button = page.action(confirm,"Подтвердить списание",func():
		if busy or not pending.is_empty() or not still_current():
			return
		var request := {"units":units,"rate":rate,"request":page.request_id()}
		if not remember(request):
			feedback = "Не удалось сохранить запрос. Монеты не списаны."
			draw()
			return
		submit(request),true)
	action.name = "ConfirmCityExchange"
	page.action(confirm,"Отмена",func():
		display.remove_child(confirm)
		confirm.queue_free())

func refresh(keep_result := false) -> void:
	if busy or actor.is_empty() or preview_mode():
		return
	busy = true
	if not keep_result or feedback.is_empty():
		feedback = "Проверяем серверный кошелёк…"
	draw()
	var response: Dictionary = await game.online_client.call_rpc(STATUS_RPC)
	if not still_current():
		return
	busy = false
	quote = response.data if response.get("ok",false) and response.get("data") is Dictionary else {}
	if quote.get("enabled",false):
		game.apply_server_super_coins(quote,actor)
		if feedback == "Проверяем серверный кошелёк…":
			feedback = ""
	elif pending.is_empty() and feedback == "Проверяем серверный кошелёк…":
		match str(quote.get("error", response.get("error_code",""))):
			"PGRST202", "42883", "exchange_not_enabled":
				feedback = "Обмен ещё не включён на сервере. Личные монеты не списываются."
			"personal_wallet_required":
				feedback = "Для обмена нужен подключённый серверный личный кошелёк."
			"city_membership_required":
				feedback = "Сначала вступите в город."
			_:
				feedback = "Не удалось проверить обмен. Проверьте подключение и повторите."
	draw()

func submit(request: Dictionary) -> void:
	if busy or not still_current() or pending != request:
		return
	busy = true
	feedback = "Проверяем обмен на сервере…"
	draw()
	var response: Dictionary = await game.online_client.call_rpc(EXCHANGE_RPC,{
		"p_city_units":int(request.units),"p_rate":int(request.rate),"p_request":str(request.request)})
	if not still_current():
		return
	busy = false
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		feedback = "Ответ не получен. Проверьте этот же обмен, не создавая новый."
		draw()
		return
	var result: Dictionary = response.data
	if not remember({}):
		feedback = "Сервер ответил, но запрос не удалось закрыть на устройстве. Проверьте его повторно."
		draw()
		return
	if result.get("ok",false):
		feedback = "Зачислено городских монет: %s." % game.format_number(int(result.city_units))
		game.clear_city_snapshots()
		game.refresh_server_super_coins.call_deferred(actor)
	else:
		match str(result.get("error","")):
			"rate_changed":
				feedback = "Курс изменился. Проверьте новый расчёт перед обменом."
			"daily_limit":
				feedback = "Недостаточно дневного лимита для этой суммы."
			"insufficient_super_balance":
				feedback = "Недостаточно супермонет. Списания не было."
			_:
				feedback = "Сервер отклонил обмен. Списания не было."
	quote = {}
	refresh(true)
