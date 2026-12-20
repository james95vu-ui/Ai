extends SceneTree

const GAME = preload("res://main.tscn")
const ACCOUNT := "00000000-0000-4000-8000-000000000091"

class DailyClient extends Node:
	var user_id := ACCOUNT
	var invalidate_once := false
	var mutate_wallet_on_periodic_read := false
	var fail_hunter_status := false
	var pause_hunter := false
	signal resume_hunter
	signal confirm_purchase
	var purchases := 0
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

	func call_rpc(method: String, payload: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true)})
		match method:
			"game_purchase_personal_energy_upgrade_v1":
				purchases += 1
				await confirm_purchase
				return {"ok":true,"data":{"enabled":true,"balance":4000,"upgrade":payload.p_upgrade,"level":2,"levels":{"energy":2 if purchases >= 2 else 1,"regen":2 if purchases >= 3 else 1,"power":2}}}
			"game_personal_manager_income_status_v1": return {"ok":true,"data":{"enabled":true,"balance":int(status_data.balance)}}
			"game_personal_energy_upgrade_status_v1": return {"ok":true,"data":{"enabled":true,"balance":int(status_data.balance),"levels":{"energy":1,"regen":1}}}
			"game_personal_energy_status_v1": return {"ok":true,"data":{"enabled":true,"balance":int(status_data.balance),"energy":400,"capacity":get_parent().capacity,"rate":get_parent().energy_regen_per_second(),"refill_count":0,"refill_price":0,"boost_active":false,"boost_seconds_remaining":0,"boost_cost":24}}
			"game_personal_tap_achievements_status_v1": return {"ok":true,"data":{"enabled":true,"balance":int(status_data.balance),"confirmed_taps":100,"claimed_goals":[],"attained_rank_index":int(status_data.attained_rank_index),"current_rank_index":int(status_data.current_rank_index),"reward_multiplier":int(status_data.reward_multiplier),"reward_source":str(status_data.reward_source)}}
			"game_personal_periodic_tap_tasks_status_v1":
				if mutate_wallet_on_periodic_read:
					get_parent().personal_wallet_request_generation += 1
					get_parent().personal_wallet_balance = 987654
				return {"ok":true,"data":status_data.duplicate(true)}
			"game_personal_coin_hunter_tasks_status_v2":
				if fail_hunter_status:
					return {"ok":false,"error":"connection timeout"}
				if pause_hunter:
					await resume_hunter
				if invalidate_once:
					invalidate_once = false
					get_parent().personal_wallet_request_generation += 1
				return {"ok":true,"data":hunter_status.duplicate(true)}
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
	var render_fixture := OS.is_debug_build() and not OS.get_environment("VOZ_QA_OUTPUT").is_empty()
	if not VisualPreview.active() and not render_fixture:
		push_error("Run with -- --visual-preview or set VOZ_QA_OUTPUT in the debug renderer")
		quit(1)
		return
	var profile := "Voz-QA-MiniTasks-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	if not check(OS.get_user_data_dir().ends_with(profile), "Use only an isolated test profile"):
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := DailyClient.new()
	game.add_child(client)
	game.online_client = client
	if is_instance_valid(game.login_timer):
		game.login_timer.stop()
	game.game_unlocked = true
	game.set_navigation_visible(true)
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
	if not check(game.body.find_child("MiniGameQueueHeader",true,false) == null and game.body.find_child("CoinHunterTask",true,false) == null,"Daily tasks never show mini-game objectives"):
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
	game.personal_server_weekly_confirmed_taps = 14999
	game.redraw_task_board()
	await process_frame
	var pending_weekly := find_button(game.body,"claim_personal_periodic_tap_task","weekly_confirmed_taps_15000")
	if not check(pending_weekly != null and pending_weekly.disabled and pending_weekly.text == "Получить","Unfinished weekly task shows the disabled claim button"):
		return
	game.personal_server_weekly_confirmed_taps = 15000
	game.redraw_task_board()
	await process_frame
	var weekly_button := find_button(game.body,"claim_personal_periodic_tap_task","weekly_confirmed_taps_15000")
	if not check(weekly_button != null and not weekly_button.disabled and weekly_button.text == "Получить","Completed weekly task enables the claim button"):
		return
	var description := game.body.find_child("TaskDescription",true,false) as Label
	if not check(description != null and description.text.contains("15 000 тапов за неделю") and description.get_line_count() >= 1 and description.get_visible_line_count() == description.get_line_count(),"Weekly instructions are visible without clipping"):
		return
	if not check(game.body.find_children("*","Label",true,false).all(func(node): return node.text != "Еженедельные задания"),"Weekly heading must only be in the pinned header"):
		return
	var weekly_title: Label
	for candidate in game.body.find_children("*","Label",true,false):
		if candidate.text == "15 000 тапов":
			weekly_title = candidate
	if not check(weekly_title != null and weekly_title.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and weekly_title.get_theme_font("font").get_string_size(weekly_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,weekly_title.get_theme_font_size("font_size")).x <= weekly_title.size.x,"Weekly task title fits even with the claim button"):
		return
	client.task_responses.append({"ok":true,"data":{"enabled":true,"claimed":true,"replayed":false,"task_id":"weekly_confirmed_taps_15000","period_start":"2026-12-21","progress":15000,"goal":15000,"reward_coins":12000,"balance":21250}})
	weekly_button.pressed.emit()
	await create_timer(0.06).timeout
	if not check(game.personal_wallet_balance == 21250 and game.personal_server_weekly_taps_claimed,"Weekly reward updates only from server result"):
		return
	var claimed_frame := game.body.find_child("TaskClaimedFrame",true,false) as PanelContainer
	if not check(claimed_frame != null and claimed_frame.get_theme_stylebox("panel").get_border_width(SIDE_LEFT) > 0,"Claimed reward stays in its own frame"):
		return
	var claimed_style := claimed_frame.get_theme_stylebox("panel") as StyleBoxFlat
	var balance_panel: Control = game.shop_balance_row(false)
	game.appearance.apply_tree(balance_panel)
	var balance_style := balance_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var same_style := claimed_style.bg_color == balance_style.bg_color and claimed_style.border_color == balance_style.border_color and claimed_style.corner_radius_top_left == balance_style.corner_radius_top_left
	balance_panel.free()
	if not check(same_style,"Claimed rewards and shop balances use the same glass and frame"):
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
	client.hunter_status.qualified_runs_today = 0
	await game.refresh_personal_coin_hunter_task_status(ACCOUNT)
	game.open_quests(3)
	await process_frame
	var hunter_play := find_button(game.body,"open_native_coin_hunter")
	if not check(hunter_play != null and has_reward_text(game.body,"0 / 1") and find_button(game.body,"claim_personal_coin_hunter_task") == null,
			"An unqualified Hunter run shows progress and offers Play, not Claim"):
		return
	game.personal_server_tower_guard_status_fresh = true
	game.personal_server_tower_guard_enabled = true
	game.personal_server_tower_guard_reward = 1800
	game.open_quests(3)
	await process_frame
	if not check(game.body.find_child("TowerGuardTask",true,false) == null and not has_reward_text(game.body,"подтверждённых тапов")
			and has_reward_text(game.body,"0 из 2") and game.body.find_child("MiniGameHeroArt",true,false) != null,
			"Available Tower is queued behind Hunter and the tap objective uses plain wording"):
		return
	hunter_play = find_button(game.body,"open_native_coin_hunter")
	var qa_output := OS.get_environment("VOZ_QA_OUTPUT")
	if not qa_output.is_empty() and DisplayServer.get_name() != "headless":
		game.open_quests(3)
		await process_frame
		await process_frame
		for attempt in range(4):
			if not is_instance_valid(game.rank_dialog):
				break
			game.rank_dialog.continued.emit()
			await create_timer(0.35).timeout
		await create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		if not check(shot != null and shot.save_png(qa_output.path_join("mini-game-daily-tasks.png")) == OK,
				"Capture the first active mini-game card"):
			return
		hunter_play = find_button(game.body,"open_native_coin_hunter")
	hunter_play.pressed.emit()
	await process_frame
	await process_frame
	if not check(is_instance_valid(game.coin_hunter_overlay), "Play opens the actual Hunter overlay"):
		return
	game.coin_hunter_overlay.close_requested.emit()
	await process_frame
	await process_frame
	if not check(game.current == 2 and game.quest_filter == 3 and not is_instance_valid(game.coin_hunter_overlay),
			"Closing Hunter returns to the Mini-games task list"):
		return
	client.hunter_status.enabled = false
	await game.refresh_personal_coin_hunter_task_status(ACCOUNT)
	game.open_quests(3)
	await process_frame
	if not check(find_button(game.body,"open_native_coin_hunter") == null and find_button(game.body,"claim_personal_coin_hunter_task") == null,
			"Disabled reward never shows a Play or Claim action in tasks"):
		return
	client.hunter_status.enabled = true
	client.hunter_status.qualified_runs_today = 1
	await game.refresh_personal_coin_hunter_task_status(ACCOUNT)
	game.open_quests(3)
	await process_frame
	var hunter_button := find_button(game.body,"claim_personal_coin_hunter_task")
	if not check(hunter_button != null and has_reward_text(game.body,game.format_number(1800)),"Coin Hunter task shows the 9x server-calculated reward and a claim button"):
		return
	var hunter_call_count := client.calls.filter(func(call): return call.method == "game_personal_claim_coin_hunter_task_v1").size()
	hunter_button.pressed.emit()
	await create_timer(0.08).timeout
	if not check(client.calls.filter(func(call): return call.method == "game_personal_claim_coin_hunter_task_v1").size() == hunter_call_count+1 and game.coins == local_coins and game.super_coins == city_tokens and game.personal_wallet_balance == 21250,"Coin Hunter claim timeout performs no local wallet or city-token fallback"):
		return
	game.open_quests(3)
	await process_frame
	hunter_button = find_button(game.body,"claim_personal_coin_hunter_task")
	client.hunter_claim_responses.append({"ok":true,"data":{"enabled":true,"claimed":true,"replayed":false,"task_id":"coin_hunter_daily_run","balance":23050,"reward_coins":1800,"base_reward_coins":200,"reward_rank_index":8,"reward_multiplier":9}})
	hunter_button.pressed.emit()
	await create_timer(0.08).timeout
	if not check(game.personal_wallet_balance == 23050 and game.personal_server_coin_hunter_claimed and game.coins == local_coins and game.super_coins == city_tokens,"Coin Hunter task credits only the response balance and immutable server receipt"):
		return
	if not check(game.body.find_child("CoinHunterTask",true,false) == null
			and find_button(game.body,"start_personal_tower_guard_task") != null
			and has_reward_text(game.body,"1 из 2") and game.body.find_child("MiniGamePreviousPaid",true,false) != null,
			"A confirmed Hunter payout immediately replaces its card with Tower"):
		return
	if not qa_output.is_empty() and DisplayServer.get_name() != "headless":
		await create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		if not check(shot != null and shot.save_png(qa_output.path_join("mini-game-next-task.png")) == OK,
				"Capture the next task after a confirmed payout"):
			return
	game.personal_server_tower_guard_claimed = true
	game.open_quests(3)
	await process_frame
	if not check(game.body.find_child("MiniGameTasksDone",true,false) != null,
			"Both confirmed payouts produce the daily completion state"):
		return
	client.hunter_status.claimed = false
	client.hunter_status.qualified_runs_today = 0
	client.status_data.day_start = Time.get_date_string_from_system(true)
	game.personal_server_daily_period = "2000-01-01"
	await game.refresh_daily_tasks_after_utc_rollover()
	await process_frame
	if not check(find_button(game.body,"open_native_coin_hunter") != null and game.body.find_child("MiniGameTasksDone",true,false) == null,
			"A new server day resets the queue to the first eligible task"):
		return
	client.status_data.daily_login_claimed = false
	game.personal_server_daily_task_fresh = false
	game.personal_server_periodic_tasks_fresh = false
	client.pause_hunter = true
	game.open_quests(0)
	await process_frame
	var heading := game.task_fixed_header.find_child("TaskSectionTitle",true,false) as Label
	var task_meter := game.body.find_child("TaskProgress",true,false) as ProgressBar
	if not check(heading.text == "Ежедневные задания" and task_meter != null and task_meter.custom_minimum_size.y == 14 and task_meter.get_parent().get_index() == 2,"Daily heading and gauge use the same size and column as upgrades"):
		return
	var daily_before_hunter := find_button(game.body,"claim_personal_daily_login") != null
	var method_seen: bool = client.calls.back().method == "game_personal_periodic_tap_tasks_status_v1"
	client.pause_hunter = false
	client.resume_hunter.emit()
	await process_frame
	if not check(daily_before_hunter and method_seen,"Daily tasks must load while a mini-game request is still waiting"):
		return
	client.invalidate_once = true
	game.personal_server_periodic_tasks_fresh = false
	game.open_quests(0)
	await process_frame
	if not check(game.personal_server_periodic_tasks_fresh and find_button(game.body,"claim_personal_daily_login") != null,"Recover interrupted task chain on the visible board"):
		return
	var previous_balance: int = game.personal_wallet_balance
	client.mutate_wallet_on_periodic_read = true
	game.personal_server_periodic_tasks_fresh = false
	await game.refresh_personal_daily_tasks_status(ACCOUNT)
	if not check(game.personal_server_periodic_tasks_fresh and game.personal_wallet_balance == 987654,"Tap progress must load even when another tap changes the coin balance during every response"):
		return
	client.mutate_wallet_on_periodic_read = false
	game.personal_wallet_balance = previous_balance
	client.fail_hunter_status = true
	await game.refresh_personal_coin_hunter_task_status(ACCOUNT)
	if not check(game.personal_server_coin_hunter_status_fresh,"A transient mini-game timeout must not erase the last confirmed board"):
		return
	client.fail_hunter_status = false
	game.open_quests(0)
	if not check(not has_reward_text(game.body,"Вклад в город") and not has_reward_text(game.body,"Приглашение друга"),"Removed tasks must not appear even as locked placeholders"):
		return
	for tab in [0,1,2]:
		game.open_quests(tab)
		if not check(find_button(game.body,"open_chest_page") == null,"No chest shortcuts in tasks"):
			return
	if not check(find_button(game.body,"claim_achievement") != null,"Special achievements stay available"):
		return
	game.show_screen(7)
	for kind in ["power","energy","regen"]:
		game.personal_wallet_balance = 100000000
		game.refresh()
		var original: Button = game.upgrade_buttons[kind]
		var count := client.purchases
		original.pressed.emit()
		original.pressed.emit()
		await process_frame
		if not check(client.purchases == count + 1 and game.personal_upgrade_busy,"Single purchase while pending %s %d %d %s %s" % [kind,count,client.purchases,game.personal_wallet_status,game.personal_upgrade_busy]):
			return
		for other in ["power","energy","regen"]:
			if not check(game.upgrade_buttons[other].disabled == (kind == other),"Only the pending purchase dims: "+kind+" vs "+other):
				return
		client.confirm_purchase.emit()
		await process_frame
		if not check(game.personal_wallet_status == "server" and not game.personal_upgrade_busy and game.upgrade_buttons[kind] == original,"Purchase completes without replacing cards"):
			return
	game.show_screen(0)
	if not check(game.body.get_child_count() > 0,"City map renders"):
		return
	game.select_preview(1)
	if not check(game.body.find_child("CityStagePlaque",true,false) != null,"City preview renders"):
		return
	for page in ["shift","orders","specialists"]:
		game.open_construction_page(page)
		if not check(game.body.get_child(0).get_child_count() > 0,"Construction renders "+page):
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
	game.show_screen(3)
	await process_frame
	if not check(find_button(game.tap_reference,"open_mini_games_page")==null,"The tapper must not show the old mini-game shortcut"):
		return
	var long_rank := "ЛЕГЕНДА РЕСПУБЛИКИ"
	game.tap_reference.fitted_field("rank",long_rank)
	var rank_label: Label = game.tap_reference.fields.rank
	var rank_font := rank_label.get_theme_font("font")
	var rank_size := rank_label.get_theme_font_size("font_size")
	if not check(rank_label.text.replace("\n"," ") == long_rank and rank_label.text.contains("\n") and rank_size >= 14,"The last rank is readable in two lines without truncation"):
		return
	for line in rank_label.text.split("\n"):
		if not check(rank_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,rank_size).x <= rank_label.size.x-4 and rank_font.get_height(rank_size)*2 <= rank_label.size.y,"Rank text fits inside its dedicated HUD slot"):
			return
	game.open_quests(0)
	await process_frame
	var tabs := game.task_fixed_header.get_node("TaskSectionTabs") as HBoxContainer
	if not check(tabs!=null and tabs.get_child_count()==4 and tabs.get_child(3).text=="Мини-игры","Tasks should have Mini-games as the fourth tab"):
		return
	tabs.get_child(3).pressed.emit()
	await process_frame
	await process_frame
	if not check(game.quest_filter==3 and game.current==2 and game.body.find_child("MiniGamesPageTitle",true,false)!=null and find_button(game.body,"launch_coin_hunter")!=null and find_button(game.body,"launch_tower_guard")!=null,"The fourth tab must open the two-game lobby within Tasks"):
		return
	await create_timer(0.30).timeout
	var origin: Vector2 = game.scroll_view.get_global_rect().get_center()
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.position = origin
	tap.pressed = true
	game.handle_upgrade_slide(tap)
	var drag := InputEventMouseMotion.new()
	drag.position = origin + Vector2(90,1)
	game.handle_upgrade_slide(drag)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = drag.position
	game.handle_upgrade_slide(release)
	await create_timer(0.30).timeout
	if not check(game.quest_filter == 2 and is_instance_valid(game.task_fixed_header) and is_zero_approx(game.body.position.x),"A right swipe changes the task tab and snaps content back under the fixed tabs"):
		return
	print("PASS period task UI: server UTC status, relocated mini-game tasks, swipes and long HUD rank")
	quit()
