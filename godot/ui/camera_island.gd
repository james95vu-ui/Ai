extends Panel

const PULSE_MIN := 0.30
var pulse: TextureRect
var pulse_tween: Tween

func _ready() -> void:
	set_meta("keep_original_appearance",true)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20
	var face := StyleBoxFlat.new()
	face.bg_color = Color("#090b0e")
	face.border_color = Color("#222a33")
	face.set_border_width_all(1)
	face.set_corner_radius_all(roundi(size.y * 0.5))
	add_theme_stylebox_override("panel",face)
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0,0.5,1.0])
	colors.colors = PackedColorArray([Color("#539be200"),Color("#98dcff"),Color("#539be200")])
	var glow := GradientTexture2D.new()
	glow.gradient = colors
	glow.width = 64
	glow.height = 2
	pulse = TextureRect.new()
	pulse.name = "CameraIslandPulse"
	pulse.texture = glow
	pulse.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pulse)
	pulse.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pulse.offset_left = 9.0
	pulse.offset_right = -9.0
	pulse.offset_top = -4.0
	pulse.offset_bottom = -2.0
	pulse.hide()

func place_capsule(bounds: Rect2) -> void:
	position = bounds.position
	size = bounds.size
	var face := get_theme_stylebox("panel") as StyleBoxFlat
	face.set_corner_radius_all(roundi(bounds.size.y * 0.5))
	show()

func sync_pulse(active: bool, animate: bool) -> void:
	var visible_activity := active and visible
	pulse.visible = visible_activity
	if visible_activity and animate:
		if pulse_tween != null and pulse_tween.is_running():
			return
		pulse.modulate.a = PULSE_MIN
		pulse_tween = create_tween().set_loops()
		pulse_tween.tween_property(pulse,"modulate:a",1.0,0.42).set_trans(Tween.TRANS_SINE)
		pulse_tween.tween_property(pulse,"modulate:a",PULSE_MIN,0.62).set_trans(Tween.TRANS_SINE)
	else:
		if pulse_tween != null:
			pulse_tween.kill()
			pulse_tween = null
		pulse.modulate.a = 0.7
