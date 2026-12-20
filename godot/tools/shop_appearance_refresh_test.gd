extends SceneTree

const GAME := preload("res://main.tscn")

func _init() -> void:
	call_deferred("_test")

func _test() -> void:
	if not VisualPreview.active():
		quit(99)
		return
	var game := GAME.instantiate()
	root.add_child(game)
	await process_frame
	game.appearance_mode = 1
	game.appearance.mode = 1
	(game.nav.get_child(game.nav.get_child_count()-1) as Button).pressed.emit()
	await process_frame
	await process_frame
	var price := game.body.find_child("PriceCaption", true, false) as Label
	var balance := game.body.find_child("ShopBalanceValue", true, false) as Label
	if price == null or balance == null:
		_fail("The bottom shop did not open")
		return
	if price.get_theme_color("font_color").get_luminance() > 0.3 or balance.get_theme_color("font_color").get_luminance() > 0.3:
		_fail("Light Shop text was already bright after the deferred restyle")
		return
	game.shop_last_super_display = "force-balance-change"
	game.refresh_shop_values()
	await process_frame
	if price.get_theme_color("font_color").get_luminance() > 0.3:
		_fail("Light Shop price turned white after the wallet refresh")
		return
	var product := str(price.get_parent().get_parent().get_meta("cosmetic_id"))
	game.open_shop_item_preview(product)
	await process_frame
	await process_frame
	game.update_shop_preview_status()
	if game.shop_preview_status == null or game.shop_preview_status.get_theme_color("font_color").get_luminance() > 0.3:
		_fail("Light Shop preview status became bright after refresh")
		return
	game.appearance_mode = 2
	game.appearance.mode = 2
	game.appearance.apply_tree(game)
	game.shop_last_super_display = "force-balance-change"
	game.refresh_shop_values()
	await process_frame
	if price.get_theme_color("font_color").get_luminance() < 0.5 or game.shop_preview_status.get_theme_color("font_color").get_luminance() < 0.5:
		_fail("Graphite Shop price and preview status should stay light")
		return
	print("PASS bottom Shop prices and preview status preserve contrast in both themes across refresh")
	game.queue_free()
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
