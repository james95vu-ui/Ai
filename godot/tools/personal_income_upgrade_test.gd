extends SceneTree

const GAME = preload("res://main.tscn")
const ACCOUNT_A := "00000000-0000-4000-8000-000000000094"
const ACCOUNT_B := "00000000-0000-4000-8000-000000000095"

class IncomeClient extends Node:
	var user_id := ACCOUNT_A
	var calls: Array[Dictionary] = []
	var fail_next_action := false
	var action_delay := 0.0
	var level := 0
	var balance := 100000
	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true),"account":user_id})
		if method == "game_personal_income_upgrade_status_v1":
			return {"ok":true,"data":{"enabled":true,"source":"server_personal_income_upgrade_v1","balance":balance,"level":level,"max_level":20,
				"income_per_hour":3600*int(level),"next_price":3600 if level==0 else 4032,"claimable":0}}
		if method == "game_personal_income_upgrade_action_v1":
			if action_delay > 0.0:
				await get_tree().create_timer(action_delay).timeout
			if fail_next_action:
				fail_next_action=false
				return {"ok":false,"error":"connection timeout"}
			var action := str(payload.get("p_action",""))
			if action == "purchase":
				level=1;balance=96400
				return {"ok":true,"data":{"enabled":true,"source":"server_personal_income_upgrade_v1","action":action,"request":payload.get("p_request"),"balance":balance,"level":1,"max_level":20,"income_per_hour":3600,"next_price":4032,"claimable":0,"charged":3600,"credited":0}}
			if action == "settle":
				balance+=30
				return {"ok":true,"data":{"enabled":true,"source":"server_personal_income_upgrade_v1","action":action,"request":payload.get("p_request"),"balance":balance,"level":1,"max_level":20,"income_per_hour":3600,"next_price":4032,"claimable":0,"charged":0,"credited":30}}
		return {"ok":false,"error":"unexpected RPC: "+method}

func _init() -> void:
	call_deferred("_test")

func check(condition: bool, detail: String, failures: Array[String]) -> void:
	if not condition:
		failures.append(detail)

