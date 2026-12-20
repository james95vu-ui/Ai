extends SceneTree

const ACCOUNT := "00000000-0000-4000-8000-000000000071"

class Client extends Node:
	var user_id := ACCOUNT
	var refresh_token := ""
	func has_google_callback() -> bool:
		return false
	var requests := 0
	var nickname_writes := 0
	var offline := false
	func call_rpc(method: String, _payload: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		if method == "game_set_nickname":
			nickname_writes += 1
			return {"ok":false}
		if method != "private_build_view_v1":
			return {"ok": false}
		requests += 1
		await get_tree().process_frame
		if offline:
			return {"ok": false}
		return {"ok": true, "data": {"city_balance": 680, "homes": [
			{"completed_at": "2026-12-19T00:00:00Z", "area": 50, "floors": 2},
			{"completed_at": null, "area": 100, "floors": 1}],
			"specialists": [{"specialist": 0, "level": 3}, {"specialist": 7, "level": 2}]}}

class GameFixture extends "res://main.gd":
	var fixture := Client.new()
	func make_online_client() -> Node:
		return fixture

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func control(game: Node, name: String) -> Control:
	return game.body.find_child(name,true,false) as Control

func capture(path: String) -> void:
	var dir := OS.get_environment("VOZ_QA_OUTPUT")
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dir.path_join(path)) == OK,"Could not save " + path)

