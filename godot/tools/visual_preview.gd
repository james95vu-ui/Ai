class_name VisualPreview
extends Node

var snapshot_callback: JavaScriptObject
var city_level_callback: JavaScriptObject

static func web() -> bool:
	return OS.has_feature("web") and OS.has_feature("visual_preview")

static func active() -> bool:
	return web() or OS.has_feature("editor") or (
		OS.is_debug_build() and (
			"--visual-preview" in OS.get_cmdline_user_args()
			or not OS.get_environment("VISUAL_MODE").is_empty()
		)
	)

func _ready() -> void:
	snapshot_callback = JavaScriptBridge.create_callback(snapshot)
	city_level_callback = JavaScriptBridge.create_callback(set_preview_city_level)
	var window = JavaScriptBridge.get_interface("window")
	window.vozReadPreview = snapshot_callback
	window.vozSetPreviewCityLevel = city_level_callback

func set_preview_city_level(args: Array) -> void:
	if args.is_empty():
		return
	var game = get_parent()
	var level: int = clampi(int(args[0]),1,20)
	for index in range(game.CITIES.size()):
		var city_name: String = game.CITIES[index]
		game.map_city_rows[city_name] = {"city_level":level}
		var art: TextureRect = game.body.find_child("MapCityArt_"+game.city_server_id(city_name),true,false)
		if is_instance_valid(art):
			art.texture = game.trim_map_texture(game.map_city_texture(city_name,level))
		var plaque: Button = game.body.find_child("MapCityButton%d" % index,true,false)
		if is_instance_valid(plaque):
			plaque.text = city_name+" · Ур. "+str(level)

