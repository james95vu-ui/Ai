extends Control

const Feed = preload("res://ui/player_rank_feed.gd")
const DARK_BACKGROUND = preload("res://ui/player-rank-dark.webp")
const LIGHT_BACKGROUND = preload("res://ui/player-rank-light.webp")
const CREST = preload("res://ui/player-rank-medal.webp")
const BRUSHED_METAL = preload("res://ui/player-rank-metal.webp")
const METAL_TINT = preload("res://ui/player_rank_medal.gdshader")
const TROPHY = preload("res://assets/redesign/icons/profile/trophy.svg")
const MEDALS := {1:"#e9bd63",2:"#c1cad6",3:"#b98773"}
const FROST = preload("res://ui/player-rank-frost.svg")
var compact := false
var panel_atlas: Dictionary = {}
var metal_skin: Image
var medal_finishes: Dictionary = {}

var game: Control
var filter_index := 0
var draft_index := 0
var reading := false
var pending := false
var light := false
var podium: HBoxContainer
var list: ScrollContainer
var rows: VBoxContainer
var columns: HBoxContainer
var status: Label
var retry: Button
var own: Label
var own_points: Label
var global_button: Button
var city_button: Button
var picker: Control
var picker_rows: VBoxContainer
var layout: MarginContainer
var back: Button
var live_clock: Timer
var live_label: Label
var has_snapshot := false
var own_rank := 0
var render_serial := 0
var rank_nodes := {}
var order: Array[String] = []

func setup(host: Control) -> void:
	game = host
	light = game.appearance_mode == 1
	compact = get_viewport_rect().size.x < 370 or get_viewport_rect().size.y < 720
	name = "PlayerCityRanking"
	z_index = 45
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := TextureRect.new()
	backdrop.name = "PlayerRankingBackdrop"
	backdrop.texture = LIGHT_BACKGROUND if light else DARK_BACKGROUND
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("#dce3e837") if light else Color("#080d151f")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_frost(Vector2(0,0),false,false)
	add_frost(Vector2(1,0),true,false)
	add_frost(Vector2(0,1),false,true)
	add_frost(Vector2(1,1),true,true)
	layout = margins(15 if not compact else 10,16,15 if not compact else 10,15)
	add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(sync_safe_area)
	sync_safe_area()
	var page := stack(layout,13 if not compact else 8)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",7)
	page.add_child(header)
	back = action(header,"‹",close_screen)
	back.name = "PlayerRankingBack"
	back.accessibility_name = "Назад"
	back.custom_minimum_size = Vector2(46,45) if compact else Vector2(50,53)
	back.add_theme_font_size_override("font_size",32)
	var headings := stack(header,1)
	headings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading := caption(headings,"Рейтинг игроков",20 if compact else 29)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.custom_minimum_size.y = 31 if compact else 39
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var caption_line := HBoxContainer.new()
	caption_line.add_theme_constant_override("separation",7)
	headings.add_child(caption_line)
	horizontal_rule(caption_line)
	var subtitle := caption(caption_line,"Тапы за всё время",12 if compact else 15,true)
	subtitle.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	horizontal_rule(caption_line)
	var cup := plate(header,accent(),false)
	cup.custom_minimum_size = Vector2(40,40) if compact else Vector2(48,48)
	cup.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon := TextureRect.new()
	icon.texture = TROPHY
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = ink()
	icon.custom_minimum_size = Vector2(23,23)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cup.add_child(icon)
	var segmented := HBoxContainer.new()
	segmented.add_theme_constant_override("separation",0)
	page.add_child(segmented)
	global_button = action(segmented,"Все города",select_city.bind(0))
	global_button.name = "PlayerRankingGlobal"
	city_button = action(segmented,"Город ▾",open_picker)
	city_button.name = "PlayerRankingCity"
	global_button.custom_minimum_size.y = 45 if compact else 53
	city_button.custom_minimum_size.y = global_button.custom_minimum_size.y
	global_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	city_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list = ScrollContainer.new()
	list.name = "PlayerRankingScroll"
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(list)
	var content := stack(list,10 if not compact else 7)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	podium = HBoxContainer.new()
	podium.name = "PlayerRankingPodium"
	podium.add_theme_constant_override("separation",2)
	content.add_child(podium)
	var table := plate(content,Color.TRANSPARENT,false)
	columns = HBoxContainer.new()
	table.add_child(columns)
	caption(columns,"Место",13,true).custom_minimum_size.x = 55 if not compact else 46
	var player := caption(columns,"Игрок / город",12,true)
	player.name = "PlayerRankingColumn"
	player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var score_heading := caption(columns,"Тапы",12,true)
	score_heading.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	score_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	refresh_filters()
	status = caption(content,"Загружаем рейтинг…",15,true)
	status.name = "PlayerRankingStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows = stack(content,6)
	rows.name = "PlayerRankingRows"
	retry = action(content,"Повторить",read_board)
	retry.name = "PlayerRankingRetry"
	retry.hide()
	var rank_footer := HBoxContainer.new()
	rank_footer.add_theme_constant_override("separation",8)
	page.add_child(rank_footer)
	horizontal_rule(rank_footer)
	var top_label := caption(rank_footer,"Топ-20",14,true)
	top_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	live_label = caption(rank_footer,"Подключаемся",12,true)
	live_label.name = "PlayerRankingLiveState"
	live_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	horizontal_rule(rank_footer)
	var my_card := plate(page,accent(),true)
	my_card.name = "PlayerRankingMyCard"
	my_card.custom_minimum_size.y = 66 if compact else 83
	var my_line := HBoxContainer.new()
	my_card.add_child(my_line)
	var my_title := stack(my_line,1)
	my_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption(my_title,"Твоё место",13,true)
	own = caption(my_title,"—",28 if compact else 34)
	own.name = "PlayerRankingOwn"
	vertical_rule(my_line)
	own_points = caption(my_line,"—",16 if compact else 24)
	own_points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	own_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	own_points.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	own_points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	live_clock = Timer.new()
	live_clock.name = "PlayerRankingLiveTimer"
	live_clock.one_shot = true
	live_clock.timeout.connect(poll_live)
	add_child(live_clock)
	prefill_board()
	read_board.call_deferred()

