extends SceneTree

const Game = preload("res://ui/coin_hunter_game.gd")

class FakeApi extends Node:
	var user_id := "00000000-0000-4000-8000-000000000091"
	var calls: Array[Dictionary] = []
	var start_ok := true
	var delay_start := false
	var start_timeout_once := false
	var malformed_start := false

	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true)})
		match method:
			"game_personal_coin_hunter_run_start_v2":
				if delay_start:
					await get_tree().create_timer(0.12).timeout
				if malformed_start:
					return {"ok":true,"data":{"enabled":true,"rules_version":1,"status":"active","coin_challenge":{"elapsed_ms":4000,"target_x":674,"target_y":356,"pickup_radius":30}}}
				if start_timeout_once:
					start_timeout_once = false
					return {"ok":false,"error":"response timeout after server commit"}
				if not start_ok:
					return {"ok":false,"error":"feature_not_enabled"}
				return {"ok":true,"data":{"enabled":true,"run_id":"10000000-0000-4000-8000-000000000091","rules_version":1,"status":"active","action_count":0,"coin_challenge":{"elapsed_ms":4000,"target_x":674,"target_y":356,"pickup_radius":30}}}
			"game_personal_coin_hunter_run_action_v2":
				return {"ok":true,"data":{"enabled":true,"accepted":true,"replayed":false,"action_count":int(payload.get("p_sequence",0)),"coin_caught":int(payload.get("p_sequence",0))>=3}}
			"game_personal_coin_hunter_run_finish_v2":
				return {"ok":true,"data":{"enabled":true,"finished":true,"qualified":true,"coin_caught":true,"status":"qualified","action_count":3}}
			"game_coin_hunter_ranking_v1":
				return {"ok":true,"data":[]}
			_:
				return {"ok":false,"error":"unexpected rpc "+method}

class FakeHost extends Node:
	var online_client: Node
	var personal_wallet_status := "server"
	var personal_wallet_account_id := "00000000-0000-4000-8000-000000000091"
	var server_manager_income_active := true
	var coins := 123
	var super_coins := 7
	var refresh_count := 0

	func refresh_personal_daily_tasks_status(_account_id: String) -> void:
		refresh_count += 1

func _init() -> void:
	call_deferred("_test")

func check(condition: bool, detail: String) -> bool:
	if not condition:
		push_error(detail)
		quit(1)
	return condition

func make_game(host: FakeHost) -> Game:
	var game := Game.new()
	game.configure(host)
	root.add_child(game)
	return game

