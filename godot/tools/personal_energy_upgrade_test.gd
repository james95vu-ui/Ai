extends SceneTree

const GAME = preload("res://main.tscn")
const ACCOUNT := "00000000-0000-4000-8000-000000000071"

class WalletClient extends Node:
	var user_id := ACCOUNT
	var calls: Array[Dictionary] = []
	var status_response: Dictionary = {"ok": true, "data": {"enabled": true, "balance": 5000}}
	var upgrade_status_response: Dictionary = {"ok": true, "data": {"enabled": true, "balance": 5000, "levels": {"energy": 1, "regen": 1}}}
	var energy_status_response: Dictionary = {"ok":true,"data":{"enabled":true,"balance":5000,"energy":400,"capacity":400,"rate":1.5,"refill_count":0,"refill_price":0,"boost_active":false,"boost_seconds_remaining":0,"boost_cost":24}}
	var purchase_responses: Array[Dictionary] = []
	var refill_responses: Array[Dictionary] = []
	var boost_responses: Array[Dictionary] = []

	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method": method, "payload": payload.duplicate(true)})
		match method:
			"game_personal_manager_income_status_v1":
				return status_response.duplicate(true)
			"game_personal_energy_upgrade_status_v1":
				return upgrade_status_response.duplicate(true)
			"game_personal_energy_status_v1":
				return energy_status_response.duplicate(true)
			"game_personal_tap_achievements_status_v1":
				return {"ok":true,"data":{"enabled":true,"balance":int(status_response.data.balance),"confirmed_taps":0,"claimed_goals":[]}}
			"game_purchase_personal_energy_upgrade_v1":
				if purchase_responses.is_empty():
					return {"ok": false, "error": "connection timeout"}
				return purchase_responses.pop_front()
			"game_personal_energy_refill_v1":
				if refill_responses.is_empty():
					return {"ok":false,"error":"connection timeout"}
				return refill_responses.pop_front()
			"game_personal_tap_boost_v1":
				if boost_responses.is_empty():
					return {"ok":false,"error":"connection timeout"}
				return boost_responses.pop_front()
			_:
				return {"ok": false, "error": "unexpected RPC " + method}

func _init() -> void:
	call_deferred("_test")

