extends SceneTree

const GAME = preload("res://main.tscn")
const ACCOUNT_A := "00000000-0000-4000-8000-000000000081"
const ACCOUNT_B := "00000000-0000-4000-8000-000000000082"
const SELLER := "00000000-0000-4000-8000-000000000083"
const OFFER := "00000000-0000-4000-8000-000000000084"

class MarketClient extends Node:
	var user_id := ACCOUNT_A
	var calls: Array[Dictionary] = []
	var balance := 10000
	var materials := 2
	var offers: Array[Dictionary] = []
	var fail_next_action := false
	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true)})
		if method == "game_personal_material_market_status_v1":
			return {"ok":true,"data":{"enabled":true,"source":"server_personal_material_market_v1","balance":balance,"materials":materials,"buy_price_per_material":12,"offers":offers.duplicate(true)}}
		if method != "game_personal_material_market_action_v1":
			return {"ok":false,"error":"unexpected RPC"}
		if fail_next_action:
			fail_next_action=false
			return {"ok":false,"error":"network timeout"}
		var action := str(payload.get("p_action",""))
		var quantity_value: Variant = payload.get("p_materials",0)
		var gross_value: Variant = payload.get("p_gross",0)
		var quantity := int(quantity_value) if quantity_value != null else 0
		var gross := int(gross_value) if gross_value != null else 0
		var result := {"ok":true,"data":{"enabled":true,"source":"server_personal_material_market_v1","action":action,"balance":balance,"materials":materials,"quantity":quantity,"gross":gross,"fee":13,"net":187,"offer_id":OFFER}}
		if action == "purchase":
			balance -= quantity*12
			materials += quantity
		elif action == "offer":
			offers.append({"id":OFFER,"buyer":user_id,"seller":str(payload.get("p_subject","")),"materials":quantity,"gross":gross,"state":"open"})
		elif action == "accept":
			for offer in offers:
				if str(offer.get("id","")) == str(payload.get("p_subject","")):
					offer.state="accepted"
		elif action == "cancel":
			for offer in offers:
				if str(offer.get("id","")) == str(payload.get("p_subject","")):
					offer.state="cancelled"
		result.data.balance=balance
		result.data.materials=materials
		return result

func _init() -> void:
	call_deferred("_test")

func check(condition: bool, detail: String, failures: Array[String]) -> void:
	if not condition:
		failures.append(detail)

func last_action_call(client: MarketClient) -> Dictionary:
	for index in range(client.calls.size()-1,-1,-1):
		if client.calls[index].get("method","") == "game_personal_material_market_action_v1":
			return client.calls[index]
	return {}

