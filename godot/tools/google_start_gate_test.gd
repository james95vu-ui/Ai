extends SceneTree

const PROFILE_ID := "e7d5699a-3470-4bdf-bc4c-e0d67809bb89"

class AuthFixture extends Node:
	var user_id := ""
	var refresh_token := ""
	var valid := false
	var calls := 0

	func has_google_callback() -> bool:
		return false

	func ensure_session(_prefer_google: bool = false) -> Dictionary:
		calls += 1
		await get_tree().process_frame
		return {"ok": valid, "error": "Login required"}

	func call_rpc(name: String, _payload: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		if name == "city_my_progress":
			return {"ok": true, "data": []}
		return {"ok": false}

class RequestFixture extends "res://online/client.gd":
	signal finish_first
	signal finish_second
	signal finish_background
	signal finished(path: String)
	func _perform_api(path: String, _payload: Dictionary, _use_session: bool) -> Dictionary:
		if path == "/first":
			await finish_first
			return {"ok":true}
		if path == "/rest/v1/rpc/background_status" or path.contains("income_upgrade_action") or path.contains("confirmed_taps_v4"):
			await finish_background
			return {"ok":true}
		await finish_second
		return {"ok":false}
	func start_background() -> void:
		await call_background_rpc("background_status",{},false)
	func start_settlement() -> void:
		await call_rpc("game_personal_income_upgrade_action_v1",{"p_action":"settle"},false)
	func start_tap_batch() -> void:
		await call_rpc("city_record_confirmed_taps_v4",{},false)
	func start_request(path: String) -> void:
		await call_api(path,{})
		finished.emit(path)

class GameFixture extends "res://main.gd":
	var auth := AuthFixture.new()

	func make_online_client() -> Node:
		return auth

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var profile := "Vozrozhdenie-QA-RequiredGoogle-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name", profile)
	if not OS.get_user_data_dir().ends_with(profile):
		_fail("Test profile not isolated")
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	var game := GameFixture.new()
	root.add_child(game)
	await process_frame
	if game.game_unlocked or not is_instance_valid(game.login_button) or game.auth.calls != 0:
		_fail("Fresh launch must show Google without starting gameplay")
		return
	var saved_city: String = game.CITIES[0]
	game.queue_free()
	await process_frame
	var file := FileAccess.open("user://player_"+PROFILE_ID+".json",FileAccess.WRITE)
	if file == null:
		_fail("Unable to create fixture save")
		return
	file.store_string(JSON.stringify({"city": saved_city, "avatar_id": "m_22_25_1", "coins": 500}))
	file.close()
	game = GameFixture.new()
	game.auth.user_id = PROFILE_ID
	game.auth.refresh_token = "test-stale-session"
	root.add_child(game)
	for frame in range(5):
		await process_frame
	if game.game_unlocked or not is_instance_valid(game.login_button) or game.auth.calls != 1 or game.login_status.text != "Login required":
		_fail("Rejected session must leave login visible despite a local save")
		return
	game.auth.valid = true
	await game.restore_login()
	if not game.game_unlocked or not game.wizard_active or not is_instance_valid(game.fast_start) or game.auth.calls != 2:
		_fail("Verified session must continue into onboarding")
		return
	var requests := RequestFixture.new()
	root.add_child(requests)
	requests.request_activity_changed.connect(game.set_hud_request_activity)
	requests.start_background()
	requests.start_settlement()
	requests.start_tap_batch()
	if game.hud_loading_spinner.visible or game.hud_loading_active != 0:
		_fail("Background status, settlements and tap batches must not light the loader")
		return
	requests.start_request("/first")
	requests.start_request("/second")
	var spinner := game.hud_loading_spinner
	if not spinner.visible or spinner.mouse_filter != Control.MOUSE_FILTER_IGNORE or game.hud_loading_active != 2:
		_fail("Shared loading spinner must start for two overlapping requests without blocking clicks")
		return
	await create_timer(0.20).timeout
	requests.finish_first.emit()
	await process_frame
	if not spinner.visible or game.hud_loading_active != 1:
		_fail("The spinner must stay visible while the second request runs")
		return
	requests.finish_second.emit()
	await process_frame
	if spinner.visible or spinner.is_processing() or game.hud_loading_active != 0:
		_fail("An unsuccessful final request must still clear the shared spinner")
		return
	requests.finish_background.emit()
	requests.queue_free()
	print("PASS fresh Google gate, rejected cached session, verified Google resume")
	quit(0)

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)