func _test() -> void:
	if not VisualPreview.active():
		push_error("Run personal income-upgrade UI coverage with -- --visual-preview.")
		quit(1)
		return
	var failures: Array[String] = []
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := IncomeClient.new()
	game.add_child(client)
	game.online_client=client
	game.game_unlocked=true
	game.city=game.CITIES[0]
	game.server_manager_income_active=true
	game.personal_wallet_status="server"
	game.personal_wallet_account_id=ACCOUNT_A
	game.personal_wallet_balance=100000
	game.personal_wallet_balance_fresh=true
	game.personal_upgrade_levels_fresh=true
	game.coins=777
	game.super_coins=45
	game.daily_spent=8
	game.total_spent=11
	game.passive_upgrade_level=14
	await game.refresh_personal_income_upgrade_status(ACCOUNT_A)
	check(game.personal_income_upgrade_fresh and game.personal_income_upgrade_level==0,"Fresh server profile starts at server level zero",failures)
	check(game.upgrade_level("income")==0 and game.upgrade_cost("income")==3600,"Saved local level and cost do not leak into the server catalog",failures)
	game.personal_ordinary_manager_fresh = true
	game.passive_upgrade_level = 25
	game.show_screen(3)
	game.tap_reference.update_values()
	check(game.tap_reference.fields.income.text == "+0" and not game.tap_reference.fields.hourly.text.contains("180"),"Real tap screen must not resurrect stale local hourly income",failures)
	game.passive_upgrade_level = 14
	game.income_page()
	var informational := false
	for line in game.body.find_children("*","Label",true,false):
		if line.text.contains("Доход ещё не куплен"):
			informational = true
	check(informational,"The income page explains why level zero earns nothing",failures)
	game.clear()
	game.current=7
	game.upgrades_page()
	await process_frame
	var purchase_button := game.upgrade_buttons.get("income") as Button
	check(purchase_button!=null and not purchase_button.disabled,"Real income-upgrade card enables from fresh server state",failures)
	client.fail_next_action=true
	await game.buy("income",true)
	var first_call: Dictionary=client.calls.back() if not client.calls.is_empty() else {}
	var first_nonce:=str(first_call.get("payload",{}).get("p_request",""))
	check(not first_nonce.is_empty(),"Purchase creates an idempotency nonce",failures)
	check(first_call.get("payload",{}).keys().size()==2 and not first_call.payload.has("price") and not first_call.payload.has("level"),"Client sends no price, level or elapsed time",failures)
	check(game.coins==777 and game.personal_wallet_balance==100000 and game.daily_spent==8 and game.total_spent==11,"Timed-out purchase makes no local debit or local fallback",failures)
	check(not game.personal_income_upgrade_fresh,"Timed-out response marks server upgrade state stale",failures)
	game.personal_wallet_status="server"
	game.personal_wallet_balance_fresh=true
	await game.refresh_personal_income_upgrade_status(ACCOUNT_A)
	await game.buy("income",true)
	var retry: Dictionary=client.calls.back() if not client.calls.is_empty() else {}
	check(str(retry.get("payload",{}).get("p_request",""))==first_nonce,"Retry uses the same nonce after timeout",failures)
	check(game.personal_income_upgrade_level==1 and game.personal_income_upgrade_rate==3600 and game.personal_wallet_balance==96400,"Server purchase response updates level, rate and balance",failures)
	check(game.coins==777 and game.passive_upgrade_level==14 and game.daily_spent==8 and game.total_spent==11,"Success keeps local saved upgrade and local spending history untouched",failures)
	client.fail_next_action=true
	game.update_personal_income_upgrade_tick(30.0)
	await process_frame
	check(game.coins==777 and game.personal_wallet_balance==96400,"Failed automatic server settlement never falls back to local coins",failures)
	game.personal_wallet_status="server"
	game.personal_wallet_balance_fresh=true
	await game.refresh_personal_income_upgrade_status(ACCOUNT_A)
	var failed_settle_nonce:=str(game.personal_upgrade_nonces.get(ACCOUNT_A+":income_upgrade_settle",""))
	await game.perform_personal_income_upgrade_action("settle")
	var settle_call: Dictionary=client.calls.back() if not client.calls.is_empty() else {}
	check(str(settle_call.get("payload",{}).get("p_request",""))==failed_settle_nonce and str(settle_call.get("payload",{}).get("p_action",""))=="settle","Automatic settlement retry keeps its original nonce",failures)
	check(game.personal_wallet_balance==96430 and game.personal_income_upgrade_rate==3600 and game.coins==777 and game.super_coins==45,"Server settlement updates only the personal server wallet",failures)
	client.action_delay = 0.12
	game.update_personal_income_upgrade_tick(30.0)
	await process_frame
	var calls_started := client.calls.size()
	await game.refresh_personal_income_upgrade_status(ACCOUNT_A)
	check(client.calls.size() == calls_started,"Background income read should not invalidate the in-flight settlement",failures)
	await create_timer(0.20).timeout
	check(not game.personal_income_upgrade_busy and game.personal_wallet_balance == 96460,"An overlapping refresh cannot strand the automatic settlement",failures)
	client.user_id=ACCOUNT_B
	game.load_server_manager_income_activation(ACCOUNT_B)
	check(not game.personal_income_upgrade_fresh and game.personal_income_upgrade_level==0 and not game.server_manager_income_active,"Account switch clears passive-upgrade state without importing local level",failures)
	game.queue_free()
	await process_frame
	if not failures.is_empty():
		for failure in failures:
			push_error(failure)
		quit(1)
		return
	print("PASS personal income upgrade UI: real card, clean server level, stable nonce retry, 30-second server settlement, no local fallback and account isolation")
	quit()
