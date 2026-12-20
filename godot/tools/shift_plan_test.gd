extends SceneTree

const GAME := preload("res://main.tscn")
const Rules := preload("res://construction_rules.gd")

class BoardClient extends Node:
	var user_id := "00000000-0000-4000-8000-000000000051"
	var wallet := {"enabled":false,"source":"legacy_save"}
	var orders := {"city_balance":124800,"homes":[],"board":[],"specialists":[],"my_jobs":[]}
	var online := true
	var accepted: Array[Dictionary] = []

	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		if method == "private_build_view_v1":
			return {"ok":true,"data":orders} if online else {"ok":false}
		if method == "game_personal_manager_income_status_v1":
			return {"ok":true,"data":wallet}
		if method == "private_build_accept_v1":
			accepted.append(payload)
			orders.board = []
			return {"ok":true}
		return {"ok":false}

func _init() -> void:
	call_deferred("_test")

func require(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition

func button(plan: Node, name: String) -> Button:
	return plan.find_child(name,true,false) as Button

func _test() -> void:
	if not require(VisualPreview.active(), "Run with -- --visual-preview"):
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := BoardClient.new()
	game.add_child(client)
	game.online_client = client
	game.personal_wallet_status = "local"
	game.server_manager_income_active = false
	game.city = game.CITIES[0]
	game.construction_state = Rules.empty_state()
	for id in ["0","2","12"]:
		game.construction_state.specialists[id] = 2
	var house := Rules.create_home(game.construction_state,"Дом у реки",1,42)
	house.city = game.city
	var busy_house := Rules.create_home(game.construction_state,"Дом в центре",1,50)
	busy_house.city = game.city
	Rules.assign_own(game.construction_state,busy_house,12,int(Time.get_unix_time_from_system()))
	game.show_screen(1)
	await process_frame
	var plan: Node = game.body.find_child("ShiftPlan",true,false)
	if not require(is_instance_valid(plan), "Cities must open shift plan"):
		return
	var specialists := button(plan,"OpenCitySpecialists")
	if not require(is_instance_valid(specialists) and specialists.text == "Специалисты", "City must link to specialist managers"):
		return
	var city_page: Node = plan.get_parent()
	specialists.pressed.emit()
	await process_frame
	if not require(city_page.screen == "specialists", "City must open the crew catalogue"):
		return
	city_page.back_to_plan()
	await process_frame
	plan = game.body.find_child("ShiftPlan",true,false)
	if not require(is_instance_valid(plan), "Back from specialists must return to City"):
		return
	var value: Label = plan.find_child("CityBalanceValue",true,false)
	if not require(value.text == game.format_number(124800)+" монет", "City balance must be queried independently"):
		return
	if not require(button(plan,"ChooseWorker_12").disabled, "Busy specialist must not be selectable"):
		return
	button(plan,"ChooseWorker_0").pressed.emit()
	button(plan,"ChooseHome_%d" % int(house.id)).pressed.emit()
	if not require(is_instance_valid(button(plan,"ConfirmShift")) and house.assignment.is_empty(), "Selection must not assign before confirmation"):
		return
	await process_frame
	await process_frame
	var modal: Control = plan.find_child("ShiftConfirmation",true,false)
	if not require(modal.get_global_rect().end.y <= root.get_visible_rect().end.y and modal.get_global_rect().position.y >= root.get_visible_rect().size.y * 0.55, "Assignment confirmation must fit the screen"):
		return
	button(plan,"CancelShift").pressed.emit()
	if not require(house.assignment.is_empty(), "Cancel must preserve assignment state"):
		return
	button(plan,"ChooseHome_%d" % int(house.id)).pressed.emit()
	button(plan,"ConfirmShift").pressed.emit()
	if not require(not house.assignment.is_empty() and int(house.assignment.specialist) == 0, "Confirmation must assign specialist to the selected home"):
		return
	if not require(int(client.orders.city_balance) == 124800 and client.accepted.is_empty(), "Local work must neither spend city balance nor send a server assignment"):
		return
	client.online = false
	await plan.load_online(true)
	value = plan.find_child("CityBalanceValue",true,false)
	if not require(value.text.begins_with(game.format_number(124800)) and value.text.ends_with("последние данные") and not plan.online_ready, "Offline city balance can show the last server value, never enable a stale order"):
		return
	client.online = true
	client.wallet = {"enabled":true,"hourly_rate":50,"specialists":[{"specialist":0,"level":3,"busy":false}]}
	client.orders.board = [{"id":8,"name":"Подготовка участка","phase":0,"own":false,"rate":12000,"remaining":400}]
	client.orders.specialists = [{"specialist":0,"level":3}]
	await plan.load_online(true)
	if not require(plan.server_mode and not is_instance_valid(button(plan,"ChooseHome_%d" % int(house.id))), "Server mode must not route to local assignments"):
		return
	plan.select_worker(0)
	plan.choose_order(8)
	if not require(client.accepted.is_empty() and is_instance_valid(button(plan,"ConfirmShift")), "City order needs confirmation"):
		return
	await plan.confirm_assignment()
	if not require(client.accepted.size() == 1 and client.accepted[0] == {"p_order":8,"p_specialist":0}, "Confirmed order must reach the original city RPC exactly once"):
		return
	root.size = Vector2i(360,780)
	await process_frame
	await process_frame
	var bounds: Rect2 = plan.get_global_rect()
	var scroll: ScrollContainer
	var item: Node = plan.get_parent()
	while item != null:
		if item is ScrollContainer:
			scroll = item
			break
		item = item.get_parent()
	if not require(is_instance_valid(scroll) and bounds.size.x <= scroll.size.x + 1, "Shift plan must fit the scroll width on a narrow phone"):
		return
	game.queue_free()
	await process_frame
	print("PASS shift plan: Cities entry, city balance, offline state, local confirmation and server order")
	quit()
