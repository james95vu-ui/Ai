extends PanelContainer
## The rank page owns wallet validation; this card only presents its values.

const Ranks = preload("res://ui/player_ranks.gd")
const GLASS = preload("res://assets/ui/ranks/path_glass.svg")
const CHEVRONS = preload("res://assets/ui/ranks/path_chevrons.svg")
const GOLD := Color("#ffc85b")
const INK := Color("#edf2ff")
const MUTED := Color("#bcc9d8")

var _bold: Font
var _regular: Font
var _current_amount: Label
var _remaining_amount: Label
var _limit: Label
var _scale: RankScale

func setup(index: int, bold_font: Font, regular_font: Font, animate := true) -> void:
	_bold = bold_font
	_regular = regular_font
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#0c2134")
	frame.border_color = Color("#e0a944")
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(26)
	frame.set_content_margin_all(15)
	add_theme_stylebox_override("panel", frame)
	var sheen := _art(GLASS, Vector2.ZERO)
	sheen.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(sheen)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	add_child(stack)
	if index < 0:
		var waiting := _text("Прогресс пока недоступен. Ждём подтверждения баланса.", 22, MUTED)
		waiting.name = "RankGoalUnavailable"
		stack.add_child(waiting)
		return
	if index == Ranks.NAMES.size() - 1:
		stack.add_child(_text("Высшее звание", 26, GOLD, true))
		stack.add_child(_rank(index, "ДОСТИГНУТО", "RankPathCurrent", GOLD))
		var complete := _text("Все звания открыты", 20, INK)
		complete.name = "RankGoalComplete"
		stack.add_child(complete)
		return
	stack.add_child(_text("Путь к званию", 28, Color("#ffeac3"), true))
	var route := HBoxContainer.new()
	route.add_theme_constant_override("separation", 12)
	route.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(route)
	route.add_child(_rank(index, "СЕЙЧАС", "RankPathCurrent", Ranks.COLORS[index]))
	var arrow_channel := Control.new()
	arrow_channel.name = "RankPathArrows"
	arrow_channel.custom_minimum_size = Vector2(34,24)
	arrow_channel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrow_channel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_channel.clip_contents = true
	route.add_child(arrow_channel)
	var arrow := _art(CHEVRONS, Vector2(34,24))
	arrow_channel.add_child(arrow)
	arrow.size = Vector2(34,24)
	if animate:
		arrow.position.x = -6
		arrow.modulate.a = 0.3
		var flow := arrow.create_tween().set_loops()
		flow.tween_property(arrow,"position:x",6.0,0.95)
		flow.parallel().tween_property(arrow,"modulate:a",1.0,0.35)
		flow.parallel().tween_property(arrow,"modulate:a",0.0,0.30).set_delay(0.65)
		flow.tween_callback(func():
			arrow.position.x = -6
			arrow.modulate.a = 0.3)
	route.add_child(_rank(index + 1, "ЦЕЛЬ", "RankGoalTitle", GOLD))
	var meter_row := HBoxContainer.new()
	meter_row.add_theme_constant_override("separation", 10)
	stack.add_child(meter_row)
	var zero := _text("0", 18, INK)
	zero.autowrap_mode = TextServer.AUTOWRAP_OFF
	zero.size_flags_vertical = Control.SIZE_SHRINK_END
	meter_row.add_child(zero)
	_scale = RankScale.new()
	_scale.name = "RankPathScale"
	_scale.badge_font = _bold
	_scale.custom_minimum_size.y = 56
	_scale.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scale.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter_row.add_child(_scale)
	_limit = _text("", 18, INK)
	_limit.name = "RankPathLimit"
	_limit.size_flags_vertical = Control.SIZE_SHRINK_END
	_limit.autowrap_mode = TextServer.AUTOWRAP_OFF
	meter_row.add_child(_limit)
	var divider := ColorRect.new()
	divider.color = Color("#49718c55")
	divider.custom_minimum_size.y = 1
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(divider)
	var amounts := HBoxContainer.new()
	amounts.add_theme_constant_override("separation", 12)
	stack.add_child(amounts)
	_current_amount = _metric(amounts, "RankPathBalance", "На балансе", INK)
	var split := ColorRect.new()
	split.color = Color("#66839a77")
	split.custom_minimum_size = Vector2(1, 46)
	split.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	amounts.add_child(split)
	_remaining_amount = _metric(amounts, "RankGoalAmount", "До повышения", GOLD)

func update_values(balance: int, threshold: int, balance_text: String, goal_text: String, limit_text: String) -> void:
	if not is_instance_valid(_scale) or threshold <= 0:
		return
	_current_amount.text = balance_text
	_remaining_amount.text = goal_text
	_limit.text = limit_text
	_scale.fill_ratio = clampf(float(balance) / float(threshold), 0.0, 1.0)

