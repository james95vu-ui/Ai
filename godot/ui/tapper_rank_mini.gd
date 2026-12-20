extends Control

const Feed = preload("res://ui/player_rank_feed.gd")
const ROW_HEIGHT := 34.0
const WIDTH := 205.0
const BODY_HEIGHT := 107.0
const FOLD_HEIGHT := 39.0
const LIVE_INTERVAL := 3.0
const FOLD_STATE := &"tapper_rank_mini_folded"
const CUP_PALETTES := [["#fff3a7","#f2ac3f","#9d4c16"],["#f0f7ff","#9fbcce","#4f667e"],["#ffdbb0","#ca8e60","#793f2a"]]
static var cups: Array[Texture2D] = []

var host: Control
var clock: Timer
var cards := {}
var account_key := ""
var light := false
var expanded := true
var clip_view: Control
var fold: Button
var fold_tween: Tween
var footer_hint := "Тапай, чтобы войти в топ"
var idle_left := 0.75
var idle_slot := 0

func setup(game: Control) -> void:
	host = game
	light = host.appearance_mode == 1
	name = "TapperRankMini"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_view = Control.new()
	clip_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_view.clip_contents = true
	clip_view.size = Vector2(WIDTH,BODY_HEIGHT)
	add_child(clip_view)
	var plate := Panel.new()
	plate.set_meta("keep_original_appearance",true)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel",surface())
	plate.size = Vector2(WIDTH,BODY_HEIGHT)
	clip_view.add_child(plate)
	for i in [1,2]:
		var divider := ColorRect.new()
		divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
		divider.color = Color("#40556536") if light else Color("#a8c8dd30")
		divider.position = Vector2(9,3 + i*ROW_HEIGHT)
		divider.size = Vector2(WIDTH-18,1)
		clip_view.add_child(divider)
	fold = host.button("",toggle_panel,1,16)
	fold.name = "TapperRankMiniFold"
	fold.set_meta("keep_original_appearance",true)
	fold.custom_minimum_size = Vector2.ZERO
	fold.size = Vector2(WIDTH,FOLD_HEIGHT)
	fold.clip_text = true
	fold.add_theme_font_override("font",host.UI_FONT)
	fold.add_theme_constant_override("outline_size",0)
	fold.add_theme_color_override("font_color",ink(true))
	fold.add_theme_color_override("font_hover_color",ink())
	fold.add_theme_color_override("font_pressed_color",ink())
	for state in ["normal","hover","pressed"]:
		fold.add_theme_stylebox_override(state,surface(state != "normal"))
	add_child(fold)
	clock = Timer.new()
	clock.name = "TapperRankMiniTimer"
	clock.one_shot = true
	clock.timeout.connect(refresh)
	add_child(clock)
	account_key = str(host.online_client.user_id)
	var data := Feed.peek(host,null)
	render(data.get("rows",[]),data.is_empty())
	update_hint(data)
	set_folded(bool(host.get_meta(FOLD_STATE,false)),false)
	if expanded:
		if data.is_empty():
			refresh.call_deferred()
		else:
			clock.start(LIVE_INTERVAL)

func ink(muted := false) -> Color:
	if light:
		return Color("#34485b") if muted else Color("#182530")
	return Color("#b5cede") if muted else Color("#ecf3f8")

