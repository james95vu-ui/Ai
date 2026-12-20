extends SceneTree

const GAME = preload("res://main.tscn")
const ACCOUNT := "00000000-0000-4000-8000-000000000092"
const OTHER_ACCOUNT := "00000000-0000-4000-8000-000000000093"

class TowerClient extends Node:
	signal release_start
	var user_id := ACCOUNT
	var calls: Array[Dictionary] = []
	var status := {"enabled":true,"balance":5000,"period_start":"2026-12-24","claimed":false,
		"qualified_waves_today":0,"base_reward":200,"reward":1800,"attained_rank_index":8,
		"current_rank_index":7,"reward_multiplier":9,"reward_source":"highest_server_attained_rank"}
	var start_results: Array[Dictionary] = []
	var action_results: Array[Dictionary] = []
	var finish_results: Array[Dictionary] = []
	var block_start_once := false
	var start_waiting := false

	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true)})
		match method:
			"game_personal_tower_guard_task_status_v2":
				return {"ok":true,"data":status.duplicate(true)}
			"game_personal_tower_guard_wave_start_v2":
				if block_start_once:
					block_start_once = false
					start_waiting = true
					await release_start
				if start_results.is_empty(): return {"ok":false,"error":"connection timeout"}
				return start_results.pop_front()
			"game_personal_tower_guard_wave_action_v2":
				if action_results.is_empty(): return {"ok":false,"error":"connection timeout"}
				return action_results.pop_front()
			"game_personal_tower_guard_wave_finish_v2":
				if finish_results.is_empty(): return {"ok":false,"error":"connection timeout"}
				var result: Dictionary = finish_results.pop_front()
				if result.get("ok",false) and result.get("data") is Dictionary and bool(result.data.get("claimed",false)):
					status.claimed = true
					status.balance = int(result.data.balance)
					status.qualified_waves_today = 1
				return result
			_:
				return {"ok":false,"error":"unexpected RPC "+method}

func check(condition: bool, detail: String) -> bool:
	if not condition:
		push_error(detail)
		quit(1)
	return condition

func find_button(node: Node, method: String) -> Button:
	for candidate in node.find_children("*","Button",true,false):
		var current := candidate as Button
		for connection in current.get_signal_connection_list("pressed"):
			if connection.callable.get_method()==method:
				return current
	return null

func make_wave() -> Array:
	return [
		{"shard_id":1,"spawn_after_ms":0,"start_x":58.0,"start_y":158.0,"control_x":167.0,"control_y":230.0,"target_x":195.0,"target_y":342.0,"duration_ms":2800,"radius":17.0},
		{"shard_id":2,"spawn_after_ms":2000,"start_x":332.0,"start_y":174.0,"control_x":260.0,"control_y":277.0,"target_x":267.0,"target_y":420.0,"duration_ms":3000,"radius":17.0},
		{"shard_id":3,"spawn_after_ms":4000,"start_x":106.0,"start_y":292.0,"control_x":191.0,"control_y":375.0,"target_x":195.0,"target_y":498.0,"duration_ms":2700,"radius":17.0},
		{"shard_id":4,"spawn_after_ms":6000,"start_x":292.0,"start_y":310.0,"control_x":168.0,"control_y":345.0,"target_x":123.0,"target_y":420.0,"duration_ms":2500,"radius":17.0}
	]

func start_response() -> Dictionary:
	return {"ok":true,"data":{"enabled":true,"reward_enabled":true,"task_id":"tower_guard_daily_wave",
		"status":"active","challenge_id":"10000000-0000-4000-8000-000000000092","rules_version":1,
		"elapsed_ms":0,"wave":make_wave()}}

func _init() -> void:
	call_deferred("_test")

