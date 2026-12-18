extends SceneTree

const GAME := preload("res://main.tscn")

class OfflineApi extends Node:
	var user_id := ""
	var ranking_online := false
	var ranking_attempts := 0
	func ensure_session() -> Dictionary:
		return {"ok":false,"error":"Preview network unavailable"}
	func call_rpc(_method: String, _params: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		if _method == "city_leaderboard":
			ranking_attempts += 1
			if ranking_online:
				return {"ok":true,"data":[{"city_name":"Проверочный город","city_level":2,"member_count":10,"total_contribution":12345}]}
		return {"ok":false,"error":"Preview network unavailable"}

func _init() -> void:
	call_deferred("_test")

func _require(value: bool, message: String) -> bool:
	if not value:
		push_error(message)
		quit(1)
	return value

func _settle() -> void:
	await process_frame
	await create_timer(0.30).timeout
	await RenderingServer.frame_post_draw

func _capture(folder: String, prefix: String, name: String) -> bool:
	var canvas := root.get_texture().get_image()
	return canvas != null and canvas.save_png(folder.path_join(prefix+"-"+name+".png")) == OK

func _test() -> void:
	if not _require(VisualPreview.active(), "Preview mode required"):
		return
	var folder := OS.get_environment("VOZ_QA_OUTPUT")
	if not _require(not folder.is_empty() and DirAccess.dir_exists_absolute(folder),"Set a QA output folder"):
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await _settle()
	var api := OfflineApi.new()
	game.add_child(api)
	game.online_client = api
	var prefix := str(root.size.x)+"x"+str(root.size.y)
	print("Mobile-sized preview ",prefix," logical=",game.get_viewport_rect().size)
	if not _require(root.size.x >= 360 and root.size.x <= 430,"Physical width outside test range"):
		return
	for tab: int in [3,0,1,2,4]:
		game.show_screen(tab)
		await _settle()
		if not _require(game.current == tab, "Did not open tab "+str(tab)):
			return
		var nav: Rect2 = game.nav_shell.get_global_rect()
		var view: Rect2 = game.get_viewport_rect().grow(1)
		if not _require(view.encloses(nav),"Bottom navigation spills outside logical viewport "+str(nav)):
			return
		if not _require(_capture(folder,prefix,"tab"+str(tab)),"Failed to capture app"):
			return
	var retry := game.body.find_child("RefreshButton",true,false) as Button
	var found_localized_error := false
	for candidate: Label in game.body.find_children("*","Label",true,false):
		if candidate.text.begins_with("Не удалось загрузить рейтинг."):
			found_localized_error = true
	if not _require(found_localized_error and retry != null and api.ranking_attempts == 1,"Ranking did not show localized offline retry"):
		return
	api.ranking_online = true
	retry.pressed.emit()
	await _settle()
	var found_city := false
	for candidate: Label in game.body.find_children("*","Label",true,false):
		if candidate.text == "Проверочный город":
			found_city = true
	if not _require(api.ranking_attempts == 2 and found_city,"Ranking did not recover after retry"):
		return
	game.open_profile(3)
	await _settle()
	var rank := game.body.find_child("ProfileRankTitle",true,false) as Label
	if not _require(rank != null and rank.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and rank.get_visible_line_count() == rank.get_line_count(),"Profile rank cannot fit all lines"):
		return
	if not _require(_capture(folder,prefix,"profile"),"Profile not rendered"):
		return
	game.settings_page()
	await _settle()
	if not _require(_capture(folder,prefix,"settings"),"Settings not rendered"):
		return
	game.close_settings()
	game.open_bottom_shop()
	await _settle()
	if not _require(_capture(folder,prefix,"shop"),"Shop not rendered"):
		return
	print("PASS mobile-sized app navigation and frames ",prefix)
	quit(0)