func surface(active := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = (Color("#dce8f1") if active else Color("#e8eef4e9")) if light else (Color("#313b43") if active else Color("#181c20e9"))
	style.border_color = Color("#758c9b9e") if light else Color("#91a8ba88")
	style.set_border_width_all(2)
	style.set_corner_radius_all(13)
	return style

func toggle_panel() -> void:
	host.set_meta(FOLD_STATE,expanded)
	set_folded(expanded,true)
	if expanded:
		refresh.call_deferred()

func set_folded(folded: bool, animate: bool) -> void:
	expanded = not folded
	if not expanded:
		clock.stop()
	update_fold_text()
	if is_instance_valid(fold_tween) and fold_tween.is_valid():
		fold_tween.kill()
	var height := BODY_HEIGHT if expanded else 0.0
	clip_view.show()
	if animate and host.effects_enabled:
		fold_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		fold_tween.tween_property(clip_view,"size:y",height,0.22)
		fold_tween.tween_property(fold,"position:y",height + (4.0 if expanded else 0.0),0.22)
		fold_tween.chain().tween_callback(clip_view.set_visible.bind(expanded))
	else:
		clip_view.size.y = height
		fold.position.y = height + (4.0 if expanded else 0.0)
		clip_view.visible = expanded
	idle_left = 0.8

func update_fold_text() -> void:
	fold.text = footer_hint + "    ▴" if expanded else "Показать тройку    ▾"
	fold.accessibility_name = "Скрыть тройку лидеров" if expanded else "Показать тройку лидеров"

func update_hint(data: Dictionary) -> void:
	var entries: Array = data.get("rows",[])
	var me: Dictionary = data.me if data.get("me") is Dictionary else {}
	var my_rank := int(me.get("rank",0))
	var my_taps := int(me.get("taps",0))
	if my_rank == 1:
		footer_hint = "Ты лидируешь!"
	elif entries.size() >= 3 and entries[2] is Dictionary:
		var try_for_first := my_rank in [2,3]
		var cutoff: Dictionary = entries[0] if try_for_first else entries[2]
		var remaining := maxi(1,int(cutoff.get("taps",0))-my_taps+1)
		footer_hint = ("До 1-го: " if try_for_first else "До топ-3: ") + str(host.compact_stat(remaining))
	else:
		footer_hint = "Каждый тап важен"
	update_fold_text()

func refresh() -> void:
	if not expanded or not is_inside_tree() or not is_visible_in_tree() or is_queued_for_deletion():
		return
	var current_owner := str(host.online_client.user_id)
	if current_owner != account_key:
		account_key = current_owner
		render([],true)
		update_hint({})
	if account_key.is_empty():
		clock.start(8.0)
		return
	var result := await Feed.refresh(host,null)
	if not expanded or not is_inside_tree() or is_queued_for_deletion():
		return
	if current_owner != str(host.online_client.user_id):
		clock.start(1.0)
		return
	if result.get("ok",false):
		render(result.data.rows)
		update_hint(result.data)
	clock.start(LIVE_INTERVAL if result.get("ok",false) else 12.0)

func _process(delta: float) -> void:
	if not expanded or not host.effects_enabled or not is_visible_in_tree():
		return
	idle_left -= delta
	if idle_left > 0.0:
		return
	idle_left = 1.22
	var slot := idle_slot
	idle_slot = (idle_slot+1)%3
	for item: Dictionary in cards.values():
		if item.slot == slot and item.points >= 0:
			if not item.has("jump") or not item.jump.is_running():
				jump(item,false)
			return

static func cup_texture(index: int) -> Texture2D:
	if cups.is_empty():
		for palette: Array in CUP_PALETTES:
			var svg := """
<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 48 48">
<defs><linearGradient id="metal" x1="0" x2="1" y1="0" y2="1" gradientUnits="objectBoundingBox">
<stop stop-color="%s"/><stop offset=".4" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>
<path d="M12 12H5v5c0 6 6 10 13 10m18-15h7v5c0 6-6 10-13 10" fill="none" stroke="url(#metal)" stroke-width="4" stroke-linecap="round"/>
<path d="M11 7h26l-2 14c-1 6-5 10-9 12v5l8 3v3H14v-3l8-3v-5c-4-2-8-6-9-12z" fill="#12171e" stroke="#131a20" stroke-width="3"/>
<path d="M11 6h26l-2 14c-1 6-5 10-9 12v6l8 3v3H14v-3l8-3v-6c-4-2-8-6-9-12z" fill="url(#metal)"/>
<path d="M12 7h24M16 10l2 9M18 41h12" stroke="#fffbea" stroke-opacity=".67" stroke-width="1.7" stroke-linecap="round"/>
<path d="m24 13 2.8 5.2 5.9.9-4.3 4.1 1 5.8-5.4-2.7-5.4 2.7 1-5.8-4.3-4.1 5.9-.9z" fill="#fffdf3" fill-opacity=".72"/>
</svg>""" % palette
			var art := Image.new()
			art.load_svg_from_string(svg)
			cups.append(ImageTexture.create_from_image(art))
	return cups[clampi(index,0,2)]

func add_text(parent: Control, rect: Rect2, points: int, tint: Color) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",host.UI_FONT)
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",tint)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.set_meta("keep_original_appearance",true)
	parent.add_child(label)
	return label

func make_card() -> Dictionary:
	var frame := Control.new()
	frame.name = "TapperRankMiniRow"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size = Vector2(WIDTH-12,ROW_HEIGHT)
	clip_view.add_child(frame)
	var cup := TextureRect.new()
	cup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cup.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cup.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cup.position = Vector2(0,3)
	cup.size = Vector2(30,28)
	cup.pivot_offset = cup.size * 0.5
	cup.set_meta("keep_original_appearance",true)
	frame.add_child(cup)
	var rank := add_text(frame,Rect2(29,3,14,28),16,ink(true))
	var title := add_text(frame,Rect2(46,3,72,28),17,ink())
	var score := add_text(frame,Rect2(120,3,73,28),16,ink(true))
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return {"frame":frame,"cup":cup,"rank":rank,"title":title,"score":score,"points":-1,"shown_points":-1,"slot":-1}

func jump(item: Dictionary, strong: bool) -> void:
	if item.has("jump") and item.jump.is_valid():
		item.jump.kill()
	var cup: TextureRect = item.cup
	var title: Label = item.title
	var score: Label = item.score
	var glow := Color("#52672b") if light else Color("#ffe4a3")
	var tween := cup.create_tween()
	item.jump = tween
	tween.tween_method(func(t: float) -> void:
		var arc := sin(PI*t)
		var bounce := arc*arc
		cup.position.y = 3.0-(10.0 if strong else 5.5)*bounce
		cup.rotation = 0.14*sin(TAU*t)*arc
		cup.scale = Vector2.ONE*(1.0+0.12*bounce)
		title.position.y = 3.0-(4.8 if strong else 2.6)*bounce
		if strong:
			score.add_theme_color_override("font_color",ink(true).lerp(glow,arc)),0.0,1.0,0.46 if strong else 0.60)
	tween.tween_callback(func() -> void:
		cup.position.y = 3.0
		cup.rotation = 0.0
		cup.scale = Vector2.ONE
		title.position.y = 3.0
		score.add_theme_color_override("font_color",ink(true)))

func send_to_slot(item: Dictionary, target: Vector2, rising: bool) -> void:
	var frame: Control = item.frame
	var origin := frame.position
	var side := 7.0 if rising else -7.0
	frame.z_index = 2 if rising else 1
	var tween := frame.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	item.motion = tween
	tween.tween_method(func(t: float) -> void:
		frame.position = origin.lerp(target,t) + Vector2(side*sin(PI*t),0),0.0,1.0,0.42)
	tween.tween_callback(func() -> void:
		frame.position = target
		frame.z_index = 0)

func show_points(item: Dictionary, amount: int) -> void:
	item.shown_points = amount
	var score: Label = item.score
	var value := "—" if amount < 0 else str(host.format_number(amount))
	var font: Font = host.UI_FONT
	if font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x > score.size.x:
		value = str(host.compact_stat(amount))
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	score.add_theme_font_size_override("font_size",clampi(floori(16.0*score.size.x/maxf(1.0,width)),12,16))
	score.text = value

func change_points(item: Dictionary, amount: int, animate: bool) -> void:
	var start := int(item.shown_points)
	if item.has("rolling") and item.rolling.is_valid():
		item.rolling.kill()
	if not animate or start < 0 or amount < 0 or start == amount:
		show_points(item,amount)
		return
	var tween: Tween = item.score.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	item.rolling = tween
	tween.tween_method(func(t: float) -> void:
		show_points(item,amount if t >= 1.0 else start+int(roundf(float(amount-start)*t))),0.0,1.0,0.42)

func render(entries: Array, waiting := false) -> void:
	var next := {}
	for i in range(3):
		var player: Dictionary = entries[i] if entries.size() > i and entries[i] is Dictionary else {}
		var key := Feed.player_key(player) if not player.is_empty() else "vacancy:"+str(i)
		var existed := cards.has(key)
		var item: Dictionary = cards[key] if existed else make_card()
		var frame: Control = item.frame
		var rank := int(player.get("rank",i+1))
		var slot_changed: bool = existed and item.slot != i
		var target := Vector2(5,3 + i*ROW_HEIGHT)
		var points := int(player.get("taps",-1))
		item.rank.text = str(rank)
		item.title.text = ("…" if waiting else "—") if player.is_empty() else str(player.get("nickname",""))
		var name_width: float = host.UI_FONT.get_string_size(item.title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		item.title.add_theme_font_size_override("font_size",clampi(floori(17.0*item.title.size.x/maxf(1.0,name_width)),13,17))
		item.cup.texture = cup_texture(rank-1)
		item.cup.modulate.a = 0.35 if player.is_empty() else 1.0
		if slot_changed or not host.effects_enabled:
			if item.has("motion") and item.motion.is_valid():
				item.motion.kill()
		if host.effects_enabled and slot_changed:
			send_to_slot(item,target,i < int(item.slot))
		elif not existed or not host.effects_enabled:
			frame.position = target
			frame.z_index = 0
		if not existed or points != item.points or not host.effects_enabled:
			change_points(item,points,host.effects_enabled and existed)
		if host.effects_enabled and existed and not player.is_empty() and (slot_changed or points > int(item.points)):
			jump(item,true)
		item.points = points
		item.slot = i
		next[key] = item
	for key: String in cards:
		if not next.has(key):
			cards[key].frame.queue_free()
	cards = next
