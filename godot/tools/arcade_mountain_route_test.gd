extends SceneTree

const Route = preload("res://ui/arcade_mountain_route.gd")
const BOARD = [
	2, 0, 4, 1, 0,
	1, 0, 0, 1, 1,
	1, 0, 4, 0, 3,
	0, 0, 1, 0, 0,
	0, 1, 0, 0, 0,
]
var receipts: Array = []
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_test")

func _require(condition: bool, detail: String) -> void:
	if not condition:
		failures.append(detail)
		push_error(detail)

func _test() -> void:
	var holder := Control.new()
	holder.size = Vector2(322, 880)
	root.add_child(holder)
	var route := Route.new()
	route.setup(BOARD)
	route.completed.connect(func(moves: Array[int]): receipts.append(moves))
	holder.add_child(route)
	route.size = holder.size
	await process_frame
	await process_frame
	_require(route.find_child("RouteBoard", true, false).get_combined_minimum_size().x <= holder.size.x, "Board fits a narrow mobile host")
	_require(route.find_child("RouteBoard", true, false).find_child("RouteTile00", true, false).accessibility_name.contains("старт"), "Keyboard and screen reader can identify the start")
	_require(not route.try_move(6) and not route.try_move(5) and not route.try_move(25), "Diagonal, wall and out-of-range moves are blocked")
	_require(route.move_history().is_empty(), "Invalid moves do not count")
	for next in [1, 6, 11, 12, 13]:
		_require(route.try_move(next), "Valid moves must work")
	_require(not route.try_move(14) and receipts.is_empty(), "Gate is locked before every beacon is collected")
	for next in [12, 7, 2, 7, 12, 13, 14]:
		_require(route.try_move(next), "Collect the remaining beacon and finish")
	_require(receipts.size() == 1 and receipts[0] == [1, 6, 11, 12, 13, 12, 7, 2, 7, 12, 13, 14], "Completion emits exact actual move indices once")
	_require(not route.try_move(13) and receipts.size() == 1, "The completed board is locked")
	route.setup(BOARD)
	_require(route.move_history().is_empty(), "Replaying clears prior moves")
	route.find_child("RouteBoard", true, false).find_child("RouteTile01", true, false).pressed.emit()
	_require(route.move_history() == [1], "A touch/button press moves to an adjacent tile")
	var tile_01 := route.find_child("RouteTile01", true, false) as Button
	var tile_02 := route.find_child("RouteTile02", true, false) as Button
	tile_01.grab_focus()
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_RIGHT
	route._input(key)
	_require(route.move_history() == [1, 2], "Arrow key moves on the same board")
	_require(root.gui_get_focus_owner() == tile_02, "After arrow movement, the visible keyboard focus follows the player tile")
	var close_button := Button.new()
	holder.add_child(close_button)
	close_button.grab_focus()
	key.keycode = KEY_LEFT
	route._input(key)
	_require(route.move_history() == [1, 2, 1] and root.gui_get_focus_owner() == close_button,
		"Route arrows never steal focus from the overlay close button")
	route.setup([2])
	_require(not route.try_move(1), "Malformed boards are safely disabled")
	holder.queue_free()
	await process_frame
	if failures.is_empty():
		print("PASS mountain route: legal moves, walls, locked gate, beacons, exact receipt, touch/keyboard, replay, narrow layout")
	quit(0 if failures.is_empty() else 1)
