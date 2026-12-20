extends SceneTree

const ACTOR := "00000000-0000-4000-8000-000000000311"
const RUN := "00000000-0000-4000-8000-000000000312"
const ICE := [1,1,0,0, 1,0,0,0, 0,0,0,0, 0,0,0,0]
const PAIRS := [0,1,2,3,4,5,0,1,2,3,4,5]
const ROUTE := [2,0,4,0,0, 0,1,1,1,0, 4,0,0,0,4, 0,1,0,1,0, 0,0,0,0,3]
const ROUTE_MOVES := [1,2,3,4,9,14,13,12,11,10,15,20,21,22,23,24]

class ArcadeClient extends Node:
	var user_id := ACTOR
	var refresh_token := ""
	var starts: Array[String] = []
	var finishes: Array[Dictionary] = []
	var ranks: Array[String] = []
	var classics: Array[String] = []
	var history_reads := 0
	var top := 0
	var bests := {"snow_pairs":0,"mountain_route":0,"ice_lights":0}
	var fail_once := true
	func has_google_callback() -> bool:
		return false
	func call_rpc(method: String, parameters: Dictionary = {}) -> Dictionary:
		await get_tree().process_frame
		match method:
			"game_arcade_ranking_v1":
				var game_name := str(parameters.p_game)
				ranks.append(game_name)
				var row := {"rank":2,"nickname":"QA","score":top}
				return {"ok":true,"data":{"rows":[{"rank":1,"nickname":"Гость","score":100}],"me":row if top else null,"my_bests":bests.duplicate(),"week_ends_at":"2026-12-21T00:00:00+00:00"}}
			"game_arcade_history_v1":
				history_reads += 1
				return {"ok":true,"data":{"weeks":[{"week_start":"2026-12-07T00:00:00Z","week_ends_at":"2026-12-14T00:00:00Z","total_score":189,"played_count":2,"scores":{"snow_pairs":92,"mountain_route":97,"ice_lights":0}}]}}
			"game_arcade_classic_ranking_v1":
				classic_result(str(parameters.p_game))
				return {"ok":true,"data":{"rows":[{"rank":1,"nickname":"QA","score":4}],"me":null,"week_ends_at":"2026-12-21T00:00:00+00:00"}}
			"game_arcade_start_v1":
				var id := str(parameters.p_game)
				starts.append(id)
				return {"ok":true,"data":{"run_id":RUN,"game":id,"board":JSON.parse_string(JSON.stringify(PAIRS if id=="snow_pairs" else (ICE if id=="ice_lights" else ROUTE)))}}
			"game_arcade_finish_v1":
				finishes.append(parameters.duplicate(true))
				if fail_once:
					fail_once = false
					return {"ok":false,"error":"network timeout"}
				bests[starts.back()] = 100
				top = 100
				return {"ok":true,"data":{"score":100,"best":100,"improved":true}}
		return {"ok":false,"error":"offline test fixture"}

	func classic_result(id: String) -> void:
		classics.append(id)

class FixtureGame extends "res://main.gd":
	var arcade_client := ArcadeClient.new()
	func make_online_client() -> Node:
		return arcade_client

func _init() -> void:
	call_deferred("_test")

func pause_frames(count := 5) -> void:
	for frame in range(count):
		await process_frame

