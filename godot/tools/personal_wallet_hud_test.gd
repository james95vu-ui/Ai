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
	var batch_timeout_next := false
	var batch_replay_next := false
	var batch_unavailable := false
	var batch_energy_limit_next := false
	var batch_taps := 6
	var batch_balance := 12465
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
		if method == "city_record_confirmed_taps_v4":
			await get_tree().create_timer(0.10).timeout
			if batch_unavailable:
				return {"ok":false,"http_status":404,"error_code":"PGRST202","error":"missing RPC"}
			if batch_timeout_next:
				batch_timeout_next = false
				return {"ok":false,"http_status":500,"error_code":"55000","error":"Server cannot accept this request"}
			var count: int = 1 if batch_energy_limit_next else payload.p_requests.size()
			var replay := batch_replay_next
			var reason := "energy" if batch_energy_limit_next else ""
			batch_replay_next = false
			batch_energy_limit_next = false
			batch_taps += count
			batch_balance += count * 20
			return {"ok":true,"data":{"confirmed":payload.p_requests.slice(0,count),"accepted":0 if replay else count,"reason":reason,
				"taps":batch_taps,"wallet_path":"bigint","wallet_balance":str(batch_balance),"super_balance":str(batch_taps + 100),
				"energy":400-batch_taps,"capacity":400,"energy_rate":1.5,"refill_count":0,"refill_price":1}}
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
	game.confirmed_tap_batch_available = false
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

	# Exercise replies that arrive after both optimistic labels have faded.
	client.tap_delay = 0.70
	client.tap_results.append({"ok":true,"data":[{"taps":2,"earned":40,"replayed":false,"wallet_path":"bigint","wallet_balance":12385,"energy":398,"capacity":400,"energy_rate":1.5,"refill_count":0,"refill_price":1}]})
	client.tap_results.append({"ok":true,"data":[{"taps":3,"earned":60,"replayed":false,"wallet_path":"bigint","wallet_balance":12405,"energy":397,"capacity":400,"energy_rate":1.5,"refill_count":0,"refill_price":1}]})
	game.effects_enabled = true
	game.tap_sparks.pulse = 0.0
	var centre: Control = game.tap_reference.centre_section
	var base_feedback_children := centre.get_child_count()
	if not check(game.tap_btn.tooltip_text.is_empty() and not game.tap_btn.accessibility_name.is_empty(), "Medallion has an accessible name without a hover tooltip"):
		return
	var tap_transform: Transform2D = game.tap_btn.get_global_transform_with_canvas()
	var mouse_hit: Vector2 = tap_transform * (game.tap_btn.size * Vector2(0.31, 0.60))
	var touch_hit: Vector2 = tap_transform * (game.tap_btn.size * Vector2(0.69, 0.40))
	var expect_mouse: Vector2 = centre.get_global_transform_with_canvas().affine_inverse() * mouse_hit - Vector2(110, 44)
	var expect_touch: Vector2 = centre.get_global_transform_with_canvas().affine_inverse() * touch_hit - Vector2(110, 44)
	press_tapper(mouse_hit, 0)
	var first_reward: Label = centre.get_child(centre.get_child_count()-1) as Label
	if not check(is_instance_valid(first_reward) and first_reward.text == "+20" and first_reward.self_modulate.a < 1.0 and first_reward.position.distance_to(expect_mouse) < 0.5, "Mouse must show +20 at its actual press point before the RPC returns; got %s expected %s active=%s queued=%s" % [str([first_reward.text, first_reward.position]) if is_instance_valid(first_reward) else centre.get_child(centre.get_child_count()-1).name, str(expect_mouse), str(game.tap_sparks.pulse), str(game.confirmed_tap_queue.size())]):
		return
	if not check(game.tap_sparks.pulse == 1.0 and game.personal_wallet_balance == 12365, "First tap must show particles before the delayed RPC changes the wallet"):
		return
	game.tap_sparks.pulse = 0.0
	touch_tapper(touch_hit)
	var second_reward: Label = centre.get_child(centre.get_child_count()-1) as Label
	if not check(is_instance_valid(second_reward) and second_reward != first_reward and second_reward.text == "+20" and second_reward.position.distance_to(expect_touch) < 0.5, "Queued touch must show +20 at its original press point before confirmation"):
		return
	if not check(game.tap_sparks.pulse == 1.0 and game.personal_wallet_balance == 12365, "Queued tap must show immediate particles and not credit coins early"):
		return
	if not check(game.server_super_balance == 5 and not game.confirmed_tap_queue.is_empty(), "Fast input is queued without spending energy or guessing rewards"):
		return
	game.tap_sparks.pulse = 0.0
	var waited := 0
	while game.confirmed_tap_draining and waited < 60:
		await create_timer(0.04).timeout
		waited += 1
	client.tap_delay = 0.0
	if not check(centre.get_child_count() <= base_feedback_children, "Server replies must not add another floating number"):
		return
	if not check(game.tap_sparks.pulse == 0.0, "Server confirmations must not replay immediate tap particles"):
		return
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

	var rate_guard := {"ok":false,"http_status":400,"error_code":"22023","error":"Tap cooldown or daily limit reached"}
	client.tap_results.append(rate_guard)
	client.tap_results.append({"ok":true,"data":[{"taps":6,"replayed":false,"wallet_path":"bigint","wallet_balance":12465,"energy":394,"capacity":400,"energy_rate":1.5,"refill_count":0,"refill_price":1}]})
	await game.tap(hit)
	tap_calls = client.calls.filter(func(call): return call.method == "city_record_confirmed_tap_v3")
	if not check(tap_calls.size() == 8 and tap_calls[6].payload.p_request == tap_calls[7].payload.p_request and game.personal_wallet_status == "server" and game.personal_energy_fresh and game.personal_wallet_balance == 12465, "Rate guard reply must retry once with original nonce without simulating an empty wallet or losing the tap"):
		return
	client.tap_results.append(rate_guard)
	client.tap_results.append(rate_guard)
	await game.tap(hit)
	game.tap(hit)
	tap_calls = client.calls.filter(func(call): return call.method == "city_record_confirmed_tap_v3")
	if not check(tap_calls.size() == 10 and game.personal_wallet_status == "server" and game.personal_energy_fresh and game.personal_wallet_balance == 12465 and game.confirmed_tap_nonce.is_empty(), "Repeated rate guard must stop bounded retries without disabling a verified wallet"):
		return

	game.confirmed_tap_rate_hold_until_ms = 0
	game.confirmed_tap_batch_available = true
	game.server_super_ready = false
	if not check(game.display_super_balance() in ["-", "—"], "Do not replace an unknown server super balance with legacy coins: %s %s %s %s" % [game.display_super_balance(),game.personal_wallet_status,game.server_manager_income_active,game.legacy_super_retired]):
		return
	game.notice_text = ""
	game.confirmed_tap_next_send_ms = Time.get_ticks_msec()+120
	for i in range(10):
		game.tap(hit)
	if not check(game.personal_wallet_balance == 12465 and game.personal_wallet_display_text() == game.format_number(12465) and game.tap_reference.fields.coins.text == game.format_number(12665), "Ten queued taps must immediately change only the displayed tapper balance"):
		return
	if not check(game.tap_reference.fields.notice.text.is_empty() and game.tap_reference.fields.coins.tooltip_text.is_empty() and game.tap_reference.fields.coins.get_theme_color("font_color") == Color("#ffda72"), "Pending balance is indicated by color only"):
		return
	game.change_game_appearance(1)
	if not check(game.tap_reference.fields.coins.get_theme_color("font_color") == Color("#8b4307") and game.tap_reference.fields.personal_summary.get_theme_color("font_color") == Color("#8b4307"), "Light theme keeps both pending balances distinct"):
		return
	game.change_game_appearance(2)
	if not check(game.tap_reference.fields.coins.get_theme_color("font_color") == Color("#ffda72") and game.tap_reference.fields.personal_summary.get_theme_color("font_color") == Color("#ffda72"), "Graphite restores the pending gold without another tap"):
		return
	await create_timer(0.55).timeout
	if not check(game.tap_reference.fields.coins.get_theme_color("font_color") == Color("#f5f4fa"), "Confirmed balance returns to its normal color"):
		return
	if not check(game.server_super_ready and game.server_super_balance == 116 and game.tap_reference.fields.top_rank.text.ends_with("116"), "The first batch must restore the real supercoin count even if the opening snapshot was missing"):
		return
	var batches := client.calls.filter(func(call): return call.method == "city_record_confirmed_taps_v4")
	if not check(batches.size() == 1 and batches[0].payload.p_requests.size() == 10 and game.personal_wallet_balance == 12665 and game.tap_reference.fields.coins.text == game.format_number(12665) and client.calls.filter(func(call): return call.method == "city_record_confirmed_tap_v3").size() == 10, "The confirmed batch must reconcile without adding the preview a second time"):
		return

	client.batch_timeout_next = true
	game.confirmed_tap_next_send_ms = Time.get_ticks_msec()+120
	game.tap(hit)
	game.tap(hit)
	await create_timer(0.5).timeout
	var lost_ids: Array = game.confirmed_tap_batch_ids.duplicate()
	if not check(lost_ids.size() == 2 and game.personal_wallet_balance == 12665 and game.tap_reference.fields.coins.text == game.format_number(12665) and game.current_notice().begins_with("Сервер не подтвердил"), "A server failure must retain original ids and retract the unconfirmed preview without claiming disconnection"):
		return
	client.batch_replay_next = true
	await game.tap(hit)
	batches = client.calls.filter(func(call): return call.method == "city_record_confirmed_taps_v4")
	if not check(batches.size() == 4 and batches[1].payload.p_requests == lost_ids and batches[2].payload.p_requests == lost_ids and batches[3].payload.p_requests.size() == 1 and game.confirmed_tap_batch_ids.is_empty() and game.personal_wallet_balance == 12725, "Recovery must retry exactly the saved batch before handling a new click"):
		return

	client.batch_energy_limit_next = true
	game.confirmed_tap_next_send_ms = Time.get_ticks_msec()+120
	game.tap(hit)
	game.tap(hit)
	if not check(game.tap_reference.fields.coins.text == game.format_number(12765), "Preview includes both pending clicks while the server is checking"):
		return
	await create_timer(0.55).timeout
	if not check(game.personal_wallet_balance == 12745 and game.tap_reference.fields.coins.text == game.format_number(12745), "A server energy rejection removes only the unconfirmed part of the preview"):
		return
	game.change_game_appearance(1)
	if not check(game.tap_reference.fields.coins.get_theme_color("font_color") == Color("#172327") and game.tap_reference.fields.personal_summary.get_theme_color("font_color") == Color("#172327"), "Light theme restores confirmed ink after server rejection"):
		return
	game.change_game_appearance(2)
	client.batch_unavailable = true
	game.confirmed_tap_next_send_ms = Time.get_ticks_msec()+120
	client.tap_results.append({"ok":true,"data":[{"taps":21,"replayed":false,"wallet_path":"bigint","wallet_balance":12765,"energy":380,"capacity":400,"energy_rate":1.5,"refill_count":0,"refill_price":1}]})
	client.tap_results.append({"ok":true,"data":[{"taps":22,"replayed":false,"wallet_path":"bigint","wallet_balance":12785,"energy":379,"capacity":400,"energy_rate":1.5,"refill_count":0,"refill_price":1}]})
	game.tap(hit)
	game.tap(hit)
	await create_timer(0.85).timeout
	if not check(not game.confirmed_tap_batch_available and game.confirmed_tap_batch_ids.is_empty() and game.personal_wallet_balance == 12785, "A missing RPC must retain the old tap route without dropping or doubling coins"):
		return

	client.batch_unavailable = false
	client.batch_taps = 22
	client.batch_balance = 12785
	game.confirmed_tap_batch_available = true
	game.confirmed_tap_next_send_ms = Time.get_ticks_msec() + 180
	var calls_before_switch := client.calls.filter(func(call):
		return call.method == "city_record_confirmed_taps_v4").size()
	press_tapper(hit,0)
	press_tapper(hit,0)
	if not check(game.confirmed_tap_queue.size() == 2, "Two actual clicks must be pending before changing tabs"):
		return
	game.show_screen(7)
	if not check(game.current == 7, "The upgrades tab opens while taps are pending"):
		return
	await create_timer(0.55).timeout
	batches = client.calls.filter(func(call): return call.method == "city_record_confirmed_taps_v4")
	if not check(batches.size() == calls_before_switch + 1 and game.personal_wallet_balance == 12825,
			"Changing tabs must not discard queued taps or duplicate credits. Calls %d -> %d; balance %d" % [
			calls_before_switch,batches.size(),game.personal_wallet_balance]):
		return
	game.show_screen(3)
	if not check(game.tap_reference.fields.coins.text == game.format_number(12825),
			"Returning to the tapper shows its confirmed balance"):
		return


	game.confirmed_tap_next_send_ms = Time.get_ticks_msec() + 180
	assert(game.tap_reward(4) == 20 and game.tap_reward(5) == 21 and game.tap_reward(50) == 30)
	var before_rapid: int = game.personal_wallet_balance
	for i in range(50):
		game.queue_confirmed_tap(hit)
	if not check(game.confirmed_tap_queue.size() == 50, "50 taps fit in the local queue"):
		return
	await create_timer(0.55).timeout
	batches = client.calls.filter(func(call): return call.method == "city_record_confirmed_taps_v4")
	if not check(batches.back().payload.p_requests.size() == 50 and game.personal_wallet_balance == before_rapid + 1000,
			"50 taps travel in one batch and credit exactly once"):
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
	var calls_before_stale_refresh := client.calls.size()
	var verified_before_stale_refresh: int = game.verified_wallet_display_balance
	await game.refresh_personal_wallet_status(ACCOUNT_A, true)
	if not check(client.calls.size() == calls_before_stale_refresh and not game.personal_wallet_status_busy, "A deferred wallet check for the previous account must not call the server or block current refresh"):
		return
	if not check(game.personal_wallet_account_id == ACCOUNT_B and game.verified_wallet_display_balance == verified_before_stale_refresh, "A deferred check must not clear current account wallet data"):
		return
	await game.refresh_personal_wallet_status(ACCOUNT_B, true)
	if not check(client.calls.size() > calls_before_stale_refresh and game.personal_wallet_balance == 22222, "A current-account refresh must still reach the wallet and retain its balance"):
		return
	if not check(game.hud.text == game.personal_wallet_display_text(), "Late response from the previous account must not update the HUD"):
		return

	# A different, genuinely unmigrated account may still use its own legacy save.
	var legacy_account := "00000000-0000-4000-8000-000000000073"
	client.user_id = legacy_account
	game.load_server_manager_income_activation(legacy_account)
	client.status_by_account[legacy_account] = {"ok":true,"data":{"enabled":false,"source":"legacy_save"}}
	game.earned_rank = 9
	game.coins = 6682973
	game.server_manager_income_active = false
	game.personal_wallet_status_busy = false
	game.pending_local_offline_reward = 0
	await game.refresh_personal_wallet_status(legacy_account)
	if not check(game.personal_wallet_status == "local", "Unmigrated account keeps legacy local mode"):
		return
	if not check(game.personal_wallet_current_rank() == 9 and game.personal_wallet_current_balance() == 6682973, "Legacy bridge must preserve saved balance and attained rank after spending"):
		return
	var before_local_credit: int = game.coins
	game.credit_coins(9, false)
	if not check(game.coins == before_local_credit + 9, "Unmigrated local wallet retains legacy tap reward behavior: mode=%s blocked=%s before=%d after=%d" % [game.personal_wallet_status,str(game.personal_wallet_blocks_local_economy()),before_local_credit,game.coins]):
		return
	var local_boost_coins: int = game.coins
	var local_boost_city_points: int = game.super_coins
	var previous_boost_end: int = game.boost_until
	game.activate_boost()
	if not check(game.coins == local_boost_coins and game.super_coins == local_boost_city_points and game.boost_until == previous_boost_end, "The server-only boost must not spend any legacy balance or start locally"):
		return
	if not check(client.calls.filter(func(call): return call.method in ["game_personal_tap_boost_v1","game_personal_tap_boost_v2"]).is_empty(), "An unmigrated wallet must not request boost activation"):
		return
	game.queue_free()
	await process_frame
	await process_frame
	print("PASS personal wallet HUD: ten taps in one request, idempotent batch retry, safe legacy fallback, account isolation and no local credit")
	quit()
