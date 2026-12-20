extends SceneTree
const Pairs = preload("res://ui/arcade_snow_pairs.gd")
var traces: Array = []
func _initialize() -> void:
	call_deferred("_run")

func require(ok: bool, why: String) -> bool:
	if not ok:
		push_error(why)
		quit(1)
	return ok

func _run() -> void:
	var game := Pairs.new()
	game.setup([0,0,1,1,2,2,3,3,4,4,5,5])
	root.add_child(game)
	game.size = Vector2(350, 720)
	await process_frame
	if not require(game._cards[0].size.x <= 95 and game._cards[0].size.x >= 42, "Cards fit a narrow 350px panel"): return
	game.size.x = 630
	await process_frame
	if not require(game._cards[0].size.x > 130 and game._cards[0].size.y <= 110, "Cards remain readable on a wide panel"): return
	if not require(game._cards.size() == 12 and game._grid.columns == 4,"4x3 board"): return
	game.completed.connect(func(moves: Array[int]): traces.append(moves))
	for id in [0,0,2,4]:
		game._cards[id].pressed.emit()
	if not require(game._moves == [0,2] and game._locked,"Invalid re-click or input during mismatch"): return
	await create_timer(0.7).timeout
	if not require(not game._locked and game._first == -1 and not game._card_icons[0].visible,"Mismatch clears both faces"): return
	for id in range(12):
		game._cards[id].pressed.emit()
	game._cards[1].pressed.emit()
	if not require(traces.size() == 1 and traces[0] == [0,2,0,1,2,3,4,5,6,7,8,9,10,11],"Completion includes only real pairs once"): return
	if not require(game._counter.text == "7" and game._pair_count.text == "6 / 6","Correct move count and win state"): return
	game.setup([0,1,2])
	if not require(game._cards[0].disabled and game._moves.is_empty(),"Reject invalid board"): return
	game.setup([0,0,1,1,2,2,3,3,4,4,5,5])
	game._cards[0].pressed.emit()
	game._cards[2].pressed.emit()
	game.setup([0,0,1,1,2,2,3,3,4,4,5,5])
	game._cards[4].pressed.emit()
	await create_timer(0.7).timeout
	if not require(game._first == 4,"Old mismatch cannot clear a new round"): return
	print("PASS: setup before and after ready, mismatch, re-click, win trace and reset race")
	quit()
