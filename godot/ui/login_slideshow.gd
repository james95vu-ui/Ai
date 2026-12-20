extends Control
## Artwork only. Authentication controls are siblings, never part of a slide.

const ART := preload("res://assets/ui/login/login_slides_atlas.webp")
const SLIDE_COUNT := 3
const SLIDE_SECONDS := 5.0
const FADE_SECONDS := 0.75
var slide_index := 0
var _motion_enabled := true
var _app_suspended := false
var _clock: Timer
var _plates: Array[AtlasTexture] = []
var _back: TextureRect
var _front: TextureRect
var _fade: Tween

func setup(effects_enabled: bool) -> void:
	_motion_enabled = effects_enabled
	name = "LoginSlideshow"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index in range(SLIDE_COUNT):
		var plate := AtlasTexture.new()
		plate.atlas = ART
		var width := ART.get_width() / float(SLIDE_COUNT)
		plate.region = Rect2(width * index, 0, width, ART.get_height())
		plate.filter_clip = true
		_plates.append(plate)
	_back = _layer()
	_front = _layer()
	_back.texture = _plates[0]
	_front.modulate.a = 0.0
	_clock = Timer.new()
	_clock.name = "SlideTimer"
	_clock.wait_time = SLIDE_SECONDS
	_clock.timeout.connect(_next_slide)
	add_child(_clock)

func _ready() -> void:
	visibility_changed.connect(_update_clock)
	_update_clock()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_app_suspended = true
		_update_clock()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_app_suspended = false
		_update_clock()

func _update_clock() -> void:
	if not is_inside_tree() or not is_instance_valid(_clock):
		return
	if _motion_enabled and not _app_suspended and is_visible_in_tree():
		if _clock.is_stopped():
			_clock.start(SLIDE_SECONDS)
		return
	_clock.stop()
	if _fade != null and _fade.is_running():
		_fade.kill()
		_finish_slide()

func _layer() -> TextureRect:
	var rect := TextureRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect

func _next_slide() -> void:
	if not _motion_enabled or _app_suspended or not is_visible_in_tree():
		return
	if _fade != null and _fade.is_running():
		return
	slide_index = (slide_index + 1) % _plates.size()
	_front.texture = _plates[slide_index]
	_front.modulate.a = 0.0
	_fade = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade.tween_property(_front, "modulate:a", 1.0, FADE_SECONDS)
	_fade.finished.connect(_finish_slide, CONNECT_ONE_SHOT)

func _finish_slide() -> void:
	_back.texture = _plates[slide_index]
	_front.modulate.a = 0.0
	_front.texture = null
	_fade = null
