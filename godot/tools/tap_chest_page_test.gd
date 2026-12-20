extends SceneTree

const GAME = preload("res://main.tscn")
class ChestClient extends Node:
	var user_id := "00000000-0000-4000-8000-000000000061"
	var calls: Array[Dictionary] = []
	var state := {"enabled":true,"opened":false,"goal":1000,"progress":999,"used_taps":0,
		"confirmed_taps":999,"wallet_balance":10000,"next_rank_index":2,"next_reward":1250}
	var fail := false

	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		if method != "game_personal_tap_chest_v2":
			return {"ok":false}
		calls.append(payload)
		return {"ok":false} if fail else {"ok":true,"data":state.duplicate()}

func _init() -> void:
	call_deferred("_test")

func capture(filename: String) -> void:
	var folder := OS.get_environment("VOZ_QA_OUTPUT")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(filename)) == OK)

func _test() -> void:
	var profile := "Voz-UI-QA-chest-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	assert(OS.get_user_data_dir().ends_with(profile))
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := ChestClient.new()
	game.add_child(client)
	game.online_client = client
	if is_instance_valid(game.login_timer):
		game.login_timer.stop()
	game.game_unlocked = true
	game.set_navigation_visible(true)
	game.city = game.CITIES[0]
	game.nickname = "QA"
	game.avatar_id = "m_18_21_1"
	game.personal_wallet_status = "server"
	game.personal_wallet_balance = 10000
	game.personal_wallet_balance_fresh = true
	game.personal_energy_fresh = true
	game.personal_income_upgrade_fresh = true
	game.personal_server_tap_achievements_fresh = true
	game.show_screen(3)
	game.remember_server_manager_income_activation(true)
	var local_before: int = game.coins
	var original_screen: int = game.current
	game.open_chest_page()
	await process_frame
	await process_frame
	var page := game.find_child("PersonalChestPage",true,false)
	var claim := page.find_child("OpenTapChestButton",true,false) as Button
	assert(game.current == original_screen and game.tap_chest_window.is_ancestor_of(page), "Chest is a window, not a screen switch")
	assert(claim.disabled and page.progress.value == 999)
	assert(not page.secondary_button.visible,"No manual refresh button before the reward")
	assert(page.status.text.contains("1 250"))
	assert(not page.note.is_visible_in_tree() and page.note.text.is_empty())
	client.state.confirmed_taps = 1325
	await page.fetch(false)
	assert(not claim.disabled and page.progress.value == 1000)
	var panel := game.tap_chest_window.find_child("ChestWindowPanel", true, false) as PanelContainer
	assert(root.get_visible_rect().encloses(panel.get_global_rect()))
	await capture("tap-chest-ready.png")
	client.fail = true
	await page.fetch(true)
	assert(page.art.open_amount == 0.0 and not page.receipt_shown)
	var nonce: String = client.calls.back().p_request
	assert(not nonce.is_empty() and not claim.disabled)
	client.fail = false
	client.state.merge({"opened":true,"replayed":true,"reward_coins":1250,
		"used_taps":1325,"confirmed_taps":1325,"wallet_balance":11250},true)
	await page.fetch(true)
	assert(client.calls.back().p_request == nonce)
	assert(game.personal_wallet_balance == 11250 and game.coins == local_before)
	assert(claim.disabled and page.progress.value == 0)
	assert(is_equal_approx(page.art.open_amount,1.0) and page.art.lid.scale.y < 0.8)
	var amount := page.find_child("TapChestRewardAmount",true,false) as Label
	assert(amount.is_visible_in_tree() and amount.text == "+1 250")
	await capture("tap-chest-receipt.png")
	assert(game.handle_back_action())
	await process_frame
	assert(not is_instance_valid(game.tap_chest_window) and game.current == original_screen)
	print("PASS tap chest page: 999 / 1000, exact prize, nonce retry, server credit, next cycle")
	quit()
