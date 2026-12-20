extends SceneTree

const GAME = preload("res://main.tscn")
const ACCOUNT_A := "00000000-0000-4000-8000-000000000081"
const ACCOUNT_B := "00000000-0000-4000-8000-000000000082"

class ManagerClient extends Node:
	var user_id := ACCOUNT_A
	var calls: Array[Dictionary] = []
	var fail_next_action := false
	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true),"account":user_id})
		if method == "game_personal_ordinary_managers_status_v1":
			return {"ok":true,"data":{"enabled":true,"source":"server_ordinary_manager_pool_v1","balance":1000000,
				"manager_count":0,"confirmed_taps":1000,"taps_required":1000,"max_managers":10,
				"next_price":10000,"hourly_rate":0,"claimable":0}}
		if method == "game_personal_ordinary_managers_action_v1":
			if fail_next_action:
				fail_next_action = false
				return {"ok":false,"error":"connection timeout"}
			var action := str(payload.get("p_action",""))
			var request := str(payload.get("p_request",""))
			if action == "hire":
				return {"ok":true,"data":{"enabled":true,"action":action,"request":request,"balance":990000,
					"manager_count":1,"confirmed_taps":1000,"hourly_rate":120,"claimable":0,"charged":10000,
					"price":10000,"amount":0,"manager_count_after":1,"confirmed_taps_at_action":1000}}
			if action == "claim":
				return {"ok":true,"data":{"enabled":true,"action":action,"request":request,"balance":990120,
					"manager_count":1,"confirmed_taps":1000,"hourly_rate":120,"claimable":0,"charged":0,
					"price":0,"amount":120,"manager_count_after":1,"confirmed_taps_at_action":1000}}
		return {"ok":false,"error":"unexpected RPC: "+method}

func _init() -> void:
	call_deferred("_test")

func check(condition: bool, detail: String, failures: Array[String]) -> void:
	if not condition:
		failures.append(detail)

