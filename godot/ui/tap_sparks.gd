extends Control

# Fixed-size particle pool. One CanvasItem, no new scene nodes per tap.
const LIMIT = 24
const Cosmetics = preload("res://ui/cosmetics.gd")
var variant = "classic"
var sparks: Array[Vector4] = []
var ages: Array[float] = []
var pulse = 0.0
var active = false

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)

func burst(critical: bool):
	if not is_inside_tree():
		return
	pulse = 1.0
	var count = (8 if critical else 5) + (5 if variant == "sunburst" else 0)
	for i in range(count):
		if sparks.size() >= LIMIT:
			sparks.pop_front()
			ages.pop_front()
		var angle = randf_range(0.0,TAU)
		sparks.append(Vector4(cos(angle),sin(angle),randf_range(0.14,0.28),randf_range(1.5,3.8) if not critical else randf_range(2.5,5.0)))
		ages.append(0.0)
	active = true
	set_process(true)
	queue_redraw()

func _process(delta):
	pulse = maxf(0.0,pulse-delta*3.2)
	for i in range(ages.size()-1,-1,-1):
		ages[i] += delta
		if ages[i] >= 0.48:
			sparks.remove_at(i)
			ages.remove_at(i)
	if sparks.is_empty() and pulse <= 0.0:
		active = false
		set_process(false)
	queue_redraw()

func _draw():
	if not active:
		return
	var center = size*0.5
	var radius = minf(size.x,size.y)*0.43
	var tint: Color = Cosmetics.ITEMS[variant].color
	if pulse > 0.0:
		draw_arc(center,radius*(1.0+(1.0-pulse)*0.12),0.0,TAU,48,Color(tint,pulse*0.65),2.5,true)
	for i in range(sparks.size()):
		var p = sparks[i]
		var t = ages[i]/0.48
		var point = center+Vector2(p.x,p.y)*radius*(0.83+t*p.z)
		var alpha = (1.0-t)*(1.0-t)
		if variant == "comet":
			draw_line(point-Vector2(p.x,p.y)*radius*t*0.23,point,Color(tint,alpha),p.w,true)
		elif variant == "sunburst":
			draw_line(point-Vector2(p.w,0),point+Vector2(p.w,0),Color(tint,alpha),2,true)
			draw_line(point-Vector2(0,p.w),point+Vector2(0,p.w),Color(tint,alpha),2,true)
		else:
			draw_circle(point,p.w*(1.0-t*0.5),Color(tint,alpha))