func _test() -> void:
	var profile := "Voz-Arcade-QA-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	assert(OS.get_user_data_dir().ends_with(profile))
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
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
	game.open_mini_games_page()
	await pause_frames()
	var hub := game.find_child("ArcadeWinterHub",true,false) as VBoxContainer
	assert(is_instance_valid(hub) and game.arcade_client.ranks == ["all"])
	var legacy := game.find_child("ArcadeClassicHub",true,false) as VBoxContainer
	assert(is_instance_valid(legacy) and game.arcade_client.classics == ["coin_hunter"])
	legacy.call("_select","tower_guard")
	await pause_frames()
	assert(game.arcade_client.classics == ["coin_hunter","tower_guard"])
	assert(hub.find_child("ArcadeLeaderboardRows",true,false).get_child_count() == 1)
	assert(game.arcade_client.history_reads == 0)
	var archive := hub.find_child("ArcadeHistory",true,false) as Control
	assert(is_instance_valid(archive))
	archive.call("toggle_history")
	await pause_frames()
	var past_weeks := archive.find_child("ArcadeWeeklyArchive",true,false) as VBoxContainer
	assert(past_weeks.visible and past_weeks.get_child_count() == 1 and game.arcade_client.history_reads == 1)
	archive.call("toggle_history")
	archive.call("toggle_history")
	await pause_frames()
	assert(game.arcade_client.history_reads == 1,"Closed weeks are reused when reopening the history")
	archive.call("toggle_history")
	hub.call("_select","snow_pairs")
	await pause_frames()
	assert(game.arcade_client.ranks == ["all","snow_pairs"])
	hub.call("_select","all")
	await pause_frames()
	hub.call("_select","snow_pairs")
	await pause_frames()
	assert(game.arcade_client.ranks == ["all","snow_pairs"],"Rapid filters reuse fresh responses without more RPCs")
	var start := hub.find_child("ArcadeStart_snow_pairs",true,false) as Button
	start.pressed.emit()
	await pause_frames()
	var overlay := game.get_node_or_null("ArcadeSession") as Control
	assert(is_instance_valid(overlay))
	assert(game.arcade_client.starts == ["snow_pairs"])
	game.redraw_task_board()
	await pause_frames()
	assert(is_instance_valid(overlay) and game.get_node_or_null("ArcadeSession")==overlay,
		"Background task updates must not dismiss an active mini-game")
	var swiping := InputEventScreenTouch.new()
	swiping.index = 3
	swiping.pressed = true
	swiping.position = Vector2(4,360)
	game._input(swiping)
	swiping = swiping.duplicate() as InputEventScreenTouch
	swiping.pressed = false
	swiping.position = Vector2(260,360)
	game._input(swiping)
	assert(game.get_node_or_null("ArcadeSession")==overlay and not overlay.is_queued_for_deletion(),"An edge drag on the board does not dismiss the round")
	var pairs := overlay.get("board_area").get_child(0) as Control
	assert(is_instance_valid(pairs))
	for i in range(6):
		pairs.call("_pick",i)
		pairs.call("_pick",i+6)
	await pause_frames()
	assert(game.arcade_client.finishes.size()==1)
	assert(overlay.get("state_label").text.contains("повторить"))
	overlay.call("submit_result")
	await pause_frames()
	assert(game.arcade_client.finishes.size()==2)
	assert(game.arcade_client.finishes.front()==game.arcade_client.finishes.back())
	assert(overlay.get("state_label").text.contains("личный рекорд"))
	assert(game.handle_back_action())
	await pause_frames()
	assert(game.get_node_or_null("ArcadeSession")==null)
	assert(hub.find_child("ArcadePersonalRank",true,false).text.contains("место: 2"))
	var practice := hub.find_child("ArcadePractice_mountain_route",true,false) as Button
	practice.pressed.emit()
	await pause_frames()
	overlay = game.get_node_or_null("ArcadeSession") as Control
	assert(is_instance_valid(overlay) and overlay.get("state_label").text.contains("Тренировка"))
	assert(game.arcade_client.starts == ["snow_pairs"])
	assert(game.handle_back_action())
	await pause_frames()
	var route_start := hub.find_child("ArcadeStart_mountain_route",true,false) as Button
	route_start.pressed.emit()
	await pause_frames()
	overlay = game.get_node_or_null("ArcadeSession") as Control
	assert(is_instance_valid(overlay) and game.arcade_client.starts == ["snow_pairs","mountain_route"])
	var route := overlay.get("board_area").get_child(0) as Control
	assert(is_instance_valid(route))
	for destination in ROUTE_MOVES:
		assert(route.call("try_move",destination))
	await pause_frames()
	assert(game.arcade_client.finishes.back().p_moves == ROUTE_MOVES)
	assert(game.arcade_client.finishes.size() == 3)
	assert(overlay.get("state_label").text.begins_with("100 из 100"))
	assert(game.handle_back_action())
	await pause_frames()
	var ice_start := hub.find_child("ArcadeStart_ice_lights",true,false) as Button
	assert(is_instance_valid(ice_start))
	ice_start.pressed.emit()
	await pause_frames()
	overlay = game.get_node_or_null("ArcadeSession") as Control
	assert(is_instance_valid(overlay) and game.arcade_client.starts.back() == "ice_lights")
	var ice := overlay.get("board_area").get_child(0) as Control
	assert(is_instance_valid(ice) and ice.call("try_move",0))
	await pause_frames()
	assert(game.arcade_client.finishes.back().p_moves == [0] and game.arcade_client.finishes.size()==4)
	assert(game.handle_back_action())
	await pause_frames()
	assert(hub.find_child("ArcadeWeeklyChecklist",true,false).text.ends_with("3 / 3"))
	game.free()
	await process_frame
	print("PASS arcade hub: navigation, all three puzzles, cached filters, receipt retry, checklist and practice isolation")
	quit()