func _test() -> void:
	if not VisualPreview.active():
		push_error("Run ordinary manager UI coverage with -- --visual-preview.")
		quit(1)
		return
	var failures: Array[String] = []
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := ManagerClient.new()
	game.add_child(client)
	game.online_client = client
	game.game_unlocked = true
	game.transfer_busy = false
	game.server_manager_income_active = true
	game.personal_wallet_status = "server"
	game.personal_wallet_account_id = ACCOUNT_A
	game.personal_wallet_balance = 1000000
	game.personal_wallet_balance_fresh = true
	game.personal_wallet_request_generation = 3
	game.managers = 3
	game.manager_level = 2
	game.coins = 777
	game.super_coins = 45
	game.daily_spent = 8
	game.total_spent = 11
	await game.refresh_personal_ordinary_manager_status(ACCOUNT_A)
	check(game.personal_ordinary_manager_ready(),"Server manager status should be tied to the active account and wallet",failures)
	check(game.personal_ordinary_manager_count==0 and game.personal_ordinary_manager_confirmed_taps==1000,"Server pool must not import the saved local count",failures)
	game.current = 7
	game.manager_page()
	await process_frame
	var panel := game.find_child("PersonalOrdinaryManagersPanel",true,false)
	var hire_button := game.find_child("OrdinaryManagerHireButton",true,false) as Button
	var claim_button := game.find_child("OrdinaryManagerClaimButton",true,false) as Button
	check(panel != null and hire_button != null and claim_button != null,"Manager page should show a distinct server ordinary-team panel",failures)
	if hire_button != null:
		check(not hire_button.disabled,"Server hire button should enable from verified taps and server balance",failures)
	if game.manager_hire_button != null:
		check(game.manager_hire_button.disabled,"Legacy local hire remains disabled for an active server wallet",failures)
	check(game.find_child("ManagerHireButton",true,false) == null and game.find_child("ManagerTrainingButton",true,false) == null, "Old local hire and training cards must not be visible online",failures)
	root.size = Vector2i(430,932)
	await process_frame
	await process_frame
	check(panel != null and panel.get_global_rect().end.x <= root.get_visible_rect().end.x + 1.0, "Server manager panel must fit a 430px-wide viewport",failures)
	game.personal_income_upgrade_fresh = true
	game.personal_income_upgrade_rate = 0
	game.update_shared_hud_values()
	check(game.display_hourly_income() == "+0","Old saved income must not leak into the server header",failures)
	game.server_super_ready=true
	game.server_super_balance=725
	game.update_shared_hud_values()
	check(game.shared_hud.fields.personal_summary.visible and game.shared_hud.fields.personal_summary.text == "1M" and game.shared_hud.fields.top_rank.text.ends_with("725"),"Upgrade header must show both verified wallets without replacing supercoins",failures)
	game.personal_ordinary_manager_confirmed_taps = 40
	game.update_personal_ordinary_manager_panel()
	var note := panel.find_child("OrdinaryManagerNote",true,false) as Label
	check(hire_button.disabled and note.text.contains("960"),"Blocked hire must show how many confirmed taps remain",failures)
	game.personal_ordinary_manager_confirmed_taps = 1000
	game.update_personal_ordinary_manager_panel()
	client.fail_next_action = true
	await game.perform_personal_ordinary_manager_action("hire")
	var first_nonce := str(client.calls.back().payload.get("p_request","")) if not client.calls.is_empty() else ""
	check(not first_nonce.is_empty(),"Hire sends a saved nonce",failures)
	check(not client.calls.is_empty() and client.calls.back().payload.keys().size()==2 and not client.calls.back().payload.has("price") and not client.calls.back().payload.has("manager_count"),"Client sends neither price nor manager count",failures)
	check(game.personal_ordinary_manager_status=="action_unconfirmed","Network timeout should display an unconfirmed server action",failures)
	check(game.personal_wallet_balance==1000000 and game.coins==777 and game.daily_spent==8 and game.total_spent==11,"Timeout must not mutate either wallet or local spending history",failures)
	await game.perform_personal_ordinary_manager_action("hire")
	var hire_call: Dictionary = client.calls.back() if not client.calls.is_empty() else {}
	check(str(hire_call.get("payload",{}).get("p_request",""))==first_nonce,"Retry reuses the nonce after a timeout",failures)
	check(game.personal_ordinary_manager_count==1 and game.personal_ordinary_manager_hourly_rate==120 and game.personal_ordinary_manager_next_price==40000,"Server response updates manager count and rate",failures)
	check(game.personal_wallet_balance==990000 and game.coins==777 and game.managers==3,"Successful hire debits only the server wallet; local team remains intact",failures)
	game.personal_ordinary_manager_claimable=120
	await game.perform_personal_ordinary_manager_action("claim")
	check(game.personal_wallet_balance==990120 and game.personal_ordinary_manager_claimable==0,"Income claim refreshes balance and pending amount from the server",failures)
	check(game.coins==777 and game.super_coins==45 and game.managers==3,"Income does not credit the local wallet or city points",failures)
	game.show_screen(7)
	await game.refresh_personal_ordinary_manager_status(ACCOUNT_A)
	await process_frame
	check(game.find_child("PersonalOrdinaryManagersPanel",true,false) == null, "A background refresh may not open Managers from the Upgrades tab",failures)
	client.user_id = ACCOUNT_B
	game.load_server_manager_income_activation(ACCOUNT_B)
	check(not game.personal_ordinary_manager_fresh and game.personal_ordinary_manager_count==0 and game.personal_ordinary_manager_account_id==ACCOUNT_B,"Switching accounts clears server manager state",failures)
	game.queue_free()
	await process_frame
	if not failures.is_empty():
		for failure in failures:
			push_error(failure)
		quit(1)
		return
	print("PASS ordinary manager UI: separate server team, confirmed tap gate, stable nonce retry, server-only hire/claim, legacy pool isolation and account switch")
	quit()
