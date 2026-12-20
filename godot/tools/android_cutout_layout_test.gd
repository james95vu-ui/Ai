extends SceneTree

const GAME := preload("res://main.gd")

class NoNetwork extends Node:
	var user_id := ""
	var refresh_token := ""
	func has_google_callback() -> bool:
		return false
	func call_rpc(_method: String, _parameters: Dictionary = {}) -> Dictionary:
		return {"ok":false}

class FixtureGame extends "res://main.gd":
	var cutout_top := 0.0
	var camera_boxes: Array[Rect2] = []
	func mobile_cutout_boxes() -> Array[Rect2]:
		return camera_boxes
	func make_online_client() -> Node:
		return NoNetwork.new()
	func mobile_cutout_top() -> float:
		return cutout_top

func _init() -> void:
	call_deferred("_test")

func _test() -> void:
	var profile := "Voz-Cutout-QA-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	assert(OS.get_user_data_dir().ends_with(profile))
	root.size = Vector2i(430,932)
	var game := FixtureGame.new()
	root.add_child(game)
	await process_frame
	if is_instance_valid(game.login_timer):
		game.login_timer.stop()
	game.game_unlocked = true
	game.city = game.CITIES[0]
	game.effects_enabled = false
	game.wizard_active = false
	game.cutout_top = 54.0
	var center := Rect2(197,26,34,28)
	game.camera_boxes = [center]
	game.show_screen(3)
	await process_frame
	var toolbar := game.find_child("TapperToolbar",true,false) as Panel
	var capsule := game.find_child("CameraIsland",true,false) as Panel
	assert(is_instance_valid(capsule) and capsule.visible,"A real top cutout has a capsule")
	assert(capsule.get_global_rect().encloses(center),"Center capsule surrounds the camera")
	assert(toolbar.get_global_rect().position.y > capsule.get_global_rect().end.y,"Toolbar stays below the capsule")
	assert(capsule.mouse_filter==Control.MOUSE_FILTER_IGNORE,"Camera capsule must not intercept taps")
	var glow := capsule.find_child("CameraIslandPulse",true,false) as TextureRect
	assert(is_instance_valid(glow) and not glow.visible,"Idle capsule does not suggest network activity")
	game.set_hud_request_activity(1)
	assert(glow.visible and capsule.get("pulse_tween")==null,"Animation-off mode keeps a static loading cue")
	game.effects_enabled = true
	game.set_hud_request_activity(1)
	assert(capsule.get("pulse_tween").is_running(),"Real activity with effects enabled pulses")
	game.set_hud_request_activity(0)
	assert(not glow.visible and capsule.get("pulse_tween")==null,"End of request stops the capsule animation")
	var side := Rect2(8,26,34,28)
	game.camera_boxes = [side]
	game.update_shared_hud_bounds()
	await process_frame
	assert(capsule.get_global_rect().encloses(side) and capsule.position.x==0.0,"Side camera capsule is clipped at the left edge, not centered")
	var wide := Rect2(123,19,166,35)
	game.camera_boxes = [wide]
	game.update_shared_hud_bounds()
	await process_frame
	assert(capsule.get_global_rect().encloses(wide) and capsule.size.x>wide.size.x,"Wide cutout retains its shape and padding")
	game.open_player_city_ranking()
	await process_frame
	var rating := game.find_child("PlayerCityRanking",true,false) as Control
	var rating_back := rating.find_child("PlayerRankingBack",true,false) as Button
	assert(rating_back.get_global_rect().position.y >= game.cutout_top,"Rating back button overlaps simulated camera")
	assert(is_zero_approx(rating.get_node("PlayerRankingBackdrop").get_global_rect().position.y),"Only the background extends behind the cutout")
	game.cutout_top = 66.0
	game.update_shared_hud_bounds()
	await process_frame
	assert(rating_back.get_global_rect().position.y >= game.cutout_top,"Rating updates the safe area after the viewport changes")
	game.handle_back_action()
	await process_frame
	assert(game.root.offset_top >= game.cutout_top)
	game.cutout_top = 0.0
	game.camera_boxes.clear()
	game.show_screen(2)
	game.show_screen(3)
	await process_frame
	assert(is_equal_approx(game.root.offset_top,30.0),"Without a cutout keep desktop spacing")
	assert(not capsule.visible,"No decorative island on a screen without a cutout")
	assert(is_equal_approx(GAME.android_top_cutout_in_view(Rect2i(0,0,1080,2400),Vector2(720,1600),[Rect2(500,0,80,95)],Rect2i(0,95,1080,2305)),64.0))
	assert(is_equal_approx(GAME.android_top_cutout_in_view(Rect2i(0,95,1080,2305),Vector2(720,1536),[Rect2(500,0,80,95)],Rect2i(0,95,1080,2305)),0.0))
	assert(is_equal_approx(GAME.android_top_cutout_in_view(Rect2i(0,0,1080,2400),Vector2(720,1600),[],Rect2i(0,95,1080,2305)),0.0))
	game.free()
	await process_frame
	print("PASS Android top safe area: simulated notch, rating navigation and desktop gap")
	quit()