func check(condition: bool, detail: String) -> bool:
	if not condition:
		push_error(detail)
		quit(1)
	return condition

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
	game.game_unlocked = true
	game.coins = 777
	game.super_coins = 33
	game.total_spent = 10
	game.load_server_manager_income_activation(ACCOUNT)
	game.server_manager_income_active = true
	game.personal_wallet_status = "offline_active"
	await game.refresh_personal_wallet_status(ACCOUNT)
	if not check(game.personal_wallet_status == "server" and game.personal_upgrade_levels_fresh, "Godot must load server balance and server-owned energy upgrade levels"):
		return
	game.energy_page()
	await process_frame
	var purchase_button: Button = game.upgrade_buttons["energy"]
	if not check(not purchase_button.disabled, "Energy purchase button must be enabled from fresh server data"):
		return
	client.upgrade_status_response = {"ok": false, "error": "offline"}
	await game.refresh_personal_wallet_status(ACCOUNT)
	if not check(not game.personal_upgrade_levels_fresh and game.upgrade_buttons["energy"].disabled, "Missing server catalogue must disable the real purchase button"):
		return
	game.upgrade_buttons["energy"].emit_signal("pressed")
	await process_frame
	if not check(client.calls.filter(func(call): return call.method == "game_purchase_personal_energy_upgrade_v1").is_empty(), "Disabled server catalogue must not call local or remote purchase"):
		return
	client.upgrade_status_response = {"ok": true, "data": {"enabled": true, "balance": 5000, "levels": {"energy": 1, "regen": 1}}}
	await game.refresh_personal_wallet_status(ACCOUNT)
	client.purchase_responses.append({"ok": false, "error": "connection timeout"})
	game.upgrade_buttons["energy"].emit_signal("pressed")
	await create_timer(0.05).timeout
	var purchase_calls := client.calls.filter(func(call): return call.method == "game_purchase_personal_energy_upgrade_v1")
	if not check(purchase_calls.size() == 1, "The actual energy button must issue the server purchase RPC"):
		return
	var nonce: String = purchase_calls[0].payload.p_request
	if not check(not nonce.is_empty() and game.personal_upgrade_nonces.get(ACCOUNT + ":energy", "") == nonce, "Uncertain RPC must keep its per-action nonce for retry"):
		return
	if not check(game.coins == 777 and game.super_coins == 33 and game.total_spent == 10, "Network failure must not debit local coins, city points, or local spend counters"):
		return
	if not check(game.personal_wallet_status == "server" and game.personal_upgrade_levels_fresh, "Status refresh can restore authoritative purchase readiness without switching to local mode"):
		return
	client.energy_status_response.data.capacity = 450
	client.energy_status_response.data.refill_price = 20
	client.energy_status_response.data.balance = 3800
	client.purchase_responses.append({"ok": true, "data": {"enabled": true, "replayed": true, "balance": 3800, "upgrade": "energy", "level": 2, "price": 1200, "levels": {"energy": 2, "regen": 1}}})
	game.upgrade_buttons["energy"].emit_signal("pressed")
	await create_timer(0.05).timeout
	purchase_calls = client.calls.filter(func(call): return call.method == "game_purchase_personal_energy_upgrade_v1")
	if not check(purchase_calls.size() == 2 and purchase_calls[1].payload.p_request == nonce, "Retry from the same Godot button must reuse the uncertain operation nonce"):
		return
	if not check(game.personal_wallet_balance == 3800 and game.reserve_level == 2 and game.personal_upgrade_levels["energy"] == 2, "Successful RPC must refresh balance and apply only the server-returned level"):
		return
	if not check(game.coins == 777 and game.super_coins == 33 and game.total_spent == 10, "Successful server purchase must leave the local wallet and city points untouched"):
		return
	if not check(not game.personal_upgrade_nonces.has(ACCOUNT + ":energy"), "Confirmed operation nonce should be cleared only after server success"):
		return
	game.personal_wallet_balance = 3800
	game.energy = 100
	game.personal_energy_refill_price = 120
	game.personal_energy_fresh = true
	game.energy_page()
	await process_frame
	var refill_button: Button = game.energy_refill_button
	if not check(not refill_button.disabled, "Server refill button must use the fresh server price and balance"):
		return
	client.refill_responses.append({"ok":false,"error":"connection timeout"})
	var local_before_refill: int = game.coins
	refill_button.emit_signal("pressed")
	await create_timer(0.05).timeout
	var refill_calls := client.calls.filter(func(call): return call.method == "game_personal_energy_refill_v1")
	if not check(refill_calls.size() == 1 and game.personal_wallet_status == "offline_active", "Actual refill button must call the server and fail closed on timeout"):
		return
	var refill_nonce: String = refill_calls[0].payload.p_request
	if not check(game.coins == local_before_refill and game.energy == 100 and game.personal_upgrade_nonces.get(ACCOUNT + ":energy_refill", "") == refill_nonce, "Uncertain refill must neither debit local coins nor fill local energy and must keep its nonce"):
		return
	game.personal_wallet_status = "server"
	game.personal_wallet_balance_fresh = true
	game.personal_energy_fresh = true
	client.refill_responses.append({"ok":true,"data":{"enabled":true,"replayed":true,"balance":3680,"energy":450,"capacity":450,"rate":1.5,"refill_count":1,"refill_price":0}})
	refill_button.emit_signal("pressed")
	await create_timer(0.05).timeout
	refill_calls = client.calls.filter(func(call): return call.method == "game_personal_energy_refill_v1")
	if not check(refill_calls.size() == 2 and refill_calls[1].payload.p_request == refill_nonce, "Retry from the real refill button must repeat the same nonce"):
		return
	if not check(game.personal_wallet_balance == 3680 and game.energy == 450 and game.energy_refills == 1, "Successful refill must use only server balance and energy values"):
		return
	if not check(game.coins == local_before_refill and game.super_coins == 33 and game.total_spent == 10, "Server refill must preserve isolated local wallet, city points, and local spending history"):
		return
	client.energy_status_response.data.boost_active = false
	client.energy_status_response.data.boost_seconds_remaining = 0
	client.energy_status_response.data.boost_cost = 24
	client.energy_status_response.data.capacity = 450
	client.energy_status_response.data.energy = 450
	client.energy_status_response.data.refill_count = 1
	client.energy_status_response.data.refill_price = 0
	client.upgrade_status_response.data.levels.energy = 2
	game.personal_wallet_balance = 3800
	game.personal_wallet_balance_fresh = true
	game.personal_server_boost_fresh = true
	game.boost_page()
	await process_frame
	var boost_button: Button = game.boost_buy_button
	if not check(not boost_button.disabled and game.boost_cost() == 24, "Server boost button must use the authoritative price and balance"):
		return
	client.boost_responses.append({"ok":false,"error":"connection timeout"})
	boost_button.emit_signal("pressed")
	await create_timer(0.05).timeout
	var boost_calls := client.calls.filter(func(call): return call.method == "game_personal_tap_boost_v1")
	if not check(boost_calls.size() == 1 and game.personal_upgrade_nonces.has(ACCOUNT + ":tap_boost"), "Uncertain boost activation must keep its nonce and not fall back locally"):
		return
	var boost_nonce: String = boost_calls[0].payload.p_request
	if not check(game.coins == local_before_refill and game.super_coins == 33, "Failed server boost must leave local and city balances unchanged"):
		return
	client.energy_status_response.data.balance = 3800
	client.boost_responses.append({"ok":true,"data":{"enabled":true,"replayed":true,"balance":3776,"energy":450,"capacity":450,"rate":1.5,"refill_count":1,"refill_price":0,"boost_active":true,"boost_seconds_remaining":60,"boost_cost":24}})
	boost_button.emit_signal("pressed")
	await create_timer(0.05).timeout
	boost_calls = client.calls.filter(func(call): return call.method == "game_personal_tap_boost_v1")
	if not check(boost_calls.size() == 2 and boost_calls[1].payload.p_request == boost_nonce, "Retry must reuse the same boost nonce"):
		return
	if not check(game.personal_wallet_balance == 3776 and game.boost_until > int(Time.get_unix_time_from_system()) and boost_button.disabled, "Successful boost must trust server balance/expiry and disable duplicate activation"):
		return
	if not check(game.coins == local_before_refill and game.super_coins == 33 and game.total_spent == 10, "Server boost must not debit local money or city points"):
		return
	print("PASS energy and boost UI: server-only refill/boost buttons, timeout, nonce retry, no local fallback, server expiry and balance refresh")
	quit()