func sync_safe_area() -> void:
	if is_instance_valid(layout):
		layout.offset_top = maxf(15.0 if compact else 22.0,game.mobile_cutout_top()+9.0)

func margins(l: int,t: int,r: int,b: int) -> MarginContainer:
	var margin := MarginContainer.new()
	for side in [["left",l],["top",t],["right",r],["bottom",b]]:
		margin.add_theme_constant_override("margin_"+side[0],side[1])
	return margin

func stack(parent: Node, gap: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	return box

func ink(muted := false) -> Color:
	if light:
		return Color("#344352") if muted else Color("#0e1925")
	return Color("#c0cfdd") if muted else Color("#f1f5fb")

func accent() -> Color:
	return Color("#48728b") if light else Color("#a6d7f0")

func horizontal_rule(parent: Node) -> void:
	var rule := ColorRect.new()
	rule.color = Color("#6f829b") if light else Color("#b7c8d986")
	rule.custom_minimum_size.y = 1
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rule)

func vertical_rule(parent: Node) -> void:
	var rule := ColorRect.new()
	rule.color = Color("#798da5") if light else Color("#b7c8d986")
	rule.custom_minimum_size.x = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rule)

func add_frost(corner: Vector2, mirror_x: bool, mirror_y: bool) -> void:
	var frost := TextureRect.new()
	frost.texture = FROST
	frost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frost.flip_h = mirror_x
	frost.flip_v = mirror_y
	frost.modulate.a = 0.31 if light else 0.46
	frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frost)
	frost.anchor_left = corner.x
	frost.anchor_right = corner.x
	frost.anchor_top = corner.y
	frost.anchor_bottom = corner.y
	frost.offset_left = -102.0 if mirror_x else 0.0
	frost.offset_right = 0.0 if mirror_x else 102.0
	frost.offset_top = -89.0 if mirror_y else 0.0
	frost.offset_bottom = 0.0 if mirror_y else 89.0

