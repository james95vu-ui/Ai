extends SceneTree

const GAME = preload("res://main.tscn")
const A := "00000000-0000-4000-8000-000000000091"
const B := "00000000-0000-4000-8000-000000000092"

class Client extends Node:
	var user_id := A
	var levels := [0,0,0,0]
	var balance := 100
	var price_multiplier := 0
	var actions := []
	var timeout := false
	var hold := false
	signal release

	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		var action := str(payload.get("p_action",""))
		if method in ["game_personal_income_upgrade_action_v1","game_personal_income_upgrade_action_v2"]:
			actions.append(payload.duplicate())
			if hold:
				await release
			if timeout:
				return {"ok":false}
			if action.begins_with("dev:"):
				var i := int(action.split(":")[1])
				balance -= [320000,500000,420000,250000][i]
				levels[i] += 1
			elif action == "settle":
				balance += 10
		elif method != "game_personal_income_upgrade_status_v1":
			return {"ok":false}
		var rates := []
		var prices := []
		var hourly := 0
		for i in range(4):
			var rate: int = [8000,12000,10000,6000][i] * levels[i]
			hourly += rate
			rates.append(rate)
			prices.append([320000,500000,420000,250000][i] if levels[i]==0 else [358400,560000,470400,280000][i])
		return {"ok":true,"data":{"enabled":true,"source":"server_personal_income_upgrade_v1",
			"price_multiplier":price_multiplier,"balance":balance,"level":0,"income_per_hour":0,"next_price":3600,"claimable":0,
			"action":action,"request":payload.get("p_request",""),
			"development":{"levels":levels.duplicate(),"prices":prices,"rates":rates,"hourly":hourly}}}

func _init():
	run.call_deferred()

func run():
	if not VisualPreview.active():
		quit(1)
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var client := Client.new()
	game.add_child(client)
	game.online_client = client
	game.game_unlocked = true
	game.city = game.CITIES[0]
	game.server_manager_income_active = true
	game.personal_wallet_status = "server"
	game.personal_wallet_account_id = A
	game.coins = 555
	game.development_levels[0] = 10
	await game.refresh_personal_income_upgrade_status(A)
	game.show_screen(7)
	for tab in game.upgrade_fixed_header.find_children("*","Button",true,false):
		if tab.text == "Строительство":
			tab.pressed.emit()
			break
	await create_timer(0.38).timeout
	assert(game.development_purchase_buttons.size()==4)
	var buttons: Dictionary = game.development_purchase_buttons.duplicate()
	var surface := game.appearance.source_style(buttons[0],"normal") as StyleBoxTexture
	assert(buttons[0].get_theme_stylebox("normal") is StyleBoxFlat,"Active theme must skin the construction button")
	assert(surface == game.upgrade_reference_surface("upgrade"),"Construction buttons must match the main upgrade cards")
	var button_face := surface.texture.get_image().get_pixel(50,14)
	var progress_fill := (game.development_rows[0].bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color
	assert(button_face.r > button_face.g and button_face.r > 0.6 and progress_fill.is_equal_approx(game.WORKSHOP_CYCLE_ACTIVE_FILL), "Construction must use the bright gold action and the same turquoise meter as other upgrades")
	assert(buttons[0].disabled and game.development_cost(0)==320000)
	assert(game.development_rows[0].income.text.begins_with("+" + game.format_number(game.Economy.development_rate(0,1)) + " "))
	buttons[0].pressed.emit()
	await process_frame
	assert(client.actions.is_empty())
	client.balance = 3000000
	await game.refresh_personal_income_upgrade_status(A)
	client.timeout = true
	buttons[0].pressed.emit()
	await process_frame
	assert(not game.development_ready() and game.coins==555)
	client.timeout = false
	await game.refresh_personal_income_upgrade_status(A)
	client.hold = true
	buttons[0].pressed.emit()
	buttons[0].pressed.emit()
	await process_frame
	assert(buttons[0].disabled and not buttons[1].disabled and client.actions.size()==2)
	assert(client.actions[0].p_request==client.actions[1].p_request)
	client.hold = false
	client.release.emit()
	assert(game.development_level(0)==1 and game.development_cost(0)==358400)
	assert(game.development_rows[0].amount.text==game.format_number(358400))
	client.hold = true
	game.update_personal_income_upgrade_tick(1.0)
	await process_frame
	assert(client.actions.back().p_action=="settle")
	buttons[1].pressed.emit()
	await process_frame
	client.hold = false
	client.release.emit()
	await process_frame
	await process_frame
	assert(game.development_level(1)==1)
	for i in [2,3]:
		buttons[i].pressed.emit()
		await process_frame
		assert(game.development_level(i)==1 and game.development_purchase_buttons[i]==buttons[i])
	assert(game.personal_wallet_balance==1510010 and game.display_hourly_income()=="+"+game.format_number(36000))
	assert(game.coins==555 and game.development_levels[0]==10)
	client.price_multiplier = 4
	client.balance = 2000000
	await game.refresh_personal_income_upgrade_status(A)
	assert(game.development_cost(0)==358400*4)
	assert(game.development_rows[0].amount.text==game.format_number(358400*4))
	client.timeout = true
	buttons[0].pressed.emit()
	await process_frame
	assert(client.actions.back().p_quoted_price == 358400*4)
	assert(client.balance == 2000000 and client.levels[0] == 1)
	client.timeout = false
	client.price_multiplier = 0
	await game.refresh_personal_income_upgrade_status(A)
	client.hold = true
	buttons[0].pressed.emit()
	await process_frame
	client.user_id = B
	game.load_server_manager_income_activation(B)
	client.release.emit()
	assert(not game.development_ready() and game.personal_wallet_balance!=client.balance)
	print("PASS development UI: tab, funds, timeout, duplicate click, shared tick, 4 cards, local isolation and account switch")
	quit(0)
