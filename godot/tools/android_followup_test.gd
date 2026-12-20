extends SceneTree

const ACCOUNT := "00000000-0000-4000-8000-000000000057"
class QA extends "res://main.gd":
	var pulses := 0
	func city_coming_soon() -> bool:
		return true
	func vibrate_tap_device() -> void:
		pulses += 1

class Client extends Node:
	var user_id := ACCOUNT
	func call_rpc(_method: String, _args: Dictionary = {}) -> Dictionary:
		return {"ok":false,"error":"test disconnection"}

func _init() -> void:
	call_deferred("_test")

func _test() -> void:
	var game := preload("res://main.tscn").instantiate()
	game.set_script(QA)
	root.add_child(game)
	await process_frame
	var client := Client.new()
	game.add_child(client)
	game.online_client = client
	game.city = game.CITIES[0]
	game.game_unlocked = true
	game.wizard_active = false
	game.load_server_manager_income_activation(ACCOUNT)
	game.server_manager_income_active = true
	game.personal_wallet_status = "server"
	game.personal_wallet_balance_fresh = true
	game.set_verified_personal_balance(12345)
	game.personal_income_upgrade_fresh = true
	game.personal_income_upgrade_rate = 36000
	game.personal_ordinary_manager_fresh = true
	game.personal_ordinary_manager_hourly_rate = 120
	game.refresh()
	var last_rate: String = game.display_hourly_income()
	await game.apply_personal_wallet_status({"ok":false},ACCOUNT)
	var passed := true
	if game.personal_wallet_display_text() != game.format_number(12345) or game.display_hourly_income() != last_rate or game.personal_wallet_balance_fresh:
		push_error("A lost wallet response must preserve the displayed numbers, not allow spending.")
		passed = false
	await game.apply_personal_wallet_status({"ok":true,"data":{"enabled":false,"error":"bigint_wallet_not_migrated"}},ACCOUNT)
	if not game.personal_wallet_blocks_local_economy():
		push_error("An already migrated account must not fall back to local currency.")
		passed = false
	var second := "00000000-0000-4000-8000-000000000058"
	client.user_id = second
	game.load_server_manager_income_activation(second)
	if game.personal_wallet_display_text() == game.format_number(12345):
		push_error("Another account must not see the old account snapshot.")
		passed = false
	await game.apply_personal_wallet_status({"ok":true,"data":JSON.parse_string("{\"enabled\":true,\"balance\":592}")},second)
	if game.personal_wallet_display_text() != game.format_number(592):
		push_error("A confirmed JSON wallet balance must restore the HUD automatically.")
		passed = false
	game.load_server_manager_income_activation(second)
	game.open_chest_page()
	if not is_instance_valid(game.tap_chest_window):
		push_error("Only the new chest dialog should open, including when a wallet is unavailable.")
		passed = false
	else:
		game.close_tap_chest_window()
	game.show_screen(1)
	if game.body.find_child("CityComingSoon",true,false) == null:
		push_error("City itself must stay closed.")
		passed = false
	game.open_profile_coin_exchange()
	if game.body.find_child("CityCoinExchange",true,false) == null:
		push_error("The exchange should be available separately from the city.")
		passed = false
	if game.NAV_TABS[2] != 3:
		push_error("Tapper must occupy the center navigation slot.")
		passed = false
	var tab: Button = game.make_navigation_button(2)
	game.add_child(tab)
	game.last_haptic_ms = -1000
	game.vibration = true
	tab.pressed.emit()
	await process_frame
	if game.pulses != 1:
		push_error("A navigation click should produce one subtle haptic.")
		passed = false
	game.last_haptic_ms = -1000
	game.vibration = false
	tab.pressed.emit()
	await process_frame
	if game.pulses != 1:
		push_error("Navigation should respect disabled vibration.")
		passed = false
	var snow: Node = game.panel_snow
	var gravity := Vector3(0,9.81,0)
	snow.settled = 1.0
	snow.gravity_sample = gravity
	snow._sample_shake(gravity + Vector3(3.2,0,0),0.02)
	snow._sample_shake(gravity - Vector3(3.2,0,0),0.10)
	if snow.shed_left != 0:
		push_error("A light touch must not clear settled snow.")
		passed = false
	snow.gravity_sample = gravity
	snow._sample_shake(gravity + Vector3(5.2,0,0),0.02)
	snow._sample_shake(gravity - Vector3(5.2,0,0),0.02)
	if snow.shed_left != 0:
		push_error("A sharp bump and immediate rebound are not an intentional shake.")
		passed = false
	snow.impulse_left = 0.0
	snow.gravity_sample = gravity
	snow._sample_shake(gravity + Vector3(5.2,0,0),0.02)
	snow._sample_shake(gravity - Vector3(5.2,0,0),0.10)
	if snow.shed_left <= 0 or snow.settled != 0:
		push_error("An intentional back-and-forth shake must start the snow animation.")
		passed = false
	await create_timer(0.25).timeout
	game.queue_free()
	await process_frame
	await process_frame
	if passed:
		print("PASS Android follow-up: wallet recovery, isolated snapshots, chest, exchange and navigation")
	quit(0 if passed else 1)
