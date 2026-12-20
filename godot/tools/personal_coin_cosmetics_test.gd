extends SceneTree

const GAME = preload("res://main.tscn")
const ACCOUNT_A := "00000000-0000-4000-8000-000000000071"
const ACCOUNT_B := "00000000-0000-4000-8000-000000000072"

class CosmeticClient extends Node:
	var user_id := ACCOUNT_A
	var calls: Array[Dictionary] = []
	var responses: Array[Dictionary] = []
	var wallet_refresh_during_action: Callable
	func call_rpc(method: String, payload: Dictionary = {}) -> Dictionary:
		calls.append({"method":method,"payload":payload.duplicate(true),"account":user_id})
		if method == "game_personal_coin_cosmetic_action_v1" and wallet_refresh_during_action.is_valid():
			wallet_refresh_during_action.call()
		if responses.is_empty():
			return {"ok":false,"error":"network timeout"}
		return responses.pop_front()

func _init() -> void:
	call_deferred("_test")

func _test() -> void:
	if not VisualPreview.active():
		push_error("Run personal cosmetic UI coverage with -- --visual-preview.")
		quit(1)
		return
	var profile := "Voz-Cosmetics-QA-" + str(Time.get_ticks_usec())
	ProjectSettings.set_setting("application/config/custom_user_dir_name",profile)
	if not OS.get_user_data_dir().ends_with(profile):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	var config_path := "user://personal_coin_cosmetic_requests.ini"
	var original_exists := FileAccess.file_exists(config_path)
	var original_bytes := FileAccess.get_file_as_bytes(config_path) if original_exists else PackedByteArray()
	var failures: Array[String] = []
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var client := CosmeticClient.new()
	game.add_child(client)
	game.online_client = client
	game.game_unlocked = true
	game.shop_screen_open = true
	game.personal_wallet_status = "server"
	game.server_manager_income_active = true
	game.personal_wallet_account_id = ACCOUNT_A
	game.personal_wallet_balance = 1200000
	game.personal_wallet_balance_fresh = true
	game.personal_wallet_request_generation = 4
	game.personal_coin_cosmetics_fresh = true
	game.personal_coin_cosmetics_account_id = ACCOUNT_A
	game.personal_coin_cosmetics_catalog = {"night_grozny":1000000,"dawn_argun":850000,"world_alpine_valley":700000}
	game.personal_coin_cosmetics_owned = {}
	game.personal_coin_cosmetics_equipped = {"world":"daylight"}
	game.coins = 777
	game.super_coins = 31
	game.daily_spent = 5
	game.total_spent = 9
	game.owned_cosmetics.erase("night_grozny")
	game.cosmetics_page("world")
	await process_frame
	for id in ["night_grozny","world_night_mosque","daylight"]:
		game.open_shop_item_preview(id)
		await game.equip_cosmetic(id)
	if not client.calls.is_empty() or is_instance_valid(game.shop_preview_layer) or game.find_child("CosmeticGroup_world",true,false) != null or game.cosmetics_current_group != "frame":
		failures.append("Retired wallpaper links must not open previews or send purchases")
	# Retain transport coverage with a mock, independently of the retired storefront.
	await game.perform_personal_coin_cosmetic_action("purchase","night_grozny")
	if client.calls.size() != 1 or client.calls[0].method != "game_personal_coin_cosmetic_action_v1":
		failures.append("Shop action must call the server cosmetic RPC")
	var nonce := str(client.calls[0].payload.get("p_request","")) if not client.calls.is_empty() else ""
	if nonce.is_empty() or client.calls[0].payload.has("price") or client.calls[0].payload.has("player"):
		failures.append("Request must have a persisted nonce and must omit client price/account")
	if game.coins != 777 or game.super_coins != 31 or game.daily_spent != 5 or game.total_spent != 9 or game.owned_cosmetics.has("night_grozny"):
		failures.append("Network timeout must not charge or import local ownership")
	var data := {"enabled":true,"balance":200000,"catalog":[
		{"id":"night_grozny","group":"world","price":1000000},
		{"id":"dawn_argun","group":"world","price":850000},
		{"id":"world_alpine_valley","group":"world","price":700000}],
		"owned":["night_grozny"],"equipped":{"world":"night_grozny"},"action":"purchase","item":"night_grozny","charged":1000000,"replayed":true}
	client.responses.append({"ok":true,"data":data})
	client.wallet_refresh_during_action = func(): game.personal_wallet_request_generation += 1
	await game.perform_personal_coin_cosmetic_action("purchase","night_grozny")
	client.wallet_refresh_during_action = Callable()
	if client.calls.size() < 2 or str(client.calls[1].payload.get("p_request","")) != nonce:
		failures.append("Retry after timeout must reuse the identical persisted nonce")
	if game.personal_wallet_balance != 200000 or not game.personal_coin_cosmetics_owned.has("night_grozny") or game.personal_coin_cosmetics_equipped.world != "night_grozny":
		failures.append("Successful replay must refresh balance, ownership and equipment from server response")
	if game.coins != 777 or game.owned_cosmetics.has("night_grozny"):
		failures.append("Successful server purchase must not mutate old local coin or ownership fields")

	game.open_shop_item_preview("dawn_argun")
	await process_frame
	client.responses.append({"ok":false,"error":"network timeout"})
	await game.refresh_personal_coin_cosmetics_status(ACCOUNT_A,true)
	if not game.personal_coin_cosmetics_fresh or is_instance_valid(game.shop_preview_layer):
		failures.append("Preserve legacy ownership without a wallpaper preview")
	var call_count_before_equip := client.calls.size()
	game.personal_coin_cosmetics_owned["dawn_argun"] = true
	var equip_data := data.duplicate(true)
	equip_data.balance = 200000
	equip_data.owned = ["night_grozny","dawn_argun"]
	equip_data.equipped = {"world":"dawn_argun"}
	equip_data.action = "equip"
	equip_data.item = "dawn_argun"
	equip_data.charged = 0
	client.responses.append({"ok":true,"data":equip_data})
	await game.perform_personal_coin_cosmetic_action("equip","dawn_argun")
	if client.calls.size() != call_count_before_equip+1 or str(client.calls.back().payload.get("p_action","")) != "equip":
		failures.append("Owned item action should equip without another purchase")
	if game.personal_wallet_balance != 200000 or game.coins != 777:
		failures.append("Equipping already owned server cosmetics must not charge either wallet")

	game.server_super_ready = true
	game.server_super_balance = 250
	game.cosmetics_page("frame")
	await process_frame
	game.open_shop_item_preview("ruby")
	await process_frame
	var panel := game.shop_preview_layer.find_child("ShopPreviewPanel",true,false) as PanelContainer
	var preview_action := panel.find_child("ShopPrice_ruby",true,false) as Button
	if panel.size.x > 380.0 or preview_action.disabled:
		failures.append("Compact centered preview enables a purchase from the verified supercoin balance, not the legacy 31")
	client.responses.append({"ok":true,"data":{"ok":true,"item":"ruby","charged":199,"super_balance":"51","owned":["ruby"]}})
	await game.equip_cosmetic("ruby")
	if game.server_super_balance != 51 or game.super_coins != 31 or not game.cosmetic_is_owned("ruby") or not game.cosmetic_is_equipped("ruby"):
		failures.append("Premium purchase must debit only the server wallet and equip the confirmed item")
	if client.calls.back().method != "game_supercoin_shop_v1" or client.calls.back().payload != {"p_item":"ruby","p_shown_price":199}:
		failures.append("Premium purchase must use the authoritative endpoint with the displayed quote")
	game.load_cosmetics({"owned_cosmetics":[], "equipped_cosmetics":{"frame":"ruby"}})
	if not game.cosmetic_is_equipped("ruby"):
		failures.append("Reloading a save must retain a confirmed premium cosmetic")
	game.equipped_cosmetics.world = "daylight"
	game.personal_coin_cosmetics_equipped.world = "dawn_argun"
	var before := client.calls.size()
	await game.equip_cosmetic("daylight")
	if client.calls.size() != before or game.personal_coin_cosmetics_equipped.world != "dawn_argun":
		failures.append("Retired default cannot overwrite a legacy purchase")
	client.user_id = ACCOUNT_B
	game.load_server_manager_income_activation(ACCOUNT_B)
	if game.personal_coin_cosmetics_fresh or not game.personal_coin_cosmetics_owned.is_empty() or game.personal_coin_cosmetics_equipped.world != "daylight":
		failures.append("Account switch must clear cached ownership and equipped state")

	if original_exists:
		var restore := FileAccess.open(config_path,FileAccess.WRITE)
		if restore == null:
			failures.append("Could not restore pre-existing cosmetic request file")
		else:
			restore.store_buffer(original_bytes)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(config_path))
	game.queue_free()
	await process_frame
	if not failures.is_empty():
		for failure in failures:
			push_error(failure)
		quit(1)
		return
	print("PASS personal coin cosmetic UI: authoritative shop purchase, no fallback on timeout, stable nonce replay, server ownership/equipment, no debit on equip, account isolation")
	quit()
