extends SceneTree

const GAME = preload("res://main.tscn")
const ACCOUNT := "00000000-0000-4000-8000-000000000071"
const RECIPIENT := "00000000-0000-4000-8000-000000000072"

class GiftClient extends Node:
	var user_id := ACCOUNT
	var calls: Array[Dictionary] = []
	var responses: Array[Dictionary] = []
	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true)})
		if responses.is_empty():
			return {"ok":false,"error":"network timeout"}
		return responses.pop_front()

func _init() -> void:
	call_deferred("_test")

func check(condition: bool, detail: String) -> bool:
	if not condition:
		push_error(detail)
		quit(1)
	return condition

func _test() -> void:
	if not VisualPreview.active():
		push_error("Run gift UI coverage with -- --visual-preview.")
		quit(1)
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := GiftClient.new()
	game.add_child(client)
	game.online_client = client
	game.personal_wallet_status = "server"
	game.personal_wallet_account_id = ACCOUNT
	game.personal_wallet_balance = 1200
	game.personal_wallet_balance_fresh = true
	game.personal_wallet_request_generation = 9
	game.coins = 777
	game.super_coins = 37
	game.open_personal_gift_page()
	await process_frame
	var recipient_edit: LineEdit = game.body.get_node("PersonalGiftRecipient")
	var amount_edit: LineEdit = game.body.get_node("PersonalGiftAmount")
	var status: Label = game.body.get_node("PersonalGiftStatus")
	recipient_edit.text = RECIPIENT
	amount_edit.text = "200"
	await game.submit_personal_gift(recipient_edit,amount_edit,status)
	if not check(client.calls.size()==1 and client.calls[0].method=="game_personal_wallet_gift_v1","Gift button must call only the server gift RPC"):
		return
	var nonce: String = client.calls[0].payload.p_request
	if not check(not nonce.is_empty() and game.personal_wallet_balance==1200 and game.coins==777 and game.super_coins==37,"Unconfirmed gift must not change any balance"):
		return
	game.queue_free()
	await process_frame
	game = GAME.instantiate()
	root.add_child(game)
	await process_frame
	client = GiftClient.new()
	game.add_child(client)
	game.online_client = client
	game.personal_wallet_status = "server"
	game.personal_wallet_account_id = ACCOUNT
	game.personal_wallet_balance = 1200
	game.personal_wallet_balance_fresh = true
	game.personal_wallet_request_generation = 9
	game.coins = 777
	game.super_coins = 37
	game.open_personal_gift_page()
	await process_frame
	recipient_edit = game.body.get_node("PersonalGiftRecipient")
	amount_edit = game.body.get_node("PersonalGiftAmount")
	status = game.body.get_node("PersonalGiftStatus")
	recipient_edit.text = RECIPIENT
	amount_edit.text = "200"
	client.responses.append({"ok":true,"data":{"enabled":true,"replayed":true,"recipient":RECIPIENT,"gross_amount":200,"fee_amount":10,"net_amount":190,"balance":1000}})
	await game.submit_personal_gift(recipient_edit,amount_edit,status)
	if not check(client.calls.size()==1 and client.calls[0].payload.p_request==nonce,"Retry after app recreation must reuse the persisted nonce for the exact recipient and amount"):
		return
	if not check(game.personal_wallet_balance==1000 and game.hud.text==game.personal_wallet_display_text(),"Confirmed gift refreshes the HUD from the server balance"):
		return
	if not check(game.coins==777 and game.super_coins==37 and status.text.contains("комиссия 10"),"Gift fee is reported without local coin or city-point mutation"):
		return
	var count_before := client.calls.size()
	recipient_edit.text = ACCOUNT
	await game.submit_personal_gift(recipient_edit,amount_edit,status)
	if not check(client.calls.size()==count_before and status.text.contains("самому себе"),"Self-gift is rejected in the UI before RPC"):
		return
	game.personal_wallet_status = "offline_active"
	recipient_edit.text = RECIPIENT
	await game.submit_personal_gift(recipient_edit,amount_edit,status)
	if not check(client.calls.size()==count_before and game.personal_wallet_balance==1000,"Offline account cannot send or fall back to the local balance"):
		return
	print("PASS personal gift UI: server-only flow, stable nonce retry, server balance refresh, fee display, self-gift and offline rejection")
	quit()