# Bake the generated brushed material once per theme, below the metal edge.
# Reuse it across all nine-slice variants rather than adding one shader per row.
func prepare_metal_skin() -> void:
	var source := BRUSHED_METAL.get_image()
	source.resize(192,96,Image.INTERPOLATE_LANCZOS)
	metal_skin = Image.create_empty(192,96,false,Image.FORMAT_RGBA8)
	metal_skin.fill(Color.TRANSPARENT)
	for y in range(8,85):
		for x in range(8,184):
			if (min(x-8,183-x)+min(y-8,84-y)) < 8:
				continue
			var grain := source.get_pixel(x,y).r - 0.32
			var reflection := exp(-pow((float(y) + float(x)*0.15 - 33.0)/15.0,2.0))
			var floor_luma := 0.84 + reflection*0.06 if light else 0.13 + reflection*0.09
			var shade := clampf(floor_luma+grain*(1.55 if light else 1.8),0.03,0.98)
			var feather := smoothstep(0.0,5.0,float(mini(mini(x-8,183-x),mini(y-8,84-y))))
			var opacity := feather*(0.62 if light else 0.76)
			metal_skin.set_pixel(x,y,Color(shade*0.96,shade,shade*1.04,opacity))

func finish_for_rank(rank: int) -> ShaderMaterial:
	if not medal_finishes.has(rank):
		var finish := ShaderMaterial.new()
		finish.shader = METAL_TINT
		finish.set_shader_parameter("tint",Color("#bccddd") if rank == 2 else Color("#d6a387"))
		medal_finishes[rank] = finish
	return medal_finishes[rank]

func style(edge: Color, raised: bool) -> StyleBoxTexture:
	var metal := edge if edge.a > 0 else (Color("#8192a3") if light else Color("#91a1ac"))
	var key := metal.to_html()+str(raised)
	if not panel_atlas.has(key):
		var face_top := "#f3f5f6" if light else ("#38444d" if raised else "#343e47")
		var face_bottom := "#dce5ec" if light else ("#242c34" if raised else "#263037")
		var shine := metal.lightened(0.47).to_html(false)
		var base := metal.to_html(false)
		var low := metal.darkened(0.61).to_html(false)
		var heavy := 3 if raised else 2
		var art := """<svg xmlns="http://www.w3.org/2000/svg" width="192" height="96" viewBox="0 0 192 96">
<defs>
<linearGradient id="face" x1="0" x2="0" y1="0" y2="100%%"><stop stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>
<linearGradient id="metal" x1="0" x2="0" y1="0" y2="100%%"><stop stop-color="#%s"/><stop offset=".22" stop-color="#%s"/><stop offset=".53" stop-color="#%s"/><stop offset=".78" stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient>
</defs>
<path d="M13 5H179L188 14V82L178 92H14L3 81V16Z" fill="#060a0e" opacity=".8"/>
<path d="M13 3H179L189 13V80L178 90H14L3 80V14Z" fill="url(#face)" fill-opacity=".92" stroke="url(#metal)" stroke-width="%d" stroke-linejoin="round"/>
<path d="M15 7H177L185 15V78L176 86H16L7 78V16Z" fill="none" stroke="#050d13" stroke-opacity=".52" stroke-width="1.2"/>
<path d="M10 15l7-7h159l7 7M10 77l8 7h158l7-7" fill="none" stroke="#%s" stroke-opacity=".30" stroke-width=".8"/>
<path d="M16 20L47 10M9 33l32-21M144 84l26-14M151 84l29-21M160 84l22-16" stroke="#ffffff" stroke-opacity=".065" stroke-width="1"/>
<path d="M19 3H66M156 3h20l10 10M111 90h65" fill="none" stroke="#%s" stroke-width=".9" stroke-opacity=".73"/>
</svg>""" % [face_top,face_bottom,shine,base,low,base,shine,heavy,shine,shine]
		var image := Image.new()
		image.load_svg_from_string(art,1.0)
		image.convert(Image.FORMAT_RGBA8)
		if metal_skin == null:
			prepare_metal_skin()
		image.blend_rect(metal_skin,Rect2i(0,0,192,96),Vector2i.ZERO)
		panel_atlas[key] = ImageTexture.create_from_image(image)
	var box := StyleBoxTexture.new()
	box.texture = panel_atlas[key]
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		box.set_texture_margin(side,18 if side in [SIDE_LEFT,SIDE_RIGHT] else 17)
	box.set_content_margin_all(9)
	return box

