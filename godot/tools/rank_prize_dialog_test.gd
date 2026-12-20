extends SceneTree

const ACTOR := "00000000-0000-4000-8000-000000000311"

class FixtureClient extends Node:
	var user_id := ACTOR
	var refresh_token := ""
	var claims := 0
	var settled := false
	func has_google_callback() -> bool:
		return false
	func call_rpc(method: String, data: Dictionary = {}) -> Dictionary:
		await get_tree().process_frame
		if method != "game_personal_rank_prize_v1":
			return {"ok":false}
		if not data.has("p_rank"):
			return {"ok":true,"data":{"ok":true,"rank_index":2,"reward_coins":0 if settled else 1250}}
		claims += 1
		if claims == 1:
			return {"ok":false,"error":"test disconnection"}
		settled = true
		return {"ok":true,"data":{"ok":true,"rank_index":2,"reward_coins":1250,"balance":26250}}

class FixtureGame extends "res://main.gd":
	var fixture := FixtureClient.new()
	var reward_sounds := 0
	var check_audio := false
	func play_reward_sound(amount: int = 1, replayed: bool = false) -> void:
		if check_audio:
			super.play_reward_sound(amount,replayed)
			return
		if amount > 0 and not replayed:
			reward_sounds += 1
	func make_online_client() -> Node:
		return fixture

func _init() -> void:
	call_deferred("_test")

func _require(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition

func _frames() -> void:
	for i in range(7):
		await process_frame

func _test() -> void:
	var profile := "Voz-Rank-Prize-QA-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	assert(OS.get_user_data_dir().ends_with(profile))
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	var game := FixtureGame.new()
	root.add_child(game)
	await process_frame
	if is_instance_valid(game.login_timer):
		game.login_timer.stop()
	game.game_unlocked = true
	game.personal_wallet_account_id = ACTOR
	game.personal_wallet_status = "server"
	game.personal_wallet_balance_fresh = true
	game.set_verified_personal_balance(25000)
	game.effects_enabled = false
	game.sound_on = false
	game.show_server_celebration()
	await _frames()
	game.show_server_celebration()
	await _frames()
	var dialog: Control = game.rank_dialog
	if not _require(is_instance_valid(dialog) and game.reward_sounds == 0,"Showing the rank window does not play the payout sound"):
		return
	var prize := dialog.find_child("RewardAmount",true,false) as Label
	var button := dialog.find_child("RewardContinue",true,false) as Button
	if not _require(prize != null and prize.text == "+1 250 монет" and button.text == "Получить" and dialog.find_child("RewardDetail",true,false) == null,
			"The online rank dialog shows the quoted reward and claim action, without the confirmation label"):
		return
	button.pressed.emit()
	button.pressed.emit()
	await _frames()
	if not _require(game.fixture.claims == 1 and game.reward_sounds == 0 and game.personal_wallet_balance == 25000 and dialog == game.rank_dialog and button.text == "Повторить",
			"Connection failure keeps the reward open and never credits locally"):
		return
	button.pressed.emit()
	await _frames()
	if not _require(game.fixture.claims == 2 and game.reward_sounds == 1 and game.personal_wallet_balance == 26250 and not is_instance_valid(game.rank_dialog),
			"Only successful server settlement updates the balance"):
		return
	game.show_server_celebration()
	await _frames()
	if not _require(not is_instance_valid(game.rank_dialog),"A settled rank never reopens"):
		return
	game.check_audio = true
	var player: AudioStreamPlayer = game.reward_audio
	if not _require(player.stream.get_length() > 0.50 and player.stream.get_length() < 0.55 and player.stream != game.click_audio.stream,
			"The reward has its own short sound"):
		return
	game.play_reward_sound(1250)
	if not _require(not player.playing,"Muted account does not play reward audio"):
		return
	game.sound_on = true
	game.play_reward_sound(0)
	game.play_reward_sound(1250,true)
	if not _require(not player.playing,"Zero payment and replay are silent"):
		return
	game.play_reward_sound(1250)
	if not _require(player.playing,"Successful payment plays the reward sound"):
		return
	game.effects_volume = 0
	game.update_effects_volume()
	if not _require(not player.playing,"Setting effects volume to zero immediately stops the sound"):
		return
	print("PASS rank prize: exact reward, claim, retry, no double credit, audio and mute")
	quit()
