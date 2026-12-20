extends SceneTree

const GAME := preload("res://main.tscn")
const EXPECTED_THEME := "res://ui/visual_refresh/theme.tres"
const EXPECTED_FONT := "res://ui/visual_refresh/fonts/RussoOne-Regular.ttf"

class DemoRank extends Node:
	var user_id := ""
	var city_calls := 0
	func call_rpc(method: String, _params: Dictionary = {}, _authenticated: bool = true) -> Dictionary:
		if method == "city_leaderboard":
			city_calls += 1
			return {"ok":true,"data":[{"city_name":"Demo","city_level":2,"member_count":10,"total_contribution":12345}]}
		return {"ok":false,"error":"Preview network disabled"}
	func ensure_session() -> Dictionary:
		return {"ok":false,"error":"Preview only"}

func _init() -> void:
	call_deferred("_test")

func _require(value: bool, message: String) -> bool:
	if not value:
		push_error(message)
		quit(1)
	return value

func _test() -> void:
	if not _require(VisualPreview.active(), "Run with -- --visual-preview only"):
		return
	if not _require(ProjectSettings.get_setting("gui/theme/custom_font", "") == EXPECTED_FONT,
			"Game-wide font must come from the packaged Russo One file"):
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var demo := DemoRank.new()
	game.add_child(demo)
	game.online_client = demo
	game.show_screen(0)
	await process_frame
	var marker := game.body.find_child("MapCityButton0",true,false) as Button
	if not _require(marker != null and marker.pressed.get_connections().size() > 0, "Map lost its city actions"):
		return
	game.show_screen(4)
	await process_frame
	if not _require(demo.city_calls == 1, "Ranking failed to request the existing result"):
		return
	var found_theme := false
	for node in game.body.get_children():
		if node is Control and node.theme != null and node.theme.resource_path == EXPECTED_THEME:
			found_theme = true
	if not _require(found_theme, "Ranking did not receive the live theme"):
		return
	game.open_profile(3)
	await process_frame
	if not _require(game.current == 8 and game.body.get_child_count() > 0, "Profile did not open"):
		return
	game.settings_page()
	await process_frame
	if not _require(is_instance_valid(game.settings_overlay), "Settings did not open"):
		return
	if not _require(game.settings_overlay.get("regular").resource_path == EXPECTED_FONT, "Settings font was not applied"):
		return
	game.close_settings()
	await process_frame
	if not _require(not is_instance_valid(game.settings_overlay), "Settings did not close"):
		return
	game.open_bottom_shop()
	await process_frame
	if not _require(game.shop_screen_open and game.shop_font().resource_path == EXPECTED_FONT, "Shop did not open with updated font"):
		return
	print("PASS live visual refresh: map actions, ranking data and theme, profile, settings close, and shop")
	quit(0)
