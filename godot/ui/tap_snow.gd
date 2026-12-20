extends Node2D
## Cosmetic layers follow actual panels and never handle pointer input.

const START_SETTLING_AT := 15.0
const FULL_DRIFT_AT := 300.0
const SHED_DURATION := 0.58
const FLAKES := 64
const SNOW := Color("#eef4f7")

class Ledge extends Node2D:
	var level := 0.0
	var corner := 10.0
	var unit := 1.0
	var seed := 0.0
	var white := false
	var drop := 0.0

	var previous_size := Vector2.ZERO

	func paint(value: float, ui_scale: float, light_theme: bool, drop_phase: float) -> void:
		var panel := get_parent() as Control
		if drop_phase != drop:
			drop = drop_phase
			queue_redraw()
		if absf(value-level) < 0.006 and value != 0.0 and value != 1.0 and panel.size == previous_size and is_equal_approx(unit,ui_scale) and white == light_theme:
			return
		if value == level and panel.size == previous_size and is_equal_approx(unit,ui_scale) and white == light_theme:
			return
		level = value
		unit = ui_scale
		white = light_theme
		previous_size = panel.size
		queue_redraw()

	func _drift_profile(t: float) -> float:
		var shift := sin(seed) * 0.075
		var first := 1.0 - smoothstep(0.0,0.22,absf(t - (0.25 + shift)))
		var second := 1.0 - smoothstep(0.0,0.25,absf(t - (0.72 + shift)))
		return first * 0.19 + second * 0.14

	func _draw() -> void:
		var panel := get_parent() as Control
		var inset := clampf(corner * 0.54,4.0 * unit,panel.size.x * 0.20)
		var origin := Vector2(inset,1.8 * unit)
		var width := panel.size.x - inset * 2.0
		if width <= 0.0:
			return
		if level < 0.01:
			return
		var shape := PackedVector2Array()
		var wet_edge := PackedFloat32Array()
		var shades := PackedColorArray()
		var steps := clampi(ceili(width / (3.0 * unit)),14,128)
		var drift_growth := smoothstep(0.18,1.0,level)
		var opacity := pow(level,0.82) * (1.0 - smoothstep(0.0,0.40,drop))
		var ridge := minf(16.0 * unit,panel.size.y * 0.28)
		for j in range(steps + 1):
			var t := float(j) / steps
			var x := width * t
			var end_fade := smoothstep(0.0,0.075,t) * smoothstep(0.0,0.075,1.0-t)
			var texture := 0.024 * sin(x / (7.5 * unit) + seed) + 0.014 * cos(x / (2.9 * unit) - seed)
			var cover := end_fade
			var height := ridge * level * end_fade * (0.65 + texture + _drift_profile(t) * drift_growth)
			var p := origin + Vector2(x,-height)
			shape.append(p)
			wet_edge.append(cover)
			shades.append(Color(SNOW,opacity * cover * (0.94 if not white else 0.98)))
		for j in range(steps,-1,-1):
			var t := float(j) / steps
			var x := width * t
			var end_fade := smoothstep(0.0,0.075,t) * smoothstep(0.0,0.075,1.0-t)
			shape.append(origin + Vector2(x,maxf(0.32,1.65 + sin(x/(9.0*unit)+seed) * 0.20) * level * unit * end_fade))
			shades.append(Color(Color("#97a9b5") if white else Color("#768d9d"),opacity * wet_edge[j] * 0.79))
		# Nonzero end thickness keeps the polygon valid during the first deposit.
		shape[0].y -= 0.12 * unit
		shape[steps].y -= 0.12 * unit
		var slide := Vector2(sin(seed) * 9.0 * drop,48.0 * drop * drop) * unit
		draw_set_transform(slide + Vector2(0,1.2*unit))
		draw_colored_polygon(shape,Color(0.025,0.045,0.065,opacity * 0.20))
		draw_set_transform(slide)
		draw_polygon(shape,shades)
		draw_set_transform(Vector2.ZERO)
		if drop > 0.0:
			_draw_shedding(width,origin)
			return
		# A light granular layer follows the bank rather than scattering over labels.
		for j in range(2,steps-1):
			var top := shape[j]
			var depth := origin.y - top.y
			if depth < 2.5 * unit or wet_edge[j] < 0.45:
				continue
			var grain := fposmod(sin(float(j) * 12.9898 + seed) * 43758.5453,1.0)
			var point := top + Vector2((grain - 0.5) * 2.4 * unit,depth * (0.16 + grain * 0.70))
			draw_circle(point,(0.32 + 0.64 * grain) * unit,Color(Color.WHITE,opacity * 0.43),true,-1.0,true)
			if depth > 3.2 * unit:
				var powder := top + Vector2((0.5 - grain) * 2.8 * unit,depth * (0.78 - grain * 0.44))
				draw_circle(powder,(0.28 + 0.3 * grain) * unit,Color(0.75,0.85,0.91,opacity * 0.54),true,-1.0,true)
			if grain > 0.57:
				draw_circle(point + Vector2(1.7,-0.65) * unit,0.48 * unit,Color(0.53,0.63,0.71,opacity * 0.45),true,-1.0,true)
			if grain > 0.82 and depth > 4.0 * unit:
				var crystal := top + Vector2(0.0,depth * 0.24)
				var sparkle := Color(Color.WHITE,opacity * (0.32 + grain * 0.24))
				for k in range(3):
					var arm := Vector2.from_angle(seed + float(k) * PI / 3.0) * (1.15 * unit)
					draw_line(crystal - arm,crystal + arm,sparkle,0.55 * unit,true)
			if j % 3 == 0 and depth > 4.2 * unit:
				var sheen := Vector2(0.0,0.72 * unit)
				draw_line(top + sheen,shape[j+1] + sheen,Color(1.0,1.0,1.0,opacity * 0.41),0.65 * unit,true)
			if grain < 0.33 and depth > 4.2 * unit:
				var relief := top + Vector2(0.0,depth * 0.66)
				draw_line(relief - Vector2(1.65,-0.28) * unit,relief + Vector2(1.15,0.34) * unit,Color(0.52,0.63,0.72,opacity * 0.24),0.8 * unit,true)
		# A few powder grains settle beyond the thick central drifts on the shoulders.
		for k in range(8):
			var grain := fposmod(sin(seed * 19.81 + float(k) * 13.17) * 3771.7,1.0)
			var side := -1.0 if k < 4 else 1.0
			var shoulder := inset if k < 4 else panel.size.x - inset
			var p := Vector2(shoulder + side * inset * grain * 0.72,(0.85 + grain * 2.2) * unit)
			draw_circle(p,(0.34 + 0.52 * grain) * unit,Color(SNOW,opacity * level * (0.18 + grain * 0.39)),true,-1.0,true)

	func _draw_shedding(width: float, origin: Vector2) -> void:
		var count := clampi(ceili(width / (9.0 * unit)),5,45)
		for i in range(count):
			var grain := fposmod(sin(float(i) * 12.9898 + seed) * 43758.5453,1.0)
			var t := (float(i) + 0.5) / count
			var p := clampf((drop - grain * 0.20) / 0.80,0.0,1.0)
			if p == 0.0 or p == 1.0:
				continue
			var point := origin + Vector2(width * t + (grain - 0.5) * 50.0 * p * unit,
					((45.0 + grain * 110.0) * p * p - 4.0) * unit)
			var radius := (1.0 + 2.4 * grain) * unit * sqrt(level)
			var alpha := (1.0 - smoothstep(0.25,1.0,p)) * minf(1.0,level * 3.0)
			if white:
				draw_circle(point,radius + 0.4 * unit,Color(0.36,0.47,0.54,alpha * 0.33),true,-1.0,true)
			draw_circle(point,radius,Color(SNOW,alpha * 0.95),true,-1.0,true)
			draw_circle(point + Vector2(radius * 1.3,-radius * 0.6),radius * 0.46,Color(SNOW,alpha * 0.66),true,-1.0,true)

