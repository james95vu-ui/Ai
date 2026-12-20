extends SceneTree

const DIALOG := preload("res://ui/cloud_conflict_dialog.gd")

func _init() -> void:
	call_deferred("_test")

func _key(code: Key, shift := false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.shift_pressed = shift
		event.pressed = down
		root.push_input(event, true)

func _test() -> void:
	var behind := Button.new()
	behind.text = "Underlying control"
	root.add_child(behind)
	behind.grab_focus()
	var dialog := DIALOG.new()
	root.add_child(dialog)
	dialog.setup({"nickname":"Demo"},{"nickname":"Demo"})
	await process_frame
	var cloud := dialog.options["cloud"] as Button
	var local := dialog.options["local"] as Button
	if root.gui_get_focus_owner() != cloud:
		_fail("Opening save choices left keyboard focus outside the modal")
		return
	if cloud.get_theme_stylebox("focus") == cloud.get_theme_stylebox("normal"):
		_fail("Focused save choice is visually identical to the inactive button")
		return
	_key(KEY_TAB)
	if root.gui_get_focus_owner() != local:
		_fail("Tab did not move to the second save choice")
		return
	_key(KEY_TAB)
	if root.gui_get_focus_owner() != cloud:
		_fail("Tab escaped the save choices instead of wrapping")
		return
	_key(KEY_TAB, true)
	if root.gui_get_focus_owner() != local:
		_fail("Reverse Tab escaped the save choices")
		return
	var selected: Array[String] = []
	dialog.selected.connect(func(answer: String): selected.append(answer))
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	if selected != ["local"]:
		_fail("Keyboard activation didn't emit exactly the focused save choice")
		return
	print("PASS cloud save picker: visible focus, forward/backward Tab containment, one keyboard choice")
	quit(0)

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
