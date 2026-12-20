extends Control
## The original first photograph stays still. Snow is behind the login controls.

const ART := preload("res://assets/ui/login/login_slides_atlas.webp")
const FLAKE_COUNTS := [26, 19, 10]
const FLAKE_SPEEDS := [0.039, 0.063, 0.093]
const FLAKE_SIZES := [1.0, 1.6, 2.45]
const FLAKE_ALPHA := [0.40, 0.64, 0.78]

var _motion_enabled := true
var _app_suspended := false
var _photo: TextureRect
var _phase := 0.0
var _flakes: Array[Vector4] = []


func setup(effects_enabled: bool) -> void:
	_motion_enabled = effects_enabled
	name = "LoginSlideshow"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _photo == null:
		var plate := AtlasTexture.new()
		plate.atlas = ART
		plate.region = Rect2(0, 0, float(ART.get_width()) / 3.0, ART.get_height())
		plate.filter_clip = true
		_photo = TextureRect.new()
		_photo.name = "FirstPhoto"
		_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_photo.show_behind_parent = true
		_photo.texture = plate
		var shader := Shader.new()
		shader.code = """
shader_type canvas_item;

void fragment() {
	vec3 original = COLOR.rgb;
	float warm = smoothstep(0.08, 0.39, original.r - original.b);
	float brightness = dot(original, vec3(0.2126, 0.7152, 0.0722));
	vec3 cold = mix(original, vec3(brightness), 0.19);
	cold += vec3(-0.005, 0.016, 0.032) * (1.0 - brightness);
	COLOR.rgb = mix(cold, original, warm * 0.84);
}
"""
		var grading := ShaderMaterial.new()
		grading.shader = shader
		_photo.material = grading
		add_child(_photo)
		_photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1926542
		for layer in range(FLAKE_COUNTS.size()):
			for i in range(FLAKE_COUNTS[layer]):
				_flakes.append(Vector4(rng.randf(), rng.randf(), rng.randf(), layer))
	_update_motion()


func _ready() -> void:
	visibility_changed.connect(_update_motion)
	resized.connect(queue_redraw)
	_update_motion()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_app_suspended = true
		_update_motion()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_app_suspended = false
		_update_motion()


func _update_motion() -> void:
	set_process(_motion_enabled and not _app_suspended and is_visible_in_tree())
	queue_redraw()


func _process(delta: float) -> void:
	_phase += delta
	queue_redraw()


func _draw() -> void:
	if not _motion_enabled or size.x <= 0.0 or size.y <= 0.0:
		return
	var unit := clampf(size.x / 400.0, 0.72, 1.65)
	for flake in _flakes:
		var layer := int(flake.w)
		var radius: float = FLAKE_SIZES[layer] * (0.72 + flake.z * 0.63) * unit
		var sway := sin(_phase * (0.93 + 0.3 * flake.z) + flake.x * TAU) * (0.014 + flake.z * 0.024)
		var x := fposmod(flake.x + _phase * 0.014 + sway, 1.0)
		var y := fposmod(flake.y + _phase * FLAKE_SPEEDS[layer] * (0.8 + flake.z * 0.45), 1.0)
		var center := Vector2(x, y) * (size + Vector2(16.0, 16.0)) - Vector2(8.0, 8.0)
		var alpha: float = FLAKE_ALPHA[layer]
		draw_circle(center, radius * 1.72, Color(0.66, 0.85, 1.0, alpha * 0.15), true, -1.0, true)
		draw_circle(center, radius, Color(0.87, 0.95, 1.0, alpha), true, -1.0, true)
