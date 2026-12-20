extends SceneTree

const Exchange := preload("res://ui/city_coin_exchange.gd")
const ACTOR := "00000000-0000-4000-8000-000000000057"

class LocalExchange extends Exchange:
	func preview_mode() -> bool:
		return false

	func remember(entry: Dictionary) -> bool:
		pending = entry
		return true

class TestServer extends Node:
	var user_id := ACTOR
	var refresh_token := ""
	var requests: Array[Dictionary] = []
	var rate := 81
	var funds := 5800
	var status_reads := 0
	var failed := false
	var malformed_once := true
	var fail_status_once := false

	func has_google_callback() -> bool:
		return false

	func call_rpc(method: String, payload: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		match method:
			Exchange.STATUS_RPC:
				status_reads += 1
				if fail_status_once:
					fail_status_once = false
					return {"ok":false}
				return {"ok":true,"data":{"enabled":true,"rate":rate,"rate_seconds":1182,"fee_percent":5,"lot":1,"daily_limit":1400,"limit_window_seconds":25200,"remaining":760,"super_balance":str(funds),"city_balance":"680","city_fraction":"0.00"}}
			Exchange.EXCHANGE_RPC:
				requests.append(payload.duplicate(true))
				if not failed:
					failed = true
					return {"ok":false}
				if malformed_once:
					malformed_once = false
					return {"ok":true,"data":{"ok":true}}
				funds = 5719
				return {"ok":true,"data":{"ok":true,"replayed":true,"city_units":1,"credited_city_units":"0.95","treasury_fee":"0.05","super_balance":"5719","city_balance":"680","city_fraction":"0.95"}}
		return {"ok":false}

class GameFixture extends "res://main.gd":
	var server := TestServer.new()

	func city_coming_soon() -> bool:
		return "--city-coming-soon" in OS.get_cmdline_user_args()

	func make_online_client() -> Node:
		return server

func _init() -> void:
	call_deferred("_test")

func require(yes: bool, message: String) -> bool:
	if not yes:
		push_error(message)
		quit(1)
	return yes

func click_button(target: Button) -> void:
	var local := target.get_global_transform_with_canvas() * (target.size / 2.0)
	var motion := InputEventMouseMotion.new()
	motion.position = local
	motion.global_position = local
	root.push_input(motion,true)
	await process_frame
	for state in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = local
		click.global_position = local
		click.pressed = state
		root.push_input(click,true)
		await process_frame


func _test() -> void:
	var profile := "Voz-Exchange-QA-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	if not require(OS.get_user_data_dir().ends_with(profile),"Use an isolated fixture"):
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	root.size = Vector2i(430,932)
	var game := GameFixture.new()
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	if is_instance_valid(game.login_timer):
		game.login_timer.stop()
	game.game_unlocked = true
	game.city = "Грозный"
	if game.city_coming_soon():
		game.show_screen(1)
		if not require(game.body.find_child("CityComingSoon",true,false) != null,"The city is closed in the release variant"):
			return
	game.open_profile(3)
	game.body.find_child("ProfileExchangeCoins",true,false).pressed.emit()
	await process_frame
	await process_frame
	var page: Node = game.body.find_child("CityCoinExchange",true,false).page
	if not require(page.screen == "exchange","Exchange must open from profile"):
		return
	for node in page.detail_surface.get_children():
		page.detail_surface.remove_child(node)
		node.queue_free()
	var exchange := LocalExchange.new()
	page.detail_surface.add_child(exchange)
	exchange.setup(page)
	var server := game.server
	if not require(exchange.buy_button != null and not exchange.buy_button.disabled and exchange.units == 1 and exchange.debit_label.text == "81","Starting quote is available at the minimum purchase"):
		return
	if not require(exchange.credit_label.text == "0,95" and exchange.fee_label.text.contains("0,05") and exchange.fee_label.text.contains("бюджет города"),"Panel shows precise result and fee before buying"):
		return
	if not require(exchange.balance_super.text == game.format_number(5800) and exchange.balance_city.text == "680" and exchange.minus_button.disabled,"Two balances and minimum are visible"):
		return
	var history := exchange.find_child("PurchaseHistoryLocked",true,false) as Button
	var market := exchange.find_child("PlayerExchangeLocked",true,false) as Button
	var hint := exchange.find_child("ExchangeRateHint",true,false) as Label
	if not require(hint != null and hint.text.replace("\n"," ") == "Чем меньше курс, тем выгоднее обмен" and exchange.find_child("RefreshCityExchange",true,false) == null,"The quote has a hint instead of a manual refresh button"):
		return
	if not require(history != null and market != null and not history.disabled and not market.disabled and history.icon != null and market.icon != null,"Both locked sections are pressable without opening"):
		return
	await process_frame
	await process_frame
	game.sound_on = true
	game.effects_volume = 100
	var before_locked: int = game.interface_transition_serial
	if not require(hint.position.y > exchange.rate_label.position.y + exchange.rate_label.size.y and hint.position.y + hint.size.y < history.position.y,"The rate advice sits between the quote and the two locked links"):
		return
	await click_button(history)
	await click_button(market)
	if not require(server.requests.is_empty() and exchange.is_inside_tree() and game.interface_transition_serial == before_locked+2 and game.page_flip_audio.stream == game.locked_button_stream and game.page_flip_audio.volume_db >= -4.0,"Locked sections play one audible cue and never open or buy"):
		return
	if not require(exchange.backdrop.color.a == 1.0 and exchange.quota_label.text.contains("1 400") and exchange.quota_label.text.contains("7 ч"),"Screen is opaque and quota comes from the current quote"):
		return
	var capture := OS.get_environment("VOZ_QA_OUTPUT")
	if not capture.is_empty() and DisplayServer.get_name() != "headless":
		await create_timer(0.35).timeout
		await RenderingServer.frame_post_draw
		if not require(root.get_texture().get_image().save_png(capture.path_join("Обмен монет — Godot.png")) == OK,"Could not save Windows screenshot"):
			return
		game.change_game_appearance(1)
		exchange.draw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(capture.path_join("exchange-light.png"))
		game.change_game_appearance(2)
		exchange.draw()
	server.funds = 1
	exchange.rate_refresh_at = 1
	exchange._process(0.0)
	await click_button(exchange.plus_button)
	if not require(exchange.debit_label.get_theme_color("font_color") == Color("#ff263b"),"Insufficient funds use saturated red"):
		return
	if not require(exchange.buy_button.text == "Обменять" and exchange.notice_label.visible and exchange.notice_label.get_rect().position.y > exchange.buy_button.get_rect().position.y,"Blocked exchange stays readable and explains why beside the action"):
		return
	if not capture.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(capture.path_join("exchange-unavailable.png"))
	if not require(exchange.units == 2 and exchange.buy_button.disabled and server.requests.is_empty(),"Plus must still let the player choose an amount when the balance is too low"):
		return
	await click_button(exchange.minus_button)
	if not require(exchange.units == 1 and exchange.buy_button.disabled,"Minus must work even when the purchase is unavailable"):
		return
	server.funds = 5800
	exchange.rate_refresh_at = 1
	exchange._process(0.0)
	if not require(exchange.debit_label.get_theme_color("font_color") == Exchange.INK,"Affordable quote restores the regular color"):
		return
	await click_button(exchange.plus_button)
	if not require(exchange.units == 2 and exchange.credit_label.text == "1,90" and server.requests.is_empty(),"Quantity update is local and never spends"):
		return
	await click_button(exchange.minus_button)
	exchange.buy_button.pressed.emit()
	if not require(server.requests.size() == 1 and server.requests[0].p_city_units == 1 and server.requests[0].p_fee_percent == 5 and exchange.pending.has("request"),"First press submits without a second panel; lost reply keeps original request"):
		return
	exchange.buy_button.pressed.emit()
	if not require(server.requests.size() == 2 and server.requests[0] == server.requests[1] and not exchange.pending.is_empty(),"Incomplete receipt must keep the original request"):
		return
	exchange.buy_button.pressed.emit()
	if not require(server.requests.size() == 3 and server.requests[0] == server.requests[2] and exchange.pending.is_empty() and exchange.balance_super.text == game.format_number(5719),"Verified retry refreshes the balance"):
		return
	server.rate = 95
	var reads := server.status_reads
	exchange.rate_refresh_at = 1
	exchange._process(0.0)
	if not require(exchange.rate_label.text == "95" and server.status_reads == reads + 1 and server.requests.size() == 3,"Timer refreshes rate, never buys"):
		return
	server.rate = 75
	server.fail_status_once = true
	exchange.rate_refresh_at = 1
	exchange._process(0.0)
	if not require(exchange.rate_retry_at > Time.get_ticks_msec() and exchange.buy_button.disabled and exchange.balance_super.text == game.format_number(5719),"A lost quote disables buying and schedules a quiet retry"):
		return
	exchange.rate_retry_at = 1
	exchange._process(0.0)
	if not require(exchange.rate_label.text == "75" and exchange.debit_label.text == "75" and server.requests.size() == 3,"Automatic retry reads the new quote without spending"):
		return
	exchange.find_child("ReturnFromProfileExchange",true,false).pressed.emit()
	await process_frame
	if not require(game.body.find_child("ProfileWallets",true,false) != null,"Back returns to profile"):
		return
	print("PASS one-panel exchange, quote and fee, direct submit, retry, timer and route")
	quit()
