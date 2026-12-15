extends SceneTree

const GAME = preload("res://main.tscn")

class BoardClient extends Node:
	var user_id := "00000000-0000-4000-8000-000000000051"
	var last_method := ""
	var last_payload := {}
	var purchase_payloads: Array = []
	var income_claim_payloads: Array = []
	var income_status_result := {"ok":true,"data":{"enabled":false,"error":"bigint_wallet_not_migrated"}}
	var income_claim_result := {"ok":false,"error":"connection timeout"}
	var wallet_result := {"ok":true,"data":{"enabled":false,"error":"server_wallet_not_enabled"}}
	var purchase_result := {"ok":true,"data":{"enabled":true,"balance":900,"rank_cap":2,"level":1,"price":0}}
	var model := {"city_balance":100, "homes":[], "board":[], "specialists":[], "my_jobs":[], "completion_reports":[]}

	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		if method == "game_personal_manager_income_status_v1":
			return income_status_result
		if method == "game_personal_manager_income_v1":
			income_claim_payloads.append(payload.duplicate(true))
			return income_claim_result
		if method == "game_personal_wallet_v1":
			return wallet_result
		if method == "game_purchase_specialist_v1":
			purchase_payloads.append(payload.duplicate(true))
			if purchase_result.get("ok", false) and purchase_result.get("data") is Dictionary and purchase_result.data.get("enabled", false):
				wallet_result = {"ok":true,"data":{"enabled":true,"balance":purchase_result.data.balance,"rank_cap":purchase_result.data.rank_cap}}
			return purchase_result
		if method == "private_build_view_v1":
			return {"ok":true, "data":model}
		last_method = method
		last_payload = payload
		return {"ok":true, "data":null}

func button_named(parent: Node, title: String) -> Button:
	for item in parent.find_children("*", "Button", true, false):
		if item.text == title:
			return item
	return null

func press(parent: Node, title: String) -> bool:
	var button := button_named(parent, title)
	if button == null:
		push_error("Missing control: " + title)
		quit(1)
		return false
	button.pressed.emit()
	return true

func _init() -> void:
	call_deferred("_test")

