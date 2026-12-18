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

	func call_rpc(name: String, _payload: Dictionary = {}) -> Dictionary:
		if name == "city_my_progress":
			return {"ok": true, "data": []}
		return {"ok": false}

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
	if not game.game_unlocked or not game.wizard_active or game.auth.calls != 2:
		_fail("Verified session must continue into onboarding")
		return
	print("PASS fresh Google gate, rejected cached session, verified Google resume")
	quit(0)

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)