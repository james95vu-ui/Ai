extends SceneTree

class PreviewGame extends "res://main.gd":
	func city_coming_soon() -> bool:
		return true

func _init() -> void:
	call_deferred("_test")

func _test() -> void:
	var scene := preload("res://main.tscn").instantiate()
	scene.set_script(PreviewGame)
	root.add_child(scene)
	await process_frame
	scene.city = scene.CITIES[0]
	scene.game_unlocked = true
	scene.wizard_active = false
	for route in [scene.show_screen.bind(1),scene.map_page,scene.city_page,scene.open_construction_page.bind("specialists"),scene.transfer_page,scene.open_profile_coin_exchange]:
		route.call()
		var view: Node = scene.body.find_child("CityComingSoon",true,false)
		if view == null or scene.body.find_child("ShiftPlan",true,false) != null or scene.body.find_child("CityCoinExchange",true,false) != null:
			push_error("A city entry point bypassed the coming-soon screen")
			quit(1)
			return
	var back := scene.body.find_child("CityComingSoonBack",true,false) as Button
	back.pressed.emit()
	await process_frame
	if scene.current != 3 or scene.body.find_child("CityComingSoon",true,false) != null:
		push_error("The preview could not return to the playable tap screen")
		quit(1)
		return
	print("PASS city tab, map, exchange, specialists and transfer are closed; tap screen stays available")
	quit()
