extends SceneTree

const GAME = preload("res://main.tscn")
const RANKS = preload("res://ui/player_ranks.gd")
const Economy = preload("res://economy.gd")
const ACCOUNT_A := "00000000-0000-4000-8000-000000000071"
const ACCOUNT_B := "00000000-0000-4000-8000-000000000072"

class WalletClient extends Node:
	var user_id := ACCOUNT_A
	var calls: Array[Dictionary] = []
	var status_by_account := {
		ACCOUNT_A: {"ok":true,"data":{"enabled":true,"balance":12345}},
		ACCOUNT_B: {"ok":true,"data":{"enabled":true,"balance":22222}}
	}
	var delayed_account := ""
	var tap_results: Array[Dictionary] = []
	var tap_delay := 0.0
	var energy_delay := 0.0
	var energy_status := {"ok":true,"data":{"enabled":true,"balance":12345,"energy":400,"capacity":400,"rate":1.5,"refill_count":0,"refill_price":0,"boost_active":false,"boost_seconds_remaining":0,"boost_cost":24}}

	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true),"account":user_id})
		if method == "game_personal_manager_income_status_v1":
			var requested_account := user_id
			if requested_account == delayed_account:
				await get_tree().create_timer(0.12).timeout
			return status_by_account.get(requested_account,{"ok":false,"error":"offline"}).duplicate(true)
		if method == "game_personal_energy_upgrade_status_v1":
			return {"ok":true,"data":{"enabled":true,"balance":12345,"levels":{"energy":1,"regen":1}}}
		if method == "game_personal_energy_status_v1":
			if energy_delay > 0.0:
				await get_tree().create_timer(energy_delay).timeout
			var result := energy_status.duplicate(true)
			result.data.balance = 22222 if user_id == ACCOUNT_B else 12345
			return result
		if method == "game_personal_tap_achievements_status_v1":
			return {"ok":true,"data":{"enabled":true,"balance":22222 if user_id == ACCOUNT_B else 12345,"confirmed_taps":0,"claimed_goals":[]}}
		if method == "city_record_confirmed_tap_v3":
			if tap_delay > 0.0:
				await get_tree().create_timer(tap_delay).timeout
			if tap_results.is_empty():
				return {"ok":false,"error":"connection timeout"}
			return tap_results.pop_front()
		return {"ok":false,"error":"unexpected RPC: "+method}

func _init() -> void:
	call_deferred("_test")

func check(condition: bool, detail: String) -> bool:
	if not condition:
		push_error(detail)
		quit(1)
	return condition

func press_tapper(point: Vector2, device: int) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.device = device
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event,true)

