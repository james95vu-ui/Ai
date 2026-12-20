extends SceneTree

const GAME = preload("res://main.tscn")
const ChestPage = preload("res://ui/chest_page.gd")

class ChestClient extends Node:
	var user_id := "00000000-0000-4000-8000-000000000061"
	var calls: Array[Dictionary] = []
	var status_bigint: Dictionary = {"ok":true,"data":{"enabled":true,"remaining_seconds":0,"total_opened":1,"wallet_balance":900,"attained_rank_index":8,"reward_multiplier":9,"reward_source":"highest_server_attained_rank","chest_reward_min":2250,"chest_reward_max":7200}}
	var status_legacy: Dictionary = {"ok":true,"data":[{"remaining_seconds":0,"total_opened":0,"wallet_coins":77}]}
	var open_bigint: Dictionary = {"ok":false,"error":"connection timeout"}
	var open_legacy: Dictionary = {"ok":true,"data":[{"reward_coins":250,"remaining_seconds":14400,"wallet_coins":327}]}

	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true)})
		match method:
			"game_personal_chest_status_v1": return status_bigint.duplicate(true)
			"game_chest_status": return status_legacy.duplicate(true)
			"game_personal_open_chest_v1": return open_bigint.duplicate(true)
			"game_open_chest": return open_legacy.duplicate(true)
		return {"ok":false,"error":"unexpected RPC"}

func _init() -> void:
	call_deferred("_test")

func _find_page(game: Node) -> Node:
	return game.find_child("PersonalChestPage", true, false)

func _press(page: Node, node_name: String) -> void:
	var control := page.find_child(node_name, true, false) as Button
	assert(control != null, "Missing chest control: " + node_name)
	control.pressed.emit()

func _test() -> void:
	if not VisualPreview.active():
		push_error("Run chest UI coverage with -- --visual-preview.")
		quit(1)
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := ChestClient.new()
	game.add_child(client)
	game.online_client = client
	game.coins = 500
	var local_before := int(game.coins)
	game.remember_server_manager_income_activation(true)
	var legacy_page := ChestPage.new()
	legacy_page.name = "PersonalChestPage"
	legacy_page.game = game
	game.body.add_child(legacy_page)
	await process_frame
	await process_frame
	var page := _find_page(game)
	assert(page is ChestPage)
	assert(client.calls.back().method == "game_personal_chest_status_v1", "Activated account uses bigint status RPC")
	assert(page.server_mode == "bigint" and page.balance == 900)
	assert(int(game.coins) == local_before)

	_press(page, "OpenChestButton")
	await process_frame
	assert(client.calls.back().method == "game_personal_open_chest_v1")
	assert(int(game.coins) == local_before, "A failed server open never credits local coins")
	var nonce: String = client.calls.back().payload.p_request
	assert(not nonce.is_empty() and nonce == page.pending_nonce)
	client.status_bigint.data.remaining_seconds = 0
	page.refresh_status()
	await process_frame
	client.open_bigint = {"ok":true,"data":{"enabled":true,"opened":true,"replayed":true,
		"reward_coins":2250,"base_reward_coins":250,"reward_rank_index":8,"reward_multiplier":9,"remaining_seconds":14400,"total_opened":2,"wallet_balance":3150}}
	_press(page, "OpenChestButton")
	await process_frame
	assert(client.calls.back().method == "game_personal_open_chest_v1")
	assert(client.calls.back().payload.p_request == nonce, "Retry reuses the same persisted chest nonce")
	assert(page.balance == 3150 and page.total_opened == 2)
	assert(int(game.coins) == local_before, "Server chest rewards never enter the local wallet")

	client.status_bigint = {"ok":false,"error":"network unavailable"}
	page.refresh_status()
	await process_frame
	assert(page.server_mode == "bigint")
	assert(client.calls.back().method == "game_personal_chest_status_v1", "Offline active status never falls back to legacy RPC")
	assert(int(game.coins) == local_before)

	game.remember_server_manager_income_activation(false)
	client.status_legacy = {"ok":true,"data":[{"remaining_seconds":0,"total_opened":0,"wallet_coins":77}]}
	page.refresh_status()
	await process_frame
	assert(client.calls.back().method == "game_chest_status", "Unmigrated account retains legacy RPC")
	client.open_legacy = {"ok":true,"data":[{"reward_coins":250,"remaining_seconds":14400,"wallet_coins":327}]}
	page.remaining_seconds = 0
	_press(page, "OpenChestButton")
	await process_frame
	assert(client.calls.back().method == "game_open_chest")
	assert(client.calls.back().payload.is_empty(), "Legacy RPC signature remains argument-free")
	assert(page.balance == 327 and int(game.coins) == local_before, "Legacy server wallet stays separate from local coins")
	print("PASS chest page: bigint status/open, no local fallback, nonce retry, offline isolation, and legacy contract")
	quit()
