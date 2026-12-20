extends SceneTree

const ACCOUNT := "00000000-0000-4000-8000-000000000075"

class Client extends Node:
	var user_id := ACCOUNT
	var refresh_token := ""
	var activations := 0
	var reject := true
	var settled_balance := 100
	var crit_balance := 1
	var crit_level := 0
	var crit_orders: Array = []
	var hold_critical_status := true
	signal release_critical_status
	signal release_critical
	signal release_boost
	func has_google_callback() -> bool:
		return false
	func call_rpc(method: String, _payload: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		if method == "game_personal_critical_v1":
			if _payload.is_empty() and hold_critical_status:
				await release_critical_status
			if not _payload.is_empty():
				crit_orders.append(_payload.duplicate())
				await release_critical
				crit_balance -= 2000
				crit_level = 1
			return {"ok":true,"data":{"enabled":true,"level":crit_level,"next_price":"2240" if crit_level == 1 else "2000","balance":str(crit_balance),"purchased":not _payload.is_empty()}}
		if method == "game_personal_tap_boost_v2":
			activations += 1
			await release_boost
			if reject:
				return {"ok":false}
			return {"ok":true,"data":{"enabled":true,"balance":1,"energy":400,"capacity":400,"refill_price":0,"refill_count":0,"boost_active":true,"boost_seconds_remaining":60,"boost_super_cost":100,"super_balance":settled_balance}}
		if method == "game_city_super_exchange_status_v1":
			await get_tree().process_frame
			return {"ok":true,"data":{"enabled":true,"super_balance":settled_balance}}
		return {"ok":false}

class Game extends "res://main.gd":
	var fixture := Client.new()
	func make_online_client() -> Node:
		return fixture

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func run() -> void:
	var isolated := "Voz-Boost-Qa-"+str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",isolated)
	if not check(OS.get_user_data_dir().ends_with(isolated),"Use an isolated fixture"):
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	root.size = Vector2i(430,932)
	var game := Game.new()
	root.add_child(game)
	await process_frame
	game.login_timer.stop()
	game.game_unlocked = true
	game.server_manager_income_active = true
	game.personal_wallet_account_id = ACCOUNT
	game.personal_wallet_status = "server"
	game.personal_wallet_balance_fresh = true
	game.personal_wallet_balance = 1
	game.capacity = 400
	game.apply_personal_energy_state({"energy":400,"capacity":400,"refill_price":0,"refill_count":0,"boost_active":false,"boost_seconds_remaining":0,"boost_super_cost":100})
	game.read_confirmed_super_balance(99,ACCOUNT)
	game.city = "Грозный"
	game.show_screen(7)
	await process_frame
	game.open_upgrade_tab(3)
	await create_timer(0.18).timeout
	if not check(game.upgrade_tab_index == 3 and game.body.modulate.a > 0.95 and game.boost_buy_button.is_visible_in_tree() and game.critical_buy_button.is_visible_in_tree() and game.critical_buy_button.disabled,"Both boost cards remain visible while the server quote is pending"):
		return
	game.fixture.hold_critical_status = false
	game.fixture.release_critical_status.emit()
	await process_frame
	var boost_price := game.boost_buy_button.get_parent().find_child("BoostPrice",true,false) as Label
	var boost_coin := boost_price.get_parent().get_child(0) as TextureRect
	if not check(boost_price.text=="100" and boost_price.size.x>10 and boost_coin.visible and boost_coin.texture is AtlasTexture and absf(boost_price.position.x-boost_coin.position.x-boost_coin.size.x)<=5 and game.boost_buy_button.disabled,"Show 100 beside its supercoin directly over the activation button"):
		return
	game.read_confirmed_super_balance(100,ACCOUNT)
	if not check(not game.boost_buy_button.disabled,"Ordinary coin balance must not prevent activation"):
		return
	game.boost_buy_button.pressed.emit()
	await process_frame
	if not check(game.display_super_balance() == "0" and game.server_super_balance == 100,"Pending: shown=%s confirmed=%s preview=%s calls=%s allowed=%s" % [game.display_super_balance(),game.server_super_balance,game.boost_preview_super_balance,game.fixture.activations,game.can_buy_supercoin_boost()]):
		return
	game.fixture.release_boost.emit()
	for frame in range(3):
		await process_frame
	if not check(game.display_super_balance() == "100","Failed purchase restores the verified balance"):
		return
	game.fixture.reject = false
	game.fixture.settled_balance = 10
	game.boost_buy_button.pressed.emit()
	await process_frame
	game.read_confirmed_super_balance(110,ACCOUNT)
	if not check(game.display_super_balance() == "0","Concurrent tap reply cannot resurrect the pre-charge display"):
		return
	game.fixture.release_boost.emit()
	for frame in range(3):
		await process_frame
	if not check(game.fixture.activations == 2 and game.server_super_balance == 10 and game.personal_wallet_balance == 1 and game.boost_until > int(Time.get_unix_time_from_system()),"The real activation button applies the confirmed supercoin debit and boost"):
		return
	if not check(game.tap_reward(0) == 40 and game.tap_reward(50) == 50,"Combo and boost add independent bonuses to the base tap reward"):
		return
	game.city = "Грозный"
	game.show_screen(3)
	await process_frame
	var tapper = game.tap_reference
	var timer := tapper.find_child("TapBoostCountdown",true,false) as Panel
	if not check(timer != null and timer.visible,"Active confirmed boost appears on the tapper"):
		return
	var now := int(Time.get_unix_time_from_system())
	var end: int = game.boost_until
	tapper.update_boost_countdown(end-3)
	var caption := timer.get_node("Time") as Label
	if not check(caption.text.ends_with("0:03") and timer.position.y + timer.size.y < tapper.medallion.position.y and timer.mouse_filter == Control.MOUSE_FILTER_IGNORE,"Countdown stays above the medallion and shows seconds"):
		return
	game.sound_on = true
	game.effects_volume = 50
	tapper.update_boost_countdown(end-3)
	var rhythm := tapper.get_node_or_null("TapBoostRhythm") as AudioStreamPlayer
	if not check(rhythm != null and rhythm.playing and rhythm.stream is AudioStreamWAV and rhythm.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,"Active boost plays a looping rhythm"):
		return
	game.sound_on = false
	tapper.update_boost_countdown(end-3)
	if not check(not rhythm.playing,"Mute stops the loop without waiting for another second"):
		return
	game.sound_on = true
	tapper.update_boost_countdown(end-3)
	if not check(rhythm.playing,"Unmute resumes rhythm while the boost is still active"):
		return
	game.effects_volume = 0
	tapper.update_boost_countdown(end-3)
	if not check(not rhythm.playing,"Zero effects volume stops the loop"):
		return
	game.sound_on = true
	game.effects_volume = 50
	tapper.update_boost_countdown(end)
	var bell := tapper.get_node_or_null("TapBoostEndSound") as AudioStreamPlayer
	if not check(not timer.visible and not rhythm.playing and bell != null and bell.playing and bell.stream.get_length() > 0.1,"Expiry hides the timer and starts the chime"):
		return
	bell.stop()
	tapper.update_boost_countdown(end+1)
	if not check(not bell.playing,"Expiry does not replay the chime"):
		return
	game.boost_until = now+60
	game.sound_on = false
	tapper.update_boost_countdown(now)
	tapper.update_boost_countdown(now+60)
	if not check(not timer.visible and not bell.playing,"Mute still hides the timer without playing audio"):
		return
	var text_width := caption.get_theme_font("font").get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.get_theme_font_size("font_size")).x
	if not check(text_width <= caption.size.x,"Timer label fits without clipping"):
		return
	game.boost_until = int(Time.get_unix_time_from_system())+1
	tapper.update_boost_countdown()
	if not check(timer.visible,"A new boost can show the timer again"):
		return
	await create_timer(1.25).timeout
	if not check(not timer.visible,"The timer reaches expiry even without tapping"):
		return
	game.fixture.crit_balance = 3000
	game.boost_page()
	await process_frame
	await process_frame
	if not check(not game.critical_buy_button.disabled and game.critical_price_caption.text.contains("2 000") and game.critical_price_caption.size.x>10 and game.critical_price_icon.visible and absf(game.critical_price_caption.position.x-game.critical_price_icon.position.x-game.critical_price_icon.size.x)<=5,"Show the server quote and its coin together above Critical Hit"):
		return
	game.critical_buy_button.pressed.emit()
	await process_frame
	game.critical_buy_button.pressed.emit()
	await process_frame
	if not check(game.critical_buy_button.disabled and game.fixture.crit_orders.size()==1 and int(game.fixture.crit_orders[0].p_quoted_price)==2000,"A pending critical purchase sends the exact quote once"):
		return
	game.fixture.release_critical.emit()
	await process_frame
	await process_frame
	if not check(game.personal_wallet_balance==1000 and game.critical_level_progress.value==1 and game.critical_status_caption.text.contains("2%") and game.critical_buy_button.disabled,"Confirmed critical debit updates balance, odds and availability"):
		return
	print("SUPERCOIN_BOOST AND CRITICAL PASS")
	quit()
