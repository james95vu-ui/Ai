extends Control

signal multiplier_reached(step: int, color: Color)

const MAX_SERIES := 50
const DRAIN_GRACE_SECONDS := 0.15
const DRAIN_PER_SECOND := 12.0
const EMPTY_HOLD_SECONDS := 2.0
const METER_SIZE := Vector2(32,352)
const TRACK := Rect2(6,7,20,338)
const LOW_COLOR := Color("#63e59a")
const MID_COLOR := Color("#ffd769")
const HIGH_COLOR := Color("#ff263b")
const IDLE_COLOR := Color("#d9dce1")

var series := 0
var empty_seconds := 0.0
var last_tick_usec := 0
var quiet := 0.0
var charge := 0.0
var highest_multiplier := 0
var displayed := 0.0
var opening := 0.0
var pulse := 0.0
var pulse_age := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = METER_SIZE
	hide()
	set_process(false)

static func tier(value: float) -> int:
	if value >= 34.0:
		return 2
	return 1 if value >= 17.0 else 0

static func gradient_color(value: float) -> Color:
	var progress := clampf(value / MAX_SERIES,0.0,1.0)
	if progress >= 1.0:
		return HIGH_COLOR
	if progress <= 0.5:
		return LOW_COLOR.lerp(MID_COLOR,progress * 2.0)
	return MID_COLOR.lerp(HIGH_COLOR,progress * 2.0 - 1.0)

func feedback_color() -> Color:
	return gradient_color(displayed) if charge > 1.0 and is_visible_in_tree() else IDLE_COLOR

func register_press() -> void:
	sync_clock()
	empty_seconds = 0.0
	var old := series
	charge = minf(MAX_SERIES,charge+1.0)
	series = floori(charge)
	if series == MAX_SERIES:
		displayed = charge
	quiet = 0.0
	@warning_ignore("integer_division")
	var multiplier_step := series / 10
	if multiplier_step > highest_multiplier:
		highest_multiplier = multiplier_step
		multiplier_reached.emit(multiplier_step,feedback_color())
	if visible or series >= 2:
		if tier(old) != tier(series) or (series == MAX_SERIES and old != MAX_SERIES):
			pulse = 1.0
			pulse_age = 0.0
		elif not visible:
			modulate.a = 0.0
		show()
		queue_redraw()
	set_process(true)

func _process(_delta: float) -> void:
	sync_clock()

func sync_clock() -> void:
	var now := Time.get_ticks_usec()
	if is_processing() and last_tick_usec > 0:
		advance((now - last_tick_usec) / 1000000.0)
	last_tick_usec = now

func advance(delta: float) -> void:
	var prior_quiet := quiet
	quiet += delta
	var drain_time := maxf(0.0,quiet-DRAIN_GRACE_SECONDS)-maxf(0.0,prior_quiet-DRAIN_GRACE_SECONDS)
	var prior_charge := charge
	charge = maxf(0.0,charge-DRAIN_PER_SECOND*drain_time)
	series = floori(charge)
	displayed = move_toward(displayed,charge,320.0*delta)
	if is_zero_approx(charge):
		charge = 0.0
		displayed = 0.0
		highest_multiplier = 0
		pulse = 0.0
		empty_seconds += maxf(0.0,drain_time - prior_charge / DRAIN_PER_SECOND)
	if charge == 0.0 and (not visible or empty_seconds >= EMPTY_HOLD_SECONDS):
		hide()
		opening = 0.0
		pulse = 0.0
		set_process(false)
		return
	if visible:
		opening = move_toward(opening,1.0,9.0*delta)
		pulse = move_toward(pulse,0.0,2.1*delta)
		pulse_age += delta
		modulate.a = opening * (0.25 + 0.75*smoothstep(0.0,4.0,charge))
		queue_redraw()

func _draw() -> void:
	var w := METER_SIZE.x
	var h := METER_SIZE.y
	var active_color := gradient_color(displayed)
	var frame := PackedVector2Array([Vector2(6,1), Vector2(w-6,1), Vector2(w-1,6),
		Vector2(w-1,h-6), Vector2(w-6,h-1), Vector2(6,h-1), Vector2(1,h-6), Vector2(1,6)])
	draw_colored_polygon(frame,Color("#091923f2"))
	frame.append(frame[0])
	draw_polyline(frame,Color("#a88b58").lerp(active_color,pulse * 0.6),1.5,true)
	draw_rect(TRACK,Color("#111d28"))
	draw_rect(TRACK.grow(1.0),Color("#364352"),false,1.0)

	# Split at yellow so vertex interpolation follows the same gradient as the tap text.
	var midpoint := MAX_SERIES * 0.5
	draw_fill(0.0,minf(displayed,midpoint))
	draw_fill(midpoint,displayed)
	if pulse > 0.0:
		var y := TRACK.end.y - displayed / MAX_SERIES * TRACK.size.y
		var point := Vector2(w * 0.5,y)
		draw_line(Vector2(TRACK.position.x,y),Vector2(TRACK.end.x,y),Color(active_color,pulse * 0.87),2.0,true)
		for i in range(4):
			var angle := TAU * float(i) / 4.0 + 0.65
			var spark := point + Vector2.from_angle(angle) * (4.0 + 20.0 * pulse_age)
			draw_circle(spark,1.4 + pulse,Color(active_color,pulse * 0.85),true,-1.0,true)

func draw_fill(bottom: float, top: float) -> void:
	if top <= bottom:
		return
	var y_bottom := TRACK.end.y - bottom / MAX_SERIES * TRACK.size.y
	var y_top := TRACK.end.y - top / MAX_SERIES * TRACK.size.y
	var low := gradient_color(bottom)
	var high := gradient_color(top)
	draw_polygon(PackedVector2Array([
		Vector2(TRACK.position.x,y_top), Vector2(TRACK.end.x,y_top),
		Vector2(TRACK.end.x,y_bottom), Vector2(TRACK.position.x,y_bottom)
	]),PackedColorArray([high,high,low,low]))