func _test() -> void:
	if not VisualPreview.active():
		push_error("Run material market UI coverage with -- --visual-preview.")
		quit(1)
		return
	var failures: Array[String] = []
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := MarketClient.new()
	game.add_child(client)
	game.online_client=client
	game.server_manager_income_active=true
	game.personal_wallet_status="server"
	game.personal_wallet_account_id=ACCOUNT_A
	game.personal_wallet_balance=10000
	game.personal_wallet_balance_fresh=true
	game.personal_wallet_request_generation=3
	game.coins=777
	game.super_coins=41
	game.open_personal_material_market_page()
	await process_frame
	check(game.personal_material_market_fresh and game.personal_material_quantity==2,"Market inventory comes from the server status RPC",failures)
	check(game.body.get_node_or_null("PersonalMaterialPurchaseQuantity")!=null and game.body.get_node_or_null("PersonalMaterialOffers")!=null,"Profile exposes the purchase and offers controls",failures)
	var purchase:=game.body.get_node("PersonalMaterialPurchaseQuantity") as LineEdit
	var status:=game.body.get_node("PersonalMaterialStatus") as Label
	purchase.text="2"
	client.fail_next_action=true
	await game.submit_personal_material_purchase(purchase,status)
	var first:Dictionary=last_action_call(client)
	var nonce:=str(first.payload.get("p_request",""))
	check(first.method=="game_personal_material_market_action_v1" and str(first.payload.get("p_action",""))=="purchase" and int(first.payload.get("p_materials",0))==2,"Purchase button calls the server action with quantity only",failures)
	check(not nonce.is_empty() and game.coins==777 and game.super_coins==41 and game.personal_wallet_balance==10000,"Network uncertainty does not change local or server-displayed balance",failures)
	check(not game.personal_material_market_fresh and not game.personal_wallet_balance_fresh,"Timed-out action marks server data stale",failures)
	game.personal_wallet_status="server"
	game.personal_wallet_balance_fresh=true
	await game.refresh_personal_material_market_status()
	await game.submit_personal_material_purchase(purchase,status)
	var retry:Dictionary=last_action_call(client)
	check(str(retry.payload.get("p_request",""))==nonce,"Retry reuses the same persisted nonce for identical terms",failures)
	check(game.personal_wallet_balance==9976 and game.personal_material_quantity==4,"Confirmed purchase refreshes server balance and inventory",failures)
	check(game.coins==777 and game.super_coins==41,"Purchase never touches local coins or city points",failures)
	var seller_edit:=game.body.get_node("PersonalMaterialSeller") as LineEdit
	var offer_quantity:=game.body.get_node("PersonalMaterialOfferQuantity") as LineEdit
	var offer_gross:=game.body.get_node("PersonalMaterialOfferGross") as LineEdit
	seller_edit.text=SELLER
	offer_quantity.text="2"
	offer_gross.text="200"
	await game.submit_personal_material_offer(seller_edit,offer_quantity,offer_gross,status)
	var offer_call:Dictionary=last_action_call(client)
	check(str(offer_call.payload.get("p_action",""))=="offer" and str(offer_call.payload.get("p_subject",""))==SELLER and int(offer_call.payload.get("p_gross",0))==200,"Offer creation sends the seller and gross terms for server validation",failures)
	check(game.personal_material_offers.size()==1 and game.personal_material_offers[0].id==OFFER,"Offer list refreshes from server response",failures)
	var visible_buttons: Array[String]=[]
	for child in (game.body.get_node("PersonalMaterialOffers") as VBoxContainer).get_children():
		if child is Button:
			visible_buttons.append(child.text)
	check("Cancel offer" in visible_buttons and "Accept offer" not in visible_buttons,"Buyer can cancel their own offer but cannot accept it",failures)
	await game.submit_personal_material_offer_action("cancel",OFFER)
	var cancel_call:Dictionary=last_action_call(client)
	check(str(cancel_call.payload.get("p_action",""))=="cancel" and str(cancel_call.payload.get("p_subject",""))==OFFER,"Buyer cancellation uses the server action",failures)
	game.personal_wallet_status="offline_active"
	var before:=client.calls.size()
	await game.submit_personal_material_purchase(purchase,status)
	check(client.calls.size()==before and game.personal_wallet_balance==9976 and game.personal_material_quantity==4,"Offline activated account cannot use local wallet or material fallback",failures)
	client.offers[0]["state"]="open"
	client.user_id=SELLER
	game.load_server_manager_income_activation(SELLER)
	game.server_manager_income_active=true
	game.personal_wallet_status="server"
	game.personal_wallet_balance_fresh=true
	await game.open_personal_material_market_page()
	visible_buttons.clear()
	for child in (game.body.get_node("PersonalMaterialOffers") as VBoxContainer).get_children():
		if child is Button:
			visible_buttons.append(child.text)
	check("Accept offer" in visible_buttons and "Cancel offer" in visible_buttons,"Seller sees accept and cancel actions for the server offer",failures)
	await game.submit_personal_material_offer_action("accept",OFFER)
	var accept_call:Dictionary=last_action_call(client)
	check(str(accept_call.payload.get("p_action",""))=="accept" and str(accept_call.payload.get("p_subject",""))==OFFER,"Seller acceptance uses the server action",failures)
	check(game.coins==777 and game.super_coins==41,"Seller-side offer action does not change local coins or city points",failures)
	client.user_id=ACCOUNT_B
	game.load_server_manager_income_activation(ACCOUNT_B)
	check(not game.personal_material_market_fresh and game.personal_material_quantity==0 and game.personal_material_offers.is_empty(),"Account switch clears material market state",failures)
	game.queue_free()
	await process_frame
	if not failures.is_empty():
		for failure in failures:
			push_error(failure)
		quit(1)
		return
	print("PASS personal material market UI: server status and purchase, stable nonce after timeout, offer creation, fresh account state, no local or city-currency fallback")
	quit()