var game: Control
var surface_root: Control
var normal_z: int
var surfaces: Array[Ledge] = []
var sky: Array[Vector4] = []
var flake_y := PackedFloat32Array()
var snowfall_time := 0.0
var settled := 0.0
var shed_left := 0.0
var shed_level := 0.0
var mobile_shake := OS.has_feature("android")
var gravity_sample := Vector3.ZERO
var first_impulse := Vector3.ZERO
var impulse_left := 0.0
var ignore_shake_until_ms := 0
const SHAKE_THRESHOLD := 4.0
const SHAKE_WINDOW := 0.30
var age := 0.0
var frame_time := 0.0
var scan_time := 0.2
var refresh_pending := false
var draw_edges: Array[Rect2] = []
var draw_flakes := PackedVector2Array()

func configure(host: Control) -> void:
	game = host
	surface_root = game
	normal_z = z_index
	get_tree().node_added.connect(_watch_panel)
	var random := RandomNumberGenerator.new()
	random.seed = 60409
	for i in range(FLAKES):
		sky.append(Vector4(random.randf(),random.randf(),random.randf(),random.randf()))
		flake_y.append(-999.0)

func _watch_panel(node: Node) -> void:
	if not (node is Panel or node is PanelContainer or node is Button) or not game.is_ancestor_of(node):
		return
	if not node.visibility_changed.is_connected(_queue_refresh):
		node.visibility_changed.connect(_queue_refresh)
		node.resized.connect(_queue_refresh)
	_queue_refresh()

