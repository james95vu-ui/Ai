extends SceneTree

const GAME = preload("res://main.tscn")
const ACCOUNT := "00000000-0000-4000-8000-000000000091"

class DailyClient extends Node:
	var user_id := ACCOUNT
	var calls: Array[Dictionary] = []
	var status_data := {"enabled":true,"balance":5000,"server_time":"2026-12-24T12:00:00+00:00",
		"day_start":"2026-12-24","day_ends_at":"2026-12-25T00:00:00+00:00",
		"week_start":"2026-12-21","week_ends_at":"2026-12-28T00:00:00+00:00",
		"confirmed_taps_today":1000,"confirmed_taps_week":15000,"boosts_today":1,
		"daily_login_claimed":false,"daily_taps_claimed":false,"daily_boost_claimed":false,
		"weekly_taps_claimed":false,"source":"server_confirmed_receipts","reward_power_level":1,
		"attained_rank_index":0,"current_rank_index":1,"reward_multiplier":1,"reward_source":"highest_server_attained_rank",
		"daily_login_reward":500,"daily_taps_reward":3000,"daily_boost_reward":750,"weekly_taps_reward":12000}
	var login_responses: Array[Dictionary] = []
	var task_responses: Array[Dictionary] = []
	var hunter_status := {"enabled":true,"balance":5000,"qualified_runs_today":1,"claimed":false,"base_reward":200,"reward":1800,"attained_rank_index":8,"current_rank_index":7,"reward_multiplier":9,"reward_source":"highest_server_attained_rank"}
	var hunter_claim_responses: Array[Dictionary] = []

	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true)})
		match method:
			"game_personal_manager_income_status_v1": return {"ok":true,"data":{"enabled":true,"balance":int(status_data.balance)}}
			"game_personal_energy_upgrade_status_v1": return {"ok":true,"data":{"enabled":true,"balance":int(status_data.balance),"levels":{"energy":1,"regen":1}}}
			"game_personal_energy_status_v1": return {"ok":true,"data":{"enabled":true,"balance":int(status_data.balance),"energy":400,"capacity":400,"rate":1.5,"refill_count":0,"refill_price":0,"boost_active":false,"boost_seconds_remaining":0,"boost_cost":24}}
			"game_personal_tap_achievements_status_v1": return {"ok":true,"data":{"enabled":true,"balance":int(status_data.balance),"confirmed_taps":0,"claimed_goals":[],"attained_rank_index":int(status_data.attained_rank_index),"current_rank_index":int(status_data.current_rank_index),"reward_multiplier":int(status_data.reward_multiplier),"reward_source":str(status_data.reward_source)}}
			"game_personal_periodic_tap_tasks_status_v1": return {"ok":true,"data":status_data.duplicate(true)}
			"game_personal_coin_hunter_tasks_status_v2": return {"ok":true,"data":hunter_status.duplicate(true)}
			"game_personal_claim_coin_hunter_task_v1":
				if hunter_claim_responses.is_empty(): return {"ok":false,"error":"connection timeout"}
				var result: Dictionary = hunter_claim_responses.pop_front()
				if result.get("ok",false) and result.get("data") is Dictionary:
					hunter_status.claimed = true
					hunter_status.balance = int(result.data.balance)
				return result
			"game_personal_claim_daily_login_v1":
				if login_responses.is_empty(): return {"ok":false,"error":"connection timeout"}
				var result: Dictionary = login_responses.pop_front()
				if result.get("ok",false) and result.get("data") is Dictionary:
					status_data.daily_login_claimed = true
					status_data.balance = int(result.data.balance)
				return result
			"game_personal_claim_periodic_tap_task_v1":
				if task_responses.is_empty(): return {"ok":false,"error":"connection timeout"}
				var result: Dictionary = task_responses.pop_front()
				if result.get("ok",false) and result.get("data") is Dictionary:
					status_data.balance = int(result.data.balance)
					match str(result.data.task_id):
						"daily_confirmed_taps_1000": status_data.daily_taps_claimed = true
						"daily_boost": status_data.daily_boost_claimed = true
						"weekly_confirmed_taps_15000": status_data.weekly_taps_claimed = true
				return result
			_: return {"ok":false,"error":"unexpected RPC "+method}

func _init() -> void:
	call_deferred("_test")

func check(condition: bool, detail: String) -> bool:
	if not condition:
		push_error(detail)
		quit(1)
	return condition