func snapshot(_args: Array) -> void:
	var game = get_parent()
	var navigation: Array = []
	var reference = game.tap_reference
	var nav_buttons = game.nav.get_children()
	for child in nav_buttons:
		var button := child as Button
		var rect := bounds(button)
		var caption := button.get_node("NavVisual/Caption") as Label
		var text_width := caption.get_theme_font("font").get_string_size(
			caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption.get_theme_font_size("font_size")
		).x
		rect.textFits = text_width <= minf(button.size.x, caption.size.x)
		rect.tab = game.NAV_TABS[button.get_index()]
		navigation.append(rect)
	var store_buttons: Dictionary = {}
	var capacity_button: Button
	var back_button: Button
	for button in game.body.find_children("*", "Button", true, false):
		if button.text.begins_with("Ёмкость +50"):
			capacity_button = button
		elif button.text == "Назад":
			back_button = button
		var name := str(button.name)
		if name == "CosmeticsShop" or name.begins_with("Cosmetic"):
			var button_rect := bounds(button)
			button_rect.disabled = button.disabled
			store_buttons[name] = button_rect
	var shortcuts: Dictionary = {}
	var shortcut_roots: Array[Control] = []
	if is_instance_valid(reference):
		shortcut_roots.append(reference)
	if is_instance_valid(game.shared_hud):
		shortcut_roots.append(game.shared_hud)
	for shortcut_root in shortcut_roots:
		for button in shortcut_root.find_children("*","Button",true,false):
			var title: String = button.tooltip_text
			var rect := bounds(button)
			if title.is_empty() or rect.is_empty():
				continue
			if not shortcuts.has(title):
				shortcuts[title] = []
			shortcuts[title].append(rect)
	var labels: Array = []
	if game.body.is_visible_in_tree():
		for label in game.body.find_children("*","Label",true,false):
			labels.append(label.text)
	var chat_styles: Dictionary = {}
	var chat_backgrounds: Dictionary = {}
	for bubble in game.body.find_children("*","PanelContainer",true,false):
		if bubble.has_meta("chat_background"):
			chat_backgrounds[str(bubble.get_meta("chat_background"))] = true
		if bubble.has_meta("chat_style"):
			var message_labels: Array = bubble.find_children("*","Label",true,false)
			if message_labels.is_empty():
				continue
			var message: Label = message_labels[0] as Label
			var style: String = bubble.get_meta("chat_style")
			chat_styles[style if not game.dedicated_voice_page else message.text] = style
	var selected: String = game.selected_building
	var city_marker = game.body.find_child("MapCityButton0",true,false)
	var city_detail_stage: Label = game.body.find_child("CityDetailStage",true,false)
	var own_city_art: TextureRect = game.body.find_child("MapCityArt_"+game.city_server_id(game.city),true,false)
	var own_city_texture: Texture2D = own_city_art.texture if is_instance_valid(own_city_art) else null
	if own_city_texture is AtlasTexture:
		own_city_texture = own_city_texture.atlas
	JavaScriptBridge.get_interface("window").vozPreviewState = JSON.stringify({
		"tab": game.current,
		"cosmetics": game.equipped_cosmetics,
		"storeButtons": store_buttons,
		"economy": [game.stage,game.contribution,game.power,game.capacity,game.regen,game.passive_income(),game.daily_spent,game.critical_level],
		"labels": labels,
		"shortcuts": shortcuts,
		"power": game.power,
		"boostUntil": game.boost_until,
		"activateBoost": bounds(game.boost_buy_button),
		"questFilter": game.quest_filter,
		"taps": game.taps,
		"coins": game.coins,
		"superCoins": game.super_coins,
		"capacity": game.capacity,
		"chatButton": shortcuts.get("Чат города",[{}])[0],
		"chatInput": bounds(game.body.find_child("ChatInput",true,false)),
		"chatSend": bounds(game.body.find_child("ChatSend",true,false)),
		"chatStyles": chat_styles,
		"chatBackgrounds": chat_backgrounds,
		"chatOpen": game.dedicated_voice_page and not game.body.find_children("*", "LineEdit", true, false).is_empty(),
		"navigation": navigation,
		"myCity": bounds(game.body.find_child("MyCityShortcut", true, false)),
		"tap": bounds(game.tap_btn),
		"energyButton": shortcuts.get("Запас энергии",[{}])[0],
		"picker": bounds(game.body.get_node_or_null("BuildingPicker")),
		"activeMapCity": bounds(city_marker),
		"mapZoomControls": bounds(game.body.get_node_or_null("MapZoomControls")),
		"cityMapLevel": game.map_city_level(game.city),
		"cityMapTexture": own_city_texture.resource_path if own_city_texture != null else "",
		"cityDetailStageText": city_detail_stage.text if is_instance_valid(city_detail_stage) else "",
		"cityDetailLandscape": bounds(game.body.find_child("CityDetailLandscape",true,false)),
		"cityDetailStats": bounds(game.body.find_child("CityDetailStats",true,false)),
		"cityDetailPlaque": bounds(game.body.find_child("CityDetailPlaque",true,false)),
		"cityDetailBack": bounds(game.body.find_child("CityDetailBack",true,false)),
		"districtProgress": bounds(game.body.find_child("DistrictProgressPanel",true,false)),
		"shopFairness": bounds(game.body.find_child("CosmeticsFairnessNote",true,false)),
		"firstBuilding": bounds(game.body.find_child("SelectBuilding0",true,false)),
		"selectedBuilding": selected,
		"buildingPercent": game.building_completion(selected) if not selected.is_empty() else 0,
		"contribute": bounds(reference.contribute_button) if is_instance_valid(reference) else {},
		"cityContribution": game.contribution,
		"capacityButton": bounds(capacity_button),
		"backButton": bounds(back_button),
	})

func bounds(control: Control) -> Dictionary:
	if not is_instance_valid(control) or not control.is_visible_in_tree() or control.is_queued_for_deletion():
		return {}
	var rect := control.get_global_transform()*Rect2(Vector2.ZERO,control.size)
	var viewport_size := get_viewport().get_visible_rect().size
	return {
		"x": rect.position.x / viewport_size.x,
		"y": rect.position.y / viewport_size.y,
		"width": rect.size.x / viewport_size.x,
		"height": rect.size.y / viewport_size.y,
	}