func _snow_active() -> bool:
	return is_instance_valid(game) and game.game_unlocked and not game.wizard_active and game.effects_enabled and game.snow_enabled

# Coalesce layout changes before drawing, without advancing the snowfall clock.
func _queue_refresh() -> void:
	if refresh_pending or not _snow_active():
		return
	refresh_pending = true
	_refresh_panels.call_deferred()

func _refresh_panels() -> void:
	refresh_pending = false
	if not is_inside_tree() or not _snow_active():
		return
	_scan_surfaces()
	scan_time = 0.0
	_update_edges()
	queue_redraw()

func eligible_style(panel: Control) -> StyleBox:
	if panel.has_meta("snow_no_ledge"):
		return null
	var key: String
	if panel is Panel or panel is PanelContainer:
		key = "panel"
	elif panel is Button and panel.size.x >= 90.0 and panel.size.y >= 34.0:
		key = "normal"
	else:
		return null
	var fill := panel.get_theme_stylebox(key)
	if fill is StyleBoxFlat and fill.bg_color.a < 0.12:
		return null
	return fill if fill is StyleBoxFlat or fill is StyleBoxTexture else null

func _scan_surfaces() -> void:
	surfaces.clear()
	if not is_instance_valid(surface_root):
		return
	for kind in ["Panel","PanelContainer","Button"]:
		for node in surface_root.find_children("*",kind,true,false):
			var panel := node as Control
			if panel.size.x < 52.0 or panel.size.y < 24.0 or not panel.is_visible_in_tree() or panel.name == &"NavSelection":
				continue
			var style := eligible_style(panel)
			if not is_instance_valid(style):
				continue
			var ledge := panel.get_node_or_null("SnowLedge") as Ledge
			if not is_instance_valid(ledge):
				ledge = Ledge.new()
				ledge.name = "SnowLedge"
				ledge.seed = float(panel.get_path().hash() % 1009) / 113.0
				panel.add_child(ledge)
			ledge.corner = style.corner_radius_top_left if style is StyleBoxFlat else 14.0
			surfaces.append(ledge)

func _input(event: InputEvent) -> void:
	if mobile_shake and event is InputEventScreenTouch:
		ignore_shake_until_ms = Time.get_ticks_msec() + 240
		impulse_left = 0.0

func _sample_shake(sample: Vector3, delta: float) -> void:
	if sample.is_zero_approx():
		gravity_sample = Vector3.ZERO
		impulse_left = 0.0
		return
	if gravity_sample.is_zero_approx():
		gravity_sample = sample
		return
	impulse_left = maxf(0.0,impulse_left - delta)
	var motion := sample - gravity_sample
	gravity_sample = gravity_sample.lerp(sample,1.0 - exp(-delta * 9.0))
	if settled < 0.01 or shed_left > 0.0 or Time.get_ticks_msec() < ignore_shake_until_ms or motion.length_squared() < SHAKE_THRESHOLD * SHAKE_THRESHOLD:
		return
	# Two opposing impulses reject a single bump and slow changes of orientation.
	var direction := motion.normalized()
	if impulse_left > 0.0 and impulse_left <= SHAKE_WINDOW - 0.065 and first_impulse.dot(direction) < -0.75:
		shed_level = settled
		shed_left = SHED_DURATION
		snowfall_time = 0.0
		settled = 0.0
		impulse_left = 0.0
	elif impulse_left == 0.0:
		first_impulse = direction
		impulse_left = SHAKE_WINDOW

