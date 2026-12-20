extends SceneTree

const GAME = preload("res://main.tscn")
const CATALOG = preload("res://ui/cosmetics.gd")
const ACTOR := "00000000-0000-4000-8000-000000000075"

class ShopFixture extends Node:
	var user_id := ACTOR
	var ordinary := 5000000
	var premium := 50000
	var ordinary_owned: Array = []
	var premium_owned: Array = []
	var world := "daylight"
	var calls := 0

	func ordinary_state() -> Dictionary:
		var items: Array = []
		for id in CATALOG.ITEMS:
			if CATALOG.ITEMS[id].get("currency","super_coins") == "coins":
				items.append({"id":id,"group":"world","price":CATALOG.ITEMS[id].price})
		return {"enabled":true,"balance":ordinary,"catalog":items,"owned":ordinary_owned.duplicate(),"equipped":{"world":world}}

	func call_rpc(method: String, data: Dictionary = {}) -> Dictionary:
		match method:
			"game_personal_coin_cosmetic_action_v1":
				calls += 1
				var id: String = data.p_item
				var charged := 0
				if data.p_action == "purchase" and id not in ordinary_owned:
					charged = CATALOG.ITEMS[id].price
					ordinary -= charged
					ordinary_owned.append(id)
				world = id
				var reply := ordinary_state()
				reply.merge({"item":id,"action":data.p_action,"charged":charged})
				return {"ok":true,"data":reply}
			"game_supercoin_shop_v1":
				var id := str(data.get("p_item",""))
				if not id.is_empty():
					calls += 1
					if data.p_shown_price != CATALOG.ITEMS[id].price:
						return {"ok":false}
					if id not in premium_owned:
						premium -= CATALOG.ITEMS[id].price
						premium_owned.append(id)
				return {"ok":true,"data":{"ok":true,"item":id,"super_balance":str(premium),"owned":premium_owned.duplicate()}}
		return {"ok":false}

func _initialize() -> void:
	call_deferred("run")

func require(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func run() -> void:
	if not require(VisualPreview.active(),"Must use isolated visual-preview runtime"):
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := ShopFixture.new()
	game.add_child(client)
	game.online_client = client
	game.game_unlocked = true
	game.server_manager_income_active = true
	game.personal_wallet_status = "server"
	game.personal_wallet_account_id = ACTOR
	game.server_super_ready = true
	game.server_super_balance = client.premium
	game.apply_personal_coin_cosmetics_data(client.ordinary_state(),ACTOR)
	game.shop_screen_open = true
	var tested := 0
	var paid := 0
	for group in CATALOG.GROUPS:
		var items: Array = game.shop_item_ids(group)
		for id in items:
			game.cosmetics_page(group)
			await process_frame
			var action := game.body.find_child("ShopPrice_"+id,true,false) as Button
			if not require(action != null,"Missing item button: "+id):
				return
			var expected: int = CATALOG.ITEMS[id].price
			var in_coins: bool = CATALOG.ITEMS[id].get("currency","super_coins") == "coins"
			var before_ordinary := client.ordinary
			var before_premium := client.premium
			var activated: bool = game.cosmetic_is_equipped(id)
			if not require(action.disabled == activated,"Incorrect initial availability: "+id):
				return
			if not activated:
				if tested % 2 == 0:
					game.open_shop_item_preview(id)
					await process_frame
					action = game.shop_preview_layer.find_child("ShopPrice_"+id,true,false) as Button
					if not require(action != null and not action.disabled,"Preview purchase unavailable: "+id):
						return
				action.pressed.emit()
				for frame in range(3):
					await process_frame
			if not require(game.cosmetic_is_equipped(id),"Item not equipped after pressing actual shop button: "+id):
				return
			if not require(client.ordinary == before_ordinary-(expected if in_coins else 0) and client.premium == before_premium-(expected if not in_coins else 0),"Wrong wallet or debit: "+id):
				return
			if not require(game.personal_wallet_balance == client.ordinary and game.server_super_balance == client.premium and game.cosmetic_is_owned(id),"Shop UI did not apply the server result: "+id):
				return
			game.close_shop_item_preview()
			tested += 1
			paid += int(expected > 0)
	var rpc_actions := client.calls
	game.queue_free()
	await process_frame
	print("PASS shop catalog UI: %d items, %d paid, %d actual test RPC actions" % [tested,paid,rpc_actions])
	quit()
