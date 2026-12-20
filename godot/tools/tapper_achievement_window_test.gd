extends SceneTree

const GAME = preload("res://main.tscn")
const ACCOUNT := "10000000-0000-4000-8000-000000000057"

class FixtureClient extends Node:
	var user_id := ACCOUNT
	var refresh_token := ""
	var chat_sent := ""
	var chat_sent_room := 0
	var chat_read_room := 0
	func ensure_session() -> Dictionary:
		return {"ok":true}
	func has_google_callback() -> bool:
		return false
	func call_rpc(method: String, payload: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		if method == "city_my_progress":
			return {"ok":true,"data":[{"city_name":get_parent().city,"city_id":1}]}
		if method == "game_chat_messages_v2":
			chat_read_room = int(payload.p_room_id)
			return {"ok":true,"data":[{"author":"general-test","author_name":"Амир","body":"Сообщение общего чата"}] if chat_read_room == -1 else []}
		if method == "game_public_send_message":
			chat_sent = str(payload.p_body)
			chat_sent_room = int(payload.p_room_id)
			return {"ok":true}
		if method == "city_record_confirmed_taps_v4":
			return {"ok":true,"data":{"confirmed":payload.p_requests,"accepted":1,"reason":"",
				"taps":100,"wallet_path":"bigint","wallet_balance":"5010","super_balance":"726",
				"energy":399,"capacity":400,"energy_rate":1.5,"refill_count":0,"refill_price":1}}
		return {"ok":false}

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition

func _capture(folder: String, filename: String) -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	return frame != null and frame.save_png(folder.path_join(filename)) == OK

func _check_and_press(dialog: Control) -> bool:
	var action := dialog.find_child("RewardContinue", true, false) as Button
	if not _require(action != null and action.has_focus(), "The active reward button is keyboard-accessible"):
		return false
	var bounds := action.get_global_rect()
	if not _require(root.get_visible_rect().encloses(bounds), "Reward action stays within the viewport"):
		return false
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = bounds.get_center()
		event.global_position = event.position
		event.pressed = down
		root.push_input(event, true)
	return true

func _check_font(control: Control) -> bool:
	var face := control.get_theme_font("font")
	return face != null and face.get_font_name() == "Russo One"

func _check_mini_font(game_view: Control) -> bool:
	var face: Font = game_view.get_script().get_script_constant_map().get("HUD_FACE")
	return face != null and face.get_font_name() == "Russo One"

func _run() -> void:
	var profile := "Voz-UI-QA-achievement-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	if not _require(OS.get_user_data_dir().ends_with(profile), "Test profile must be isolated"):
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	var folder := OS.get_environment("VOZ_QA_OUTPUT")
	if not _require(not folder.is_empty() and DirAccess.dir_exists_absolute(folder),"Set a capture directory"):
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var bare_label := Label.new()
	root.add_child(bare_label)
	var project_font_ok := _check_font(bare_label)
	bare_label.queue_free()
	if not _require(project_font_ok, "A new scene uses packaged Russo One without overrides"):
		return
	await create_timer(0.35).timeout
	if not _require(await _capture(folder,"russo-login.png"), "Could not capture login screen"):
		return
	var client := FixtureClient.new()
	game.add_child(client)
	game.online_client = client
	game.login_timer.stop()
	game.set_account_save_paths(ACCOUNT)
	game.load_server_manager_income_activation(ACCOUNT)
	game.game_unlocked = true
	game.set_navigation_visible(true)
	game.city = game.CITIES[0]
	game.nickname = "QA"
	game.avatar_id = "m_18_21_1"
	game.personal_wallet_status = "server"
	game.server_manager_income_active = true
	game.personal_wallet_balance = 4990
	game.personal_wallet_balance_fresh = true
	game.personal_energy_fresh = true
	game.personal_income_upgrade_fresh = true
	game.personal_income_upgrade_rate = 10800
	game.personal_server_tap_achievements_fresh = true
	game.personal_server_confirmed_taps = 99
	game.server_super_ready = true
	game.server_super_balance = 725
	game.effects_enabled = true
	game.sound_on = false
	game.show_screen(3)
	await process_frame
	await create_timer(0.25).timeout
	if not _require(game.tap_reference.fields.top_rank.is_visible_in_tree() and root.get_visible_rect().encloses(game.tap_reference.fields.top_rank.get_global_rect()) and game.tap_reference.fields.top_rank.text.ends_with("725"),"Visible tapper must show the real supercoin count"):
		return
	print("geometry window=",root.size," viewport=",root.get_visible_rect()," scene=",game.size," tapper=",game.tap_reference.size," artwork=",game.tap_reference.artwork.scale," top_rank=",game.tap_reference.fields.top_rank.get_global_rect()," transform=",game.tap_reference.fields.top_rank.get_global_transform_with_canvas())
	if not _require(_check_font(game.tap_reference.fields.coins)
			and _check_font(game.tap_reference.fields.top_rank), "Tapper uses one font for values and labels"):
		return
	var compact := game.tap_reference.find_child("CompactHUD",true,false) as Panel
	if not _require(compact != null and root.get_visible_rect().encloses(compact.get_global_rect()),
			"The compact HUD stays inside the viewport"):
		return
	var portrait := game.tap_reference.find_child("CompactProfilePortrait",true,false) as Control
	var profile_action := game.tap_reference.find_child("CompactProfileAction",true,false) as Button
	if not _require(portrait != null and compact.get_global_rect().encloses(portrait.get_global_rect())
			and profile_action != null and profile_action.is_visible_in_tree()
			and portrait.size == Vector2(146,146) and portrait.get_global_rect().end.x < game.tap_reference.fields.player.get_global_rect().position.x and profile_action.get_global_rect().encloses(portrait.get_global_rect())
			and portrait.get_child_count() == 1 and portrait.get_child(0).get_child_count() == 2,
			"Compact HUD shows the actual avatar, equipped frame and profile action"):
		return
	var coin_label: Label = game.tap_reference.fields.coins
	if not _require(is_equal_approx(game.tap_reference.balance_icon.get_global_rect().get_center().y,coin_label.get_global_rect().get_center().y), "Main coin icon is aligned with the balance"):
		return
	var snow = game.panel_snow
	snow._scan_surfaces()
	if not _require(snow != null and game.tap_reference.income_section.get_node("TapRewardStrip").has_node("SnowLedge")
			and game.nav_shell.has_node("SnowLedge"), "Snow attaches to visible panel edges"):
		return
	for i in range(500):
		snow._process(0.12)
	if not _require(snow.settled > 0.05 and snow.settled < 0.09, "Only a thin trace of snow can settle in the first minute"):
		return
	snow.snowfall_time = 299.7
	for i in range(3):
		snow._process(0.12)
	if not _require(snow.settled > 0.99, "Snow reaches full cover at 300 seconds"):
		return
	var ledge: Node = game.nav_shell.get_node("SnowLedge")
	if not _require(ledge.has_method("_drift_profile"), "Snow has a soft drift profile"):
		return
	ledge.set("seed", 0.0)
	var drift_min := 1.0
	var drift_max := 0.0
	for i in range(10,91):
		var drift := float(ledge.call("_drift_profile",float(i) / 100.0))
		drift_min = minf(drift_min,drift)
		drift_max = maxf(drift_max,drift)
	if not _require(drift_max > 0.12 and drift_max < 0.26 and drift_min < 0.04, "Snow has shallow local drifts and a level base"):
		return
	if not _require(await _capture(folder,"snow-settled.png"), "Could not capture snow on the panels"):
		return
	var press := InputEventScreenTouch.new()
	press.pressed = true
	press.position = Vector2(30,60)
	game._input(press)
	press.pressed = false
	game._input(press)
	var snow_click := InputEventMouseButton.new()
	snow_click.button_index = MOUSE_BUTTON_LEFT
	snow_click.pressed = true
	snow_click.position = Vector2(32,64)
	game._input(snow_click)
	snow_click.pressed = false
	game._input(snow_click)
	if not _require(snow.settled > 0.99 and is_equal_approx(snow.snowfall_time,300.0), "Touch and mouse clicks do not clear snow"):
		return
	if not _require(ProjectSettings.get_setting("input_devices/sensors/enable_accelerometer") == true
			and snow.has_method("_sample_shake"), "Phone accelerometer and shake detector are enabled"):
		return
	var gravity := Vector3(0,9.81,0)
	for i in range(50):
		var tilt := gravity.rotated(Vector3.FORWARD,float(i) * 0.014)
		snow._sample_shake(tilt,0.02)
	if not _require(snow.settled > 0.99, "Tilting the phone leaves the snow alone"):
		return
	for i in range(50):
		snow._sample_shake(gravity,0.02)
	snow._sample_shake(gravity + Vector3(3.2,0,0),0.02)
	snow._sample_shake(gravity - Vector3(3.2,0,0),0.08)
	if not _require(snow.shed_left == 0.0, "A light bump must not clear the snow"):
		return
	for i in range(24):
		snow._sample_shake(gravity,0.02)
	snow._sample_shake(gravity + Vector3(5.2,0,0),0.02)
	if not _require(snow.settled > 0.99, "One jolt does not clear snow"):
		return
	snow._sample_shake(gravity - Vector3(5.2,0,0),0.08)
	if not _require(snow.settled == 0.0 and snow.shed_left > 0.0 and snow.snowfall_time == 0.0,
			"A light back-and-forth shake clears the snow and starts the animation"):
		return
	snow._process(0.12)
	if not _require(snow.draw_flakes.size() == snow.sky.size() and snow.shed_left > 0.0,
			"Snow keeps falling while the ledges shed"):
		return
	if not _require(await _capture(folder,"snow-shake.png"), "Could not capture snow sliding off the panels"):
		return
	for i in range(6):
		snow._process(0.12)
	if not _require(snow.shed_left == 0.0 and snow.snowfall_time > 0.0 and snow.settled == 0.0,
			"Shedding completes and the five-minute cycle starts again"):
		return
	game.effects_enabled = false
	snow._process(0.016)
	if not _require(not snow.visible, "Disabling effects hides the snow"):
		return
	game.effects_enabled = true
	var initial_frame: String = game.equipped_cosmetics.frame
	game.equipped_cosmetics.frame = "silver_crystal"
	game.tap_reference.update_header_portrait()
	var equipped_frame := portrait.get_child(0).get_child(1) as TextureRect
	if not _require(equipped_frame.texture == preload("res://assets/ui/cosmetic_frames/silver_crystal_generated_v2.png"),
			"Changing the equipped frame refreshes the HUD portrait: "+str(equipped_frame.texture.resource_path)+" "+str(game.tap_reference.header_frame_id)):
		return
	game.equipped_cosmetics.frame = initial_frame
	game.tap_reference.update_header_portrait()
	await process_frame
	var initial_coins: int = game.personal_wallet_balance
	game.personal_wallet_balance = 18_000_000_000
	game.tap_reference.update_compact_balance(true)
	for key in ["personal_summary","energy","income","top_rank"]:
		var value: Label = game.tap_reference.fields[key]
		var width := value.get_theme_font("font").get_string_size(value.text,HORIZONTAL_ALIGNMENT_LEFT,-1,value.get_theme_font_size("font_size")).x
		var tile := game.tap_reference.header_layer.get_node_or_null("HudMetric_"+key) as Panel
		if not _require(value.is_visible_in_tree() and tile != null and tile.get_global_rect().encloses(value.get_global_rect())
				and width <= value.size.x,"Compact HUD value fits without truncation: " + key):
			return
	if not _require(game.tap_reference.fields.personal_summary.text == "18B" and game.tap_reference.fields.personal_summary.accessibility_name == game.format_number(18_000_000_000),
			"The compact panel shows the exact extended coin balance"):
		return
	game.personal_wallet_balance = initial_coins
	game.tap_reference.update_compact_balance(true)
	var upper: Rect2 = game.tap_reference.fields.coins.get_global_rect()
	var medal: Rect2 = game.tap_btn.get_global_rect()
	var lower: Rect2 = game.tap_reference.fields.power.get_global_rect()
	var dock = game.tap_reference.bottom_section.get_node("HomeChat")
	var chat: Rect2 = dock.get_global_rect()
	var preview := dock.find_child("CompactChatMessages",true,false) as VBoxContainer
	var toggle := dock.find_child("CompactChatToggle",true,false) as Button
	var send := dock.find_child("CompactChatSend",true,false) as Button
	var expand := dock.find_child("CompactChatExpand",true,false) as Button
	var rules := dock.find_child("CompactChatRules",true,false) as Button
	var private_inbox := dock.find_child("CompactChatPrivate",true,false) as Button
	if not _require(preview != null and toggle != null and send != null and expand != null and rules != null and private_inbox != null
			and dock.get_node_or_null("ReflectionLayer/LiveReflection") != null,
			"The compact chat has a live glass surface, preview, send, rules, private and expand controls"):
		return
	dock.show_messages([
		{"author":"current","author_name":"Муса","body":"Почти готово."},
		{"author":"third","author_name":"Иса","body":"Как стройка?"},
		{"author":"second","author_name":"Али","body":"Всем привет!"},
		{"author":"first","author_name":"Амир","body":"Добрый вечер!\nКак дела?"},
		{"author":"old","author_name":"Старый","body":"Earlier"}])
	await process_frame
	var actual: Array[String] = []
	for row in preview.get_children():
		var author := row.get_node("ChatAuthor") as Label
		var message := row.get_node("ChatBody") as Label
		if row.is_visible_in_tree() and chat.encloses(message.get_global_rect()):
			actual.append(author.text + " " + message.text)
	if not _require(actual == ["Амир: Добрый вечер! Как дела?","Али: Всем привет!","Иса: Как стройка?","Муса: Почти готово."]
			and chat.encloses(send.get_global_rect()) and chat.end.y <= game.nav_shell.get_global_rect().position.y - 7.0,
			"The four newest messages fit in order without hiding the composer or navigation: %s" % [actual]):
		return
	if not _require(upper.end.y < medal.position.y and medal.position.y - upper.end.y < 42.0
			and medal.end.y < lower.position.y and lower.position.y - medal.end.y < 37.0
			and lower.end.y < chat.position.y,"Tapper elements stay grouped without overlapping the chat"):
		return

	game.tap_chest_account = str(game.online_client.user_id)
	game.tap_chest_data = {"confirmed_taps":736,"used_taps":0,"next_reward":250}
	game.tap_reference.update_balance_values()
	var chest_label: Label = game.tap_reference.fields.chest
	if not _require(chest_label.text == "736 / 1 000 тапов" and not game.tap_reference.fields.has("hourly"),
			"The chest shows verified progress instead of a duplicate income display"):
		return
	if not _require(await _capture(folder,"tapper-supercoins.png"),"Could not capture visible tapper"):
		return
	dock.input.text = "Черновик"
	toggle.pressed.emit()
	await process_frame
	await process_frame
	var collapsed: Rect2 = dock.get_global_rect()
	if not _require(game.home_chat_collapsed and not preview.is_visible_in_tree() and not send.is_visible_in_tree()
			and toggle.is_visible_in_tree() and collapsed.size.y < chat.size.y * 0.5 and is_equal_approx(collapsed.end.y,chat.end.y),
			"Collapsing keeps the header pinned and hides messages and composer"):
		return
	if not _require(await _capture(folder,"tapper-chat-collapsed.png"),"Could not capture collapsed chat"):
		return
	game.home_chat_collapsed = false
	game.load_gameplay_settings()
	if not _require(game.home_chat_collapsed,"Collapsed chat preference is saved locally"):
		return
	toggle.pressed.emit()
	await process_frame
	await process_frame
	if not _require(not game.home_chat_collapsed and preview.is_visible_in_tree() and send.is_visible_in_tree()
			and dock.input.text == "Черновик" and dock.get_global_rect().is_equal_approx(chat),
			"Reopening restores the four rows, draft and original bottom anchor"):
		return
	rules.pressed.emit()
	var rule_windows: Array = dock.get_children().filter(func(node): return node is AcceptDialog)
	var rules_window := (rule_windows.front() as AcceptDialog) if not rule_windows.is_empty() else null
	if not _require(rules_window != null and rules_window.visible and rules_window.title == "Правила чата" and rules_window.ok_button_text == "Понятно","Styled chat rules open from the dock"):
		return
	if not _require(rules_window.size.y <= 470 and rules_window.get_ok_button().get_global_rect().end.y < rules_window.size.y,
			"Chat rules stay compact and keep the confirmation button on screen"):
		return
	if not _require(await _capture(folder,"tapper-chat-rules.png"),"Could not capture the chat rules"):
		return
	rules_window.queue_free()
	await process_frame
	var chooser := dock.find_child("CompactChatRoomPicker",true,false) as MenuButton
	if not _require(chooser != null and chooser.get_popup().item_count == 2,"Chat header offers separate city and global rooms"):
		return
	var city_room: int = dock.public_room_id()
	dock.input.text = "Городской черновик"
	chooser.get_popup().id_pressed.emit(1)
	for i in range(3):
		await process_frame
	if not _require(game.home_chat_general and client.chat_read_room == -1 and dock.input.text.is_empty()
			and dock.latest_messages.size() == 1 and dock.latest_messages[0].author == "general-test",
			"Changing rooms loads only the global feed and never copies a city draft into it"):
		return
	if not _require(await _capture(folder,"tapper-chat-general.png"),"Could not capture global chat"):
		return
	dock.input.text = "QA global"
	send.pressed.emit()
	await process_frame
	if not _require(client.chat_sent == "QA global" and client.chat_sent_room == -1,"Global message is sent only to its own room"):
		return
	chooser.get_popup().id_pressed.emit(0)
	for i in range(3):
		await process_frame
	if not _require(not game.home_chat_general and client.chat_read_room == city_room and dock.latest_messages.is_empty()
			and dock.input.text == "Городской черновик","Returning to the city restores only its draft and discards global history"):
		return
	dock.input.text = "QA chat"
	send.pressed.emit()
	await process_frame
	if not _require(client.chat_sent == "QA chat" and client.chat_sent_room == city_room and dock.input.text.is_empty(),"Send uses the original public-chat route and clears the accepted draft"):
		return
	expand.pressed.emit()
	await process_frame
	var overlay_chat := game.home_chat_overlay.get_node_or_null("ExpandedHomeChat") as Control if is_instance_valid(game.home_chat_overlay) else null
	if not _require(overlay_chat != null and not overlay_chat.get("private_view_active")
			and overlay_chat.find_child("ExpandedGlobalChat",true,false) is Button
			and not overlay_chat.has_method("show_smiles") and not overlay_chat.has_method("open_report"),
			"The full chat also switches channels, without emoji picker or reporting actions"):
		return
	overlay_chat.call("close_expanded")
	await process_frame
	private_inbox.pressed.emit()
	await process_frame
	overlay_chat = game.home_chat_overlay.get_node_or_null("ExpandedHomeChat") as Control if is_instance_valid(game.home_chat_overlay) else null
	if not _require(overlay_chat != null and overlay_chat.get("private_view_active"),"Private inbox remains reachable"):
		return
	overlay_chat.call("close_expanded")
	await process_frame
	var hit: Vector2 = game.tap_btn.get_global_transform_with_canvas() * (game.tap_btn.size * 0.5)
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = hit
		click.global_position = hit
		click.pressed = down
		root.push_input(click,true)
	await create_timer(0.25).timeout
	if not _require(game.personal_wallet_balance == 5010 and game.tap_reference.fields.top_rank.text.ends_with("726") and game.tap_reference.fields.personal_summary.text == "5,01K","Confirmed click must update both visible currencies"):
		return
	if not _require(is_instance_valid(game.rank_dialog),"A new server rank must open the congratulations window"):
		return
	await create_timer(0.35).timeout
	if not _require(await _capture(folder,"new-rank.png"),"Could not capture visible rank window"):
		return
	if not _check_and_press(game.rank_dialog):
		return
	await create_timer(0.2).timeout
	if not _require(is_instance_valid(game.rank_dialog),"A new confirmed tap achievement must open its own congratulations window"):
		return
	await create_timer(0.35).timeout
	if not _require(game.rank_dialog.badge.texture.resource_path.ends_with("achievement_cup.svg"),
			"Achievement must use the dedicated vector artwork"):
		return
	if not _require(_check_font(game.rank_dialog.find_child("RewardContinue", true, false)),
			"Achievement and reward buttons use Russo One"):
		return
	if not _require(await _capture(folder,"new-achievement.png"),"Could not capture visible achievement window"):
		return
	if not _check_and_press(game.rank_dialog):
		return
	game.load_server_celebration_state(ACCOUNT)
	await create_timer(0.2).timeout
	if not _require(not is_instance_valid(game.rank_dialog) and game.personal_wallet_balance == 5010,"Dismissals must not reopen or mint a reward"):
		return
	game.open_tapper_ranks()
	await process_frame
	var goal := game.body.find_child("RankGoalAmount", true, false) as Label
	var next_rank := game.body.find_child("RankGoalTitle", true, false) as Label
	if not _require(goal != null and next_rank != null, "Rank page shows next title and goal"):
		return
	if not _require(goal.text.contains(game.format_number(19990)) and next_rank.text.contains("Строитель"),
			"5010 coins should be 19990 short of Builder"):
		return
	if not _require(root.get_visible_rect().encloses(goal.get_global_rect()),
			"The remaining coins are visible on the rank page"):
		return
	var path_scale: Control = game.body.find_child("RankPathScale", true, false)
	var current_rank := game.body.find_child("RankPathCurrent", true, false) as Label
	var rank_balance := game.body.find_child("RankPathBalance", true, false) as Label
	var target := game.body.find_child("RankPathLimit", true, false) as Label
	if not _require(path_scale != null and current_rank != null and rank_balance != null
			and target != null, "Rank infographic needs the route, live scale and balance metrics"):
		return
	if not _require(is_equal_approx(float(path_scale.get("fill_ratio")), 5010.0 / 25000.0)
			and current_rank.text == "Рабочий" and rank_balance.text == game.format_number(5010)
			and target.text == game.format_number(25000), "The scale and numbers use real wallet state"):
		return
	if not _require(game.body.find_children("RankStatusTag","Label",true,false).size() == 1,
			"The list must retain only the current-rank tag"):
		return
	for tag in game.body.find_children("RankStatusTag","Label",true,false):
		var font: Font = tag.get_theme_font("font")
		var text_size: Vector2 = font.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				tag.get_theme_font_size("font_size"))
		if not _require(tag.size.x >= text_size.x and tag.size.y < 38,
				"Rank tags must fit in one readable line"):
			return
	if not _require(_check_font(goal) and _check_font(next_rank)
			and path_scale.get("badge_font").get_font_name() == "Russo One",
			"Rank headings, balance, and the canvas scale use Russo One"):
		return
	if not _require(await _capture(folder,"rank-progress.png"),"Could not capture visible rank progress"):
		return
	game.personal_wallet_balance = 5230
	game.update_rank_detail_progress()
	if not _require(goal.text.contains(game.format_number(19770)), "The visible goal updates with the balance"):
		return
	if not _require(is_equal_approx(float(path_scale.get("fill_ratio")), 5230.0 / 25000.0)
			and rank_balance.text == game.format_number(5230), "Scale and wallet figures must update together"):
		return
	game.personal_wallet_balance_fresh = false
	game.update_rank_detail_progress()
	await process_frame
	if not _require(is_instance_valid(rank_balance) and rank_balance.text == String.chr(8212),
			"Unverified balance never shows a fabricated coin count"):
		return
	game.personal_wallet_balance_fresh = true
	game.server_celebration_rank = 10
	game.personal_wallet_balance = 1000000012
	game.update_rank_detail_progress()
	await process_frame
	var high_goal := game.body.find_child("RankGoalTitle",true,false) as Label
	var high_balance := game.body.find_child("RankPathBalance",true,false) as Label
	if not _require(high_goal != null and high_goal.text == "Легенда республики"
			and high_balance != null and high_balance.text == game.format_number(1000000012)
			and root.get_visible_rect().encloses(high_goal.get_global_rect()),
			"A billion-coin balance fits with a long goal title"):
		return
	if not _require(await _capture(folder,"rank-progress-long.png"), "Could not capture long rank names"):
		return
	game.personal_wallet_balance = 0
	game.update_rank_detail_progress()
	await process_frame
	var zero_scale: Control = game.body.find_child("RankPathScale",true,false)
	if not _require(zero_scale != null and is_zero_approx(float(zero_scale.get("fill_ratio"))),
			"Zero balance starts the path at zero"):
		return
	game.personal_wallet_balance = 18000000000
	game.update_rank_detail_progress()
	await process_frame
	if not _require(game.body.find_child("RankGoalComplete",true,false) != null,
			"The final rank does not show another coin goal"):
		return
	game.personal_wallet_balance = 5010
	game.update_rank_detail_progress()
	await process_frame
	var back := game.body.find_child("RankPageBack",true,false) as Button
	if not _require(back != null and root.get_visible_rect().encloses(back.get_global_rect()),
			"Rank page has an accessible Back button"):
		return
	var back_position := back.get_global_rect().get_center()
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = back_position
		click.global_position = back_position
		click.pressed = down
		root.push_input(click,true)
	await process_frame
	if not _require(is_instance_valid(game.tap_reference) and not game.rank_page_open,
			"The Back button returns to the tapper without reopening the rank page"):
		return
	snow.snowfall_time = 300.0
	snow._process(0.04)
	snow.scan_time = 0.0
	game.show_screen(7)
	await process_frame
	if not _require(game.shared_hud.fields.top_rank.is_visible_in_tree() and root.get_visible_rect().encloses(game.shared_hud.fields.top_rank.get_global_rect()) and game.shared_hud.fields.top_rank.text.ends_with("726"),"The upgrades window must keep the supercoin card visible"):
		return
	var upgrade_panel := game.body.find_child("UpgradeCard",true,false) as PanelContainer
	if not _require(upgrade_panel != null and upgrade_panel.has_node("SnowLedge") and upgrade_panel.get_node("SnowLedge").level > 0.99, "Settled snow is visible on the first frame of new upgrade cards"):
		return
	if not _require(await _capture(folder,"upgrades-supercoins.png"),"Could not capture upgrades"):
		return
	var shared_profile := game.shared_hud.find_child("CompactProfileAction",true,false) as Button
	var portrait_position := shared_profile.get_global_rect().get_center()
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = portrait_position
		click.global_position = portrait_position
		click.pressed = down
		root.push_input(click,true)
	await process_frame
	await process_frame
	if not _require(game.current == 8 and game.profile_return_tab == 7,
			"Tapping the framed avatar opens the profile from Upgrades"):
		return
	game.handle_close_button()
	await process_frame
	if not _require(game.current == 3,"Closing profile follows the existing Back route to the tapper"):
		return
	game.open_native_coin_hunter()
	await create_timer(0.25).timeout
	if not _require(is_instance_valid(game.coin_hunter_overlay)
			and _check_mini_font(game.coin_hunter_overlay), "Coin Hunter canvas uses Russo One"):
		return
	if not _require(await _capture(folder,"russo-coin-hunter.png"), "Could not capture Coin Hunter"):
		return
	game.close_native_coin_hunter()
	await process_frame
	game.launch_tower_guard()
	await create_timer(0.25).timeout
	if not _require(is_instance_valid(game.tower_guard_overlay)
			and _check_mini_font(game.tower_guard_overlay), "Tower Guard canvas uses Russo One"):
		return
	if not _require(await _capture(folder,"russo-tower-guard.png"), "Could not capture Tower Guard"):
		return
	game.show_screen(2)
	game.show_screen(3)
	await process_frame
	var backdrop: Texture2D = game.tap_reference.background_image.texture
	if not _require(backdrop == preload("res://assets/tapper_backgrounds/graphite_city_v1.webp")
			and game.tap_reference.background_image.material is ShaderMaterial,
			"Graphite uses the blurred city panorama"):
		return
	game.personal_coin_cosmetics_fresh = true
	game.personal_coin_cosmetics_account_id = ACCOUNT
	game.personal_coin_cosmetics_owned["night_grozny"] = true
	game.personal_coin_cosmetics_equipped["world"] = "dawn_argun"
	game.show_screen(2)
	game.show_screen(3)
	await process_frame
	if not _require(game.tap_reference.background_image.texture == preload("res://assets/tapper_backgrounds/graphite_city_v1.webp")
			and game.tap_reference.background_image.material is ShaderMaterial
			and game.city_art.texture == game.tap_reference.background_image.texture
			and not game.tap_reference.background_image.material.get_shader_parameter("lift_shadows"),
			"A legacy equipped cosmetic cannot replace the theme panorama"):
		return
	game.home_chat_general = true
	game.online_page("chat")
	await process_frame
	var chat_panel = game.body.get_child(0)
	var open_rules := chat_panel.find_child("OnlineChatRules",true,false) as Button
	if not _require(open_rules != null and is_instance_valid(chat_panel.input),"Top chat loads"):
		return
	chat_panel.input.text = "draft"
	open_rules.pressed.emit()
	await process_frame
	chat_panel.timer.timeout.emit()
	await process_frame
	if not _require(is_instance_valid(game.chat_rules_layer) and game.chat_rules_layer.is_inside_tree(),"Rules survive chat refresh"):
		return
	game.handle_back_action()
	await process_frame
	if not _require(not is_instance_valid(game.chat_rules_layer) and is_instance_valid(chat_panel) and game.home_chat_general and chat_panel.input.text == "draft","Back closes only rules and preserves the room and draft"):
		return
	open_rules.pressed.emit()
	await process_frame
	var done := chat_panel.find_child("ChatRulesDone",true,false) as Button
	if not _require(is_instance_valid(done),"Rules reopen"):
		return
	done.pressed.emit()
	await process_frame
	chat_panel.timer.timeout.emit()
	if not _require(not is_instance_valid(game.chat_rules_layer) and chat_panel.input.text == "draft","Confirmation returns to the same chat"):
		return
	print("PASS top chat rules, refresh, Back, confirmation and draft")
	print("PASS shared Russo One on login, tapper, rank, achievements and both mini-game canvases")
	print("PASS Windows UI: rank path baseline, live progress, zero and max, long titles, reward dialogs and Back")
	quit(0)
