extends SceneTree

const ACTOR := "00000000-0000-4000-8000-000000000311"

class RankingClient extends Node:
	var user_id := ACTOR
	var refresh_token := ""
	var queries: Array = []
	var delay := false
	var fail_once := false
	var single_city := false
	var live_revision := 0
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
		if city_filter != null and city_filter != "Грозный":
			return {"ok":true,"data":{"rows":[],"me":null}}
		var players := ["Аслан","Магомед","Адам","Иса","Тимур","Мансур","Муса","Рамзан","Хасан","Билал"]
		var towns := ["Грозный","Аргун","Шали","Урус-Мартан","Гудермес"]
		var result: Array = []
		for i in range(20 if city_filter == null else (1 if single_city else 6)):
			var player_index := (1-i) if i < 2 and live_revision > 0 else i
			var nickname: String = players[player_index%players.size()]
			if player_index >= players.size():
				nickname += "2"
			var points := 148520-i*7851
			if i == 0 and live_revision > 0:
				points = 148900 if live_revision == 1 else 149100
			result.append({"rank":i+1,"nickname":nickname,"city":towns[player_index%towns.size()] if city_filter == null else city_filter,"taps":points})
		var mine := {"rank":(36 if live_revision > 0 else 37) if city_filter == null else 7,"taps":54270}
		return {"ok":true,"data":{"rows":result,"me":mine}}

class FixtureGame extends "res://main.gd":
	var ranking_client := RankingClient.new()
	func make_online_client() -> Node:
		return ranking_client

func _init() -> void:
	call_deferred("_test")

func pause_frames(count := 7) -> void:
	for frame in range(count):
		await process_frame

func check(passed: bool, message: String) -> bool:
	if not passed:
		push_error(message)
		quit(1)
	return passed

func capture(name: String) -> void:
	var folder := OS.get_environment("VOZ_QA_OUTPUT")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	await create_timer(0.20).timeout
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame == null or frame.save_png(folder.path_join(name)) != OK:
		push_error("Ranking capture failed: "+name)
		quit(1)