func find_button(node: Node, method: String, bound_argument: String = "") -> Button:
	for candidate in node.find_children("*", "Button", true, false):
		var button := candidate as Button
		for connection in button.get_signal_connection_list("pressed"):
			var callable: Callable = connection.callable
			if callable.get_method() != method:
				continue
			if bound_argument.is_empty() or bound_argument in callable.get_bound_arguments():
				return button
	return null

func has_reward_text(node: Node, formatted: String) -> bool:
	for candidate in node.find_children("*", "Label", true, false):
		if (candidate as Label).text.contains(formatted):
			return true
	return false

func _test() -> void:
	if not VisualPreview.active():
		push_error("Run with -- --visual-preview")
		quit(1)
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := DailyClient.new()
	game.add_child(client)
	game.online_client = client
	game.city = game.CITIES[0]
	game.coins = 91
	game.super_coins = 17
	game.load_server_manager_income_activation(ACCOUNT)
	game.server_manager_income_active = true
	await game.refresh_personal_wallet_status(ACCOUNT)
	if not check(game.personal_server_daily_task_fresh and game.personal_server_periodic_tasks_fresh and game.personal_server_daily_period == "2026-12-24" and game.personal_server_week_start == "2026-12-21","Task status must use the server UTC day/week and fresh counters"):
		return
	game.open_quests(0)
	await process_frame
	if not check(find_button(game.body,"claim_personal_tower_guard_task") == null and has_reward_text(game.body,"Tower Guard"),"Tower Guard stays visible as unavailable online with no reward/claim button until the deterministic wave is wired to gameplay"):
		return
	var login_button := find_button(game.body,"claim_personal_daily_login")
	if not check(login_button != null,"Fresh unclaimed login task must expose its server button"):
		return
	var local_coins: int = game.coins
	var city_tokens: int = game.super_coins
	login_button.pressed.emit()
	await create_timer(0.06).timeout
	var login_calls := client.calls.filter(func(call): return call.method == "game_personal_claim_daily_login_v1")
	if not check(login_calls.size() == 1 and login_calls[0].payload.is_empty(),"Daily login claim sends no client period or reward"):
		return
	if not check(game.coins == local_coins and game.super_coins == city_tokens and game.personal_server_daily_task_fresh,"Uncertain login claim has no local fallback and refreshes status"):
		return
	game.open_quests(0)
	await process_frame
	login_button = find_button(game.body,"claim_personal_daily_login")
	client.login_responses.append({"ok":true,"data":{"enabled":true,"claimed":true,"replayed":false,"task_id":"daily_login","period_start":"2026-12-24","period_ends_at":"2026-12-25T00:00:00+00:00","reward_coins":500,"balance":5500}})
	login_button.pressed.emit()
	await create_timer(0.06).timeout
	if not check(game.personal_wallet_balance == 5500 and game.personal_server_daily_login_claimed,"Login updates the personal balance from server response"):
		return
	game.open_quests(0)
	await process_frame
	var tap_task_button := find_button(game.body,"claim_personal_periodic_tap_task","daily_confirmed_taps_1000")
	var boost_task_button := find_button(game.body,"claim_personal_periodic_tap_task","daily_boost")
	if not check(tap_task_button != null and boost_task_button != null,"Server confirmed 1,000 taps and server boost must expose both daily task buttons"):
		return
	tap_task_button.pressed.emit()
	await create_timer(0.06).timeout
	var task_calls := client.calls.filter(func(call): return call.method == "game_personal_claim_periodic_tap_task_v1")
	if not check(task_calls.size() == 1 and task_calls[0].payload == {"p_task_id":"daily_confirmed_taps_1000"},"Tap task claim sends only the task identifier, not a counter/reward"):
		return
	if not check(game.coins == local_coins and game.super_coins == city_tokens and game.personal_wallet_balance == 5500,"Task timeout must not grant local coins or city tokens"):
		return
	game.open_quests(0)
	await process_frame
	tap_task_button = find_button(game.body,"claim_personal_periodic_tap_task","daily_confirmed_taps_1000")
	client.task_responses.append({"ok":true,"data":{"enabled":true,"claimed":true,"replayed":false,"task_id":"daily_confirmed_taps_1000","period_start":"2026-12-24","progress":1000,"goal":1000,"reward_coins":3000,"balance":8500}})
	tap_task_button.pressed.emit()
	await create_timer(0.06).timeout
	if not check(game.personal_wallet_balance == 8500 and game.personal_server_daily_taps_claimed,"Daily confirmed-tap claim updates balance and receipt from server"):
		return
	game.open_quests(0)
	await process_frame
	boost_task_button = find_button(game.body,"claim_personal_periodic_tap_task","daily_boost")
	client.task_responses.append({"ok":true,"data":{"enabled":true,"claimed":true,"replayed":false,"task_id":"daily_boost","period_start":"2026-12-24","progress":1,"goal":1,"reward_coins":750,"balance":9250}})
	boost_task_button.pressed.emit()
	await create_timer(0.06).timeout
	if not check(game.personal_wallet_balance == 9250 and game.personal_server_daily_boost_claimed,"Daily server boost claim updates the wallet"):
		return
	game.open_quests(1)
	await process_frame
	var weekly_button := find_button(game.body,"claim_personal_periodic_tap_task","weekly_confirmed_taps_15000")
	if not check(weekly_button != null,"Server-confirmed 15,000-tap week exposes the existing weekly task"):
		return
	client.task_responses.append({"ok":true,"data":{"enabled":true,"claimed":true,"replayed":false,"task_id":"weekly_confirmed_taps_15000","period_start":"2026-12-21","progress":15000,"goal":15000,"reward_coins":12000,"balance":21250}})
	weekly_button.pressed.emit()
	await create_timer(0.06).timeout
	if not check(game.personal_wallet_balance == 21250 and game.personal_server_weekly_taps_claimed,"Weekly reward updates only from server result"):
		return
	if not check(game.coins == local_coins and game.super_coins == city_tokens,"Server task claims do not modify local coins or city tokens"):
		return
	client.status_data.attained_rank_index = 8
	client.status_data.current_rank_index = 7
	client.status_data.reward_multiplier = 9
	client.status_data.daily_login_reward = 4500
	client.status_data.daily_taps_reward = 27000
	client.status_data.daily_boost_reward = 6750
	client.status_data.weekly_taps_reward = 108000
	await game.refresh_personal_daily_tasks_status(ACCOUNT)
	if not check(game.personal_server_reward_rank_index == 8 and game.personal_server_current_rank_index == 7 and game.personal_server_reward_multiplier == 9,"Honored Citizen reward rank is server-owned and remains distinct from the current balance rank"):
		return
	game.open_quests(0)
	await process_frame
	if not check(has_reward_text(game.body,game.format_number(4500)),"Honored Citizen login card shows the server-provided 4,500-coin reward"):
		return
	game.open_quests(0)
	await process_frame
	client.hunter_status.balance = 21250
	var hunter_button := find_button(game.body,"claim_personal_coin_hunter_task")
	if not check(hunter_button != null and has_reward_text(game.body,game.format_number(1800)),"Coin Hunter task shows the 9x server-calculated reward and a claim button"):
		return
	var hunter_call_count := client.calls.filter(func(call): return call.method == "game_personal_claim_coin_hunter_task_v1").size()
	hunter_button.pressed.emit()
	await create_timer(0.08).timeout
	if not check(client.calls.filter(func(call): return call.method == "game_personal_claim_coin_hunter_task_v1").size() == hunter_call_count+1 and game.coins == local_coins and game.super_coins == city_tokens and game.personal_wallet_balance == 21250,"Coin Hunter claim timeout performs no local wallet or city-token fallback"):
		return
	game.open_quests(0)
	await process_frame
	hunter_button = find_button(game.body,"claim_personal_coin_hunter_task")
	client.hunter_claim_responses.append({"ok":true,"data":{"enabled":true,"claimed":true,"replayed":false,"task_id":"coin_hunter_daily_run","balance":23050,"reward_coins":1800,"base_reward_coins":200,"reward_rank_index":8,"reward_multiplier":9}})
	hunter_button.pressed.emit()
	await create_timer(0.08).timeout
	if not check(game.personal_wallet_balance == 23050 and game.personal_server_coin_hunter_claimed and game.coins == local_coins and game.super_coins == city_tokens,"Coin Hunter task credits only the response balance and immutable server receipt"):
		return
	game.server_manager_income_active = false
	game.personal_wallet_status = "local"
	game.earned_coins = 0
	game.level_rewarded = 1
	game.daily_reward_day = ""
	game.day = Time.get_date_string_from_system()
	game.claim_daily()
	if not check(game.coins == local_coins + 500 and game.super_coins == city_tokens + 1,"Legacy daily login keeps its prior local coin/token reward"):
		return
	if not check(client.calls.filter(func(call): return call.method == "game_personal_claim_periodic_tap_task_v1").size() == 4,"Legacy behavior made no extra periodic task RPC"):
		return
	print("PASS period task UI: server UTC status, confirmed tap/boost claims, no timeout fallback, wallet-only rewards and guest legacy")
	quit()
