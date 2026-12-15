extends SceneTree

const GAME := preload("res://main.tscn")
const Cache := preload("res://online/read_snapshots.gd")
const VIEW := "private_build_view_v1"
const WALLET := "game_personal_manager_income_status_v1"

class Server extends Node:
	signal release
	var user_id := "00000000-0000-4000-8000-000000000057"
	var requests := 0
	var delay := false
	var accessible := true
	var amount := 1200

	func call_rpc(method: String, _payload: Dictionary = {}) -> Dictionary:
		if method == VIEW:
			requests += 1
			var result := {"ok": accessible, "data": {"city_balance": amount, "homes": [], "board": [], "specialists": [], "my_jobs": [], "completion_reports": []}}
			if delay:
				await release
			return result
		if method == WALLET:
			return {"ok": true, "data": {"enabled": false}}
		return {"ok": false}

func _init() -> void:
	call_deferred("_test")

func require(yes: bool, why: String) -> bool:
	if not yes:
		push_error(why)
		quit(1)
	return yes

func _test() -> void:
	if not require(VisualPreview.active(), "Preview required for isolated test"):
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	var server := Server.new()
	game.add_child(server)
	game.online_client = server
	game.city = game.CITIES[0]
	game.show_screen(1)
	await process_frame
	var page: Node = game.body.find_child("ShiftPlan", true, false).get_parent()
	if not require(server.requests == 1, "Shift loads once"):
		return
	page.open_category("orders")
	if not require(page.status.text.contains(game.format_number(1200)) and server.requests == 1, "Orders paint cached balance immediately without an extra RPC"):
		return
	page.open_category("shift")
	page.open_category("orders")
	if not require(server.requests == 1, "Fast tab navigation must reuse requests"):
		return
	# Simulate expiry without a long wait.
	game.city_snapshots._entries[VIEW].at -= Cache.MAX_AGE_MS
	server.delay = true
	server.amount = 840
	page.open_category("shift")
	page.open_category("orders")
	if not require(server.requests == 2 and page.status.text.contains(game.format_number(1200)) and page.require_live_orders, "One shared refresh; stale balance still visible; spending blocked"):
		return
	server.delay = false
	server.release.emit()
	await process_frame
	if not require(page.status.text.contains(game.format_number(840)) and not page.require_live_orders, "New response updates the visible tab"):
		return
	var surface = page.order_surface
	await page.reload_orders(true)
	if not require(surface == page.order_surface, "Unchanged result must preserve the rendered content"):
		return
	server.accessible = false
	await page.reload_orders(true)
	if not require(surface == page.order_surface and page.status.text.contains(game.format_number(840)) and page.require_live_orders, "Failure keeps existing content and disables stale actions"):
		return
	server.accessible = true
	server.delay = true
	page.reload_orders(true)
	server.user_id = "00000000-0000-4000-8000-000000000058"
	server.release.emit()
	await process_frame
	if not require(game.city_snapshot(VIEW).is_empty(), "Previous account response must not enter new account cache"):
		return
	print("PASS city tabs paint cached content, coalesce refresh, keep data offline, and isolate accounts")
	quit(0)