func plate(parent: Node, edge: Color, raised: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_meta("keep_original_appearance",true)
	panel.add_theme_stylebox_override("panel",style(edge,raised))
	parent.add_child(panel)
	return panel

func caption(parent: Node,value: String,points: int, muted := false) -> Label:
	var label := Label.new()
	label.set_meta("keep_original_appearance",true)
	label.text = value
	label.add_theme_font_override("font",game.UI_FONT)
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",ink(muted))
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func button_style(button: Button, active: bool) -> void:
	for state in ["normal","hover","pressed","focus","disabled"]:
		var panel := style(accent() if active or state == "focus" else Color.TRANSPARENT,active or state in ["hover","pressed"])
		panel.set_content_margin_all(5)
		button.add_theme_stylebox_override(state,panel)
		button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",ink())

func action(parent: Node, value: String, callback: Callable) -> Button:
	var button := Button.new()
	button.set_meta("keep_original_appearance",true)
	button.text = value
	button.clip_text = true
	button.custom_minimum_size.y = 45
	button.add_theme_font_override("font",game.UI_FONT)
	button.add_theme_font_size_override("font_size",15)
	button_style(button,false)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func city_name(index: int) -> String:
	return "Все города" if index == 0 else str(game.CITIES[index-1])

func refresh_filters() -> void:
	button_style(global_button,filter_index==0)
	button_style(city_button,filter_index!=0)
	city_button.text = (city_name(filter_index) if filter_index else "Город")+" ▾"
	columns.get_node("PlayerRankingColumn").text = "Игрок" if filter_index else "Игрок / город"

func sync_picker_list(query: String) -> void:
	erase(picker_rows)
	var needle := query.strip_edges().to_lower().replace("ё","е")
	for index in range(game.CITIES.size()+1):
		var place := city_name(index)
		if not needle.is_empty() and not place.to_lower().replace("ё","е").contains(needle):
			continue
		var candidate := action(picker_rows,("✓  " if draft_index == index else "    ")+place,choose_draft.bind(index))
		candidate.name = "PlayerRankingCityOption"+str(index)
		candidate.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button_style(candidate,draft_index==index)
	if picker_rows.get_child_count() == 0:
		caption(picker_rows,"Города не найдены",15,true)

func choose_draft(index: int) -> void:
	draft_index = index
	var search := picker.find_child("PlayerRankingCitySearch",true,false) as LineEdit
	sync_picker_list(search.text)
	var picked := picker_rows.get_node_or_null("PlayerRankingCityOption"+str(index)) as Button
	if picked:
		picked.grab_focus()

func open_picker() -> void:
	if is_instance_valid(picker):
		return
	draft_index = filter_index
	picker = Control.new()
	picker.name = "PlayerRankingCityPicker"
	picker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(picker)
	picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("#05101bc4")
	picker.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe := margins(8,0,8,6)
	picker.add_child(safe)
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.anchor_top = 0.26
	var box := plate(safe,accent(),true)
	box.add_theme_stylebox_override("panel",style(accent(),true))
	var contents := stack(box,7)
	var head := HBoxContainer.new()
	contents.add_child(head)
	var title := caption(head,"Выбрать город",21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var dismiss := action(head,"×",close_picker)
	dismiss.custom_minimum_size.x = 42
	dismiss.accessibility_name = "Закрыть выбор города"
	var search := LineEdit.new()
	search.name = "PlayerRankingCitySearch"
	search.set_meta("keep_original_appearance",true)
	search.placeholder_text = "Поиск города"
	search.custom_minimum_size.y = 44
	search.add_theme_font_override("font",game.UI_FONT)
	search.add_theme_font_size_override("font_size",15)
	search.add_theme_color_override("font_color",ink())
	search.add_theme_color_override("font_placeholder_color",ink(true))
	search.add_theme_stylebox_override("normal",style(Color.TRANSPARENT,false))
	search.add_theme_stylebox_override("focus",style(accent(),true))
	contents.add_child(search)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contents.add_child(scroll)
	picker_rows = stack(scroll,5)
	picker_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(sync_picker_list)
	sync_picker_list("")
	var apply := action(contents,"Показать рейтинг",apply_picker)
	apply.name = "PlayerRankingCityApply"
	button_style(apply,true)
	if not OS.has_feature("mobile"):
		search.grab_focus()

func close_picker() -> void:
	if is_instance_valid(picker):
		picker.queue_free()
		picker.hide()
		picker = null
		city_button.grab_focus()

func apply_picker() -> void:
	var chosen := draft_index
	close_picker()
	select_city(chosen)

func close_screen() -> void:
	if is_instance_valid(picker):
		close_picker()
	else:
		game.show_screen(3)

func erase(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func select_city(index: int) -> void:
	if index == filter_index or index not in range(game.CITIES.size()+1):
		return
	filter_index = index
	refresh_filters()
	erase(podium)
	erase(rows)
	reset_live_board()
	list.scroll_vertical = 0
	prefill_board()
	read_board()

func selected_city() -> Variant:
	return null if filter_index == 0 else city_name(filter_index)

func prefill_board() -> void:
	var data := Feed.peek(game,selected_city())
	if not data.is_empty():
		show_snapshot(data)
		return
	# Keep the layout present on an uncached city, without inventing players.
	for i in [1,0,2]:
		_add_podium({},i,true)
	for i in range(3):
		var shell := plate(rows,Color.TRANSPARENT,false)
		shell.name = "PlayerRankingPlaceholder"
		shell.custom_minimum_size.y = 49 if compact else 56
		caption(shell,"—",15,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func poll_live() -> void:
	if not is_visible_in_tree() or reading:
		live_clock.start()
		return
	read_board()

func set_live_state(message: String, ok: bool = false) -> void:
	live_label.text = message
	live_label.add_theme_color_override("font_color", (Color("#14736b") if light else Color("#81e3c9")) if ok else ink(true))

func read_board() -> void:
	if reading:
		pending = true
		return
	var actor := str(game.online_client.user_id)
	if actor.is_empty():
		status.text = "Войди в аккаунт, чтобы открыть рейтинг."
		status.show()
		set_live_state("Не в сети")
		return
	var requested_index := filter_index
	var city_filter: Variant = selected_city()
	reading = true
	retry.hide()
	if not has_snapshot:
		status.text = "Получаем свежие данные…"
		status.show()
	var result := await Feed.refresh(game,city_filter)
	if not is_inside_tree() or is_queued_for_deletion():
		return
	reading = false
	if actor != str(game.online_client.user_id):
		erase(podium)
		erase(rows)
		reset_live_board()
		prefill_board()
		pending = false
		read_board()
		return
	if pending:
		pending = false
		read_board()
		return
	if requested_index != filter_index:
		return
	var data: Variant = result.get("data")
	if not result.get("ok",false) or not data is Dictionary or not data.get("rows") is Array:
		set_live_state("Переподключение")
		if not has_snapshot:
			status.text = "Не удалось загрузить рейтинг."
			retry.show()
		live_clock.start(10.0)
		return
	set_live_state("● В эфире",true)
	live_clock.start(3.0)
	show_snapshot(data)

func reset_live_board() -> void:
	has_snapshot = false
	rank_nodes.clear()
	order.clear()
	render_serial += 1
	own_rank = 0
	own.text = "—"
	own_points.text = "—"
	own_points.remove_meta("shown_taps")
	own_points.remove_meta("confirmed_taps")
	set_live_state("Подключаемся")

func ranking_key(entry: Dictionary) -> String:
	return Feed.player_key(entry)

func show_snapshot(data: Dictionary) -> void:
	var animate: bool = has_snapshot and game.effects_enabled
	var me: Variant = data.get("me")
	var next_rank := int(me.get("rank",0)) if me is Dictionary else 0
	own.text = "#%s" % game.format_number(next_rank) if next_rank > 0 else "—"
	if next_rank > 0:
		update_tap_label(own_points,int(me.get("taps",0)),animate," тапов")
		if animate and own_rank > 0 and own_rank != next_rank:
			pulse_live_label(own, next_rank < own_rank)
	else:
		own_points.text = "Нет места в зачёте"
		own_points.remove_meta("shown_taps")
		own_points.remove_meta("confirmed_taps")
	own_rank = next_rank
	var entries: Array = data.rows.filter(func(entry):return entry is Dictionary)
	status.text = ("В этом списке пока нет игроков." if filter_index else "Пока нет игроков с подтверждёнными тапами.") if entries.is_empty() else ""
	status.visible = entries.is_empty()
	var updated_order: Array[String] = []
	for entry: Dictionary in entries:
		updated_order.append(ranking_key(entry)+"#"+str(entry.get("rank",0)))
	if has_snapshot and updated_order == order:
		for entry: Dictionary in entries:
			var card: Control = rank_nodes.get(ranking_key(entry))
			if is_instance_valid(card):
				update_tap_label(card.get_meta("rank_count"),int(entry.get("taps",0)),animate)
		return
	var previous := {}
	if animate:
		for key: String in rank_nodes:
			var card: Control = rank_nodes[key]
			var score: Label = card.get_meta("rank_count")
			previous[key] = {"pos":card.global_position,"shown_taps":score.get_meta("shown_taps"),"rank":card.get_meta("server_rank")}
	var scroll_before := list.scroll_vertical
	erase(rows)
	erase(podium)
	rank_nodes.clear()
	order = updated_order
	has_snapshot = true
	render_serial += 1
	var top := mini(3,entries.size())
	if top > 0:
		for i in [1,0,2]:
			_add_podium(entries[i] if i < top else {},i)
	for i in range(top,entries.size()):
		_add_rank_row(entries[i])
	if not previous.is_empty():
		for key: String in rank_nodes:
			if not previous.has(key):
				continue
			var card: Control = rank_nodes[key]
			var score: Label = card.get_meta("rank_count")
			var confirmed := int(score.get_meta("confirmed_taps"))
			score.set_meta("shown_taps",int(previous[key].shown_taps))
			score.remove_meta("confirmed_taps")
			update_tap_label(score,confirmed,true)
		move_cards.call_deferred(previous,render_serial,scroll_before)

func register_rank_card(entry: Dictionary,card: Control,count: Label) -> void:
	count.name = "PlayerRankingPoints"
	update_tap_label(count,int(entry.get("taps",0)),false)
	card.set_meta("rank_count",count)
	card.set_meta("server_rank",int(entry.get("rank",0)))
	rank_nodes[ranking_key(entry)] = card

func move_cards(previous: Dictionary, serial: int, scroll_before: int) -> void:
	# Let the containers place the new panels before applying travel offsets.
	await get_tree().process_frame
	if not is_inside_tree() or is_queued_for_deletion() or render_serial != serial:
		return
	list.scroll_vertical = scroll_before
	for key: String in rank_nodes:
		if not previous.has(key):
			continue
		var card: Control = rank_nodes[key]
		var rank := int(card.get_meta("server_rank"))
		var old_rank := int(previous[key].rank)
		var offset: Vector2 = previous[key].pos - card.global_position
		if old_rank == rank and offset.length() < 3.0:
			continue
		var target := card.position
		card.position += offset.limit_length(330.0)
		card.z_index = 1
		var tween := card.create_tween().set_parallel(true)
		card.set_meta("rank_slide",tween)
		tween.tween_property(card,"position",target,0.44).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.chain().tween_callback(card.set.bind("z_index",0))
		if rank < old_rank:
			pulse_live_label(card.get_meta("rank_count"),true)

func update_tap_label(target: Label, amount: int, animate: bool, suffix := "") -> void:
	if int(target.get_meta("confirmed_taps",-1)) == amount:
		return
	var previous := int(target.get_meta("shown_taps",amount))
	target.set_meta("confirmed_taps",amount)
	if target.has_meta("rank_count_tween"):
		var old: Tween = target.get_meta("rank_count_tween")
		if old.is_valid():
			old.kill()
	if not animate or previous == amount:
		set_shown_taps(1.0,target,amount,amount,suffix)
		return
	var tween := target.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	target.set_meta("rank_count_tween",tween)
	tween.tween_method(set_shown_taps.bind(target,previous,amount,suffix),0.0,1.0,0.48)
	if amount > previous:
		pulse_live_label(target,true)

func set_shown_taps(weight: float, target: Label, previous: int, amount: int, suffix: String) -> void:
	var value := amount if weight == 1.0 else previous+int(roundf(float(amount-previous)*weight))
	target.set_meta("shown_taps",value)
	target.text = tap_count(value)+suffix

func pulse_live_label(target: Label, rising: bool) -> void:
	if target.has_meta("rank_pulse"):
		var old: Tween = target.get_meta("rank_pulse")
		if old.is_valid():
			old.kill()
	var normal := target.get_theme_color("font_color")
	if target.has_meta("rank_original_ink"):
		normal = target.get_meta("rank_original_ink")
	target.set_meta("rank_original_ink",normal)
	var highlight := (Color("#12715c") if light else Color("#88f2cf")) if rising else accent()
	target.add_theme_color_override("font_color",highlight)
	target.pivot_offset = target.size * 0.5
	target.scale = Vector2.ONE * 1.09
	var tween := target.create_tween().set_parallel(true)
	target.set_meta("rank_pulse",tween)
	tween.tween_property(target,"scale",Vector2.ONE,0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(tint: Color): target.add_theme_color_override("font_color",tint),highlight,normal,0.65)

func tap_count(taps: int) -> String:
	return game.format_number(taps) if taps < 10000000 else game.compact_stat(taps)

func _add_podium(entry: Dictionary, slot: int, waiting := false) -> void:
	var vacant := entry.is_empty()
	var rank := int(entry.get("rank",slot+1))
	var metal := Color("#8998a5") if vacant else Color(MEDALS.get(rank,"#a6d7f0"))
	var slot_frame := Control.new()
	slot_frame.name = "PlayerRankingPodiumPlace"+str(slot+1)
	slot_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_frame.size_flags_stretch_ratio = 1.12 if slot == 0 else 1.0
	slot_frame.size_flags_vertical = Control.SIZE_SHRINK_END
	slot_frame.custom_minimum_size.y = (159 if slot==0 else 141) if compact else (218 if slot==0 else 188)
	podium.add_child(slot_frame)
	var card := plate(slot_frame,metal,slot==0 and not vacant)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_top = 18.0 if compact else 27.0
	var column := stack(card,4 if compact else 7)
	column.alignment = BoxContainer.ALIGNMENT_END
	var base_size := 17 if compact else 23
	var name_label := caption(column,("…" if waiting else "Свободно") if vacant else str(entry.get("nickname","")),base_size,vacant)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.resized.connect(fit_podium_name.bind(name_label,base_size))
	fit_podium_name.call_deferred(name_label,base_size)
	if filter_index == 0:
		caption(column,"—" if vacant else str(entry.get("city","")),12 if compact else 15,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var chip := plate(column,metal,true)
	chip.custom_minimum_size.y = 37 if compact else 43
	var amount := caption(chip,"—" if vacant else tap_count(int(entry.get("taps",0))),15 if compact else 19,vacant)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not vacant:
		register_rank_card(entry,slot_frame,amount)
	var mark := Control.new()
	var crest_size := Vector2(70,57) if compact else (Vector2(112,92) if slot==0 else Vector2(98,81))
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_frame.add_child(mark)
	mark.anchor_left = 0.5
	mark.anchor_right = 0.5
	mark.offset_left = -crest_size.x * 0.5
	mark.offset_right = crest_size.x * 0.5
	mark.offset_bottom = crest_size.y
	var badge := TextureRect.new()
	badge.set_meta("keep_original_appearance",true)
	badge.texture = CREST
	badge.name = "PlayerRankingMedalArt"
	if vacant or rank in [2,3]:
		badge.material = finish_for_rank(2 if vacant else rank)
	if vacant:
		mark.modulate.a = 0.52
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_child(badge)
	badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var place := caption(mark,str(rank),23 if compact else (32 if slot==0 else 28))
	place.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	place.offset_bottom = -11
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place.add_theme_color_override("font_color",Color("#1a242e") if rank==2 else Color("#332010"))

func fit_podium_name(label: Label, base_size: int) -> void:
	if not is_instance_valid(label) or label.size.x < 10:
		return
	var font: Font = game.UI_FONT
	var points := base_size
	while points > 12 and font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x > label.size.x - 2.0:
		points -= 1
	if label.get_theme_font_size("font_size") != points:
		label.add_theme_font_size_override("font_size",points)

func _add_rank_row(entry: Dictionary) -> void:
	var shell := plate(rows,Color.TRANSPARENT,false)
	shell.custom_minimum_size.y = 49 if compact else 56
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",9)
	shell.add_child(line)
	var tile := plate(line,Color.TRANSPARENT,false)
	tile.custom_minimum_size.x = 40 if compact else 49
	var place := caption(tile,"%02d" % int(entry.get("rank",0)),17 if compact else 19)
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vertical_rule(line)
	var identity := stack(line,1)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption(identity,str(entry.get("nickname","")),17)
	if filter_index == 0:
		caption(identity,str(entry.get("city","")),12,true)
	var count := caption(line,tap_count(int(entry.get("taps",0))),17)
	count.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	register_rank_card(entry,shell,count)