func _rank(index: int, caption: String, node_name: String, ink: Color) -> HBoxContainer:
	var group := HBoxContainer.new()
	group.alignment = BoxContainer.ALIGNMENT_CENTER
	group.add_theme_constant_override("separation", 10)
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_child(Ranks.badge(index, 71))
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 1)
	group.add_child(names)
	var kicker := _text(caption, 18, Color("#ebd29c"))
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	names.add_child(kicker)
	var title := _text(Ranks.NAMES[index], 27, ink, true)
	title.name = node_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	names.add_child(title)
	return group

func _metric(row: HBoxContainer, node_name: String, caption: String, ink: Color) -> Label:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)
	row.add_child(column)
	var amount := _text("", 30, ink, true)
	amount.name = node_name
	amount.autowrap_mode = TextServer.AUTOWRAP_OFF
	column.add_child(amount)
	column.add_child(_text(caption, 17, MUTED))
	return amount

func _text(value: String, font_size: int, ink: Color, strong := false) -> Label:
	var entry := Label.new()
	entry.text = value
	entry.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.add_theme_font_override("font", _bold if strong else _regular)
	entry.add_theme_font_size_override("font_size", font_size)
	entry.add_theme_color_override("font_color", ink)
	return entry

func _art(texture: Texture2D, extent: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.custom_minimum_size = extent
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return rect

class RankScale extends Control:
	const BAR_Y := 44.0
	const BAR_INSET := 6.0
	const BUBBLE_HEIGHT := 25.0
	var badge_font: Font
	var fill_ratio := 0.0:
		set(value):
			if is_equal_approx(fill_ratio, value):
				return
			fill_ratio = value
			queue_redraw()

	func _draw() -> void:
		if badge_font == null or size.x <= 2.0 * BAR_INSET:
			return
		var track_width := size.x - 2.0 * BAR_INSET
		var marker := BAR_INSET + fill_ratio * track_width
		draw_line(Vector2(BAR_INSET, BAR_Y), Vector2(size.x - BAR_INSET, BAR_Y),
				Color("#3b5671"), 9, true)
		draw_line(Vector2(BAR_INSET, BAR_Y - 4.0), Vector2(size.x - BAR_INSET, BAR_Y - 4.0),
				Color("#8196b0"), 1, true)
		for index in range(1, 6):
			var x := BAR_INSET + track_width * index / 5.0
			draw_line(Vector2(x, BAR_Y - 8), Vector2(x, BAR_Y + 7),
					Color("#a5b7cd"), 1.5, true)
		if fill_ratio > 0.0:
			draw_line(Vector2(BAR_INSET, BAR_Y), Vector2(marker, BAR_Y), Color("#fbc45d"), 9, true)
			draw_circle(Vector2(BAR_INSET, BAR_Y), 4.5, Color("#fbc45d"), true, -1.0, true)
		draw_circle(Vector2(marker, BAR_Y), 9, Color("#0e2136"), true, -1.0, true)
		draw_circle(Vector2(marker, BAR_Y), 8, Color("#ffd978"), false, 2.0, true)
		draw_circle(Vector2(marker, BAR_Y), 4, Color("#ffd978"), true, -1.0, true)
		var percentage := "%d%%" % floori(fill_ratio * 100.0)
		var text_width := badge_font.get_string_size(percentage, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var bubble_width := maxf(42.0, text_width + 16.0)
		var bubble_left := clampf(marker - bubble_width * 0.5, 0.0, maxf(0.0, size.x - bubble_width))
		var pointer_x := clampf(marker, bubble_left + 6.0, bubble_left + bubble_width - 6.0)
		var bubble := StyleBoxFlat.new()
		bubble.bg_color = Color("#503a79")
		bubble.border_color = Color("#a588d3")
		bubble.set_border_width_all(1)
		bubble.set_corner_radius_all(7)
		var r := Rect2(bubble_left, 0, bubble_width, BUBBLE_HEIGHT)
		draw_style_box(bubble, r)
		draw_colored_polygon(PackedVector2Array([
			Vector2(pointer_x - 5, BUBBLE_HEIGHT - 2), Vector2(pointer_x + 5, BUBBLE_HEIGHT - 2),
			Vector2(marker, BAR_Y - 13)]), Color("#8b6dc2"))
		var pos := Vector2(bubble_left + (bubble_width - text_width) * 0.5,
				(BUBBLE_HEIGHT - badge_font.get_height(16)) * 0.5 + badge_font.get_ascent(16))
		draw_string(badge_font, pos, percentage, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#fcf6ff"))