func run() -> void:
	var profile := "Voz-Profile-QA-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	if not check(OS.get_user_data_dir().ends_with(profile),"Use an isolated fixture"):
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
	game.avatar_id = "m_22_25_1"
	game.set_navigation_visible(true)
	var client := game.fixture
	game.nickname = "ШИШИШИШИ"
	game.personal_wallet_status = "server"
	game.personal_wallet_account_id = ACCOUNT
	game.personal_wallet_balance = 405486941
	game.personal_wallet_balance_fresh = true
	game.server_super_ready = true
	game.server_super_balance = 5800
	game.construction_state.homes = [
		{"completed_at": 123, "area": 42, "floors": 1, "assignment": {}},
		{"completed_at": 0, "area": 60, "floors": 1, "assignment": {}}]
	game.open_profile(0)
	for frame in range(5):
		await process_frame
	if not check(not game.has_method("open_personal_material_market_page"),"Personal material market must not have a client entry point"):
		return
	for row in game.body.find_children("*","Label",true,false):
		if not check(row.text != "Рынок материалов","Personal material market must not appear in the profile"):
			return
	var wallets := control(game,"ProfileWallets") as HBoxContainer
	if not check(wallets != null and wallets.get_child_count() == 3,"Profile must show three balance cards on one row"):
		return
	var actual_columns: Array[String] = []
	for name in ["ProfileCoins","ProfileSuperCoins","ProfileCityCoins"]:
		var value := control(game,name) as Label
		if not check(value != null,"Missing " + name):
			return
		var card := value.get_parent().get_parent().get_parent() as PanelContainer
		var reflection := card.get_node_or_null("ReflectionLayer/LiveReflection") as ColorRect
		if not check(reflection != null and reflection.mouse_filter == Control.MOUSE_FILTER_IGNORE and reflection.size.is_equal_approx(card.size) and reflection.position.is_zero_approx() and card.get_children().filter(func(child: Node) -> bool: return child is Control).size() == 1,"Glass paints behind the card contents without taking a layout slot or intercepting clicks"):
			return
		var fill := card.get_theme_stylebox("panel") as StyleBoxFlat
		if not check(is_equal_approx(fill.bg_color.a,0.46),"Profile wallet cards use graphite transparency"):
			return
		if not check(value.size.y >= value.get_theme_font("font").get_height(value.get_theme_font_size("font_size")),"Balance text must have room to render"):
			return
		actual_columns.append(value.text)
	if not check(actual_columns == ["405,49M","5,8K","680"],"Wallets must read three separate balances"):
		return
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var before := root.get_texture().get_image()
		await create_timer(0.9).timeout
		await RenderingServer.frame_post_draw
		var after := root.get_texture().get_image()
		var change := 0.0
		for card in wallets.get_children():
			for weight in [0.2,0.5,0.8]:
				var sample := Vector2i(root.get_final_transform() * card.get_global_transform_with_canvas() * Vector2(card.size.x*weight,4))
				var first := before.get_pixelv(sample)
				var last := after.get_pixelv(sample)
				change = maxf(change,Vector3(first.r-last.r,first.g-last.g,first.b-last.b).length())
		if not check(change > 0.017,"Profile glass visibly changes between rendered frames"):
			return
	var super_icon := wallets.get_child(1).find_child("ProfileWalletIcon",true,false) as TextureRect
	var city_icon := wallets.get_child(2).find_child("ProfileWalletIcon",true,false) as TextureRect
	if not check(super_icon.texture is AtlasTexture and city_icon.texture == game.profile_city_token and city_icon.material is ShaderMaterial,"Profile uses the game's purple coin and golden city token"):
		return
	var stats := game.body.find_children("ProfileStatsIcon","TextureRect",true,false)
	if not check(stats.size() == 7,"All seven statistic rows carry an icon"):
		return
	for entry in stats:
		if not check(entry.material == game.appearance.glyph_material,"Statistic icons share theme ink"):
			return
	var house_count := control(game,"ProfileBuiltHomes") as Label
	var built_area := control(game,"ProfileBuiltArea") as Label
	if not check(house_count != null and built_area != null and house_count.text == "2" and built_area.text == "142 м²","Count only commissioned homes, adding the area of each floor"):
		return
	var nick := control(game,"ProfileNickname") as Label
	var pencil := control(game,"ProfileEditNickname")
	if not check(pencil != null and absf(pencil.position.x - nick.position.x - nick.size.x) < 10 and absf(nick.size.x - nick.get_theme_font("font").get_string_size(nick.text,HORIZONTAL_ALIGNMENT_LEFT,-1,nick.get_theme_font_size("font_size")).x) < 4,"Pencil must follow the actual nickname"):
		return
	await capture("profile-balances.png")
	game.rename_page()
	await process_frame
	if not check(is_instance_valid(game.rename_name_field) and game.rename_name_field.max_length == 8,"Rename field limits input to eight characters"):
		return
	await game.rename_player("123456789",game.rename_name_field)
	if not check(client.nickname_writes == 0 and game.rename_status_label.text.contains("2 до 8"),"An overlong nickname is rejected locally with the correct rule"):
		return
	game.close_rename_dialog()
	await process_frame
	var crew := control(game,"ProfileHiredSpecialistsButton") as Button
	if not check(crew != null and crew.get_child(1).text.ends_with("2") and client.requests == 1,"Specialist count must come from the same read"):
		return
	crew.pressed.emit()
	for frame in range(4):
		await process_frame
	var roster := control(game,"ProfileSpecialistsRoster")
	if not check(roster != null and roster.get_child_count() == 2,"Roster should list hired specialists only"):
		return
	if not check(roster.find_child("ProfileSpecialist0",true,false).text == "Уровень 3" and roster.find_child("ProfileSpecialist7",true,false).text == "Уровень 2","Roster should show each specialist's level"):
		return
	await capture("profile-specialists.png")
	game.page_back_action.call()
	await process_frame
	if not check(control(game,"ProfileWallets") != null,"Roster back action must reopen profile"):
		return
	var actions := control(game,"ProfileCoinActions") as HBoxContainer
	var gift := control(game,"ProfileGiftCoins") as Button
	var exchange := control(game,"ProfileExchangeCoins") as Button
	if not check(actions != null and gift != null and exchange != null and gift.get_parent() == actions and exchange.get_parent() == actions,
		"Gift and exchange must sit side by side"):
		return
	exchange.pressed.emit()
	await process_frame
	await process_frame
	if not check(control(game,"CityCoinExchange") != null,"Profile must open the existing exchange"):
		return
	var back := control(game,"ReturnFromProfileExchange") as Button
	if not check(back != null,"Exchange from profile needs a return button"):
		return
	back.pressed.emit()
	await process_frame
	await process_frame
	if not check(control(game,"ProfileCoinActions") != null,"Return button must reopen the profile"):
		return
	client.offline = true
	game.clear_city_snapshots()
	game.open_profile(0)
	for frame in range(4):
		await process_frame
	if not check((control(game,"ProfileCityCoins") as Label).text == "—" and (control(game,"ProfileBuiltHomes") as Label).text == "—","Unknown online data must not display false zeroes"):
		return

	var rank_hit := control(game,"ProfileRankButton") as Button
	if not check(rank_hit != null and rank_hit.size.x > 300,"The rank card is one full-width button"):
		return
	var title_point: Vector2 = control(game,"ProfileRankTitle").get_global_rect().get_center()
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = title_point
		click.global_position = title_point
		click.pressed = down
		root.push_input(click,true)
	await process_frame
	await process_frame
	if not check(game.rank_page_open and not game.shared_hud.visible and not game.nav_shell.visible,"Tapping rank text opens the full-screen rank page"):
		return
	var arrows := control(game,"RankPathArrows")
	if not check(arrows != null and arrows.get_child(0).position.x != 0.0,"Rank route animates its chevrons"):
		return
	await capture("ranks-full-screen.png")
	game.close_ranks_page()
	await process_frame
	if not check(game.nav_shell.visible and game.shared_hud.visible,"Closing ranks restores the profile chrome"):
		return
	var world: Texture2D = game.city_art.texture
	game.open_bottom_shop()
	for frame in range(4):
		await process_frame
	var premium := control(game,"ShopCrystalBalance")
	var premium_label := premium.find_child("ShopBalanceValue",true,false) as Label
	var premium_icon := premium.find_child("ShopBalanceIcon",true,false) as TextureRect
	var premium_caption := premium.find_child("ShopBalanceCaption",true,false) as Label
	var ordinary := control(game,"ShopCoinBalance")
	if not check(premium_caption.get_parent() == premium_label.get_parent() and premium_caption.get_index() < premium_icon.get_index() and premium_icon.get_index() < premium_label.get_index() and game.compact_balance("1 450 000") == "1,45M" and (premium.get_theme_stylebox("panel") as StyleBoxFlat).bg_color == (ordinary.get_theme_stylebox("panel") as StyleBoxFlat).bg_color,"Shop balance labels, icons and values share one line and the same panel tint"):
		return
	if not check(premium_label.text == "5,8K" and premium_label.accessibility_name == game.format_number(5800) and premium_label.size.y >= 24 and premium_icon != null and premium_icon.texture is AtlasTexture,"Shop uses the formatted server balance and the game's supercoin icon"):
		return
	game.server_super_balance = 5811
	game.update_supercoin_displays()
	if not check(premium_label.text == "5,81K" and premium_label.accessibility_name == game.format_number(5811),"Shop updates when the server balance changes"):
		return
	if not check(game.city_art.texture == world and game.city_art.material != null,"Profile and shop share the blurred gameplay panorama"):
		return
	for asset in ["shop_plaque.svg","shop_tab.svg","text_effect_row.svg","text_effect_price.svg"]:
		var texture := load("res://assets/redesign/ui/"+asset) as Texture2D
		var center := texture.get_image().get_pixelv(Vector2i(texture.get_size()*0.5))
		if not check(center.b > center.g and center.b > center.r,"Shop chrome uses deep blue instead of green: "+asset):
			return
	var tile := game.shop_frame_card_style(false) as StyleBoxFlat
	if not check(tile.bg_color.b > tile.bg_color.g,"Unselected shop cards use a blue surface"):
		return
	await capture("shop-shared-wallet.png")
	game.change_game_appearance(1)
	await process_frame
	if not check(premium.get_theme_stylebox("panel").bg_color.get_luminance() > 0.60
			and premium_label.get_theme_color("font_color").get_luminance() < 0.38,"The shop wallet and text pick up the milk palette while remaining readable"):
		return
	await capture("shop-white-appearance.png")
	game.show_screen(7)
	for frame in range(4):
		await process_frame
	var upgrade := control(game,"UpgradeCard")
	if not check(upgrade != null and upgrade.get_theme_stylebox("panel").bg_color.get_luminance() > 0.60,
			"Newly opened upgrade cards inherit the currently selected theme"):
		return
	game.change_game_appearance(2)
	if not check(upgrade.get_theme_stylebox("panel").bg_color.r >= 0.06 and upgrade.get_theme_stylebox("panel").bg_color.b < 0.22
			and upgrade.get_theme_stylebox("panel").bg_color.a <= 0.47 and game.shade_layer.self_modulate.a < 0.5,
			"Upgrade cards repaint immediately without reopening the tab"):
		return
	await capture("upgrades-graphite-appearance.png")
	game.open_profile(7)
	for frame in range(4):
		await process_frame
	var graphite_wallet := control(game,"ProfileCoins").get_parent().get_parent().get_parent() as PanelContainer
	if not check(graphite_wallet != null and graphite_wallet.get_theme_stylebox("panel").bg_color.r >= 0.06 and graphite_wallet.get_theme_stylebox("panel").bg_color.b < 0.22
			and graphite_wallet.get_theme_stylebox("panel").bg_color.a <= 0.47,
			"The profile opens in the active graphite theme"):
		return
	await capture("profile-graphite-appearance.png")
	game.open_bottom_shop()
	await process_frame
	var graphite_shop := control(game,"ShopCoinBalance")
	if not check(graphite_shop != null and graphite_shop.get_theme_stylebox("panel").bg_color.a <= 0.47, "Shop balances use transparent graphite glass"):
		return
	await capture("shop-graphite-appearance.png")
	game.change_game_appearance(0)
	if not check(game.appearance_mode == 2 and game.city_art.texture == world, "Retired options cannot override graphite"):
		return
	print("PASS profile: separate wallets, complete homes, area, nickname edit, specialist roster, and offline state")
	quit()
