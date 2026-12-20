extends SceneTree

const GAME = preload("res://main.tscn")
const ACCOUNT := "00000000-0000-4000-8000-000000000081"

class WalletClient extends Node:
	var user_id := ACCOUNT
	var calls: Array[Dictionary] = []
	var status := {"ok":true,"data":{"enabled":true,"balance":5000}}
	var upgrade_status := {"ok":true,"data":{"enabled":true,"balance":5000,"levels":{"energy":1,"regen":1}}}
	var energy_status := {"ok":true,"data":{"enabled":true,"balance":5000,"energy":400,"capacity":400,"rate":1.5,"refill_count":0,"refill_price":0,"boost_active":false,"boost_seconds_remaining":0,"boost_cost":24}}
	var achievement_status := {"ok":true,"data":{"enabled":true,"balance":5000,"confirmed_taps":99,"claimed_goals":[],"attained_rank_index":0,"current_rank_index":1,"reward_multiplier":1,"reward_source":"highest_server_attained_rank"}}
	var claim_responses: Array[Dictionary] = []

	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true)})
		match method:
			"game_personal_manager_income_status_v1": return status.duplicate(true)
			"game_personal_energy_upgrade_status_v1": return upgrade_status.duplicate(true)
			"game_personal_energy_status_v1": return energy_status.duplicate(true)
			"game_personal_tap_achievements_status_v1": return achievement_status.duplicate(true)
			"game_personal_tap_achievement_claim_v1":
				if claim_responses.is_empty(): return {"ok":false,"error":"unexpected claim"}
				return claim_responses.pop_front()
			_: return {"ok":false,"error":"unexpected RPC "+method}

func _init() -> void:
	call_deferred("_test")

func check(condition: bool, detail: String) -> bool:
	if not condition:
		push_error(detail)
		quit(1)
	return condition

func find_claim_button(node: Node) -> Button:
	for candidate in node.find_children("*", "Button", true, false):
		var button := candidate as Button
		for connection in button.get_signal_connection_list("pressed"):
			if connection.callable.get_method() == "claim_achievement":
				return button
	return null

func _test() -> void:
	if not VisualPreview.active():
		push_error("Run with -- --visual-preview")
		quit(1)
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := WalletClient.new()
	game.add_child(client)
	game.online_client = client
	game.city = game.CITIES[0]
	game.coins = 77
	game.super_coins = 13
	game.load_server_manager_income_activation(ACCOUNT)
	game.server_manager_income_active = true
	await game.refresh_personal_wallet_status(ACCOUNT)
	if not check(game.personal_server_tap_achievements_fresh and game.personal_server_confirmed_taps == 99,"Achievement progress must load from confirmed server taps"):
		return
	game.open_quests(2)
	await process_frame
	if not check(find_claim_button(game.body) == null,"Below-threshold server achievement must not expose a claim button"):
		return
	client.achievement_status.data.confirmed_taps = 100
	await game.refresh_personal_tap_achievements_status(ACCOUNT)
	game.open_quests(2)
	await process_frame
	var claim_button := find_claim_button(game.body)
	if not check(claim_button != null,"The 100-tap server achievement must expose the real claim button at threshold"):
		return
	var local_coins: int = game.coins
	var city_tokens: int = game.super_coins
	client.claim_responses.append({"ok":false,"error":"connection timeout"})
	claim_button.pressed.emit()
	await create_timer(0.06).timeout
	var claim_calls := client.calls.filter(func(call): return call.method == "game_personal_tap_achievement_claim_v1")
	if not check(claim_calls.size() == 1 and claim_calls[0].payload.p_goal == 100,"The achievement button must send only the selected goal to the server"):
		return
	if not check(game.coins == local_coins and game.super_coins == city_tokens and game.personal_server_tap_achievements_fresh,"An uncertain claim must not mutate local coins/city tokens and must refresh verified progress"):
		return
	client.claim_responses.append({"ok":true,"data":{"enabled":true,"claimed":true,"replayed":true,"goal":100,"reward_coins":200,"balance":5200,"confirmed_taps":100,"claimed_goals":[100]}})
	game.open_quests(2)
	await process_frame
	claim_button = find_claim_button(game.body)
	if not check(claim_button != null,"A claim can be safely retried after a lost response"):
		return
	claim_button.pressed.emit()
	await create_timer(0.06).timeout
	claim_calls = client.calls.filter(func(call): return call.method == "game_personal_tap_achievement_claim_v1")
	if not check(claim_calls.size() == 2 and claim_calls[1].payload.p_goal == 100,"Retry must use the same idempotent achievement goal"):
		return
	if not check(game.personal_wallet_balance == 5200 and game.personal_server_tap_achievements_claimed == [100],"UI must update from the server claim receipt"):
		return
	if not check(game.coins == local_coins and game.super_coins == city_tokens and game.achievements.is_empty(),"Server claims must leave local and city balances and local save claims untouched"):
		return
	game.server_manager_income_active = false
	game.personal_wallet_status = "local"
	game.taps = 100
	game.earned_coins = 0
	game.level_rewarded = 1
	game.earned_rank = 0
	game.claim_achievement(100)
	if not check(game.coins == local_coins + 200 and game.super_coins == city_tokens + 1,"Unmigrated local achievements preserve the existing coin and city-token reward"):
		return
	if not check(client.calls.filter(func(call): return call.method == "game_personal_tap_achievement_claim_v1").size() == 2,"Local legacy achievement mode must not call the server"):
		return
	print("PASS tap achievement UI: server threshold, actual claim button, timeout/replay, no local fallback, legacy guest reward")
	quit()