func _process(delta: float) -> void:
	if not is_instance_valid(game):
		return
	if not _snow_active():
		if visible:
			hide()
			for ledge in game.find_children("SnowLedge","Node2D",true,false):
				ledge.hide()
		snowfall_time = 0.0
		settled = 0.0
		shed_left = 0.0
		scan_time = 0.20
		gravity_sample = Vector3.ZERO
		impulse_left = 0.0
		return
	# The full-screen ranking is drawn above the regular game HUD.
	var ranking := game.get_node_or_null("PlayerCityRanking") as Control
	if is_instance_valid(ranking) and (ranking.is_queued_for_deletion() or not ranking.is_visible_in_tree()):
		ranking = null
	var current_root := ranking if is_instance_valid(ranking) else game
	if surface_root != current_root:
		surface_root = current_root
		z_index = ranking.z_index + normal_z if is_instance_valid(ranking) else normal_z
		scan_time = 0.20
	show()
	var step := minf(delta,0.12)
	age += step
	snowfall_time = minf(FULL_DRIFT_AT,snowfall_time + step)
	settled = smoothstep(START_SETTLING_AT,FULL_DRIFT_AT,snowfall_time)
	shed_left = maxf(0.0,shed_left - step)
	if mobile_shake and not Engine.is_editor_hint():
		_sample_shake(Input.get_accelerometer(),step)
	scan_time += step
	if scan_time >= 0.20:
		scan_time = 0.0
		_scan_surfaces()
	frame_time += step
	if frame_time >= 1.0/30.0:
		_update_frame(frame_time)
		frame_time = 0.0

func _update_edges() -> void:
	var view := game.get_viewport_rect()
	var base := clampf(view.size.x / 720.0,0.65,1.3)
	draw_edges.clear()
	for ledge in surfaces:
		if not is_instance_valid(ledge) or not ledge.get_parent().is_visible_in_tree():
			continue
		var panel := ledge.get_parent() as Control
		var transform := panel.get_global_transform_with_canvas()
		var bounds := Rect2(transform.origin,(transform * panel.size - transform.origin).abs())
		if not view.intersects(bounds):
			continue
		# A scrolled-off top edge cannot catch a flake in front of the scroll view.
		var parent := panel.get_parent()
		while parent is Control:
			if parent.clip_contents:
				bounds = bounds.intersection(parent.get_global_rect())
			parent = parent.get_parent()
		if bounds.size.x < 2.0 or bounds.size.y < 2.0:
			continue
		if absf(bounds.position.y - transform.origin.y) < 0.8:
			draw_edges.append(bounds)
		ledge.show()
		var local_scale := base / maxf(0.1,transform.x.length())
		var drop_phase := maxf(0.001,1.0 - shed_left / SHED_DURATION) if shed_left > 0.0 else 0.0
		ledge.paint(shed_level if shed_left > 0.0 else settled,local_scale,game.appearance_mode == 1,drop_phase)

func _update_frame(delta: float) -> void:
	_update_edges()
	var view := game.get_viewport_rect()
	var base := clampf(view.size.x / 720.0,0.65,1.3)
	draw_flakes.clear()
	for i in range(sky.size()):
		var f := sky[i]
		var w := view.size.x
		var h := view.size.y
		var x := fposmod(f.x * w + age * (7.0 + 13.0 * f.w) * base + sin(age * 0.95 + f.y * TAU) * 13.0 * base,w)
		var previous := f.y * h if flake_y[i] < -900.0 else flake_y[i]
		var y := previous + (36.0 + f.z * 76.0) * base * delta
		if y > h + 8.0:
			y = -8.0
		elif i % 4 == 0 and settled > 0.0:
			for edge in draw_edges:
				if previous < edge.position.y and y >= edge.position.y and x > edge.position.x + 3.0 and x < edge.end.x - 3.0:
					y = -8.0 - f.w * h * 0.12
					break
		flake_y[i] = y
		draw_flakes.append(Vector2(x,y))
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(game):
		return
	var unit := clampf(game.get_viewport_rect().size.x / 720.0,0.65,1.3)
	var white: bool = game.appearance_mode == 1
	for i in range(draw_flakes.size()):
		var point := draw_flakes[i]
		var over_panel := false
		for edge in draw_edges:
			if edge.has_point(point):
				over_panel = true
				break
		if over_panel:
			continue
		var f := sky[i]
		var radius := (0.72 + 1.95 * f.z * f.z) * unit
		if white:
			draw_circle(point,radius + 0.46 * unit,Color(0.34,0.46,0.54,0.22),true,-1.0,true)
		draw_circle(point,radius,Color(SNOW,0.24 + 0.46 * f.w),true,-1.0,true)