func _test() -> void:
	if not VisualPreview.active():
		push_error("Run the smoke test with -- --visual-preview to avoid using a player session.")
		quit(1)
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	game.show_screen(1)
	await process_frame
	var page: Node
	for child in game.body.get_children():
		if child.has_method("open_home"):
			page = child
	if not is_instance_valid(page):
		push_error("City tab did not load private construction")
		quit(1)
		return
	page.navigate("homes")
	await process_frame
	assert(page.find_child("CityDetailHeader",true,false) != null)
	assert(button_named(page,"Запланировать дом") != null)
	page.navigate("new")
	await process_frame
	assert(page.find_child("CityDetailSurface",true,false) != null)
	assert(page.find_children("*","LineEdit",true,false).size() > 0)
	var rules = preload("res://construction_rules.gd")
	var home := rules.create_home(game.construction_state, "Проверка", 1, 42)
	home.city = game.city
	game.construction_state.specialists["0"] = 1
	page.open_home(int(home.id))
	await process_frame
	game.personal_wallet_status = "offline_unknown"
	page.assign(0)
	assert(home.assignment.is_empty() and page.find_child("CityAssignSheet",true,false) == null)
	game.personal_wallet_status = "local"
	page.assign(0)
	assert(home.assignment.is_empty() and page.find_child("CityAssignSheet",true,false) != null)
	# If the marked work advances while the player is reading confirmation, don't
	# silently assign the next step from an old quote.
	home.step = 1
	if not press(page,"Подтвердить"):
		return
	assert(home.assignment.is_empty())
	home.step = 0
	page.assign(0)
	if not press(page,"Подтвердить"):
		return
	if home.assignment.is_empty():
		push_error("The passport did not assign a manager")
		quit(1)
		return
	page.open_stage(0)
	await process_frame
	var board_tab: Button
	for button in page.find_children("*", "Button", true, false):
		if button.text == "Заказы":
			board_tab = button
	if board_tab == null:
		push_error("Missing orders tab")
		quit(1)
		return
	board_tab.pressed.emit()
	await process_frame
	if page.screen != "orders":
		push_error("Orders tab did not open")
		quit(1)
		return
	var previous: Node = game.online_client
	var mock := BoardClient.new()
	game.add_child(mock)
	game.online_client = mock
	page.open_category("orders")
	assert(button_named(page,"Мои сетевые стройки") != null)
	assert(button_named(page,"Создать сетевой дом") == null)
	if not press(page,"Мои сетевые стройки"):
		return
	if not press(page, "Выбрать первого сетевого специалиста бесплатно"):
		return
	assert(mock.last_method == "private_build_choose_first_v1")
	var entry: LineEdit
	for item in page.find_children("*", "LineEdit", true, false):
		if item.placeholder_text == "Название дома":
			entry = item
	assert(entry != null)
	entry.text = "Тестовый дом"
	if not press(page, "Создать сетевой дом"):
		return
	assert(mock.last_method == "private_build_create_v1" and mock.last_payload.p_name == entry.text)
	mock.model.homes = [{"id":2,"name":"Дом","phase":0,"step_idx":0}]
	page.navigate("orders")
	if not press(page,"Подготовить задание своему менеджеру"):
		return
	assert(int(mock.last_payload.p_rate) == 0)
	var own_token := str(mock.last_payload.p_request)
	if not press(page, "Опубликовать за указанную ставку"):
		return
	assert(int(mock.last_payload.p_rate) == 0, "Paid order wasn't submitted before confirming.")
	if not press(page,"Отмена"):
		return
	assert(int(mock.last_payload.p_rate) == 0, "Cancel has no server side effect.")
	if not press(page,"Опубликовать за указанную ставку") or not press(page,"Подтвердить"):
		return
	assert(mock.last_method == "private_build_post_v1" and int(mock.last_payload.p_rate) == 1)
	assert(str(mock.last_payload.p_request) != own_token, "Free and paid intents cannot share an idempotency key.")
	var paid_token := str(mock.last_payload.p_request)
	if not press(page,"Опубликовать за указанную ставку") or not press(page,"Подтвердить"):
		return
	assert(str(mock.last_payload.p_request) == paid_token, "Same quote retries use the original token.")
	mock.model.board = [{"id":9,"home_id":3,"name":"Другой дом","phase":0,"step_idx":0,"own":false,"rate":20,"remaining":120}]
	mock.model.specialists = [{"specialist":0,"level":1}]
	page.open_order_details(9)
	assert(button_named(page,"Ко всем заказам") != null)
	if not press(page,"Принять заказ"):
		return
	assert(mock.last_method == "private_build_post_v1","Opening acceptance does not start work.")
	if not press(page,"Подтвердить"):
		return
	assert(mock.last_method == "private_build_accept_v1" and int(mock.last_payload.p_order) == 9)
	mock.model.my_jobs = [{"id":9,"home_id":3,"name":"Другой дом","status":"active","mine":true,"last_beat_seq":1,"specialist":0,"rate":20}]
	page.open_order_details(9)
	assert(button_named(page,"Принять заказ") == null,"Busy specialist cannot be offered for another order.")
	page.open_network_builds()
	if not press(page,"Отменить задание"):
		return
	assert(mock.last_method == "private_build_accept_v1","Opening cancellation does not stop work.")
	if not press(page,"Подтвердить"):
		return
	assert(mock.last_method == "private_build_work_v1" and mock.last_payload.p_cancel)
	page.navigate("specialists")
	await process_frame
	assert(not page.server_wallet_enabled)
	assert(page.personal_wallet_status == "disabled")
	var coins_before_modal := int(game.coins)
	page.confirm_purchase(1,0,18000)
	await process_frame
	await process_frame
	var purchase_sheet: Control = page.find_child("CityPurchaseSheet",true,false)
	assert(purchase_sheet != null and purchase_sheet.get_global_rect().position.y >= root.get_visible_rect().size.y * 0.55, "Purchase sheet must not cover the whole phone")
	page.back_to_plan()
	assert(page.find_child("CityPurchaseSheet",true,false) == null and int(game.coins) == coins_before_modal)
	mock.wallet_result = {"ok":true,"data":{"enabled":true,"balance":1000,"rank_cap":3}}
	page.navigate("specialists")
	await process_frame
	assert(page.server_wallet_enabled and page.server_wallet_balance == 1000)
	mock.purchase_result = {"ok":false,"error":"connection timeout"}
	if not press(page, "Нанять за серверные монеты"):
		return
	await process_frame
	assert(not mock.purchase_payloads.is_empty())
	var nonce: String = mock.purchase_payloads.back().p_request
	assert(not nonce.is_empty())
	assert(page.pending_specialist_requests.has("1"))
	var retry_nonce: String = page.pending_specialist_requests["1"].nonce
	assert(retry_nonce == nonce)
	mock.purchase_result = {"ok":true,"data":{"enabled":true,"balance":900,"rank_cap":2,"level":1,"price":0}}
	page.retry_server_purchase(1)
	await process_frame
	assert(mock.purchase_payloads.size() == 2)
	assert(mock.purchase_payloads[0].p_request == mock.purchase_payloads[1].p_request)
	assert(page.server_wallet_balance == 900)
	assert(rules.level(game.construction_state, 1) == 1)
	var coins_before_server_claim := int(game.coins)
	game.construction_state.specialists["1"] = 1
	mock.income_status_result = {"ok":true,"data":{"enabled":true,"balance":123,"claimable":7,"hourly_rate":5,"specialists":[{"specialist":1,"level":1,"busy":false,"hourly_rate":5,"claimable":7}]}}
	page.navigate("specialists")
	await process_frame
	assert(game.server_manager_income_active and page.personal_wallet_status == "bigint_server")
	assert(page.server_wallet_balance == 123)
	assert(game.manager_income_per_second() == 0, "Activated specialist income must not be credited locally")
	assert(game.construction_offline_income(3600) == 0, "Activated manager income never accrues in local offline rewards")
	assert(press(page, "Забрать доход специалистов"))
	await process_frame
	assert(mock.income_claim_payloads.size() == 1)
	var income_nonce: String = mock.income_claim_payloads[0].p_request
	assert(not income_nonce.is_empty() and page.pending_manager_income_nonce == income_nonce)
	assert(int(game.coins) == coins_before_server_claim, "A failed server claim never falls back to local coins")
	mock.income_claim_result = {"ok":true,"data":{"enabled":true,"replayed":true,"amount":7,"balance":130}}
	mock.income_status_result.data.balance = 130
	mock.income_status_result.data.claimable = 0
	page.claim_server_manager_income()
	await process_frame
	assert(mock.income_claim_payloads.size() == 2)
	assert(mock.income_claim_payloads[0].p_request == mock.income_claim_payloads[1].p_request, "Retry uses the same nonce")
	assert(page.server_wallet_balance == 130 and page.pending_manager_income_nonce.is_empty())
	assert(int(game.coins) == coins_before_server_claim)
	mock.income_status_result = {"ok":false,"error":"offline"}
	page.navigate("specialists")
	await process_frame
	assert(page.personal_wallet_status == "offline_server_active", "An activated account never shows local fallback while offline")
	assert(game.manager_income_per_second() == 0, "A status network failure cannot restore local manager accrual")
	game.remember_server_manager_income_activation(false)
	assert(game.manager_income_per_second() == 5, "Unactivated accounts retain the local specialist income formula")
	game.online_client = previous
	page.navigate("homes")
	game.queue_free()
	await process_frame
	print("Construction UI smoke checks passed: homes, quotes, specialists, orders and cancellation")
	quit()
