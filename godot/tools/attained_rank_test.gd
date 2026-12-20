extends SceneTree

const GAME := preload("res://main.tscn")
const RANKS := preload("res://ui/player_ranks.gd")
const ACCOUNT_A := "00000000-0000-4000-8000-000000000071"
const ACCOUNT_B := "00000000-0000-4000-8000-000000000072"

class RankClient extends Node:
	var user_id := ACCOUNT_A
	var attained := 8
	func call_rpc(method: String, _payload: Dictionary = {}) -> Dictionary:
		if method == "game_personal_tap_achievements_status_v1":
			return {"ok":true,"data":{"enabled":true,"balance":12345,"confirmed_taps":0,"claimed_goals":[],
				"current_rank_index":RANKS.index_for(12345),"attained_rank_index":attained,"reward_multiplier":attained+1}}
		return {"ok":false}

func _init() -> void:
	call_deferred("_test")

func check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition

func _test() -> void:
	if not check(VisualPreview.active(), "Run in isolated visual-preview mode"):
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := RankClient.new()
	game.add_child(client)
	game.online_client = client
	game.city = game.CITIES[0]
	game.game_unlocked = true
	game.load_server_manager_income_activation(ACCOUNT_A)
	game.server_manager_income_active = true
	game.personal_wallet_status = "server"
	game.personal_wallet_balance_fresh = true
	game.set_verified_personal_balance(RANKS.THRESHOLDS[8])
	game.show_screen(3)
	game.set_verified_personal_balance(12345)
	game.refresh()
	if not check(game.personal_wallet_current_rank() == 8 and game.personal_wallet_current_balance() == 12345
			and game.tap_reference.fields.rank.get_meta("full_rank_title","") == RANKS.NAMES[8], "Spending lowers the wallet but keeps the title on the tapper"):
		return
	game.open_profile(3)
	await process_frame
	if not check(game.profile_rank_card_index == 8, "Profile shows the same attained rank"):
		return
	game.personal_wallet_status = "offline_active"
	game.personal_wallet_balance_fresh = false
	if not check(game.rank_page_progress_index() == 8,"Temporary disconnect must not hide a verified rank"):
		return
	game.load_server_manager_income_activation(ACCOUNT_A)
	game.personal_wallet_status = "server"
	await game.refresh_personal_tap_achievements_status(ACCOUNT_A)
	if not check(game.personal_wallet_current_rank() == 8 and game.personal_wallet_current_balance() == 12345,
			"Server restores the attained rank after reloading the account"):
		return
	client.attained = 2
	await game.refresh_personal_tap_achievements_status(ACCOUNT_A)
	if not check(game.personal_wallet_current_rank() == 8, "An older snapshot cannot lower the attained rank"):
		return
	client.user_id = ACCOUNT_B
	game.load_server_manager_income_activation(ACCOUNT_B)
	game.personal_wallet_status = "server"
	await game.refresh_personal_tap_achievements_status(ACCOUNT_B)
	if not check(game.personal_wallet_current_rank() == maxi(2,RANKS.index_for(12345)), "Another account does not inherit the previous title"):
		return
	print("PASS attained rank survives spending and reconnect; stale replies and accounts stay isolated")
	quit()