func _test() -> void:
	if not VisualPreview.active():
		push_error("Run with -- --visual-preview")
		quit(1)
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := TowerClient.new()
	game.add_child(client)
	game.online_client = client
	game.server_manager_income_active = true
	game.personal_wallet_status = "server"
	game.personal_wallet_account_id = ACCOUNT
	game.personal_wallet_balance = 5000
	game.personal_wallet_balance_fresh = true
	game.personal_server_reward_rank_index = 8
	game.personal_server_reward_multiplier = 9
	game.personal_server_tower_guard_status_fresh = true
	game.personal_server_tower_guard_enabled = true
	game.personal_server_tower_guard_reward = 1800
	game.coins = 91
	game.super_coins = 17
	client.start_results.append({"ok":false,"error":"connection timeout"})
	client.start_results.append(start_response())
	game.open_quests(3)
	await process_frame
	var start_button := find_button(game.body,"start_personal_tower_guard_task")
	if not check(start_button!=null,"Enabled server task exposes an explicit start button"):
		return
	start_button.pressed.emit()
	await create_timer(0.08).timeout
	var start_calls := client.calls.filter(func(call): return call.method=="game_personal_tower_guard_wave_start_v2")
	if not check(start_calls.size()==1 and game.tower_guard_overlay==null,"Start timeout does not start the local random game"):
		return
	var saved_nonce := str(game.personal_server_tower_guard_start_nonce)
	if not check(not saved_nonce.is_empty() and game.coins==91 and game.super_coins==17,"Uncertain server start keeps its nonce and never pays locally"):
		return
	game.open_quests(3)
	await process_frame
	start_button=find_button(game.body,"start_personal_tower_guard_task")
	if not check(start_button!=null,"Server status refresh keeps retry available"):
		return
	start_button.pressed.emit()
	await create_timer(0.12).timeout
	start_calls=client.calls.filter(func(call): return call.method=="game_personal_tower_guard_wave_start_v2")
	if not check(start_calls.size()==2 and start_calls[0].payload.p_request==saved_nonce and start_calls[1].payload.p_request==saved_nonce,"Retry reuses the same idempotency nonce"):
		return
	var overlay: Node = game.get("tower_guard_overlay")
	if not check(overlay!=null and bool(overlay.get("server_task_mode")) and overlay.get("server_wave").size()==4,"Daily task opens the server-issued four-shard wave in the familiar Tower Guard screen"):
		return
	var wave: Array = overlay.get("server_wave")
	if not check(int(wave[0].start_x)==58 and int(wave[0].target_y)==342,"Client displays the exact server-issued coordinates"):
		return
	client.action_results.append({"ok":false,"error":"connection timeout"})
	client.action_results.append({"ok":true,"data":{"enabled":true,"accepted":true,"replayed":true,"hit":true,
		"hit_shard_id":1,"action_count":1,"shards_destroyed":1,"lives":3,"elapsed_ms":1500}})
	overlay.set("field_scale",1.0)
	overlay.set("field_scale_x",1.0)
	overlay.call("_handle_tap",Vector2(195,342))
	await create_timer(0.08).timeout
	if not check(bool(overlay.get("server_action_failed")) and overlay.get("server_pending_action").sequence==1,"Action timeout preserves one pending sequence for exact retry"):
		return
	var action_calls := client.calls.filter(func(call): return call.method=="game_personal_tower_guard_wave_action_v2")
	var pending_action: Dictionary = overlay.get("server_pending_action")
	overlay.call("_handle_tap",Vector2(330,300))
	await create_timer(0.08).timeout
	action_calls=client.calls.filter(func(call): return call.method=="game_personal_tower_guard_wave_action_v2")
	if not check(action_calls.size()==2 and action_calls[0].payload==action_calls[1].payload and action_calls[1].payload.p_sequence==1,"Action retry sends the same coordinates/sequence and does not trust a client score"):
		return
	if not check(bool(overlay.get("server_destroyed").has(1)) and int(overlay.get("score"))==1 and game.coins==91 and game.super_coins==17,"Only the server hit result changes the wave display; local wallets remain untouched"):
		return
	overlay.set("server_anchor_elapsed_ms",10000.0)
	overlay.set("server_anchor_local_msec",Time.get_ticks_msec())
	client.finish_results.append({"ok":false,"error":"connection timeout"})
	client.finish_results.append({"ok":true,"data":{"enabled":true,"finished":true,"replayed":false,"qualified":true,"claimed":true,
		"task_id":"tower_guard_daily_wave","period_start":"2026-12-24","balance":6800,"base_reward_coins":200,
		"reward_coins":1800,"reward_rank_index":8,"reward_multiplier":9,"lives":1}})
	overlay.call("_finish_server_wave")
	await create_timer(0.08).timeout
	if not check(bool(overlay.get("server_finish_failed")) and game.personal_wallet_balance==5000 and game.coins==91,"Uncertain finish has no local reward fallback"):
		return
	overlay.call("_handle_tap",Vector2(195,400))
	await create_timer(0.12).timeout
	await process_frame
	if not check(bool(overlay.get("server_task_finished")) and game.personal_wallet_balance==6800 and game.personal_server_tower_guard_claimed,"Server finish receipt updates the server wallet and daily claim status"):
		return
	if not check(game.coins==91 and game.super_coins==17,"Tower Guard reward does not touch legacy coins or city tokens"):
		return
	game.close_tower_guard()
	game.launch_tower_guard()
	await process_frame
	var offline_game: Node = game.get("tower_guard_overlay")
	if not check(offline_game!=null and not bool(offline_game.get("server_task_mode")) and offline_game.get("enemies").size()==4,"Original random offline Tower Guard still starts with its four opening shards"):
		return
	game.close_tower_guard()
	var resumed := preload("res://ui/tower_guard_game.gd").new()
	resumed.configure_server_task(game,{
		"challenge_id":"10000000-0000-4000-8000-000000000094","wave":make_wave(),"elapsed_ms":3100,
		"action_count":2,"shards_destroyed":1,"lives":1,"shield_cooldown_remaining_ms":425,
		"shard_state":[{"shard_id":1,"status":"destroyed"},{"shard_id":2,"status":"impacted"},
			{"shard_id":3,"status":"flying"},{"shard_id":4,"status":"flying"}]},ACCOUNT,100)
	root.add_child(resumed)
	await process_frame
	if not check(int(resumed.get("server_action_sequence"))==2 and int(resumed.get("score"))==1 and int(resumed.get("lives"))==1,
		"Resuming an issued wave restores the authoritative sequence, score and lives"):
		return
	if not check(resumed.get("server_destroyed").has(1) and resumed.get("server_impacted").has(2) and float(resumed.get("shield_cooldown"))>0.30 and float(resumed.get("shield_cooldown"))<=0.425,
		"Resuming restores destroyed/impacted shards and server cooldown"):
		return
	resumed.queue_free()
	game.queue_free()
	await process_frame

	var switched_game := GAME.instantiate()
	root.add_child(switched_game)
	await process_frame
	var switched_client := TowerClient.new()
	switched_client.block_start_once = true
	switched_client.start_results.append(start_response())
	switched_game.add_child(switched_client)
	switched_game.online_client = switched_client
	switched_game.server_manager_income_active = true
	switched_game.personal_wallet_status = "server"
	switched_game.personal_wallet_account_id = ACCOUNT
	switched_game.personal_wallet_balance = 5000
	switched_game.personal_wallet_balance_fresh = true
	switched_game.coins = 93
	switched_game.super_coins = 7
	switched_game.personal_server_tower_guard_status_fresh = true
	switched_game.personal_server_tower_guard_enabled = true
	switched_game.open_quests(3)
	await process_frame
	var switch_button := find_button(switched_game.body,"start_personal_tower_guard_task")
	if not check(switch_button!=null,"Account-switch test has a server-task start control"):
		return
	switch_button.pressed.emit()
	await process_frame
	if not check(switched_client.start_waiting,"Start request is pending before account switch"):
		return
	switched_client.user_id = OTHER_ACCOUNT
	switched_client.release_start.emit()
	await create_timer(0.1).timeout
	if not check(switched_game.tower_guard_overlay==null and switched_game.personal_wallet_balance==5000 and switched_game.coins==93 and switched_game.super_coins==7,"Late start response after account switch cannot open a wave or alter either wallet"):
		return
	print("PASS Tower Guard server UI: retry nonce, server wave coordinates, action replay, finish timeout/retry, rank receipt, account switch guard and unchanged random offline game")
	quit()
