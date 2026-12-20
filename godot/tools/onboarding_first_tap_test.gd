extends SceneTree

const ACCOUNT := "e7d5699a-3470-4bdf-bc4c-e0d67809bb99"
const AVATAR_PLACEHOLDER := "res://assets/redesign/icons/profile.svg"

class FreshAccount extends Node:
	signal finish_tap
	var user_id := ACCOUNT
	var refresh_token := ""
	var registrations: Array[Dictionary] = []
	var batches: Array[Dictionary] = []
	var account_bootstrapped := false
	var joined_city := ""
	var balance := 0

	func has_google_callback() -> bool:
		return false

	func ensure_session(_prefer_google: bool = false) -> Dictionary:
		await get_tree().process_frame
		return {"ok": true}

	func call_rpc(method: String, data: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		match method:
			"game_bootstrap_clean_owner_wallet_v1":
				account_bootstrapped = true
				return {"ok": true, "data": {"enabled": true}}
			"game_my_nickname":
				return {"ok": true, "data": []}
			"game_my_avatar":
				return {"ok": true, "data": null}
			"game_personal_manager_income_status_v1":
				return {"ok": true, "data": {"enabled": account_bootstrapped, "balance": balance}}
			"game_personal_energy_upgrade_status_v1":
				return {"ok": true, "data": {"enabled": true, "levels": {"energy": 1, "regen": 1, "power": 1}}}
			"game_personal_energy_status_v1":
				return {"ok": true, "data": {"enabled": true, "balance": balance, "energy": 400 if batches.is_empty() else 399,
					"capacity": 400, "rate": 1.5, "refill_count": 0, "refill_price": 0}}
			"game_city_super_exchange_status_v1":
				return {"ok": true, "data": {"enabled": true, "super_balance": 0 if batches.is_empty() else 1}}
			"game_save_sync":
				return {"ok": true, "data": {"revision": 0, "save": null}}
			"city_leaderboard":
				return {"ok": true, "data": []}
			"city_my_progress":
				return {"ok": true, "data": [] if joined_city.is_empty() else [{"city_name": joined_city, "city_level": 1}]}
			"game_finish_registration":
				registrations.append(data.duplicate())
				joined_city = "Грозный"
				return {"ok": true, "data": joined_city}
			"city_record_confirmed_taps_v4":
				batches.append(data.duplicate(true))
				await finish_tap
				balance = 20
				return {"ok": true, "data": {"confirmed": data.p_requests, "accepted": 1, "taps": 1,
					"wallet_path": "bigint", "wallet_balance": "20", "super_balance": "1",
					"energy": 399, "capacity": 400, "energy_rate": 1.5, "refill_count": 0, "refill_price": 0}}
		return {"ok": false, "error": "Unsupported fixture RPC"}

class TestGame extends "res://main.gd":
	var auth := FreshAccount.new()

	func make_online_client() -> Node:
		return auth

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, detail: String) -> bool:
	if not ok:
		push_error(detail)
		quit(1)
	return ok

func press_at(point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)

func run() -> void:
	var profile := "Voz-Onboard-FirstTap-QA-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name", profile)
	if not check(OS.get_user_data_dir().ends_with(profile), "Use isolated temporary save profile"):
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	root.size = Vector2i(430,932)
	var game := TestGame.new()
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	if not check(not game.game_unlocked and is_instance_valid(game.login_button), "Fresh install requires Google"):
		return

	await game.restore_login()
	var page := game.find_child("FastStart", true, false)
	if not check(page != null and game.auth.account_bootstrapped and game.city.is_empty() and game.avatar_id.is_empty() and game.equipped_cosmetics.frame.is_empty(),
		"Verified new account has wallet but no city or auto-granted cosmetics"):
		return
	var field := page.find_child("FastStartName", true, false) as LineEdit
	var start := page.find_child("FastStartBegin", true, false) as Button
	field.text = "Nika"
	field.text_changed.emit("Nika")
	start.pressed.emit()
	page.confirm_button.pressed.emit()
	for i in range(4):
		await process_frame
	if not check(game.auth.registrations == [{"p_nickname":"Nika","p_avatar_id":null,"p_city_id":game.city_server_id("Грозный")}],
		"Fast start registers exactly once and intentionally sends null for avatar"):
		return
	if not check(game.city == "Грозный" and game.current == 3 and not game.wizard_active and game.auth.batches.is_empty(),
		"New player enters tapper without any automatic taps"):
		return
	var avatar_holder := game.find_child("CompactProfilePortrait", true, false)
	var portrait = avatar_holder.get_child(0) if avatar_holder and avatar_holder.get_child_count() == 1 else null
	var picture := portrait.get_child(0) as TextureRect if portrait and portrait.get_child_count() == 1 else null
	if not check(game.avatar_id.is_empty() and game.equipped_cosmetics.frame.is_empty() and picture != null and picture.texture.resource_path == AVATAR_PLACEHOLDER,
		"Actual new-player HUD has only a neutral avatar placeholder and no frame overlay"):
		return
	if not check(game.personal_wallet_status == "server" and game.personal_wallet_balance_fresh and game.personal_energy_fresh and game.personal_wallet_balance == 0,
		"Server wallet and energy ready before the first tap"):
		return
	if not check(is_instance_valid(game.tap_btn), "Tap target exists immediately after confirmation"):
		return
	var point: Vector2 = game.tap_btn.get_global_transform_with_canvas() * (game.tap_btn.size * 0.5)
	press_at(point)
	await process_frame
	if not check(game.auth.batches.size() == 1 and game.auth.batches[0].p_requests.size() == 1
		and game.auth.batches[0].p_city_id == game.city_server_id("Грозный") and game.personal_wallet_balance == 0,
		"Real tap input submits one request and authoritative balance stays unchanged until acknowledgment"):
		return
	game.auth.finish_tap.emit()
	for i in range(3):
		await process_frame
	if not check(game.personal_wallet_balance == 20 and game.server_super_balance == 1 and game.taps == 1 and game.confirmed_tap_queue.is_empty(),
		"First receipt updates both balances and tap count once, with no pending retry"):
		return
	game.queue_free()
	await process_frame
	print("PASS fresh Google account: optional avatar, unframed HUD, first confirmed tap")
	quit()
