extends SceneTree

const Game := preload("res://main.tscn")
const Exchange := preload("res://ui/city_coin_exchange.gd")

class LocalExchange extends Exchange:
	func preview_mode() -> bool:
		return false

	func remember(entry: Dictionary) -> bool:
		pending = entry
		return true

class TestServer extends Node:
	var user_id := "00000000-0000-4000-8000-000000000057"
	var requests: Array[Dictionary] = []
	var failed := false
	var deployed := false

	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		match method:
			Exchange.STATUS_RPC:
				if not deployed:
					return {"ok":false,"error_code":"PGRST202"}
				return {"ok":true,"data":{"enabled":true,"rate":10,"lot":10,"daily_limit":1000,"remaining":1000,"super_balance":"300","city_balance":"0"}}
			Exchange.EXCHANGE_RPC:
				requests.append(payload.duplicate(true))
				if not failed:
					failed = true
					return {"ok":false}
				return {"ok":true,"data":{"ok":true,"replayed":true,"city_units":int(payload.p_city_units)}}
		return {"ok":false}

func _init() -> void:
	call_deferred("_test")

func require(yes: bool, message: String) -> bool:
	if not yes:
		push_error(message)
		quit(1)
	return yes

func _test() -> void:
	if not require(VisualPreview.active(), "Preview required"):
		return
	var game := Game.instantiate()
	root.add_child(game)
	await process_frame
	game.show_screen(1)
	var plan: Node = game.body.find_child("ShiftPlan",true,false)
	var page: Node = plan.get_parent()
	plan.find_child("OpenCityExchange",true,false).pressed.emit()
	if not require(page.screen == "exchange" and page.find_child("CityCoinExchange",true,false) != null, "Exchange must open from the shift plan"):
		return
	var server := TestServer.new()
	game.add_child(server)
	game.online_client = server
	var exchange := LocalExchange.new()
	page.detail_surface.add_child(exchange)
	exchange.setup(page)
	if not require(exchange.feedback.begins_with("Обмен ещё не включён") and server.requests.is_empty(), "Missing server endpoint is explained without charging"):
		return
	server.deployed = true
	await exchange.refresh()
	var amount := exchange.find_child("CityExchangeAmount",true,false) as SpinBox
	if not require(amount != null and int(amount.max_value) == 30, "Amount bounded by confirmed personal balance"):
		return
	amount.value = 20
	exchange.find_child("PreviewCityExchange",true,false).pressed.emit()
	if not require(server.requests.is_empty(), "Preview must not spend any coins"):
		return
	exchange.find_child("ConfirmCityExchange",true,false).pressed.emit()
	if not require(server.requests.size() == 1 and server.requests[0].p_city_units == 20 and exchange.pending.has("request"), "Lost reply keeps the original transaction"):
		return
	exchange.find_child("RetryCityExchange",true,false).pressed.emit()
	if not require(server.requests.size() == 2 and server.requests[0] == server.requests[1] and exchange.pending.is_empty(), "Retry uses precisely the same request"):
		return
	print("PASS exchange panel: city route, server quote cap, explicit confirmation and exact replay")
	quit(0)
