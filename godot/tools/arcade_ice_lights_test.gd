extends SceneTree

const Puzzle := preload("res://ui/arcade_ice_lights.gd")
var emitted: Array[int] = []
var signal_count := 0

func _initialize() -> void:
	call_deferred("_run")

func _capture(moves: Array[int]) -> void:
	emitted.assign(moves)
	signal_count += 1

func _run() -> void:
	root.size = Vector2i(320, 640)
	var game := Puzzle.new()
	game.animations_enabled = false
	game.setup([1.0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	game.completed.connect(_capture)
	root.add_child(game)
	await process_frame
	assert(game.get_combined_minimum_size().x <= 320)
	assert(not game.try_move(-1) and not game.try_move(16))
	assert(game.try_move(0) and emitted == [0] and signal_count == 1)
	assert(not game.try_move(0) and signal_count == 1)
	var board := [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	game.setup(board)
	assert(game.try_move(3))
	assert(game._board == [1, 0, 1, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0])
	game.setup(board)
	for i in 200:
		assert(game.try_move(5))
	assert(not game.try_move(5) and game.move_history().size() == 200 and signal_count == 1)
	board[0] = 0.5
	game.setup(board)
	assert(not game.try_move(0) and game.move_history().is_empty())
	print("ICE LIGHTS: mobile sizing, neighbor rules, cap, validation and one-shot signal passed")
	quit()
