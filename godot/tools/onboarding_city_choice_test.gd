extends SceneTree

const PROFILE_ID := "e7d5699a-3470-4bdf-bc4c-e0d67809bb89"

class AuthFixture extends Node:
	var user_id := PROFILE_ID
	var refresh_token := ""
	var locked_city := ""
	var membership_ok := true
	var stats_ok := true
	var leaderboard_requests := 0

	func has_google_callback() -> bool:
		return false

	func call_rpc(name: String, _payload: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		await get_tree().process_frame
		if name == "city_my_progress":
			return {"ok": membership_ok, "data": [] if locked_city.is_empty() else [{"city_name":locked_city}]}
		if name == "city_leaderboard":
			leaderboard_requests += 1
			return {"ok":stats_ok,"data":[
				{"city_name":"Грозный","member_count":218,"online_count":22,"total_contribution":999999},
				{"city_name":"Урус-Мартан","member_count":124,"online_count":18,"total_contribution":999999},
				{"city_name":"Аргун","member_count":109,"online_count":12,"total_contribution":999999},
				{"city_name":"Шали","member_count":96,"online_count":9,"total_contribution":999999},
				{"city_name":"Гудермес","member_count":87,"online_count":8,"total_contribution":999999},
				{"city_name":"Курчалой","member_count":74,"online_count":7,"total_contribution":999999}
			]}
		return {"ok": false}

class GameFixture extends "res://main.gd":
	var auth := AuthFixture.new()

	func make_online_client() -> Node:
		return auth

func _initialize() -> void:
	call_deferred("_test")

func _require(test: bool, message: String) -> bool:
	if not test:
		push_error(message)
		quit(1)
	return test

func _test() -> void:
	var profile := "Vozrozhdenie-QA-CityChoice-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name", profile)
	if not _require(OS.get_user_data_dir().ends_with(profile), "Test profile not isolated"):
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	root.size = Vector2i(430,932)
	var game := GameFixture.new()
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	game.game_unlocked = true
	game.wizard_active = true
	game.wizard_step = 2
	game.render_wizard()
	for frame in range(5):
		await process_frame
	var page: Control = game.wizard_city_page
	var capture := "--capture-city-choice" in OS.get_cmdline_user_args()
	if not _require(is_instance_valid(page) and page.rows.get_child_count() == game.CITIES.size() and game.wizard_city == "" and page.choose.disabled, "Full city list and no implicit selection"):
		return
	if capture and not _require(game.get_viewport_rect().grow(1).encloses(page.choose.get_global_rect()), "City chooser primary button should be fully onscreen"):
		return
	if not _require((page.rows.get_child(0) as Button).accessibility_name == "Грозный", "Count sorting wrong"):
		return
	page._search("урус")
	if not _require(page.rows.get_child_count() == 1, "Search did not narrow cities"):
		return
	page.rows.get_child(0).pressed.emit()
	if not _require(game.wizard_city == "Урус-Мартан" and not page.choose.disabled, "City did not select"):
		return
	if capture:
		page._search("")
		await _capture("city-selection.png")
		page._search("урус")
	page.details.pressed.emit()
	await process_frame
	if not _require(page.detail_open and _contains_label(page, "Игроки по городам") and _contains_label(page, "124") and not _contains_label(page, "999999") and not _contains_label(page, "Вклад"), "Detail metrics not correct"):
		return
	if capture:
		await _capture("city-details.png")
	game.handle_back_action()
	if not _require(not page.detail_open and page.query == "урус" and game.auth.leaderboard_requests == 1, "Back should retain selection and filter without re-fetch"):
		return
	page.choose.pressed.emit()
	if not _require(game.wizard_step == 3 and game.wizard_city == "Урус-Мартан", "Confirmation did not proceed to existing final step"):
		return
	game.auth.locked_city = "Шали"
	game.auth.membership_ok = false
	game.wizard_choices = []
	game.wizard_step = 2
	game.render_wizard()
	for frame in range(5):
		await process_frame
	page = game.wizard_city_page
	if not _require(page.retry.visible and page.choose.disabled, "Unverified availability must block choosing"):
		return
	game.auth.membership_ok = true
	page.retry.pressed.emit()
	for frame in range(4):
		await process_frame
	if not _require(page.rows.get_child_count() == 1 and game.wizard_city == "Шали" and not page.retry.visible, "Existing member city must remain the only choice"):
		return
	page.set_statistics(null, false)
	if not _require(not page.choose.disabled and "недоступна" in page.status.text, "Missing statistics must not block an allowed city"):
		return
	print("PASS city search, sorting, explicit choice, stats chart, back, confirmation, retry, membership restriction")
	quit(0)

func _contains_label(root_node: Node, search: String) -> bool:
	if root_node is Label and search in root_node.text:
		return true
	for item in root_node.get_children():
		if _contains_label(item, search):
			return true
	return false
func _capture(name: String) -> void:
	for frame in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var folder := OS.get_environment("TEMP").path_join("voz-city-choice-review-20261216")
	DirAccess.make_dir_recursive_absolute(folder)
	var image := root.get_texture().get_image()
	if image == null or image.save_png(folder.path_join(name)) != OK:
		push_error("Screenshot not saved: "+name)
	else:
		print("Captured "+folder.path_join(name)+" size="+str(image.get_size()))