func touch_tapper(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = point
		event.pressed = down
		root.push_input(event,true)


func _test() -> void:
	if not VisualPreview.active():
		push_error("Run personal wallet coverage with -- --visual-preview.")
		quit(1)
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := WalletClient.new()
	game.add_child(client)
	game.online_client = client
	game.city = game.CITIES[0]
	game.show_screen(3)
	await process_frame
	game.claimed.clear()
	game.achievements.clear()
	game.daily_taps = 0
	game.weekly_taps = 0
	game.daily_contributions = 0
	game.daily_invites = 0
	game.daily_boosts = 0
	game.day = Time.get_date_string_from_system()
	game.daily_reward_day = game.day
	game.coins = 777
	game.load_server_manager_income_activation(ACCOUNT_A)
	game.server_manager_income_active = true
	game.personal_wallet_status = "offline_active"
	game.personal_wallet_balance_fresh = false
	game.personal_wallet_request_generation += 1
	game.personal_wallet_status_busy = false
	await game.refresh_personal_wallet_status(ACCOUNT_A)
	if not check(game.personal_wallet_status == "server" and game.personal_wallet_balance == 12345 and game.personal_energy_fresh, "HUD status RPC must load the bigint server wallet and energy: status=%s balance=%d energy_fresh=%s levels=%s" % [game.personal_wallet_status,game.personal_wallet_balance,str(game.personal_energy_fresh),str(game.personal_upgrade_levels_fresh)]):
		return
	if not check(game.personal_wallet_current_rank() == RANKS.index_for(12345), "Displayed rank must use the current server balance, not the saved local rank"):
		return
	if not check(game.hud.text == game.personal_wallet_display_text(), "HUD balance must use the current wallet formatter"):
		return
	if not check(game.personal_wallet_status_label.text == game.personal_wallet_status_text(), "HUD must show the wallet source label"):
		return
	if not check(game.personal_wallet_display_text() != game.format_number(game.coins), "Server balance must remain separate from saved local coins"):
		return
	game.energy = 27.0
	game.paused_at = Time.get_ticks_msec() - 5000
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	if not check(is_equal_approx(game.energy, 27.0), "Returning from background must not estimate active-account energy from the local clock"):
		return

	game.game_unlocked = true
	game.energy = 0
	var local_before: int = game.coins
	var city_points_before: int = game.super_coins
	game.buy("income")
	if not check(game.coins == local_before, "Legacy coin-priced upgrades must remain blocked for migrated accounts"):
		return
	game.daily_reward_day = game.day
	var daily_marker_before: String = game.daily_reward_day
	game.claim_daily()
	if not check(game.daily_reward_day == daily_marker_before and game.super_coins == city_points_before, "A local daily reward must not be marked claimed or mutate city points while the server wallet is active"):
		return
	client.tap_results.append({"ok":false,"error":"connection timeout"})
	await game.tap()
	var tap_calls := client.calls.filter(func(call): return call.method == "city_record_confirmed_tap_v3")
	var first_tap: Dictionary = tap_calls.back()
	if not check(first_tap.method == "city_record_confirmed_tap_v3", "Activated tap must use the energy-aware server confirmed-tap RPC: calls=%s wallet=%s wfresh=%s energy=%s efresh=%s account=%s/%s" % [str(client.calls.map(func(call): return call.method)),game.personal_wallet_status,str(game.personal_wallet_balance_fresh),str(game.energy),str(game.personal_energy_fresh),game.personal_wallet_account_id,str(client.user_id)]):
		return
	var nonce: String = first_tap.payload.p_request
	if not check(not nonce.is_empty() and game.personal_wallet_status == "server" and game.personal_wallet_balance_fresh and game.personal_energy_fresh and game.hud.text == game.personal_wallet_display_text(), "After a lost response, a status check may restore current server state while the request nonce remains available"):
		return
	if not check(game.coins == local_before and game.super_coins == city_points_before, "Network failure must not credit local coins or city points"):
		return
	var refresh_wait := 0
	while refresh_wait < 10 and not game.personal_energy_fresh:
		await create_timer(0.02).timeout
		refresh_wait += 1
	if not check(game.personal_energy_fresh, "Status refresh after tap timeout must restore server energy: status=%s calls=%s" % [game.personal_wallet_status,str(client.calls.map(func(call): return call.method))]):
		return
	game.personal_wallet_status = "server"
	game.personal_wallet_balance_fresh = true
	client.tap_results.append({"ok":true,"data":[{"taps":1,"earned":20,"replayed":true,"wallet_path":"bigint","wallet_balance":12365,"energy":399,"capacity":400,"energy_rate":1.5,"refill_count":0,"refill_price":1}]})
	await game.tap()
	tap_calls = client.calls.filter(func(call): return call.method == "city_record_confirmed_tap_v3")
	if not check(tap_calls.size() == 2 and tap_calls[1].payload.p_request == nonce, "Retry after an uncertain response must reuse the exact nonce"):
		return
	if not check(game.personal_wallet_balance == 12365 and game.hud.text == game.personal_wallet_display_text(), "Successful response must refresh HUD from the server result: balance=%d status=%s fresh=%s hud=%s expected=%s energy_fresh=%s" % [game.personal_wallet_balance,game.personal_wallet_status,str(game.personal_wallet_balance_fresh),game.hud.text,game.personal_wallet_display_text(),str(game.personal_energy_fresh)]):
		return
	if not check(game.energy == 399 and game.personal_energy_fresh, "Accepted tap must set energy from the server response, not local energy"):
		return
	if not check(game.personal_wallet_current_rank() == RANKS.index_for(12365), "Rank progress must refresh from the accepted server tap balance"):
		return
	if not check(game.coins == local_before and game.super_coins == city_points_before, "Server taps must not mutate legacy coins or city points"):
		return

	game.legacy_super_retired = true
	game.server_super_ready = true
	game.server_super_balance = 5
	game.update_shared_hud_values()
	if not check(str(game.shared_hud.fields.top_rank.text).ends_with("5"), "Visible top tile uses the server super coin balance"):
		return
	client.energy_delay = 0.85
	game.refresh_personal_energy_upgrade_status(ACCOUNT_A)
	await process_frame
	if not check(game.personal_energy_fresh, "A routine energy refresh cannot disarm the next tap"):
		return

	client.tap_delay = 0.10
	client.tap_results.append({"ok":true,"data":[{"taps":2,"earned":40,"replayed":false,"wallet_path":"bigint","wallet_balance":12385,"energy":398,"capacity":400,"energy_rate":1.5,"refill_count":0,"refill_price":1}]})
	client.tap_results.append({"ok":true,"data":[{"taps":3,"earned":60,"replayed":false,"wallet_path":"bigint","wallet_balance":12405,"energy":397,"capacity":400,"energy_rate":1.5,"refill_count":0,"refill_price":1}]})
	game.tap()
	game.tap()
	if not check(game.server_super_balance == 5 and not game.confirmed_tap_queue.is_empty(), "Fast input is queued without spending energy or guessing rewards"):
		return
	var waited := 0
	while game.confirmed_tap_draining and waited < 30:
		await create_timer(0.04).timeout
		waited += 1
	client.tap_delay = 0.0
	tap_calls = client.calls.filter(func(call): return call.method == "city_record_confirmed_tap_v3")
	if not check(tap_calls.size() == 4 and tap_calls[2].payload.p_request != tap_calls[3].payload.p_request, "Two fast taps must get distinct confirmed requests"):
		return
	if not check(game.server_super_balance == 7 and str(game.shared_hud.fields.top_rank.text).ends_with("7"), "Both acknowledgments must reach the visible super coin tile"):
		return

	await create_timer(0.90).timeout
	client.energy_delay = 0
	if not check(game.energy == 397 and game.personal_wallet_balance == 12405, "An old energy response cannot overwrite confirmed tap energy or coins"):
		return
	client.tap_results.append({"ok":true,"data":[{"taps":4,"earned":80,"replayed":false,"wallet_path":"bigint","wallet_balance":12425,"energy":396,"capacity":400,"energy_rate":1.5,"refill_count":0,"refill_price":1}]})
	client.tap_results.append({"ok":true,"data":[{"taps":5,"earned":100,"replayed":false,"wallet_path":"bigint","wallet_balance":12445,"energy":395,"capacity":400,"energy_rate":1.5,"refill_count":0,"refill_price":1}]})
	var hit: Vector2 = game.tap_btn.get_global_transform_with_canvas()*(game.tap_btn.size*0.5)
	touch_tapper(hit)
	press_tapper(hit,InputEvent.DEVICE_ID_EMULATION)
	press_tapper(hit,0)
	await create_timer(0.65).timeout
	tap_calls = client.calls.filter(func(call): return call.method == "city_record_confirmed_tap_v3")
	if not check(tap_calls.size() == 6 and game.server_super_balance == 9, "Real touch and mouse events each award once; synthetic click cannot double count"):
		return

	client.delayed_account = ACCOUNT_A
	game.personal_wallet_request_generation += 1
	game.personal_wallet_status_busy = false
	game.call_deferred("refresh_personal_wallet_status", ACCOUNT_A)
	await process_frame
	client.user_id = ACCOUNT_B
	game.load_server_manager_income_activation(ACCOUNT_B)
	game.server_manager_income_active = true
	game.personal_wallet_status_busy = false
	await game.refresh_personal_wallet_status(ACCOUNT_B)
	await create_timer(0.18).timeout
	if not check(game.personal_wallet_account_id == ACCOUNT_B and game.personal_wallet_balance == 22222, "Switching accounts must retain the new account balance"):
		return
	if not check(game.hud.text == game.personal_wallet_display_text(), "Late response from the previous account must not update the HUD"):
		return

	client.status_by_account[ACCOUNT_B] = {"ok":true,"data":{"enabled":false,"source":"legacy_save"}}
	game.earned_rank = 9
	game.coins = 6682973
	game.server_manager_income_active = false
	game.personal_wallet_status_busy = false
	game.pending_local_offline_reward = 0
	await game.refresh_personal_wallet_status(ACCOUNT_B)
	if not check(game.personal_wallet_status == "local", "Unmigrated account keeps legacy local mode"):
		return
	if not check(game.personal_wallet_current_rank() == 9 and game.personal_wallet_current_balance() == 6682973, "Legacy bridge must preserve saved balance and attained rank after spending"):
		return
	var before_local_credit: int = game.coins
	game.credit_coins(9, false)
	if not check(game.coins == before_local_credit + 9, "Unmigrated local wallet retains legacy tap reward behavior: mode=%s blocked=%s before=%d after=%d" % [game.personal_wallet_status,str(game.personal_wallet_blocks_local_economy()),before_local_credit,game.coins]):
		return
	var local_boost_cost: int = Economy.tap_value(game.power) * 24
	var local_boost_coins: int = game.coins
	var local_boost_city_points: int = game.super_coins
	game.activate_boost()
	if not check(game.coins == local_boost_coins-local_boost_cost and game.super_coins == local_boost_city_points and game.boost_until >= int(Time.get_unix_time_from_system())+59, "Legacy boost behavior must keep its existing local price, 60-second duration, and separate city points"):
		return
	if not check(client.calls.filter(func(call): return call.method == "game_personal_tap_boost_v1").is_empty(), "Unmigrated local boost must not call the server boost RPC"):
		return
	game.queue_free()
	await process_frame
	await process_frame
	print("PASS personal wallet HUD: server tap and no fallback, nonce retry, account isolation, legacy mode and unchanged local boost")
	quit()
