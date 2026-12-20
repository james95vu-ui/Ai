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
	var price_multiplier := 0
	var balance := 100000
	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true),"account":user_id})
		if method == "game_personal_income_upgrade_status_v1":
			return {"ok":true,"data":{"enabled":true,"source":"server_personal_income_upgrade_v1","price_multiplier":price_multiplier,"balance":balance,"level":level,"max_level":20,
				"income_per_hour":3600*int(level),"next_price":3600 if level==0 else 4032,"claimable":0}}
		if method in ["game_personal_income_upgrade_action_v1","game_personal_income_upgrade_action_v2"]:
			if action_delay > 0.0:
				await get_tree().create_timer(action_delay).timeout
			if fail_next_action:
				fail_next_action=false
				return {"ok":false,"error":"connection timeout"}
			var action := str(payload.get("p_action",""))
			if action == "purchase":
				if price_multiplier > 0:
					if payload.get("p_quoted_price") != 16128:
						return {"ok":false,"error":"quote mismatch"}
					level=2;balance-=16128
					return {"ok":true,"data":{"enabled":true,"source":"server_personal_income_upgrade_v1","price_multiplier":price_multiplier,"action":action,"request":payload.get("p_request"),"balance":balance,"level":2,"max_level":20,"income_per_hour":7200,"next_price":4522,"claimable":0,"charged":16128,"credited":0}}
				level=1;balance=96400
				return {"ok":true,"data":{"enabled":true,"source":"server_personal_income_upgrade_v1","price_multiplier":price_multiplier,"action":action,"request":payload.get("p_request"),"balance":balance,"level":1,"max_level":20,"income_per_hour":3600,"next_price":4032,"claimable":0,"charged":3600,"credited":0}}
			if action == "settle":
				balance+=1
				return {"ok":true,"data":{"enabled":true,"source":"server_personal_income_upgrade_v1","price_multiplier":price_multiplier,"action":action,"request":payload.get("p_request"),"balance":balance,"level":1,"max_level":20,"income_per_hour":3600,"next_price":4032,"claimable":0,"charged":0,"credited":1}}
		if method == "game_purchase_personal_energy_upgrade_v1" and payload.p_upgrade == "power":
			balance -= 600
			return {"ok":true,"data":{"enabled":true,"balance":balance,"upgrade":"power","level":2,
				"levels":{"energy":1,"regen":1,"power":2}}}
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
	check(game.tap_reference.fields.income.text == "+0" and not game.tap_reference.fields.has("hourly"),"Real tap screen must not resurrect stale local hourly income",failures)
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
	game.personal_ordinary_manager_fresh=false
	check(game.display_hourly_income()=="+3 600","Confirmed passive income must remain visible while the manager status is unavailable",failures)
	game.set_process(false)
	var before_first_tick := client.calls.size()
	game.update_personal_income_upgrade_tick(0.99)
	await process_frame
	check(client.calls.size() == before_first_tick,"No settlement before one second",failures)
	client.fail_next_action=true
	game.update_personal_income_upgrade_tick(0.01)
	await process_frame
	check(client.calls.size() == before_first_tick + 1 and not game.personal_income_upgrade_fresh,"Settlement starts at one second",failures)
	check(game.coins==777 and game.personal_wallet_balance==96400,"Failed automatic server settlement never falls back to local coins",failures)
	check(game.personal_wallet_status=="server" and game.personal_wallet_balance_fresh,"A passive settlement timeout must not disable the wallet",failures)
	var before_recovery:=client.calls.size()
	game.update_personal_income_upgrade_tick(1.0)
	await process_frame
	await process_frame
	check(client.calls.size()>before_recovery and game.personal_income_upgrade_fresh,"Automatic income must retry refreshing after a settlement outage",failures)
	var failed_settle_nonce:=str(game.personal_upgrade_nonces.get(ACCOUNT_A+":income_upgrade_settle",""))
	await game.perform_personal_income_upgrade_action("settle")
	var settle_call: Dictionary=client.calls.back() if not client.calls.is_empty() else {}
	check(str(settle_call.get("payload",{}).get("p_request",""))==failed_settle_nonce and str(settle_call.get("payload",{}).get("p_action",""))=="settle","Automatic settlement retry keeps its original nonce",failures)
	check(game.personal_wallet_balance==96401 and game.personal_income_upgrade_rate==3600 and game.coins==777 and game.super_coins==45,"Server settlement updates only the personal server wallet",failures)
	client.action_delay = 0.12
	game.update_personal_income_upgrade_tick(1.0)
	await process_frame
	game.refresh()
	check(purchase_button == game.upgrade_buttons.get("income") and not purchase_button.disabled,"A background settlement must not hide or disable the purchase button",failures)
	var calls_started := client.calls.size()
	game.update_personal_income_upgrade_tick(0.75)
	await game.refresh_personal_income_upgrade_status(ACCOUNT_A)
	check(client.calls.size() == calls_started,"Background income read should not invalidate the in-flight settlement",failures)
	await create_timer(0.20).timeout
	check(not game.personal_income_upgrade_busy and game.personal_wallet_balance == 96402,"An overlapping refresh cannot strand the automatic settlement",failures)
	client.action_delay = 0.0
	game.update_personal_income_upgrade_tick(0.24)
	await process_frame
	check(client.calls.size() == calls_started,"No extra request before the next one-second tick",failures)
	game.update_personal_income_upgrade_tick(0.02)
	await process_frame
	check(client.calls.size() == calls_started + 1 and game.personal_wallet_balance == 96403,"Network time counts toward the next tick without double credit",failures)
	var power_button := game.upgrade_buttons.get("power") as Button
	check(power_button != null and not power_button.disabled,"Power is purchasable through the actual online upgrades card",failures)
	power_button.pressed.emit()
	await process_frame
	await process_frame
	check(game.upgrade_level("power") == 2 and game.tap_reward() == 21 and game.personal_wallet_balance == 95803,
		"Power purchase charges 600 only on the server and shows 21 coins per tap",failures)
	check(game.upgrade_card_values.power.description.text.begins_with("21"),
		"The price/level card updates without rebuilding the screen",failures)
	# Production supplies base next_price separately from the player's rank multiplier.
	client.price_multiplier = 4
	await game.refresh_personal_income_upgrade_status(ACCOUNT_A)
	check(game.personal_income_upgrade_fresh and game.upgrade_cost("income") == 16128,
		"Ranked status accepts a base next_price but the purchase shows the multiplied price",failures)
	var before_ranked_balance: int = game.personal_wallet_balance
	game.update_personal_income_upgrade_tick(1.0)
	await process_frame
	check(game.personal_income_upgrade_fresh and game.personal_wallet_balance == before_ranked_balance + 1,
		"Ranked settlement credits the wallet on the next tick without rejecting a base next_price",failures)
	await game.buy("income",true)
	var ranked_purchase: Dictionary = client.calls.back()
	check(ranked_purchase.method == "game_personal_income_upgrade_action_v2" and ranked_purchase.payload.get("p_quoted_price") == 16128,
		"Ranked purchase sends the exact price shown to the player",failures)
	check(game.personal_income_upgrade_fresh and game.personal_income_upgrade_level == 2 and game.personal_wallet_balance == before_ranked_balance + 1 - 16128,
		"Ranked purchase accepts the server receipt and records its debit and level",failures)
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
	print("PASS personal income upgrade UI: real card, clean server level, stable nonce retry, 1-second server settlement and recovery, no local fallback and account isolation")
	quit()
