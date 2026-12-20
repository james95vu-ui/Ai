extends Control

const BASE = preload("res://ui/icons/tap_chest_reward.svg")
const LID = preload("res://ui/icons/tap_chest_reward_lid.svg")
const ART_SIZE := Vector2(360,180)

var lid := TextureRect.new()
var body := Control.new()
var sparks := Control.new()
var open_amount := 0.0
var press_motion: Tween
var show_sparks := false

func _ready() -> void:
	custom_minimum_size.y = 172
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_texture(lid,LID)
	add_texture(TextureRect.new(),BASE)
	sparks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(sparks)
	sparks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sparks.draw.connect(draw_gold)
	resized.connect(sync_layers)
	sync_layers()

func add_texture(node: TextureRect, texture: Texture2D) -> void:
	node.texture = texture
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func unit() -> float:
	return minf(size.x / ART_SIZE.x,size.y / ART_SIZE.y)

func sync_layers() -> void:
	var zoom := unit()
	var origin := (size - ART_SIZE * zoom) * 0.5
	body.pivot_offset = size * Vector2(0.5,0.68)
	lid.pivot_offset = origin + Vector2(180,86) * zoom
	lid.scale = Vector2(1.0,lerpf(1.0,0.62,open_amount))
	lid.rotation = -0.07 * open_amount
	lid.position = Vector2(-4.0,-48.0) * zoom * open_amount
	sparks.queue_redraw()

func press() -> void:
	if press_motion != null:
		press_motion.kill()
	press_motion = create_tween().set_trans(Tween.TRANS_SINE)
	press_motion.tween_property(body,"scale",Vector2(1.035,0.93),0.075)
	press_motion.tween_property(body,"scale",Vector2.ONE,0.13).set_ease(Tween.EASE_OUT)

func set_open_amount(value: float) -> void:
	open_amount = value
	sync_layers()

func reveal(animate: bool) -> void:
	if not animate:
		set_open_amount(1.0)
		return
	show_sparks = true
	var motion := create_tween()
	motion.tween_method(set_open_amount,0.0,0.14,0.11).set_trans(Tween.TRANS_SINE)
	motion.tween_method(set_open_amount,0.14,1.0,0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await motion.finished

func draw_gold() -> void:
	if open_amount < 0.02:
		return
	var zoom := unit()
	sparks.draw_set_transform((size - ART_SIZE * zoom) * 0.5,0.0,Vector2.ONE * zoom)
	var mouth := PackedVector2Array([Vector2(90,88-39*open_amount),Vector2(266,88-48*open_amount),
		Vector2(252,90),Vector2(107,90)])
	sparks.draw_colored_polygon(mouth,Color("#263127"))
	sparks.draw_polyline(mouth,Color("#b58950"),1.6,true)
	if not show_sparks:
		return
	var reveal_alpha := smoothstep(0.0,0.45,open_amount)
	for i in range(12,0,-1):
		var radius := float(i)
		sparks.draw_circle(Vector2(180,91),radius*4.8,Color(1.0,0.72,0.25,reveal_alpha*0.024),true,-1.0,true)
	sparks.draw_line(Vector2(109,93),Vector2(251,93),Color(1.0,0.83,0.43,reveal_alpha*0.70),2.0,true)
	if reveal_alpha < 0.18:
		return
	var spread: Array[Vector2] = [Vector2(-94,-40),Vector2(-66,-60),Vector2(-43,-78),Vector2(-14,-71),
		Vector2(26,-75),Vector2(51,-59),Vector2(81,-47),Vector2(103,-32)]
	for i in range(spread.size()):
		var point := Vector2(180,94) + spread[i] * open_amount
		var ray := (3.0 + (i % 3)) * reveal_alpha
		var alpha := reveal_alpha * lerpf(1.0,0.6,smoothstep(0.7,1.0,open_amount))
		var diamond := PackedVector2Array([point+Vector2(0,-ray*1.6),point+Vector2(ray,0),
			point+Vector2(0,ray*1.6),point+Vector2(-ray,0)])
		sparks.draw_colored_polygon(diamond,Color(1.0,0.83,0.48,alpha))
