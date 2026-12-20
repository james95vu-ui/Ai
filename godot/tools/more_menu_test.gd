extends SceneTree

const ACCOUNT := "00000000-0000-4000-8000-000000000073"

class Client extends Node:
	var user_id := ACCOUNT
	var owner_access := false
	var calls := 0
	var refresh_token := ""
	func has_google_callback() -> bool:
		return false
	func call_rpc(method: String, _payload: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		if method == "game_is_owner":
			calls += 1
			await get_tree().process_frame
			return {"ok":true,"data":owner_access}
		return {"ok":false}

class Game extends "res://main.gd":
	var fixture := Client.new()
	var last_online_mode := ""
	var haptic_count := 0
	func make_online_client() -> Node:
		return fixture
	func online_page(mode: String):
		last_online_mode = mode
	func vibrate_tap_device() -> void:
		haptic_count += 1

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func run() -> void:
	var isolated := "Voz-More-Qa-"+str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",isolated)
	if not check(OS.get_user_data_dir().ends_with(isolated),"Use an isolated fixture"):
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	root.size = Vector2i(430,932)
	var game := Game.new()
	root.add_child(game)
	await process_frame
	game.login_timer.stop()
	game.game_unlocked = true
	game.city = "Грозный"
	game.show_screen(3)
	var header := game.tap_reference
	await process_frame
	await process_frame
	var chat := header.header_layer.get_node("TapperChatIcon") as TextureRect
	var bell := header.header_layer.get_node("TapperNotificationsIcon") as TextureRect
	var gear := header.header_layer.get_node("TapperSettingsIcon") as TextureRect
	if not check(chat != null and bell != null and gear != null and chat.size == bell.size and bell.size == gear.size and chat.position.y == bell.position.y and bell.position.y == gear.position.y and bell.position.x-chat.position.x == gear.position.x-bell.position.x and chat.material == bell.material and bell.material == gear.material,"Chat, notifications and settings share one color and an evenly spaced row"):
		return
	var close := header.header_layer.get_node_or_null("TapperClose") as Button
	var chips: Array[Node] = header.header_layer.find_children("HudMetric_*","Panel",true,false)
	var profile := header.header_layer.get_node("CompactHUD") as Panel
	if not check(close != null and close.position.y == header.header_layer.get_node("TapperChat").position.y and chips.size() == 4,"Split HUD has four upper actions and four separate metric tiles"):
		return
	var toolbar := header.header_layer.get_node("TapperToolbar") as Panel
	var reflection := toolbar.get_node_or_null("ReflectionLayer/LiveReflection") as ColorRect
	if not check(reflection != null and reflection.mouse_filter == Control.MOUSE_FILTER_IGNORE and reflection.material is ShaderMaterial,"HUD reflection is rendered without intercepting clicks"):
		return
	var nav_reflection := game.nav_shell.get_node_or_null("ReflectionLayer/LiveReflection") as ColorRect
	if not check(nav_reflection != null and nav_reflection.mouse_filter == Control.MOUSE_FILTER_IGNORE and nav_reflection.size.is_equal_approx(game.nav_shell.size),"Bottom reflection covers navigation behind the buttons"):
		return
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var before := root.get_texture().get_image()
		await create_timer(0.9).timeout
		await RenderingServer.frame_post_draw
		var after := root.get_texture().get_image()
		var change := 0.0
		for x in [118,220,440,605]:
			var sample := Vector2i(root.get_final_transform() * toolbar.get_global_transform_with_canvas() * Vector2(x,10))
			var a := before.get_pixelv(sample)
			var b := after.get_pixelv(sample)
			change = maxf(change,Vector3(a.r-b.r,a.g-b.g,a.b-b.b).length())
		if not check(change > 0.025,"HUD reflection visibly changes between rendered frames"):
			return
		change = 0.0
		for weight in [0.2,0.4,0.6,0.8]:
			var sample := Vector2i(root.get_final_transform() * game.nav_shell.get_global_transform_with_canvas() * Vector2(game.nav_shell.size.x*weight,4))
			var a := before.get_pixelv(sample)
			var b := after.get_pixelv(sample)
			change = maxf(change,Vector3(a.r-b.r,a.g-b.g,a.b-b.b).length())
		if not check(change > 0.025,"Bottom navigation visibly shimmers between rendered frames"):
			return
	for chip in chips:
		if not check(chip.position.x >= profile.position.x+profile.size.x+8.0 and chip.size.y == 88.0 and chip.position.y+chip.size.y <= 297.0,"Metric chips stay to the right of the player in a compact header"):
			return
	var balance_glyph := header.header_layer.get_node("HudGlyph_personal_summary") as TextureRect
	var income_glyph := header.header_layer.get_node("HudGlyph_income") as TextureRect
	if not check(balance_glyph.texture is AtlasTexture and income_glyph.texture is AtlasTexture and balance_glyph.texture.atlas.resource_path.ends_with("split-hud-icons.svg") and balance_glyph.texture.region != income_glyph.texture.region,"Balance uses the single coin and income uses a different stacked coin glyph"):
		return
	if not check(header.find_child("TapperAdmin",true,false) == null and game.fixture.calls == 1,"Players do not see the owner shortcut"):
		return
	game.show_screen(6)
	if not check(game.current == 3 and game.body.find_child("MoreMenuActions",true,false) == null,"The old More route no longer opens"):
		return
	game.fixture.owner_access = true
	game.fixture.user_id = "00000000-0000-4000-8000-000000000074"
	game.show_screen(7)
	game.show_screen(3)
	for frame in range(4):
		await process_frame
	var admin := game.tap_reference.find_child("TapperAdmin",true,false) as Button
	if not check(admin != null and game.fixture.calls == 2,"Only a server-verified owner gets the tapper shortcut"):
		return
	game.fixture.user_id = ACCOUNT
	admin.pressed.emit()
	await process_frame
	if not check(game.last_online_mode.is_empty(),"A stale owner shortcut cannot open under another account"):
		return
	game.vibration = true
	game.personal_energy_fresh = true
	game.personal_wallet_status = "server"
	game.personal_wallet_balance_fresh = true
	game.confirmed_tap_draining = true
	await game.queue_confirmed_tap(Vector2.ZERO)
	await game.queue_confirmed_tap(Vector2.ZERO)
	game.confirmed_tap_queue.clear()
	game.confirmed_tap_draining = false
	if not check(game.haptic_count == 1,"Taps vibrate once per throttle interval"):
		return
	game.vibration = false
	game.last_haptic_ms = -1000
	game.play_tap_haptic()
	if not check(game.haptic_count == 1,"Vibration respects the player's toggle"):
		return
	print("PASS corner controls, owner-only shortcut, retired More and haptic toggle")
	quit(0)
