extends SceneTree

const GAME := preload("res://main.tscn")
const DIALOG := preload("res://ui/cloud_conflict_dialog.gd")

func _init() -> void:
	call_deferred("_test")

func _touch(at: Vector2, down: bool, cancelled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = at
	event.pressed = down
	event.canceled = cancelled
	root.push_input(event, true)

func _test() -> void:
	if not VisualPreview.active():
		quit(99)
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	game.show_screen(3)
	await process_frame
	if not is_instance_valid(game.tap_btn):
		push_error("Tap target missing")
		quit(99)
		return
	var choices := {"Загрузить из облака":"cloud","Оставить это устройство":"local"}
	for caption: String in choices:
		var dialog := DIALOG.new()
		game.add_child(dialog)
		game.cloud_conflict_dialog = dialog
		dialog.setup({"nickname":"Demo","coins":500},{"nickname":"Demo","coins":400})
		var selected: Array[String] = []
		dialog.selected.connect(func(answer: String): selected.append(answer))
		dialog.choose("later")
		if dialog.options.size() != 2 or not selected.is_empty():
			push_error("The save dialog must require one of the two save choices")
			quit(1)
			return
		await process_frame
		var button: Button
		for candidate: Button in dialog.panel.find_children("*","Button",true,false):
			if candidate.text == caption:
				button = candidate
		if not is_instance_valid(button):
			push_error("Missing selection control")
			quit(99)
			return
		var point := button.get_global_transform_with_canvas() * (button.size / 2.0)
		var underlying := game.tap_btn as Control
		var rel := underlying.get_global_transform_with_canvas().affine_inverse() * point
		var parent_space: Vector2 = underlying.get_parent().get_global_transform_with_canvas().affine_inverse() * point
		underlying.position = parent_space - underlying.size / 2.0
		rel = underlying.get_global_transform_with_canvas().affine_inverse() * point
		if not Rect2(Vector2.ZERO, underlying.size).has_point(rel):
			push_error("Could not place game input under the dialog")
			quit(99)
			return
		var before := int(game.coins)
		_touch(point, true)
		_touch(point, false, true)
		if not selected.is_empty():
			push_error("Canceled touch selected a save")
			quit(1)
			return
		_touch(Vector2(5,5), true)
		_touch(point, false)
		if not selected.is_empty():
			push_error("Touch starting outside the button selected a save")
			quit(1)
			return
		_touch(point, true)
		_touch(point, false)
		if selected != [choices[caption]]:
			push_error("Selection not delivered to save dialog: "+str(choices[caption])+" (tapper balance change "+str(int(game.coins)-before)+")")
			quit(1)
			return
		if int(game.coins) != before:
			push_error("Game awarded coins for a modal tap")
			quit(1)
			return
		dialog.queue_free()
		game.cloud_conflict_dialog = null
		await process_frame
	game.queue_free()
	await process_frame
	await process_frame
	print("PASS cloud save choices: native touch, canceled/outside touch, no underlying tap")
	quit(0)