func _test() -> void:
	var host := FakeHost.new()
	var api := FakeApi.new()
	host.online_client = api
	host.add_child(api)
	root.add_child(host)
	var game := make_game(host)
	await process_frame
	game.set_process(false)
	game.server_run_test_override = true
	game._begin_run()
	await create_timer(0.03).timeout
	for _i in range(3):
		game._press_jump()
	await create_timer(0.55).timeout
	game._end_run()
	await create_timer(0.08).timeout
	var starts := api.calls.filter(func(call): return call.method == "game_personal_coin_hunter_run_start_v2")
	var actions := api.calls.filter(func(call): return call.method == "game_personal_coin_hunter_run_action_v2")
	var finishes := api.calls.filter(func(call): return call.method == "game_personal_coin_hunter_run_finish_v2")
	if not check(starts.size()==1 and starts[0].payload.has("p_request"),"Server run start uses one request nonce; starts="+str(starts)):
		return
	if not check(actions.size()==3 and actions[0].payload.p_sequence==1 and actions[2].payload.p_sequence==3,"Jump events are sent as an ordered server journal"):
		return
	if not check(game.server_coin_challenge.target_x==674 and game.server_coin_challenge.target_y==356 and game.server_coin_caught,"Server-issued coin coordinates and server-confirmed catch reach the Coin Hunter view"):
		return
	if not check(finishes.size()==1 and finishes[0].payload.keys()==["p_run_id"],"Run finish sends only the server run id; no score or reward is submitted"):
		return
	if not check(host.refresh_count==1 and host.coins==123 and host.super_coins==7,"Qualified run refreshes server task status without local wallet or city reward"):
		return
	if not check(api.calls.all(func(call): return call.method!="game_personal_claim_coin_hunter_task_v1" and call.method!="game_personal_open_chest_v1"),"Completing a run does not award locally"):
		return
	game.queue_free()

	var offline_host := FakeHost.new()
	offline_host.server_manager_income_active = false
	offline_host.personal_wallet_status = "local"
	var offline_api := FakeApi.new()
	offline_host.online_client = offline_api
	offline_host.add_child(offline_api)
	root.add_child(offline_host)
	var offline_game := make_game(offline_host)
	await process_frame
	offline_game.set_process(false)
	offline_game._begin_run()
	offline_game._press_jump()
	await create_timer(0.04).timeout
	if not check(offline_api.calls.filter(func(call): return call.method.begins_with("game_personal_coin_hunter_run_")).is_empty(),"Local and offline play never creates a verified run or reward"):
		return
	offline_game.queue_free()

	var failed_host := FakeHost.new()
	var failed_api := FakeApi.new()
	failed_api.start_ok = false
	failed_host.online_client = failed_api
	failed_host.add_child(failed_api)
	root.add_child(failed_host)
	var failed_game := make_game(failed_host)
	await process_frame
	failed_game.set_process(false)
	failed_game.server_run_test_override = true
	failed_game._begin_run()
	await create_timer(0.04).timeout
	failed_game._press_jump()
	failed_game._end_run()
	await create_timer(0.04).timeout
	if not check(failed_api.calls.filter(func(call): return call.method=="game_personal_coin_hunter_run_action_v2" or call.method=="game_personal_coin_hunter_run_finish_v2").is_empty(),"Disabled or failed server start cannot fall back to a client result"):
		return
	if not check(failed_host.coins==123 and failed_host.super_coins==7,"Failed run does not alter either wallet"):
		return
	failed_game.queue_free()

	var malformed_host := FakeHost.new()
	var malformed_api := FakeApi.new()
	malformed_api.malformed_start = true
	malformed_host.online_client = malformed_api
	malformed_host.add_child(malformed_api)
	root.add_child(malformed_host)
	var malformed_game := make_game(malformed_host)
	await process_frame
	malformed_game.set_process(false)
	malformed_game.server_run_test_override = true
	malformed_game._begin_run()
	await create_timer(0.04).timeout
	malformed_game._press_jump()
	malformed_game._end_run()
	await create_timer(0.04).timeout
	if not check(not malformed_game.server_run_active and malformed_api.calls.filter(func(call): return call.method=="game_personal_coin_hunter_run_action_v2" or call.method=="game_personal_coin_hunter_run_finish_v2").is_empty(),"Malformed server run response cannot qualify or fall back to client progress"):
		return
	malformed_game.queue_free()

	var retry_host := FakeHost.new()
	var retry_api := FakeApi.new()
	retry_api.start_timeout_once = true
	retry_host.online_client = retry_api
	retry_host.add_child(retry_api)
	root.add_child(retry_host)
	var retry_game := make_game(retry_host)
	await process_frame
	retry_game.set_process(false)
	retry_game.server_run_test_override = true
	retry_game._begin_run()
	await create_timer(0.62).timeout
	var retried_starts := retry_api.calls.filter(func(call): return call.method=="game_personal_coin_hunter_run_start_v2")
	if not check(retried_starts.size()==2 and retried_starts[0].payload.p_request==retried_starts[1].payload.p_request and retry_game.server_run_active,"Uncertain run start retries with the identical nonce and recovers the server run"):
		return
	retry_game._press_jump()
	await create_timer(0.14).timeout
	retry_game._end_run()
	await create_timer(0.05).timeout
	retry_game.queue_free()

	var switched_host := FakeHost.new()
	var switched_api := FakeApi.new()
	switched_api.delay_start = true
	switched_host.online_client = switched_api
	switched_host.add_child(switched_api)
	root.add_child(switched_host)
	var switched_game := make_game(switched_host)
	await process_frame
	switched_game.set_process(false)
	switched_game.server_run_test_override = true
	switched_game._begin_run()
	await create_timer(0.02).timeout
	switched_api.user_id = "00000000-0000-4000-8000-000000000092"
	switched_host.personal_wallet_account_id = switched_api.user_id
	await create_timer(0.2).timeout
	if not check(not switched_game.server_run_active and switched_game.server_run_id.is_empty(),"Late run response from a previous account is discarded"):
		return
	print("PASS Coin Hunter client: server run nonce/coin target, sequenced jump overlap receipt, score-free finish, no local award, offline/disabled behavior and account-switch race")
	quit()
