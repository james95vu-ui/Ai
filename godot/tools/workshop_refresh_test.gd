extends SceneTree

const GAME = preload("res://main.tscn")
const ACCOUNT := "00000000-0000-4000-8000-000000000081"
var failed := false

class WorkshopClient extends Node:
	var user_id := ACCOUNT
	var requests := 0
	var claimable := 0
	var fail_once := false
	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		if method != "game_personal_workshops_v1" or not payload.is_empty():
			return {"ok":false}
		requests += 1
		if fail_once:
			fail_once = false
			return {"ok":false}
		return {"ok":true,"data":{"enabled":true,"levels":[1],"upgrade_prices":[2500],
			"balance":100000,"daily_numerator":5800,"elapsed_seconds":requests,"claimable":claimable}}

func _init() -> void:
	run.call_deferred()

func check(ok: bool, detail: String) -> void:
	if not ok:
		failed = true
		push_error(detail)

func run() -> void:
	if not VisualPreview.active():
		quit(1)
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := WorkshopClient.new()
	game.add_child(client)
	game.online_client = client
	game.personal_wallet_status = "server"
	game.personal_wallet_account_id = ACCOUNT
	var content := VBoxContainer.new()
	game.add_child(content)
	await game.show_server_workshops(content)
	var collect := content.find_child("WorkshopCollect",true,false) as Button
	check(collect != null and collect.disabled,"At zero the collection button must be disabled")
	if collect == null:
		quit(1)
		return
	var panel: Node = content.get_child(0)
	client.fail_once = true
	await create_timer(5.2).timeout
	check(is_instance_valid(panel) and collect.disabled,"Status failure must not replace the panel")
	client.claimable = 1
	await create_timer(5.2).timeout
	check(client.requests == 3 and is_instance_valid(panel) and not collect.disabled,
		"One supercoin enables collection without reopening or replacing the panel")
	content.queue_free()
	await create_timer(5.2).timeout
	check(client.requests == 3,"Leaving the panel must stop status requests")
	game.queue_free()
	await process_frame
	if not failed:
		print("PASS workshop auto-refresh")
	quit(1 if failed else 0)
