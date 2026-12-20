extends SceneTree

const GiftPage = preload("res://ui/supercoin_gift.gd")
const ACTOR := "00000000-0000-4000-8000-000000000001"
var failed := false

class FakePush extends RefCounted:
	var requested := false
	var release_enabled := false
	func releasePushEnabled() -> bool:
		return release_enabled
	func setReleasePushEnabled(value: bool) -> bool:
		release_enabled = value
		return true
	func syncReleasePush() -> void:
		pass
	var allowed := false
	var binding := ""
	const BINDING := "00000000-0000-4000-8000-000000000033"
	func giftPushConfigured() -> bool:
		return true
	func giftPushBinding(_actor: String) -> String:
		return binding
	func giftNotificationsEnabled() -> bool:
		return allowed
	func enableGiftPush(_actor: String) -> bool:
		binding = BINDING
		return true
	func requestGiftNotificationPermission() -> void:
		requested = true
	func giftPushToken(_binding: String) -> String:
		return "fixture." + "t".repeat(42)
	func clearGiftPushBinding() -> bool:
		binding = ""
		return true

class FakeOnline extends Node:
	var user_id := "00000000-0000-4000-8000-000000000001"
	var payloads: Array[Dictionary] = []
	var task_claimed := false
	var wallet_offline := false
	var wallet_reads := 0
	var bulletin_enabled := false
	var push_updates: Array[Dictionary] = []
	var bulletin_read := false
	var bulletin_claims := 0
	var notice_unread := true
	var notices_cleared := false
	var clear_fails := true
	var noticed_ids: Array = []
	var refresh_token := ""
	func has_google_callback() -> bool:
		return false
	func call_rpc(name_rpc: String, data: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		await get_tree().process_frame
		if name_rpc == "game_personal_periodic_tap_tasks_status_v1":
			return {"ok":true,"data":{"enabled":true,"balance":8000 if task_claimed else 5000,
				"day_start":"2099-12-19","day_ends_at":"2099-12-20T00:00:00+00:00",
				"week_start":"2099-12-14","week_ends_at":"2099-12-21T00:00:00+00:00",
				"confirmed_taps_today":0,"confirmed_taps_week":0,"boosts_today":0,
				"daily_login_claimed":true,"daily_taps_claimed":false,"daily_boost_claimed":false,
				"weekly_taps_claimed":false,"attained_rank_index":0,"current_rank_index":0,
				"reward_multiplier":1,"reward_source":"highest_server_attained_rank",
				"daily_login_reward":500,"daily_taps_reward":3000,"daily_boost_reward":750,"weekly_taps_reward":12000,
				"gift_supercoins_progress":1000,"gift_supercoins_reward":3000,"gift_supercoins_claimed":task_claimed}}
		if name_rpc == "game_personal_claim_periodic_tap_task_v1" and data.p_task_id == "gift_supercoins_1000":
			task_claimed = true
			return {"ok":true,"data":{"enabled":true,"claimed":true,"task_id":"gift_supercoins_1000","balance":8000,"reward_coins":3000}}
		if name_rpc == "game_super_gift_inbox_clear_v1":
			if clear_fails:
				return {"ok":false}
			notices_cleared = true
			return {"ok":true,"data":{"entries":[],"has_unread":false}}
		if name_rpc == "game_super_gift_inbox_v1":
			if notices_cleared:
				return {"ok":true,"data":{"entries":[],"has_unread":false}}
			if data.get("p_read_ids",[]) == [77]:
				noticed_ids = data.p_read_ids
				notice_unread = false
			return {"ok":true,"data":{"has_unread":notice_unread,"entries":[{"id":"77","unread":notice_unread,"amount":125,"sender_nickname":"Горец"}]}}
		if name_rpc == "game_player_bulletins_v1":
			if data.get("p_read_ids",[]) == [88]:
				bulletin_read = true
			return {"ok":true,"data":{"rows":[{"id":88,"kind":"event","title":"Тестовый сезон","body":"Событие по расписанию","read":bulletin_read,"reward_coins":70,"claimed":bulletin_claims>0}] if bulletin_enabled else []}}
		if name_rpc == "game_player_owner_event_claim_v1":
			if int(data.get("p_event",0))!=88:
				return {"ok":false}
			bulletin_claims += 1
			bulletin_read = true
			return {"ok":true,"data":{"ok":true,"balance":"8070","applied":true}}
		if name_rpc == "game_transfer_push_bind_v1":
			push_updates.append(data.duplicate())
			return {"ok":true,"data":true}
		if name_rpc == "game_super_gift_verify_v1":
			wallet_reads += 1
			if wallet_offline:
				return {"ok":false}
			if data.get("p_nickname") == "МойНик":
				return {"ok":true,"data":{"ok":true,"remaining":1000,"super_balance":"1250",
					"ticket":null,"recipient":{"nickname":"МойНик","is_self":true,"level":12}}}
			var reply := {"ok":true,"super_balance":"1250","remaining":1000}
			if data.has("p_nickname"):
				reply.merge({"ticket":"check-ticket","recipient":{"nickname":data.p_nickname,"avatar_id":"m_18_21_1","city":"Грозный","rank_index":10,"level":12}})
			return {"ok":true,"data":reply}
		if name_rpc != "game_super_gift_send_v1":
			return {"ok":false}
		payloads.append(data.duplicate())
		if payloads.size() == 1:
			return {"ok":false}
		return {"ok":true,"data":{"ok":true,"replayed":true,"amount":int(data.p_amount),"super_balance":"1150","remaining":900}}

class FakeGame extends "res://main.gd":
	var fixture := FakeOnline.new()
	var android_push: FakePush
	func gift_notification_bridge() -> Object:
		return android_push
	func make_online_client() -> Node:
		return fixture

func _initialize() -> void:
	call_deferred("run")

func require(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)

func run() -> void:
	var isolated := "Voz-Gift-QA-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",isolated)
	if not OS.get_user_data_dir().ends_with(isolated):
		push_error("Gift tests must use an isolated profile")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	root.size = Vector2i(430,932)
	var game := FakeGame.new()
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	if is_instance_valid(game.login_timer):
		game.login_timer.stop()
	game.game_unlocked = true
	game.city = "Грозный"
	game.personal_wallet_status = "server"
	game.personal_wallet_account_id = ACTOR
	game.read_confirmed_super_balance("1200",ACTOR)
	game.fixture.wallet_offline = true
	game.open_profile(0)
	var button := game.body.find_child("ProfileGiftCoins",true,false) as Button
	require(is_instance_valid(button),"gift button on live profile")
	if button == null:
		quit(1)
		return
	button.pressed.emit()
	await process_frame
	var page := game.body.get_node_or_null("SupercoinGift") as GiftPage
	require(is_instance_valid(page),"gift button opens actual page")
	if page == null:
		quit(1)
		return
	await process_frame
	await process_frame
	require(page.balance == 1200 and page.quota_text.text.contains("связ"),"first connection failure keeps the cached balance and labels the empty status strip")
	page.nickname.text = "Гость"
	page.nickname.text_changed.emit(page.nickname.text)
	require(page.send_button.disabled and page.verify_button.disabled,"even a filled nickname cannot verify a new transfer while offline")
	var reads_before := game.fixture.wallet_reads
	game.fixture.wallet_offline = false
	await create_timer(4.0).timeout
	require(game.fixture.wallet_reads == reads_before+1 and page.balance == 1250,"game retries the read automatically without reopening the panel")
	require(game.fixture.payloads.is_empty(),"automatic recovery must not submit transfers")
	require(page.balance == 1250,"server balance")
	require(page.send_button.disabled,"no unverified send")
	require(page.send_button.text == "Перевести" and page.verify_button.text == "Проверить" and page.action_hint.visible,"disabled actions remain labelled and offer a next step")
	if not OS.get_environment("GIFT_QA_SCREENSHOT").is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var folder := OS.get_environment("GIFT_QA_SCREENSHOT").get_base_dir()
		require(root.get_texture().get_image().save_png(folder.path_join("gift-initial.png")) == OK,"initial panel screenshot")
	require(not page.minimum_hint.visible,"minimum hidden before editing")
	page.amount_text.text = "99"
	page.amount_text.text_changed.emit("99")
	require(page.minimum_hint.visible and page.send_button.disabled,"below-minimum warning and block")
	page.amount_text.text = "100"
	page.amount_text.text_changed.emit("100")
	require(not page.minimum_hint.visible,"minimum hint clears at 100")
	game.equipped_cosmetics.frame = "tower_keeper"
	page.nickname.text = "МойНик"
	await page.verify_recipient()
	require(page.player_name.text == "МойНик" and page.player_found.text == "Это вы","own account renders")
	require(page.send_button.disabled and page.ticket.is_empty(),"own account cannot receive a self-gift")
	var equipped_portrait := game.cosmetic_portrait(156)
	require(page.portrait.get_child(1).texture == equipped_portrait.get_child(1).texture,"Searching yourself uses the actual equipped frame")
	equipped_portrait.free()
	page.nickname.text = "Горец"
	page.nickname.text_changed.emit("Горец")
	await page.verify_recipient()
	require(page.player_level.text == "Уровень 12","level badge")
	var rank := page.panel.get_node_or_null("GiftPlayerRank") as Label
	require(rank != null and rank.position.y >= page.player_details.position.y+page.player_details.size.y and rank.text.contains("Легенда республики"),"long rank gets a separate line below city")
	require(is_instance_valid(page.portrait),"framed avatar")
	require(not page.send_button.disabled,"verified send")
	page.nickname.text_changed.emit("Другой")
	require(page.ticket.is_empty() and page.send_button.disabled,"edited nick must invalidate")
	page.nickname.text = "Горец"
	await page.verify_recipient()
	page.change_amount(1)
	require(page.amount_text.text == "101","stepper plus")
	page.change_amount(-1)
	require(page.amount_text.text == "100","stepper minus")
	require(page.area.color.a == 1.0,"transfer backdrop hides the underlying navigation")
	page.apply_status({"daily_limit":100000,"minimum":100,"remaining":100000})
	page.amount_text.text = "100000"
	page.render_buttons()
	require(page.amount_text.max_length >= 6 and page.amount_text.text == "100000" and page.quota_text.text.contains("100 000"),"new quota and the largest amount stay visible")
	page.apply_status({"daily_limit":1000,"remaining":1000})
	page.amount_text.text = "100"
	page.render_buttons()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var screenshot := OS.get_environment("GIFT_QA_SCREENSHOT")
		if not screenshot.is_empty():
			require(root.get_texture().get_image().save_png(screenshot) == OK,"screenshot save")
			game.change_game_appearance(1)
			page.render_buttons()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(screenshot.get_base_dir().path_join("gift-light.png"))
			game.change_game_appearance(2)
			page.render_buttons()
	await page.send_gift()
	require(not page.pending.is_empty() and not page.nickname.editable and page.send_button.text.contains("Проверить"),"freeze uncertain transfer and show status check")
	game.open_profile(0)
	await process_frame
	(game.body.find_child("ProfileGiftCoins",true,false) as Button).pressed.emit()
	await process_frame
	page = game.body.get_node_or_null("SupercoinGift") as GiftPage
	require(is_instance_valid(page) and not page.pending.is_empty() and page.send_button.text.contains("Проверить"),"reopening restores the pending transfer")
	if not is_instance_valid(page):
		quit(1)
		return
	await page.send_gift()
	require(page.pending.is_empty() and page.wallet_current and page.remaining == 900,"successful retry clears pending")
	require(game.online_client.payloads.size() == 2 and game.online_client.payloads[0] == game.online_client.payloads[1],"retries keep the exact payload")
	require(game.server_super_balance == 1150,"confirmed server supercoin amount")
	require(page.send_button.disabled and page.send_button.text == "Перевести","successful transfer requires recipient verification before another send")
	game.server_manager_income_active = true
	game.open_quests(2)
	for frame in range(8):
		await process_frame
	var task_seen := false
	for node in game.body.find_children("*","Label",true,false):
		if node.text == "Подари другу 1 000 супермонет":
			task_seen = true
	require(task_seen and game.task_category_has_reward(2),"special task: visible=%s, badge=%s, period=%s, state=%s, wallet=%s, screen=%s, wizard=%s, unlocked=%s, city=%s, labels=%s" % [task_seen,game.task_category_has_reward(2),game.personal_server_periodic_tasks_fresh,game.personal_super_gift_task,game.personal_wallet_status,game.current,game.wizard_active,game.game_unlocked,game.city,game.body.find_children("*","Label",true,false).map(func(l): return l.text)])
	await game.claim_personal_periodic_tap_task("gift_supercoins_1000")
	require(game.fixture.task_claimed and game.personal_wallet_balance == 8000,"claim credits ordinary wallet")
	require(game.personal_super_gift_task.claimed and not game.task_category_has_reward(2),"claimed badge clears")
	game.show_screen(3)
	var power_text: Label = game.tap_reference.fields.power
	var overlap := false
	for control in game.tap_reference.income_section.find_children("*","Button",true,false):
		overlap = overlap or control.get_global_rect().intersects(power_text.get_global_rect())
	require(not overlap and power_text.mouse_filter == Control.MOUSE_FILTER_IGNORE,"tap power text must not overlap a hidden button")
	var strip := game.tap_reference.income_section.get_node_or_null("TapRewardStrip") as Panel
	var chest_text: Label = game.tap_reference.fields.chest
	require(strip != null and strip.get_global_rect().encloses(power_text.get_global_rect()) and strip.get_global_rect().encloses(chest_text.get_global_rect()) and strip.mouse_filter == Control.MOUSE_FILTER_IGNORE,"The shared glass reward strip contains both values without swallowing taps")
	await game.refresh_transfer_notices()
	var bell_dot := game.tap_reference.header_layer.find_child("TransferNoticeDot",true,false) as Panel
	require(game.transfer_notice_unread and bell_dot.visible,"A committed gift lights the notification dot")
	game.notifications_page()
	for frame in range(5):
		await process_frame
	require(game.fixture.noticed_ids == [77] and not game.transfer_notice_unread,"Opening the inbox acknowledges only the rendered notice")
	var found_transfer := false
	var has_old_blocks := false
	for node in game.body.find_children("*","Label",true,false):
		found_transfer = found_transfer or (node.text.contains("Горец") and node.text.contains("125"))
		has_old_blocks = has_old_blocks or node.text in ["Город","Ежедневная награда","Главные события","Полученные переводы"]
	require(found_transfer and not has_old_blocks,"The inbox shows the transfer instead of legacy tiles")
	var clear_button := game.body.find_child("ClearNotifications",true,false) as Button
	require(clear_button != null and not clear_button.disabled,"clear button is available when notices are present")
	if clear_button != null:
		clear_button.pressed.emit()
		await process_frame
		await process_frame
		require(game.transfer_notice_entries.size() == 1,"failed clear keeps the notice")
		game.fixture.clear_fails = false
		clear_button.pressed.emit()
		for frame in range(5):
			await process_frame
		await game.refresh_transfer_notices()
		require(game.fixture.notices_cleared and game.transfer_notice_entries.is_empty() and not game.transfer_notice_unread,"cleared notices do not return on refresh")
		var empty_label := game.body.find_child("TransferNotices",true,false).get_child(0) as Label
		require(empty_label.text == "Нет новых уведомлений" and clear_button.disabled,"generic empty state after clearing")
	game.fixture.bulletin_enabled = true
	await game.refresh_owner_bulletins()
	var claim_visible := false
	for node in game.body.find_children("*","Button",true,false):
		claim_visible = claim_visible or node.text.begins_with("Получить · 70")
	require(claim_visible and game.owner_bulletin_unread,"Scheduled event appears in the notification inbox")
	await game._claim_owner_event(88)
	require(game.fixture.bulletin_claims == 1 and game.personal_wallet_balance == 8070 and not game.owner_bulletin_unread,"Event claim uses the confirmed wallet and clears the badge")
	game.android_push = FakePush.new()
	game.notifications_page()
	await process_frame
	var release_toggle := game.body.find_child("ReleasePushToggle",true,false) as Button
	require(is_instance_valid(release_toggle),"Independent release push toggle is visible")
	if is_instance_valid(release_toggle):
		release_toggle.pressed.emit()
		await process_frame
		require(game.android_push.release_enabled and game.android_push.requested and game.android_push.binding.is_empty(),"Release toggle opts in independently and requests Android permission")
		release_toggle.pressed.emit()
		await process_frame
		require(not game.android_push.release_enabled,"Release push can be disabled")
		game.android_push.requested = false
	await game.sync_transfer_push()
	require(game.fixture.push_updates.is_empty(),"No push registration before choosing it")
	await game.toggle_transfer_push()
	await game.sync_transfer_push()
	require(game.android_push.requested and game.fixture.push_updates.is_empty(),"Android permission is required before token registration")
	game.android_push.allowed = true
	await game.sync_transfer_push()
	await game.sync_transfer_push()
	require(game.fixture.push_updates.size() == 1 and game.fixture.push_updates[0].has("p_token"),"Register the chosen binding only once")
	await game.toggle_transfer_push()
	require(game.android_push.binding.is_empty() and game.fixture.push_updates.back() == {"p_binding":FakePush.BINDING},"Opt-out clears the local binding and revokes the queued route")
	print("SUPERCOIN_GIFT_UI AND OWNER_BULLETINS ", "FAILED" if failed else "PASS")
	quit(1 if failed else 0)
