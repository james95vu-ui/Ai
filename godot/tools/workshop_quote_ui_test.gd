extends SceneTree
const ID := "00000000-0000-4000-8000-000000000081"
class Client extends Node:
	var user_id := ID
	var refresh_token := ""
	var last_action: Dictionary
	signal finish_status
	signal finish_action
	signal request_activity_changed(active: int)
	var hold_action := false
	var lose_action_reply := false
	var processed: Dictionary = {}
	var collect_requests := 0
	var fail_status := false
	var hold_status := false
	var remaining := [43200,43200,65000,17200]
	var claimable := [10,100,80,100]
	func has_google_callback() -> bool:
		return false
	func call_rpc(method: String, payload: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		if method == "game_personal_workshop_resolve_v1":
			return {"ok":true,"data":"confirmed" if processed.has(payload.get("p_request")) else "cancelled"}
		if method != "game_personal_workshops_v3" or (fail_status and payload.is_empty()):
			return {"ok":false}
		if payload.is_empty() and hold_status:
			request_activity_changed.emit(1)
			await finish_status
			request_activity_changed.emit(0)
		if not payload.is_empty() and hold_action:
			request_activity_changed.emit(1)
			await finish_action
			request_activity_changed.emit(0)
		if payload.get("p_action") == "collect":
			collect_requests += 1
			var slot := int(payload.p_slot)-1
			remaining[slot] = 86400
			claimable[slot] = 0
		var cycles: Array[Dictionary] = []
		for i in range(remaining.size()):
			cycles.append({"slot":i+1,"remaining_seconds":remaining[i],"claimable":claimable[i]})
		var data := {"enabled":true,"levels":[1,2,3,5],"upgrade_prices":[7500,60000,202500,0],"price_multiplier":3,"balance":"1240000","super_balance":"1000","confirmed_taps":1800,"daily_numerator":63800,"daily_denominator":60,"claimable":int(claimable.reduce(func(a,b): return a+b,0)),"cycles":cycles,"legacy_due":73,"next_price":480000}
		if not payload.is_empty():
			last_action = payload.duplicate()
			data.request = payload.p_request
			processed[payload.p_request] = true
			if lose_action_reply:
				return {"ok":false}
		return {"ok":true,"data":data}

class Game extends "res://main.gd":
	var fixture := Client.new()
	var page_flip_calls := 0
	func play_page_flip() -> void:
		page_flip_calls += 1
		super.play_page_flip()
	func make_online_client() -> Node:
		return fixture

func _initialize() -> void:
	run.call_deferred()

func drag_upgrade_page(game: Game, delta: Vector2) -> void:
	game.scroll_view.size.y = 760
	var origin: Vector2 = game.scroll_view.get_global_rect().position + Vector2(150,45)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = origin
	down.pressed = true
	game.handle_upgrade_slide(down)
	var drag := InputEventMouseMotion.new()
	drag.position = origin + delta
	drag.relative = delta
	game.handle_upgrade_slide(drag)
	down.position = drag.position
	down.pressed = false
	game.handle_upgrade_slide(down)

func run() -> void:
	var profile := "Voz-Workshop-Quote-"+str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	if not OS.get_user_data_dir().ends_with(profile):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	root.size = Vector2i(430,932)
	var game := Game.new()
	root.add_child(game)
	await process_frame
	game.login_timer.stop()
	game.sound_on = false
	game.page_flip_audio.stop()
	game.play_page_flip()
	if game.page_flip_audio.playing:
		push_error("Page flip must respect the disabled sound setting")
		quit(1)
		return
	game.sound_on = true
	game.effects_volume = 0
	game.update_effects_volume()
	game.play_page_flip()
	if game.page_flip_audio.playing:
		push_error("Page flip must respect zero effects volume")
		quit(1)
		return
	game.effects_volume = 100
	game.update_effects_volume()
	game.play_page_flip()
	if not game.page_flip_audio.playing or absf(game.page_flip_audio.stream.get_length()-0.16) > 0.005:
		push_error("Page flip must play one short sound when enabled")
		quit(1)
		return
	game.page_flip_audio.stop()
	var modal := Control.new()
	game.add_child(modal)
	game.register_window_sound(modal)
	if game.page_flip_audio.stream != game.window_open_stream or not game.page_flip_audio.playing:
		push_error("Opening a game overlay must play its own sound")
		quit(1)
		return
	modal.queue_free()
	await process_frame
	await process_frame
	if game.page_flip_audio.stream != game.window_close_stream or not game.page_flip_audio.playing:
		push_error("Closing the overlay must play a distinct sound")
		quit(1)
		return
	game.sound_on = false
	game.play_tap_sound()
	if game.tap_audio.playing:
		push_error("Muted medallion taps must not play audio")
		quit(1)
		return
	game.sound_on = true
	game.play_tap_sound()
	if not game.tap_audio.playing or game.tap_audio.stream == game.window_close_stream:
		push_error("Medallion taps need their own audio effect")
		quit(1)
		return
	game.tap_audio.stop()
	game.page_flip_audio.stop()
	game.set_navigation_visible(true)
	await create_timer(0.35).timeout
	var first_tab := game.nav.get_child(0) as Button
	var lens := first_tab.get_node_or_null("NavSelection") as Panel
	if lens == null or not lens.visible or lens.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		push_error("Bottom navigation needs one shared, noninteractive gold frame")
		quit(1)
		return
	var start := lens.position.x
	game.page_flip_calls = 0
	game.game_unlocked = true
	game.server_manager_income_active = true
	game.personal_wallet_account_id = ID
	game.personal_wallet_status = "server"
	game.personal_wallet_balance_fresh = true
	game.city = "Грозный"
	game.show_screen(7)
	if game.page_flip_audio.stream != game.page_flip_stream or not game.page_flip_audio.playing:
		push_error("Bottom navigation must play the page flip")
		quit(1)
		return
	game.page_flip_audio.stop()
	game.show_screen(7)
	if game.page_flip_audio.playing:
		push_error("Refreshing the active section must stay quiet")
		quit(1)
		return
	var native_dialog := AcceptDialog.new()
	game.add_child(native_dialog)
	native_dialog.popup_centered(Vector2i(250,160))
	if game.page_flip_audio.stream != game.window_open_stream or not game.page_flip_audio.playing:
		push_error("Native dialogs must play the shared opening sound")
		quit(1)
		return
	native_dialog.hide()
	if game.page_flip_audio.stream != game.window_close_stream or not game.page_flip_audio.playing:
		push_error("Hiding a native dialog must play the shared closing sound")
		quit(1)
		return
	native_dialog.queue_free()
	game.page_flip_audio.stop()
	var standalone_button := Button.new()
	game.add_child(standalone_button)
	standalone_button.pressed.emit()
	await process_frame
	await process_frame
	if not game.click_audio.playing or game.click_audio.stream != game.tap_audio.stream:
		push_error("Plain buttons anywhere in the game must use the shared tap sound")
		quit(1)
		return
	standalone_button.queue_free()
	game.click_audio.stop()
	var transition_button := Button.new()
	transition_button.pressed.connect(game.play_page_flip,CONNECT_DEFERRED)
	game.add_child(transition_button)
	var cue_count: int = game.interface_transition_serial
	transition_button.pressed.emit()
	await process_frame
	await process_frame
	if game.click_audio.playing or game.interface_transition_serial != cue_count+1:
		push_error("A window or tab transition must not also play the generic button click")
		quit(1)
		return
	transition_button.queue_free()
	await create_timer(0.08).timeout
	var upgrades := game.nav.get_child(1) as Button
	var goal := upgrades.get_global_rect().get_center().x
	if lens.position.x <= start or lens.get_global_rect().get_center().x >= goal:
		push_error("The same frame must visibly travel between neighboring tabs")
		quit(1)
		return
	game.open_bottom_shop()
	game.show_screen(7)
	await create_timer(0.37).timeout
	if not is_equal_approx(lens.get_global_rect().get_center().x,goal) or not lens.scale.is_equal_approx(Vector2.ONE):
		push_error("Rapid navigation must settle on the last tab at normal size")
		quit(1)
		return
	game.effects_enabled = false
	game.show_screen(3)
	if not is_equal_approx(lens.get_global_rect().get_center().x,first_tab.get_global_rect().get_center().x):
		push_error("Animations off must move the gold frame instantly")
		quit(1)
		return
	game.show_screen(7)
	game.effects_enabled = true
	game.page_flip_calls = 0
	var tab: Button
	for control in game.upgrade_fixed_header.find_children("*","Button",true,false):
		if control.text == "Мастерские":
			tab = control
	if tab == null:
		push_error("Missing workshops tab")
		quit(1)
		return
	tab.pressed.emit()
	await create_timer(0.38).timeout
	await process_frame
	await process_frame
	for row in game.body.find_children("*","Label",true,false):
		if row.text == "Возрождение ЧР":
			push_error("Workshop content repeats the game title")
			quit(1)
			return
		if row.text.contains("1 240 000") or row.text.contains("Личные монеты:"):
			push_error("Workshop content repeats the balance already visible in the HUD")
			quit(1)
			return
	if game.page_flip_calls != 1:
		push_error("Opening a different upgrade tab must play the page flip once")
		quit(1)
		return
	var panel := game.body.find_child("WorkshopPanel",true,false) as VBoxContainer
	var row := panel.find_child("WorkshopCard2",true,false) as Control
	var max_row := panel.find_child("WorkshopCard4",true,false) as Control
	if row == null or max_row == null or panel.find_child("WorkshopCollect",true,false) != null:
		push_error("Missing compact workshop list")
		quit(1)
		return
	var upgrade := row.find_child("WorkshopUpgrade",true,false) as Button
	var collect := row.find_child("WorkshopRowCollect",true,false) as Button
	if upgrade == null or collect == null or not upgrade.is_visible_in_tree() or not collect.is_visible_in_tree():
		push_error("The first page must show workshop actions without a popup")
		quit(1)
		return
	var meter := row.find_child("WorkshopCycleMeter",true,false) as ProgressBar
	var steps := row.find_child("WorkshopLevelSteps",true,false) as HBoxContainer
	var active := panel.find_child("WorkshopActiveCount",true,false) as Label
	var paused := panel.find_child("WorkshopPausedCount",true,false) as Label
	var delta := row.find_child("WorkshopIncomeGain",true,false) as Label
	if meter == null or meter.value != 43200 or steps == null or steps.get_child_count() != 5 or active == null or active.text != "4" or paused.text != "0" or delta.text != "+96,67":
		push_error("Missing or incorrect workshop infographics")
		quit(1)
		return
	var grade := row.find_child("WorkshopLevel",true,false) as Label
	var amount := row.find_child("WorkshopIncome",true,false) as Label
	var claim := panel.find_child("WorkshopClaimable",true,false) as Label
	var daily_caption := panel.find_child("WorkshopDailyCaption",true,false) as Label
	var claim_icon := claim.get_parent().get_child(0) as TextureRect
	if daily_caption == null or daily_caption.get_line_count() != 1 or not claim_icon.texture is AtlasTexture:
		push_error("The summary must fit and use the purple supercoin medallion")
		quit(1)
		return
	if (grade.get_line_count() != 1 or grade.text != "Ур. 2 / 5" or amount.text != "193,33" or claim.text != "290"
			or row.get_global_rect().end.x > root.size.x + 1 or collect.size.x < 100 or upgrade.size.x < 100):
		push_error("Incorrect workshop amounts, level or button width: %s %s %s %d / %d; actions %d + %d" % [grade.text,amount.text,claim.text,row.get_global_rect().end.x,root.size.x,collect.size.x,upgrade.size.x])
		quit(1)
		return
	if max_row.find_child("WorkshopUpgrade",true,false) != null or max_row.find_child("WorkshopNextIncome",true,false).text != "Ур. 5/5" or max_row.find_child("WorkshopIncomeGain",true,false).text != "483,33":
		push_error("A max-level workshop shows an upgrade")
		quit(1)
		return
	if (not game.fixture.last_action.is_empty() or upgrade.disabled or not upgrade.text.contains("60 000")
			or row.find_child("WorkshopNextIncome",true,false).text != "290,00"):
		push_error("Incorrect inline price or next income")
		quit(1)
		return
	game.fixture.fail_status = true
	await game.workshop_status(panel)
	if not upgrade.disabled or not collect.disabled:
		push_error("Stale workshop actions remain clickable")
		quit(1)
		return
	game.fixture.fail_status = false
	await game.workshop_status(panel)
	row = panel.find_child("WorkshopCard2",true,false) as Control
	meter = row.find_child("WorkshopCycleMeter",true,false) as ProgressBar
	upgrade = row.find_child("WorkshopUpgrade",true,false) as Button
	collect = row.find_child("WorkshopRowCollect",true,false) as Button
	if upgrade.disabled or collect.disabled:
		push_error("Workshop actions did not recover after a server error")
		quit(1)
		return
	upgrade.pressed.emit()
	await process_frame
	await process_frame
	var sent := game.fixture.last_action
	if sent.get("p_action") != "upgrade" or sent.get("p_slot") != 2 or sent.get("p_expected") != 2 or sent.get("p_quoted_price") != 60000:
		push_error("Incorrect workshop purchase quote")
		quit(1)
		return
	var cycle := row.find_child("WorkshopRowCycle",true,false) as Label
	var due := row.find_child("WorkshopRowClaimable",true,false) as Label
	var badge := row.find_child("WorkshopRevenue",true,false) as Control
	var inline_price: Dictionary = upgrade.get_meta("WorkshopPrice")
	if not inline_price.coin.visible or absf(inline_price.price.position.x-inline_price.coin.position.x-inline_price.coin.size.x)>5:
		push_error("Workshop prices must place the coin beside the numeric amount")
		quit(1)
		return
	var due_caption := badge.find_child("WorkshopRevenueCaption",true,false) as Label
	var badge_rect := badge.get_global_rect()
	for action_button in [collect,upgrade]:
		if absf(action_button.size.x - badge.size.x) > 1.0 or not is_equal_approx(action_button.size.y,badge.size.y):
			push_error("Workshop actions and payout must have equal dimensions: %s vs %s" % [action_button.size,badge.size])
			quit(1)
			return
	if due_caption.text != "К сбору" or due.get_parent().get_parent() != due_caption.get_parent() or not (game.appearance.source_style(badge,"panel") is StyleBoxTexture) or not badge.is_ancestor_of(due) or collect.get_parent() != badge.get_parent() or upgrade.get_parent() != badge.get_parent() or collect.get_global_rect().end.x >= badge_rect.position.x or upgrade.get_global_rect().position.x <= badge_rect.end.x:
		push_error("Workshop payout badge must sit between collect and upgrade")
		quit(1)
		return
	if cycle.text != "До остановки: 12 ч 00 мин" or cycle.get_line_count() != 1:
		push_error("Missing workshop-specific countdown")
		quit(1)
		return
	var max_badge := panel.find_child("WorkshopCard4",true,false).find_child("WorkshopRevenue",true,false) as Control
	var max_due := max_badge.find_child("WorkshopRowClaimable",true,false) as Label
	var original_badge_width := max_badge.size.x
	game.fixture.claimable[3] = 484
	await game.workshop_status(panel)
	await process_frame
	await process_frame
	var last_word := max_badge.find_child("WorkshopRevenueCaption",true,false) as Label
	var coin := max_due.get_parent().get_node_or_null("WorkshopRevenueCoin") as TextureRect
	if coin == null or not coin.texture is AtlasTexture or max_due.get_theme_color("font_color") != game.appearance.text_color(Color("#42e1ca")) or last_word.get_theme_color("font_color") != game.appearance.text_color(Color.WHITE) or last_word.get_index() != 0 or coin.get_index() != 0:
		push_error("Workshop payout needs a white caption, purple coin and turquoise amount in that order")
		quit(1)
		return
	var max_bounds := max_badge.get_global_rect()
	if max_due.text != "484" or not is_equal_approx(max_badge.size.x, original_badge_width) or last_word.get_global_rect().position.x < max_bounds.position.x + 4 or max_due.get_global_rect().end.x > max_bounds.end.x - 4 or max_due.get_theme_font_size("font_size") < 26:
		push_error("Maximum 24-hour payout must fit without resizing the badge")
		quit(1)
		return
	game.fixture.claimable[3] = 100
	game.fixture.remaining[1] = 0
	await game.workshop_status(panel)
	if meter.value != 86400 or active.text != "3" or paused.text != "1" or cycle.text != "Остановлено" or collect.text != "Забрать и запустить" or collect.disabled or claim.text != "290" or due.text != "100":
		push_error("Expired slot did not preserve its payout and independent restart")
		quit(1)
		return
	game.fixture.hold_action = true
	collect.pressed.emit()
	await process_frame
	if not game.hud_loading_spinner.visible or panel.find_child("WorkshopLoadingSpinner",true,false) != null or not collect.disabled or collect.text != "Забираем…":
		push_error("Collecting must show progress without letting the same button send twice")
		quit(1)
		return
	game.fixture.hold_action = false
	game.fixture.finish_action.emit()
	await process_frame
	await process_frame
	var other := panel.find_child("WorkshopCard1",true,false).find_child("WorkshopRowCycle",true,false) as Label
	if meter.value != 0 or active.text != "4" or paused.text != "0" or game.find_child("WorkshopDetail",true,false) != null or game.fixture.last_action.get("p_action") != "collect" or game.fixture.last_action.get("p_slot") != 2 or cycle.text != "До остановки: 24 ч 00 мин" or other.text != "До остановки: 12 ч 00 мин" or claim.text != "190" or due.text != "0" or not collect.disabled:
		push_error("Collection should stay on the page and not affect another slot")
		quit(1)
		return
	var initial_tabs := game.root.find_child("UpgradeSectionTabs",true,false) as HBoxContainer
	var stable_tabs_rect := initial_tabs.get_global_rect()
	for route in [1,3,0,2]:
		var sections := game.root.find_child("UpgradeSectionTabs",true,false) as HBoxContainer
		if sections == null or sections.get_child_count() != 4:
			push_error("Missing shared four-tab navigation")
			quit(1)
			return
		var tab_button := sections.get_child(route) as Button
		tab_button.pressed.emit()
		await create_timer(0.38).timeout
		await process_frame
		await process_frame
		sections = game.root.find_child("UpgradeSectionTabs",true,false) as HBoxContainer
		if sections == null or sections.get_child_count() != 4:
			push_error("A route dropped the shared navigation")
			quit(1)
			return
		if game.scroll_view.is_ancestor_of(sections) or sections.get_parent() != game.upgrade_fixed_header or sections.get_global_rect().end.y > game.scroll_view.get_global_rect().position.y:
			push_error("Upgrade navigation must remain above and outside the scrolling content")
			quit(1)
			return
		if route == 1:
			var heading := game.upgrade_fixed_header.get_node("UpgradeFixedTitle").get_child(0).get_child(0) as Label
			var width := heading.get_theme_font("font").get_string_size(heading.text,HORIZONTAL_ALIGNMENT_LEFT,-1,heading.get_theme_font_size("font_size")).x
			if heading.text != "Строительство" or width > heading.size.x:
				push_error("Construction heading must use its own title without clipping")
				quit(1)
				return
		if not sections.get_global_rect().is_equal_approx(stable_tabs_rect):
			push_error("Upgrade tab coordinates changed on page %d: %s to %s; title area %s" % [route,stable_tabs_rect,sections.get_global_rect(),game.upgrade_fixed_header.get_child(0).get_global_rect()])
			quit(1)
			return
		for i in range(4):
			var item := sections.get_child(i) as Button
			var text_width := item.get_theme_font("font").get_string_size(item.text,HORIZONTAL_ALIGNMENT_LEFT,-1,item.get_theme_font_size("font_size")).x
			if bool(item.get_meta("selected",false)) != (i == route) or item.size.x < text_width+8 or not item.get_theme_stylebox("normal") is StyleBoxFlat:
				push_error("Wrong tab %s route %d marked %s width %.1f needs %.1f style %s" % [item.text,route,item.get_meta("selected",false),item.size.x,text_width+8.0,item.get_theme_stylebox("normal").get_class()])
				quit(1)
				return
		if route == 3:
			for art in ["coin-growth","tap"]:
				var original := game.body.find_child("BoostArt_"+art,true,false) as TextureRect
				if original == null or original.texture == null or original.modulate != Color.WHITE or not original.material is ShaderMaterial or not original.texture.resource_path.ends_with("/icons/"+art+".svg"):
					push_error("Boost art must use the original icon with brighter tint: " + art)
					quit(1)
					return
		if route == 0:
			var distinct_icons := {}
			var originals := {"income":"coin-growth","power":"tap","energy":"energy","regen":"boost"}
			for kind in ["income","power","energy","regen"]:
				var icon := game.body.find_child("UpgradeArt_"+kind,true,false) as TextureRect
				var scale_bar := game.upgrade_card_values[kind].bar as ProgressBar
				var fill := scale_bar.get_theme_stylebox("fill") as StyleBoxFlat
				var track := game.appearance.source_style(scale_bar,"background") as StyleBoxFlat
				if icon == null or icon.texture == null or icon.modulate != Color.WHITE or not icon.material is ShaderMaterial or not icon.texture.resource_path.ends_with("/icons/"+str(originals[kind])+".svg"):
					push_error("Main upgrades need their original artwork with brighter tint: " + kind)
					quit(1)
					return
				distinct_icons[icon.texture] = true
				if fill == null or track == null or not fill.bg_color.is_equal_approx(Color("#20cbb9")) or not fill.border_color.is_equal_approx(Color("#80ebdd")) or not track.bg_color.is_equal_approx(Color("#1a293d")):
					push_error("Upgrade level meter must use the active workshop cycle palette")
					quit(1)
					return
				if scale_bar.value != game.upgrade_level(kind) or scale_bar.max_value != game.UPGRADE_LIMITS[kind]:
					push_error("A redesigned meter misreports the upgrade level")
					quit(1)
					return
			if distinct_icons.size() != 4:
				push_error("The four upgrade icons must use different art")
				quit(1)
				return
		var actions := game.body.find_children("*","Button",true,false)
		if actions.is_empty():
			push_error("Upgrade route %d has no action buttons to verify" % route)
			quit(1)
			return
		for node in actions:
			var action := node as Button
			var face := game.appearance.source_style(action,"normal")
			if route != 2:
				var column := action.get_parent() as VBoxContainer
				if column == null or column.get_child_count() < 2:
					push_error("Improvement card is missing a dedicated action column")
					quit(1)
					return
				var price_row := column.get_child(0) as HBoxContainer
				var card := column.get_parent().get_parent() as PanelContainer
				if column.name != "UpgradeCardActions" or column.custom_minimum_size.x != 166 or card.custom_minimum_size.y != 140 or price_row == null or price_row.get_global_rect().end.y > action.get_global_rect().position.y or absf(price_row.size.x-action.size.x)>1.0 or face != game.upgrade_reference_surface("upgrade"):
					push_error("Improvement cards must match the right-hand price and action column on page %d" % route)
					quit(1)
					return
			if face not in [game.upgrade_reference_surface("bronze"),game.upgrade_reference_surface("amber"),game.upgrade_reference_surface("navy"),game.upgrade_reference_surface("upgrade")] or game.appearance.source_style(action,"disabled") != game.upgrade_reference_surface("disabled") or game.appearance.source_style(action,"pressed") != game.upgrade_reference_surface("pressed" if route == 2 else "upgrade_pressed") or not action.get_theme_stylebox("focus") is StyleBoxFlat:
				push_error("Upgrade route %d button %s does not use all workshop states" % [route,action.text])
				quit(1)
				return
			var text_width := action.get_theme_font("font").get_string_size(action.text,HORIZONTAL_ALIGNMENT_LEFT,-1,action.get_theme_font_size("font_size")).x
			var icon_width := float(action.get_theme_constant("icon_max_width"))+8.0 if action.icon != null else 0.0
			if not action.is_visible_in_tree():
				continue
			var content_width := action.size.x-icon_width-8.0
			var caption_fits := text_width <= content_width+1.0
			if action.autowrap_mode != TextServer.AUTOWRAP_OFF:
				var paragraph := TextParagraph.new()
				paragraph.width = content_width
				paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
				paragraph.add_string(action.text,action.get_theme_font("font"),action.get_theme_font_size("font_size"))
				caption_fits = paragraph.get_line_count() <= 2 and paragraph.get_size().y <= action.size.y-8.0
			if not caption_fits or action.size.y < 44.0:
				push_error("Upgrade route %d button %s is too small: %s / %.1f" % [route,action.text,action.size,text_width+icon_width+8.0])
				quit(1)
				return
	var redesigned := game.body.find_child("WorkshopCard2",true,false) as Control
	if redesigned == null or redesigned.find_child("WorkshopGainMetric",true,false) == null:
		push_error("Workshop card is missing the reference comparison row")
		quit(1)
		return
	var hero_art := game.body.find_child("WorkshopHeroArtwork",true,false) as TextureRect
	if hero_art == null or hero_art.size.x/hero_art.get_parent().size.x < 0.53 or hero_art.size.x/hero_art.get_parent().size.x > 0.64:
		push_error("Reference hero artwork should fill about three fifths of the summary")
		quit(1)
		return
	var card_art := redesigned.find_child("WorkshopCardArtwork",true,false) as TextureRect
	if hero_art == null or not hero_art.texture.resource_path.ends_with("workshop-hero-v2.png") or card_art == null or not card_art.texture is AtlasTexture:
		push_error("Missing dedicated hero or workshop art")
		quit(1)
		return
	var regions := {}
	for slot in range(1,13):
		var picture: AtlasTexture = game.workshop_slot_art(slot)
		var bounds := Rect2(Vector2.ZERO,picture.atlas.get_size())
		if picture.get_size() != Vector2(356,356) or not bounds.encloses(picture.region) or regions.has(picture.region) or not picture.filter_clip:
			push_error("A workshop art region repeats or clips outside the atlas")
			quit(1)
			return
		regions[picture.region] = true
	if card_art.texture.region != game.workshop_slot_art(2).region:
		push_error("Rendered card did not use the artwork for its own slot")
		quit(1)
		return
	var shown_name := redesigned.find_child("WorkshopName",true,false) as Label
	if shown_name == null or shown_name.text != "Водяная мельница":
		push_error("A workshop must display its own name, not a number")
		quit(1)
		return
	var current_panel := game.body.find_child("WorkshopPanel",true,false) as VBoxContainer
	var upcoming := current_panel.find_child("WorkshopUpcoming",true,false) as Control
	var preview_art := upcoming.find_child("WorkshopUpcomingArt",true,false) as TextureRect
	var preview_title := upcoming.find_child("WorkshopUpcomingName",true,false) as Label
	var preview_income := upcoming.find_child("WorkshopUpcomingIncome",true,false) as Label
	var preview_open := upcoming.find_child("WorkshopOpen",true,false) as Button
	if preview_title.text != game.workshop_name(5) or preview_art.texture.region != game.workshop_slot_art(5).region or preview_income.text != "96,67" or not preview_open.text.contains("480 000") or preview_open.disabled or upcoming.get_global_rect().end.x > root.size.x+1:
		push_error("Next workshop preview must show the correct image, first-level payout and server quote")
		quit(1)
		return
	var empty: Dictionary = current_panel.get_meta("latest").duplicate(true)
	empty.levels = []
	empty.cycles = []
	empty.daily_numerator = 0
	empty.confirmed_taps = 999
	game.render_workshop_state(current_panel,empty)
	await process_frame
	upcoming = current_panel.find_child("WorkshopUpcoming",true,false)
	if upcoming.find_child("WorkshopUpcomingName",true,false).text != game.workshop_name(1) or upcoming.find_child("WorkshopUpcomingIncome",true,false).text != "96,67" or not upcoming.find_child("WorkshopOpen",true,false).disabled or not upcoming.find_child("WorkshopUpcomingHint",true,false).text.contains("999 / 1 000"):
		push_error("First workshop must show prospective income and tap requirement before it is unlocked")
		quit(1)
		return
	var varied: Dictionary = current_panel.get_meta("latest").duplicate(true)
	varied.daily_base_numerators = [4320,4560,4800,5040,5280,5520,5880,6120,6480,6840,7200,7560]
	game.render_workshop_state(current_panel,varied)
	await process_frame
	var varied_offer := current_panel.find_child("WorkshopUpcoming",true,false) as Control
	if varied_offer.find_child("WorkshopUpcomingIncome",true,false).text != "72,00":
		push_error("First workshop preview must use the individual server income")
		quit(1)
		return
	var catalog: Dictionary = current_panel.get_meta("latest").duplicate(true)
	catalog.confirmed_taps = 1800
	catalog.opening_offers = [{"type":2,"price":41600},{"type":8,"price":980480}]
	game.render_workshop_state(current_panel,catalog)
	await process_frame
	var arrow := current_panel.find_child("WorkshopNext",true,false) as Button
	if arrow == null:
		push_error("Multiple offers must have a selector")
		quit(1)
		return
	game.fixture.last_action = {}
	if is_instance_valid(game.rank_dialog):
		game.rank_dialog.queue_free()
		game.rank_dialog = null
	game.scroll_view.size.y = 760
	var slide := current_panel.find_child("WorkshopSlideFrame",true,false) as Control
	var touch := InputEventScreenTouch.new()
	touch.index = 3
	touch.pressed = true
	touch.position = slide.get_global_rect().get_center()
	game._input(touch)
	var vertical := InputEventScreenDrag.new()
	vertical.index = touch.index
	vertical.position = touch.position + Vector2(4,86)
	vertical.relative = Vector2(4,86)
	game._input(vertical)
	touch.pressed = false
	var origin := touch.position
	touch.position = vertical.position
	game._input(touch)
	if int(current_panel.get_meta("selected_workshop_type",0)) != 0:
		push_error("Vertical scroll must not switch workshop offers")
		quit(1)
		return
	touch.position = origin
	touch.pressed = true
	game._input(touch)
	touch.position -= Vector2(100,0)
	touch.pressed = false
	game._input(touch)
	await process_frame
	await process_frame
	await create_timer(0.3).timeout
	var flipped_frame := current_panel.find_child("WorkshopSlideFrame",true,false) as Control
	var flipped_title := flipped_frame.find_child("WorkshopUpcomingName",true,false) as Label
	var flipped_income := flipped_frame.find_child("WorkshopUpcomingIncome",true,false) as Label
	var clip := flipped_frame.get_global_rect().grow(1.0)
	var flipped_art := flipped_frame.find_child("WorkshopUpcomingArt",true,false) as TextureRect
	var art_ratio := flipped_art.size.x/flipped_frame.size.x
	var income_row := flipped_income.get_parent() as HBoxContainer
	var icon := income_row.get_child(0) as Control
	var suffix := income_row.get_child(2) as Control
	var centered_income := absf((icon.get_global_rect().position.x + suffix.get_global_rect().end.x)*0.5 - flipped_title.get_global_rect().get_center().x) <= 2.0
	if art_ratio < 0.44 or art_ratio > 0.51 or flipped_title.horizontal_alignment != HORIZONTAL_ALIGNMENT_CENTER or not centered_income:
		push_error("Workshop offer must balance large artwork with centered details")
		quit(1)
		return
	if not clip.encloses(flipped_title.get_global_rect()) or not clip.encloses(flipped_income.get_global_rect()):
		push_error("Workshop title and income must still be inside the visible card after sliding")
		quit(1)
		return
	if int(current_panel.get_meta("selected_workshop_type",0)) != 8:
		push_error("A left touch swipe must show the next workshop")
		quit(1)
		return
	game.scroll_view.size.y = 760
	if is_instance_valid(game.rank_dialog):
		game.rank_dialog.queue_free()
		game.rank_dialog = null
	slide = current_panel.find_child("WorkshopSlideFrame",true,false) as Control
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = slide.get_global_rect().get_center()
	game._input(mouse)
	var mouse_drag := InputEventMouseMotion.new()
	mouse_drag.position = mouse.position + Vector2(105,0)
	mouse_drag.relative = Vector2(105,0)
	game._input(mouse_drag)
	mouse.pressed = false
	mouse.position = mouse_drag.position
	game._input(mouse)
	await process_frame
	await process_frame
	if int(current_panel.get_meta("selected_workshop_type",0)) != 2 or not game.fixture.last_action.is_empty():
		push_error("A right mouse drag must show the previous workshop without buying")
		quit(1)
		return
	arrow = current_panel.find_child("WorkshopNext",true,false) as Button

	var flips_before_arrow := game.page_flip_calls
	arrow.pressed.emit()
	await process_frame
	await process_frame
	if game.page_flip_calls != flips_before_arrow+1:
		push_error("Changing a workshop card must play the page flip once")
		quit(1)
		return
	var selected_offer := current_panel.find_child("WorkshopUpcoming",true,false) as Control
	var selected_art := selected_offer.find_child("WorkshopUpcomingArt",true,false) as TextureRect
	var buy_selected := selected_offer.find_child("WorkshopOpen",true,false) as Button
	if not game.fixture.last_action.is_empty() or selected_offer.find_child("WorkshopUpcomingName",true,false).text != game.workshop_name(8) or selected_art.texture.region != game.workshop_slot_art(8).region or selected_offer.find_child("WorkshopUpcomingIncome",true,false).text != "102,00" or not buy_selected.text.contains("980 480"):
		push_error("Browsing must update name, artwork, quote and yield without making a purchase")
		quit(1)
		return
	buy_selected.pressed.emit()
	await process_frame
	await process_frame
	var choice: Dictionary = game.fixture.last_action
	if choice.get("p_action") != "open_choice" or choice.get("p_slot") != 8 or choice.get("p_expected") != 0 or choice.get("p_quoted_price") != 980480:
		push_error("Buy action must quote the selected workshop type")
		quit(1)
		return
	current_panel.set_meta("selected_workshop_type",0)
	var twelve: Dictionary = catalog.duplicate(true)
	twelve.opening_offers = []
	twelve.levels = []
	twelve.upgrade_prices = []
	twelve.cycles = []
	twelve.daily_numerator = 69600
	for slot in range(1,13):
		twelve.levels.append(1)
		twelve.upgrade_prices.append(15000)
		twelve.cycles.append({"slot":slot,"remaining_seconds":43200 if slot%2 == 0 else 0,"claimable":14})
	game.render_workshop_state(current_panel,twelve)
	await process_frame
	await process_frame
	if current_panel.find_child("WorkshopUpcoming",true,false) != null:
		push_error("Next workshop preview must disappear once all workshops are owned")
		quit(1)
		return
	var workshop_one := current_panel.find_child("WorkshopCard1",true,false)
	var workshop_last := current_panel.find_child("WorkshopCard12",true,false)
	if workshop_one.find_child("WorkshopIncome",true,false).text != "72,00" or workshop_last.find_child("WorkshopIncome",true,false).text != "126,00" or workshop_last.find_child("WorkshopNextIncome",true,false).text != "252,00":
		push_error("Workshop cards must use individual server rates for current income and upgrades")
		quit(1)
		return
	var pinned := game.root.find_child("UpgradeSectionTabs",true,false) as HBoxContainer
	var pinned_y := pinned.get_global_rect().position.y
	game.scroll_view.size.y = 380
	game.scroll_view.scroll_vertical = 160
	await process_frame
	if game.scroll_view.scroll_vertical <= 0 or not is_equal_approx(pinned.get_global_rect().position.y,pinned_y):
		push_error("Scrolling the long workshop list must not move the upgrade tabs")
		quit(1)
		return
	var names := {}
	for slot in range(1,13):
		var named_card := current_panel.find_child("WorkshopCard%d" % slot,true,false) as Control
		var title := named_card.find_child("WorkshopName",true,false) as Label
		var text_width := title.get_theme_font("font").get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title.get_theme_font_size("font_size")).x
		var art := named_card.find_child("WorkshopCardArtwork",true,false) as TextureRect
		var meter_check := named_card.find_child("WorkshopCycleMeter",true,false) as ProgressBar
		var ratio: float = art.size.x/art.get_parent().size.x
		if ratio < 0.26 or ratio > 0.35 or meter_check.get_global_rect().position.y >= art.get_global_rect().end.y or named_card.get_global_rect().end.x > root.size.x+1:
			push_error("Workshop card layout does not match the side-by-side reference: " + title.text)
			quit(1)
			return
		if names.has(title.text) or title.text.contains("Мастерская") or title.size.x+1 < text_width or title.get_line_count() != 1:
			push_error("Duplicate or clipped workshop name: " + title.text)
			quit(1)
			return
		names[title.text] = true
	game.workshop_cached_status.clear()
	game.workshop_cached_account = ""
	game.fixture.user_id = "00000000-0000-4000-8000-000000000082"
	if not game.cached_workshop_status(game.fixture.user_id).is_empty():
		push_error("A different account must not see the saved workshop cards")
		quit(1)
		return
	game.fixture.user_id = ID
	game.fixture.hold_status = true
	game.manager_page()
	var reentry := game.body.find_child("WorkshopPanel",true,false) as VBoxContainer
	var cached_card := reentry.find_child("WorkshopCard2",true,false) as Control
	if cached_card == null or not game.hud_loading_spinner.visible or reentry.find_child("WorkshopLoadingSpinner",true,false) != null or not cached_card.find_child("WorkshopUpgrade",true,false).disabled or not reentry.find_child("WorkshopOpen",true,false).disabled:
		push_error("Workshop cards must appear immediately from disk, with purchases disabled until the reply")
		quit(1)
		return
	game.fixture.hold_status = false
	game.fixture.finish_status.emit()
	await process_frame
	await process_frame
	if not is_instance_valid(cached_card) or cached_card != reentry.find_child("WorkshopCard2",true,false) or cached_card.find_child("WorkshopUpgrade",true,false).disabled or reentry.find_child("WorkshopOpen",true,false).disabled:
		push_error("Background refresh must update existing cards in place and restore live purchases")
		quit(1)
		return
	var pending_store := ConfigFile.new()
	pending_store.set_value("requests",ID,{"p_action":"upgrade","p_request":"00000000-0000-4000-8000-000000000398","p_slot":2,"p_expected":2,"p_quoted_price":60000})
	pending_store.save("user://workshop_requests.cfg")
	var last_before_recovery: Dictionary = game.fixture.last_action.duplicate()
	game.manager_page()
	await process_frame
	var recovery_panel := game.body.find_child("WorkshopPanel",true,false) as VBoxContainer
	var recoverable_collect := recovery_panel.find_child("WorkshopCard1",true,false).find_child("WorkshopRowCollect",true,false) as Button
	if not recovery_panel.get_meta("pending",{}).is_empty() or recoverable_collect.disabled or game.fixture.last_action != last_before_recovery:
		push_error("The server must release an abandoned upgrade automatically without attempting to buy it")
		quit(1)
		return
	for node in recovery_panel.find_children("*","Button",true,false):
		if node.text.begins_with("Проверить") or node.text.begins_with("Повторить") or node.text == "Не повторять":
			push_error("The workshop must not need manual recovery buttons")
			quit(1)
			return
	game.fixture.hold_action = true
	recoverable_collect.pressed.emit()
	await process_frame
	game.boost_page()
	await process_frame
	game.manager_page()
	var return_during_claim := game.body.find_child("WorkshopPanel",true,false) as VBoxContainer
	await process_frame
	game.fixture.hold_action = false
	game.fixture.finish_action.emit()
	await process_frame
	pending_store = ConfigFile.new()
	pending_store.load("user://workshop_requests.cfg")
	if pending_store.has_section_key("requests",ID):
		push_error("A confirmed payout must release the persisted request even if its tab was closed")
		quit(1)
		return
	await game.workshop_status(return_during_claim,true)
	if not return_during_claim.get_meta("pending",{}).is_empty():
		push_error("Reopening during payout must not keep an already-confirmed request blocked")
		quit(1)
		return
	await process_frame
	var loss_collect := return_during_claim.find_child("WorkshopCard3",true,false).find_child("WorkshopRowCollect",true,false) as Button
	var before_collects := game.fixture.collect_requests
	game.fixture.lose_action_reply = true
	loss_collect.pressed.emit()
	await process_frame
	await process_frame
	await process_frame
	game.fixture.lose_action_reply = false
	if not return_during_claim.get_meta("pending",{}).is_empty() or game.fixture.collect_requests != before_collects+1:
		push_error("An already processed payout must resolve by checking the receipt, without replaying it")
		quit(1)
		return
	var before_swipe := game.upgrade_fixed_header.find_child("UpgradeSectionTabs",true,false) as HBoxContainer
	var tab_position := before_swipe.get_global_rect()
	for target in [1,2,3,3]:
		var distance := 110.0 if target == 1 else -110.0
		var previous := game.upgrade_tab_index
		drag_upgrade_page(game,Vector2(distance,0))
		if target != previous:
			await create_timer(0.055).timeout
			if game.upgrade_tab_index != previous or not game.upgrade_tab_leaving or absf(game.body.position.x) < 20.0:
				push_error("Outgoing upgrade page must visibly move before switching tabs")
				quit(1)
				return
			await create_timer(0.115).timeout
			var opacity_ok: bool = is_equal_approx(game.body.modulate.a,1.0) if target == 3 else game.body.modulate.a < 1.0
			if game.upgrade_tab_index != target or absf(game.body.position.x) < 10.0 or not opacity_ok:
				push_error("Incoming slide target %d current %d x %.1f alpha %.2f" % [target,game.upgrade_tab_index,game.body.position.x,game.body.modulate.a])
				quit(1)
				return
		await create_timer(0.24).timeout
		await process_frame
		await process_frame
		var current_tabs := game.upgrade_fixed_header.find_child("UpgradeSectionTabs",true,false) as HBoxContainer
		if game.upgrade_tab_index != target or not current_tabs.get_global_rect().is_equal_approx(tab_position):
			push_error("Swipe must switch only the content while keeping the upgrade tabs pinned")
			quit(1)
			return
	await create_timer(0.26).timeout
	if not is_zero_approx(game.body.position.x):
		push_error("Upgrade content must settle back in the viewport")
		quit(1)
		return
	print("PASS Workshops tab, reference proportions, all names, artwork and inline actions")
	quit()
