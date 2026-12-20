extends Control

signal continued

const Ranks = preload("res://ui/player_ranks.gd")
const GOLD := Color("#ffd76b")
const PANEL_ART = preload("res://assets/ui/rewards/rank_panel.webp")
const BUTTON_ART = preload("res://assets/ui/rewards/rank_button.webp")
const REWARD_ART = preload("res://assets/ui/rewards/reward_strip.webp")
const MASTER_ART = preload("res://assets/ui/rewards/master_badge.webp")
var elapsed := 0.0
var animated := true
var accent := Color("#92e381")
var canvas: Control
var badge: TextureRect
const TITLE_FONT: Font = preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")
var detail_style: StyleBoxFlat
var card_size := Vector2(640, 790)

func setup(index: int, amount: String, effects: bool, heading := "", display_title := "", detail := "", button_text := "", badge_override: Texture2D = null):
	animated = effects
	accent = Color("#9bff2c") if Ranks.NAMES[index] == "Мастер" else Ranks.COLORS[index]
	if badge_override != null:
		accent = GOLD
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 100
	var shade := ColorRect.new()
	shade.color = Color("#030711cf")
	shade.set_meta("appearance_modal_dim",shade.color)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.size = card_size
	add_child(canvas)
	canvas.draw.connect(draw_card)
	var heading_label := caption("НОВОЕ ЗВАНИЕ!" if heading.is_empty() else heading, Rect2(24, 48, 592, 60), 46, Color.WHITE)
	fit_caption(heading_label, 46, 580)
	var brand := TextureRect.new()
	brand.texture = preload("res://assets/redesign/icons/city-silhouette.svg")
	brand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brand.position = Vector2(288, 118)
	brand.size = Vector2(64, 42)
	brand.modulate = GOLD
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(brand)
	badge = Ranks.badge(index, 340)
	if Ranks.NAMES[index] == "Мастер":
		badge.texture = MASTER_ART
	if badge_override != null:
		badge.texture = badge_override
	badge.size = Vector2(340, 340)
	badge.position = Vector2(150, 152)
	if badge_override != null:
		badge.size = Vector2(308, 308)
		badge.position = Vector2(166, 154)
	badge.pivot_offset = badge.size * 0.5
	canvas.add_child(badge)
	var rank_title := caption(Ranks.NAMES[index] if display_title.is_empty() else display_title, Rect2(32, 465, 576, 74), 60, accent)
	fit_caption(rank_title, 60, 560)
	var reward_art := TextureRect.new()
	reward_art.texture = REWARD_ART
	reward_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	reward_art.position = Vector2(70, 548)
	reward_art.size = Vector2(500, 140)
	reward_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if detail.is_empty():
		canvas.add_child(reward_art)
		var amount_label := caption("+" + amount + " монет", Rect2(230, 590, 300, 58), 36, Color("#fff4d5"))
		amount_label.name = "RewardAmount"
		fit_caption(amount_label, 36, 290)
	else:
		reward_art.free()
		detail_style = StyleBoxFlat.new()
		detail_style.bg_color = Color("#0c2434")
		detail_style.border_color = Color("#8b713f")
		detail_style.set_border_width_all(1)
		detail_style.set_corner_radius_all(13)
		var detail_label := caption(detail, Rect2(82, 566, 476, 66), 30, Color("#fff4d5"))
		detail_label.name = "RewardDetail"
		fit_caption(detail_label, 30, 455)
	var button_art := TextureRect.new()
	button_art.texture = BUTTON_ART
	button_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	button_art.position = Vector2(70, 650)
	button_art.size = Vector2(500, 140)
	button_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(button_art)
	var next := Button.new()
	next.name = "RewardContinue"
	next.text = "Забрать награду" if button_text.is_empty() else button_text
	next.position = Vector2(108, 684)
	next.size = Vector2(424, 64)
	next.add_theme_font_override("font", TITLE_FONT)
	next.add_theme_font_size_override("font_size", 28)
	for state in ["normal", "hover", "pressed"]:
		next.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("#fff6c4")
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(24)
	next.add_theme_stylebox_override("focus", focus)
	next.mouse_entered.connect(func(): button_art.modulate = Color(1.12, 1.12, 1.12))
	next.mouse_exited.connect(func(): button_art.modulate = Color.WHITE)
	next.button_down.connect(func(): button_art.modulate = Color(0.85, 0.85, 0.85))
	next.button_up.connect(func(): button_art.modulate = Color.WHITE)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		next.add_theme_color_override(state, Color("#37220b"))
	next.pressed.connect(func(): continued.emit())
	canvas.add_child(next)
	resized.connect(layout)
	layout()
	next.grab_focus()
	set_process(animated)
	if animated:
		canvas.modulate.a = 0.0
		canvas.pivot_offset = card_size * 0.5
		canvas.rotation = -0.015
		var reveal := create_tween().set_parallel(true)
		reveal.tween_property(canvas, "modulate:a", 1.0, 0.24)
		reveal.tween_property(canvas, "rotation", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func caption(text: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var text_label := Label.new()
	text_label.text = text
	text_label.position = rect.position
	text_label.size = rect.size
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.add_theme_font_override("font", TITLE_FONT)
	text_label.add_theme_font_size_override("font_size", font_size)
	text_label.add_theme_color_override("font_color", color)
	text_label.add_theme_color_override("font_outline_color", Color("#071020"))
	text_label.add_theme_constant_override("outline_size", 2)
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(text_label)
	return text_label

func fit_caption(text_label: Label, starting_size: int, available_width: float):
	text_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var font_size := starting_size
	while font_size > 18 and TITLE_FONT.get_string_size(text_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available_width:
		font_size -= 1
	text_label.add_theme_font_size_override("font_size", font_size)

func layout():
	var factor := minf(1.0, minf((size.x - 32.0) / card_size.x, (size.y - 48.0) / card_size.y))
	canvas.scale = Vector2.ONE * maxf(0.1, factor)
	canvas.position = (size - card_size * canvas.scale) * 0.5

func _process(delta: float):
	if animated and is_instance_valid(canvas):
		elapsed += delta
		canvas.queue_redraw()

func draw_card():
	var pulse := 0.7 + 0.3 * sin(elapsed * 2.3)
	canvas.draw_texture_rect(PANEL_ART, Rect2(-20, -24, 680, 838), false)
	var center := Vector2(320, 322)
	for ring in range(24, 0, -1):
		var glow := Color(accent, (0.008 + 0.005 * pulse))
		canvas.draw_circle(center, 95 + ring * 7, glow)
	if detail_style != null:
		canvas.draw_style_box(detail_style, Rect2(70, 565, 500, 70))
	canvas.draw_line(Vector2(148, 140), Vector2(270, 140), GOLD, 2, true)
	canvas.draw_line(Vector2(492, 140), Vector2(370, 140), GOLD, 2, true)
	for spark in range(36):
		var x := 22.0 + fmod(spark * 137.5, 596)
		var y := 185.0 + fmod(spark * 97.0 - elapsed * (10 + spark % 5) + 6000, 485)
		var alpha := 0.2 + 0.65 * absf(sin(elapsed * 1.3 + spark))
		canvas.draw_circle(Vector2(x, y), 1.2 + spark % 3 * 0.45, Color(GOLD, alpha))

func play_sound(volume: int):
	var rate := 22050
	var data := PackedByteArray()
	data.resize(rate * 2)
	for sample in range(rate):
		var time := float(sample) / rate
		var value := 0.0
		for note in range(4):
			var age := time - note * 0.1
			if age >= 0.0:
				var frequency: float = [523.25, 659.25, 783.99, 1046.5][note]
				value += sin(TAU * frequency * age) * minf(age * 100, 1.0) * exp(-age * 5.5) * 0.18
		data.encode_s16(sample * 2, clampi(roundi(value * 32767), -32768, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = linear_to_db(volume / 100.0) - 6.0
	add_child(player)
	player.play()
