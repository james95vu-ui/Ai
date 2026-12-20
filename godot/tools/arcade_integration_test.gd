extends SceneTree

const ACTOR := "00000000-0000-4000-8000-000000000311"

class ArcadeClient extends Node:
	var user_id := ACTOR
	var refresh_token := ""
	var classics: Array[String] = []
	var retired_requests: Array[String] = []
	func has_google_callback() -> bool:
		return false
	func call_rpc(method: String, parameters: Dictionary = {}) -> Dictionary:
		await get_tree().process_frame
		match method:
			"game_arcade_classic_ranking_v1":
				classics.append(str(parameters.p_game))
				return {"ok":true,"data":{"rows":[{"rank":1,"nickname":"QA","score":4}],"me":null,"week_ends_at":"2026-12-21T00:00:00+00:00"}}
			"game_arcade_ranking_v1","game_arcade_history_v1","game_arcade_start_v1","game_arcade_finish_v1":
				retired_requests.append(method)
		return {"ok":false}

class FixtureGame extends "res://main.gd":
	var arcade_client := ArcadeClient.new()
	func make_online_client() -> Node:
		return arcade_client

func _init() -> void:
	call_deferred("_test")

func pause_frames() -> void:
	for frame in range(5):
		await process_frame

func _require(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition

func _test() -> void:
	var profile := "Voz-Classic-QA-" + str(Time.get_ticks_usec())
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
	for name in ["ArcadeWinterHub","ArcadeHistory","ArcadeRankingPanel","ArcadeWeeklyChecklist","ArcadeStart_snow_pairs","ArcadeStart_mountain_route","ArcadeStart_ice_lights"]:
		if not _require(game.find_child(name,true,false) == null, "Removed winter control remains: " + name):
			return
	var menu_text := ""
	for item in game.body.find_children("*","Label",true,false):
		menu_text += item.text + "\n"
	if not _require("Охотник за монетами" in menu_text and "Щит хребта" in menu_text,"Both original mini-games remain in the menu"):
		return
	var legacy := game.find_child("ArcadeClassicHub",true,false) as VBoxContainer
	if not _require(is_instance_valid(legacy) and game.arcade_client.classics == ["coin_hunter"],"Coin Hunter classic ranking loads"):
		return
	legacy.call("_select","tower_guard")
	await pause_frames()
	if not _require(game.arcade_client.classics == ["coin_hunter","tower_guard"] and game.arcade_client.retired_requests.is_empty(),"Tower Guard ranking works without retired RPCs"):
		return
	if not _require(legacy.find_child("ArcadeLeaderboardRows",true,false).get_child_count() == 1,"Classic score renders"):
		return
	game.queue_free()
	await pause_frames()
	print("PASS arcade hub: original games and rankings only")
	quit()
