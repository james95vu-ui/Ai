extends SceneTree

const GAME := preload("res://main.tscn")
const PANEL := preload("res://online/panel.gd")

class NoSession extends Node:
	func ensure_session() -> Dictionary:
		return {"ok": false, "error": "Login required"}

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var qa_dir := "Vozrozhdenie-QA-Google-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name", qa_dir)
	if not OS.get_user_data_dir().ends_with(qa_dir):
		push_error("Isolated profile unavailable")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	game.game_unlocked = true
	game.SAVE_FILE = ""
	if not is_instance_valid(game.login_timer):
		game.login_timer = Timer.new()
		game.add_child(game.login_timer)
	game.login_timer.stop()
	var unavailable := NoSession.new()
	game.add_child(unavailable)
	var panel := PANEL.new()
	game.body.add_child(panel)
	panel.configure(unavailable, game, "connect")
	await process_frame
	for entry in panel.results.get_children():
		if entry is Button and entry.text == "Войти через Google":
			entry.pressed.emit()
			await process_frame
			if not game.game_unlocked and is_instance_valid(game.login_button) and not game.login_timer.is_stopped():
				print("PASS Windows online panel recovers Google login and starts callback timer")
				quit(0)
				return
	push_error("Online panel did not recover Google login")
	quit(1)