func _test() -> void:
	var profile := "Voz-Player-Rank-QA-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	assert(OS.get_user_data_dir().ends_with(profile))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(320,640) if DisplayServer.get_name() == "headless" else Vector2i(430,900)
	var game := FixtureGame.new()
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	if is_instance_valid(game.login_timer):
		game.login_timer.stop()
	game.game_unlocked = true
	game.city = game.CITIES[0]
	game.effects_enabled = false
	game.wizard_active = false
	game.change_game_appearance(2)
	game.show_screen(3)
	await pause_frames()
	var button := game.find_child("TapperPlayerRanking",true,false) as Button
	if not check(is_instance_valid(button),"home ranking button"):
		return
	var mini := game.find_child("TapperRankMini",true,false) as Control
	if not check(is_instance_valid(mini) and mini.cards.size() == 3 and mini.cards.has("аслан|Грозный"),"Tapper shows three real ranking leaders"):
		return
	var leading: Dictionary = mini.cards["аслан|Грозный"]
	var fold := mini.find_child("TapperRankMiniFold",true,false) as Button
	if not check(is_instance_valid(fold) and leading.cup.texture != null and leading.score.text == game.format_number(148520),"Each real leader has a cup and a confirmed score"):
		return
	game.effects_enabled = true
	mini.idle_left = 0.0
	await pause_frames(6)
	if not check(leading.cup.position.y < 3.0 and leading.title.position.y < 3.0,"Idle bounce moves both the trophy and nickname"):
		return
	game.effects_enabled = false
	fold.pressed.emit()
	await pause_frames(4)
	if not check(not mini.clip_view.visible and mini.clock.is_stopped(),"Bottom arrow collapses the podium and pauses polling"):
		return
	fold.pressed.emit()
	await pause_frames(7)
	if not check(mini.clip_view.visible and mini.cards.size() == 3 and mini.clock.wait_time <= 3.0,"Bottom arrow reopens the podium and resumes live polling"):
		return
	if not check(mini.get_global_rect().position.y >= button.get_global_rect().end.y and mini.get_global_rect().size.x <= button.get_global_rect().size.x+9.0,"Compact leaders sit directly beneath the ranking button"):
		return
	await capture("tapper-leading-three.png")
	game.ranking_client.delay = true
	button.pressed.emit()
	await pause_frames(2)
	var cached_board := game.find_child("PlayerCityRanking",true,false) as Control
	if not check(is_instance_valid(cached_board) and cached_board.find_child("PlayerRankingRows",true,false).get_child_count() == 17,"Full table opens from the tapper snapshot immediately while server response is delayed"):
		return
	await pause_frames(10)
	game.ranking_client.delay = false
	game.ranking_client.queries = [null]
	var board := game.find_child("PlayerCityRanking",true,false) as Control
	if not check(is_instance_valid(board),"ranking page"):
		return
	var rows := board.find_child("PlayerRankingRows",true,false) as VBoxContainer
	var own := board.find_child("PlayerRankingOwn",true,false) as Label
	var status := board.find_child("PlayerRankingStatus",true,false) as Label
	var chooser := board.find_child("PlayerRankingCity",true,false) as Button
	var podium := board.find_child("PlayerRankingPodium",true,false) as HBoxContainer
	var scrolling := board.find_child("PlayerRankingScroll",true,false) as ScrollContainer
	var dark_image := board.get_node("PlayerRankingBackdrop") as TextureRect
	if not check(podium.get_child_count() == 3 and rows.get_child_count() == 17 and own.text == "#37" and game.ranking_client.queries == [null] and dark_image.texture.resource_path.ends_with("dark.webp"),"Global podium, top 20 and player outside the top"):
		return
	var winner := podium.get_node("PlayerRankingPodiumPlace1") as Control
	var runner := podium.get_node("PlayerRankingPodiumPlace2") as Control
	if not check(winner.size.y > runner.size.y+14 and winner.global_position.y < runner.global_position.y and winner.size.x >= runner.size.x,
			"The larger centered winner and lower side cards match the reference proportions"):
		return
	var medal := winner.find_child("PlayerRankingMedalArt",true,false) as TextureRect
	var silver := runner.find_child("PlayerRankingMedalArt",true,false) as TextureRect
	var panel_image_dark := (rows.get_child(0).get_theme_stylebox("panel") as StyleBoxTexture).texture.get_image()
	if not check(medal.texture.resource_path.ends_with("medal.webp") and silver.material is ShaderMaterial
			and panel_image_dark.get_pixel(80,42) != panel_image_dark.get_pixel(90,42),
			"Volumetric medal art and actual brushed variation are present"):
		return
	var clock := board.get_node_or_null("PlayerRankingLiveTimer") as Timer
	if not check(is_instance_valid(clock) and clock.wait_time <= 3.0,"Ranking refreshes automatically while the page is open"):
		return
	clock.stop()
	game.ranking_client.fail_once = true
	var calls_before := game.ranking_client.queries.size()
	clock.start(0.04)
	await create_timer(0.12).timeout
	clock.stop()
	if not check(game.ranking_client.queries.size() == calls_before+1,"An elapsed clock fetches a fresh ranking without input"):
		return
	if not check(rows.get_child_count() == 17 and own.text == "#37","Temporary refresh failure keeps the last confirmed board"):
		return
	game.ranking_client.live_revision = 1
	game.effects_enabled = true
	clock.timeout.emit()
	await pause_frames(8)
	clock.stop()
	var live_winner := podium.get_node("PlayerRankingPodiumPlace1") as Control
	var winner_count := live_winner.find_child("PlayerRankingPoints",true,false) as Label
	var winner_slot_motion = live_winner.get_meta("rank_slide") if live_winner.has_meta("rank_slide") else null
	if not check(own.text == "#36" and is_instance_valid(winner_count) and winner_count.get_meta("confirmed_taps",0) == 148900 and winner_slot_motion is Tween,"One server response swaps places and animates the new winner"):
		return
	if not check(game.panel_snow.z_index > board.z_index and game.panel_snow.draw_flakes.size() == 64,"Moving snow remains above the ranking when effects are on"):
		return
	await create_timer(0.65).timeout
	if not check(winner_count.text == game.format_number(148900),"Tween lands on the exact confirmed tap count"):
		return
	game.ranking_client.live_revision = 2
	game.effects_enabled = false
	clock.timeout.emit()
	await pause_frames(6)
	clock.stop()
	if not check(podium.get_node("PlayerRankingPodiumPlace1") == live_winner and winner_count.text == game.format_number(149100),"Count-only refresh updates the card in place and respects disabled effects"):
		return
	game.ranking_client.live_revision = 0
	clock.timeout.emit()
	await pause_frames(6)
	clock.stop()
	game.ranking_client.queries = [null]
	var own_y := own.global_position.y
	scrolling.scroll_vertical = 250
	await pause_frames()
	if not check(own.global_position.y == own_y and chooser.get_global_rect().end.x <= root.size.x,"Player row is pinned and controls fit a narrow screen"):
		return
	scrolling.scroll_vertical = 0
	await pause_frames()
	await capture("rating-dark.png")
	chooser.pressed.emit()
	await pause_frames()
	var picker := board.get_node("PlayerRankingCityPicker") as Control
	var query := picker.find_child("PlayerRankingCitySearch",true,false) as LineEdit
	var confirm := picker.find_child("PlayerRankingCityApply",true,false) as Button
	var first := picker.find_child("PlayerRankingCityOption1",true,false) as Button
	if not check(is_instance_valid(first) and is_instance_valid(confirm) and confirm.get_global_rect().end.y <= root.size.y,"Scrollable picker with accessible action"):
		return
	await capture("rating-city-picker.png")
	query.text = "гроз"
	query.text_changed.emit(query.text)
	await pause_frames()
	first = picker.find_child("PlayerRankingCityOption1",true,false) as Button
	if not check(picker.find_child("PlayerRankingCityOption2",true,false)==null and is_instance_valid(first),"Search filters the real city list"):
		return
	first.pressed.emit()
	if not check(game.ranking_client.queries.size() == 1,"No server request until choosing Show ranking"):
		return
	confirm.pressed.emit()
	await pause_frames()
	if not check(game.ranking_client.queries == [null,game.CITIES[0]] and own.text == "#7" and rows.get_child_count() == 3 and chooser.text.begins_with("Грозный"),"City selection changes both the table and personal place"):
		return
	await capture("rating-city-dark.png")
	game.ranking_client.single_city = true
	board.call("read_board")
	await pause_frames()
	var vacant := podium.get_node("PlayerRankingPodiumPlace2") as Control
	var has_vacancy := false
	for label in vacant.find_children("*","Label",true,false):
		has_vacancy = has_vacancy or label.text == "Свободно"
	if not check(podium.get_child_count()==3 and rows.get_child_count()==0 and has_vacancy,
			"A city with one player keeps the decorated three-slot layout without invented scores"):
		return
	game.ranking_client.single_city = false
	chooser.pressed.emit()
	await pause_frames()
	if not check(game.handle_back_action(),"Back closes the picker first"):
		return
	await pause_frames()
	if not check(board.get_node_or_null("PlayerRankingCityPicker") == null and is_instance_valid(board),"Closing the city picker keeps the ranking open"):
		return
	game.ranking_client.delay = true
	board.call("select_city",2)
	if not check(podium.get_child_count() == 3 and rows.get_child_count() == 3 and rows.get_child(0).name.begins_with("PlayerRankingPlaceholder"),"An uncached city keeps the decorative layout visible without another city's scores"):
		return
	board.call("select_city",3)
	await pause_frames(13)
	if not check(game.ranking_client.queries.slice(-2) == [game.CITIES[1],game.CITIES[2]] and rows.get_child_count()==0 and status.text.contains("пока нет"),"Rapid changes keep the latest selection and empty state"):
		return
	game.ranking_client.fail_once = true
	board.call("select_city",4)
	await pause_frames()
	var retry := board.find_child("PlayerRankingRetry",true,false) as Button
	if not check(retry.visible and rows.get_child_count()==3,"A cold network failure exposes retry without blanking the table"):
		return
	retry.pressed.emit()
	await pause_frames()
	if not check(not retry.visible and rows.get_child_count()==0,"Retry shows the server's confirmed empty state"):
		return
	game.ranking_client.fail_once = true
	board.call("select_city",0)
	if not check(rows.get_child_count()==17,"Previously visited filter opens from cache immediately"):
		return
	await pause_frames()
	if not check(not retry.visible and rows.get_child_count()==17,"Cached results survive an unsuccessful background request"):
		return
	if not check(game.handle_back_action(),"Back closes the ranking"):
		return
	await pause_frames()
	if not check(not is_instance_valid(board) and is_instance_valid(game.find_child("TapperPlayerRanking",true,false)),"Back returns to home"):
		return
	var new_mini := game.find_child("TapperRankMini",true,false) as Control
	game.ranking_client.live_revision = 1
	game.effects_enabled = true
	new_mini.clock.timeout.emit()
	await pause_frames(9)
	var mini_leader: Dictionary = new_mini.cards["магомед|Аргун"]
	if not check(mini_leader.slot == 0 and mini_leader.points == 148900 and mini_leader.has("motion"),"Mini cards cross over when the server confirms the new leader"):
		return
	var second: Dictionary = new_mini.cards["аслан|Грозный"]
	if not check(second.slot == 1 and second.has("motion") and mini_leader.frame.position.y > 3.0 and second.frame.position.y < 37.0 and mini_leader.shown_points > 140669 and mini_leader.shown_points < 148900,"Swapping leaders visibly cross between vertical rows instead of jumping to the destination"):
		return
	await create_timer(0.52).timeout
	if not check(is_equal_approx(mini_leader.frame.position.y,3.0) and is_equal_approx(second.frame.position.y,37.0) and mini_leader.score.text == game.format_number(148900),"Vertical arc settles each nickname at its server position"):
		return
	game.effects_enabled = false
	game.ranking_client.live_revision = 0
	game.change_game_appearance(1)
	game.find_child("TapperPlayerRanking",true,false).pressed.emit()
	await pause_frames()
	var white_board := game.find_child("PlayerCityRanking",true,false)
	var light_image := white_board.get_node("PlayerRankingBackdrop") as TextureRect
	var first_row := white_board.find_child("PlayerRankingRows",true,false).get_child(0) as PanelContainer
	var primary := first_row.get_child(0).get_child(0).get_child(0) as Label
	var surface := first_row.get_theme_stylebox("panel") as StyleBoxTexture
	var panel_image := surface.texture.get_image()
	if not check(light_image.texture.resource_path.ends_with("light.webp") and panel_image.get_pixel(panel_image.get_width()/2,panel_image.get_height()/2).get_luminance()>0.6 and primary.get_theme_color("font_color").get_luminance()<0.1,
			"Light theme uses a separate image and readable dark ink"):
		return
	await capture("rating-light.png")
	game.free()
	await process_frame
	print("PASS player city ranking UI: podium, searchable city picker, pinned place, two backgrounds, animated and collapsible mini podium, warm and cold cache, motion, snowfall, retry and back")
	quit()
