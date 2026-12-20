extends SceneTree

const ACTOR := "00000000-0000-4000-8000-000000000311"

class RankingClient extends Node:
	var user_id := ACTOR
	var refresh_token := ""
	var queries: Array = []
	var delay := false
	var fail_once := false
	func has_google_callback() -> bool:
		return false
	func call_rpc(method: String, parameters: Dictionary = {}) -> Dictionary:
		if method != "game_player_city_ranking_v1":
			return {"ok":false}
		var city_filter: Variant = parameters.get("p_city")
		queries.append(city_filter)
		if delay:
			for frame in range(4):
				await get_tree().process_frame
		if fail_once:
			fail_once = false
			return {"ok":false}
		if city_filter != null:
			return {"ok":true,"data":{"rows":[],"me":null}}
		return {"ok":true,"data":{"rows":[{"rank":1,"nickname":"QA","city":"Грозный","taps":1234}],"me":{"rank":24,"taps":5}}}

class FixtureGame extends "res://main.gd":
	var ranking_client := RankingClient.new()
	func make_online_client() -> Node:
		return ranking_client

func _init() -> void:
	call_deferred("_test")

func pause_frames(count := 7) -> void:
	for frame in range(count):
		await process_frame

func _test() -> void:
	var profile := "Voz-Player-Rank-QA-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	assert(OS.get_user_data_dir().ends_with(profile))
	root.size = Vector2i(320,640)
	var game := FixtureGame.new()
	root.add_child(game)
	await process_frame
	if is_instance_valid(game.login_timer):
		game.login_timer.stop()
	game.game_unlocked = true
	game.city = game.CITIES[0]
	game.effects_enabled = false
	game.wizard_active = false
	game.show_screen(3)
	await pause_frames()
	var button := game.find_child("TapperPlayerRanking",true,false) as Button
	assert(is_instance_valid(button),"home ranking button")
	button.pressed.emit()
	await pause_frames()
	var board := game.find_child("PlayerCityRanking",true,false)
	assert(is_instance_valid(board),"ranking page")
	var rows := board.find_child("PlayerRankingRows",true,false) as VBoxContainer
	var own := board.find_child("PlayerRankingOwn",true,false) as Label
	var status := board.find_child("PlayerRankingStatus",true,false) as Label
	var chooser := board.find_child("PlayerRankingCity",true,false) as OptionButton
	assert(rows.get_child_count()==1 and own.text.contains("24"))
	assert(chooser.get_item_text(0)=="Все города" and chooser.item_count==game.CITIES.size()+1)
	assert(chooser.get_global_rect().end.x <= root.size.x)
	assert(game.ranking_client.queries==[null])
	game.ranking_client.delay = true
	chooser.select(1)
	chooser.item_selected.emit(1)
	chooser.select(2)
	chooser.item_selected.emit(2)
	await pause_frames(13)
	assert(game.ranking_client.queries==[null,game.CITIES[0],game.CITIES[1]])
	assert(rows.get_child_count()==0 and status.text.contains("пока нет"))
	game.ranking_client.fail_once = true
	chooser.select(0)
	chooser.item_selected.emit(0)
	await pause_frames()
	var retry := board.find_child("PlayerRankingRetry",true,false) as Button
	assert(retry.visible and rows.get_child_count()==0)
	retry.pressed.emit()
	await pause_frames()
	assert(not retry.visible and rows.get_child_count()==1)
	assert(game.handle_back_action())
	await pause_frames()
	assert(not is_instance_valid(board) and is_instance_valid(game.find_child("TapperPlayerRanking",true,false)))
	game.change_game_appearance(1)
	game.find_child("TapperPlayerRanking",true,false).pressed.emit()
	await pause_frames()
	var white_board := game.find_child("PlayerCityRanking",true,false)
	var first := white_board.find_child("PlayerRankingRows",true,false).get_child(0) as PanelContainer
	var primary := first.get_child(0).get_child(0) as Label
	var surface := first.get_theme_stylebox("panel") as StyleBoxFlat
	assert(surface.bg_color.get_luminance()>0.6 and primary.get_theme_color("font_color").get_luminance()<0.1)
	game.free()
	await process_frame
	print("PASS player city ranking UI: home, cities, retry, narrow viewport, back")
	quit()
