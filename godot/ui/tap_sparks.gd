extends Control

# Fixed-size particle pool. One CanvasItem, no new scene nodes per tap.
const LIMIT = 24
const Cosmetics = preload("res://ui/cosmetics.gd")
var variant = "classic"
var sparks: Array[Vector4] = []
var ages: Array[float] = []
var pulse = 0.0
var active = false
var preview_mode := false

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)

func burst(critical: bool):
	if not is_inside_tree():
		return
	pulse = 1.0
	var count = (8 if critical else 5) + (5 if variant in ["sunburst","restoration_fireworks"] else 0) + (7 if variant == "city_awakening" else 0)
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
	var center: Vector2 = size*0.5
	var radius: float = minf(size.x,size.y)*0.43
	var tint: Color = Cosmetics.ITEMS[variant].color
	if not active:
		if preview_mode:
			_draw_preview(center,radius,tint)
		return
	if pulse > 0.0:
		draw_arc(center,radius*(1.0+(1.0-pulse)*0.12),0.0,TAU,48,Color(tint,pulse*0.65),2.5,true)
	for i in range(sparks.size()):
		var p: Vector4 = sparks[i]
		var t: float = ages[i]/0.48
		var point: Vector2 = center+Vector2(p.x,p.y)*radius*(0.83+t*p.z)
		var alpha: float = (1.0-t)*(1.0-t)
		if variant == "city_awakening":
			var base: Vector2 = center+Vector2(p.x*radius*0.79,radius*0.65)
			var tower_height: float = radius*(0.20+absf(p.y)*0.43)*(1.0-t*0.24)
			var tower_top: Vector2 = base-Vector2(0,tower_height)
			draw_line(base,tower_top,Color(tint,alpha*0.82),maxf(1.0,p.w*0.65),true)
			draw_line(tower_top-Vector2(p.w*1.1,0),tower_top+Vector2(p.w*1.1,0),Color(tint,alpha),maxf(1.0,p.w*0.48),true)
			for window_row in range(3):
				var window_point: Vector2 = base.lerp(tower_top,float(window_row+1)/4.0)
				draw_rect(Rect2(window_point-Vector2(1.2,1.2),Vector2(2.4,2.4)),Color(tint,alpha))
			draw_circle(tower_top,p.w*0.72,Color(tint,alpha))
		elif variant == "restoration_fireworks":
			var direction := Vector2(p.x,p.y).normalized()
			var inner: Vector2 = center+direction*radius*(0.28+t*0.07)
			var outer: Vector2 = center+direction*radius*(0.72+t*0.18)
			draw_line(inner,outer,Color(tint,alpha),maxf(1.2,p.w*0.75),true)
			var cross: Vector2 = Vector2(-direction.y,direction.x)*p.w*1.5
			draw_line(outer-cross,outer+cross,Color(tint,alpha),1.5,true)
			draw_circle(outer,p.w*0.85,Color("#fff1c1",alpha))
		elif variant == "comet":
			draw_line(point-Vector2(p.x,p.y)*radius*t*0.23,point,Color(tint,alpha),p.w,true)
		elif variant == "sunburst":
			draw_line(point-Vector2(p.w,0),point+Vector2(p.w,0),Color(tint,alpha),2,true)
			draw_line(point-Vector2(0,p.w),point+Vector2(0,p.w),Color(tint,alpha),2,true)
		else:
			draw_circle(point,p.w*(1.0-t*0.5),Color(tint,alpha))

func _draw_preview(center: Vector2, radius: float, tint: Color):
	if variant == "city_awakening":
		draw_arc(center,radius*0.62,0.0,TAU,36,Color(tint,0.72),2.6,true)
		for i in range(5):
			var x := center.x+radius*(float(i)-2.0)*0.23
			var tower_height := radius*(0.22+float((i*3)%4)*0.09)
			var tower_width := radius*0.11
			var tower_rect := Rect2(x-tower_width*0.5,center.y+tower_height*0.24,tower_width,tower_height)
			draw_rect(tower_rect,Color(tint,0.18),true)
			draw_rect(tower_rect,Color(tint,0.88),false,1.7)
			for row in range(2):
				draw_rect(Rect2(x-1.6,center.y+tower_height*0.38+row*6,3.2,3.2),Color("#fff0ab",0.95))
		return
	if variant == "restoration_fireworks":
		for i in range(12):
			var angle := TAU*float(i)/12.0
			var direction := Vector2(cos(angle),sin(angle))
			draw_line(center+direction*radius*0.26,center+direction*radius*0.78,Color(tint,0.9),2.7,true)
			draw_circle(center+direction*radius*0.84,2.5,Color("#fff0ab",0.95))
		return
	if variant == "comet":
		draw_arc(center,radius*0.62,-PI*0.28,PI*1.38,36,Color(tint,0.82),2.6,true)
	else:
		draw_arc(center,radius*0.58,0.0,TAU,36,Color(tint,0.55),2.0,true)
	for i in range(8):
		var angle := TAU*float(i)/8.0-PI*0.5
		var direction := Vector2(cos(angle),sin(angle))
		var inner := center+direction*radius*0.72
		var outer := center+direction*radius*(1.02 if variant == "sunburst" else 0.94)
		if variant == "sunburst":
			var cross := Vector2(-direction.y,direction.x)*2.1
			draw_line(inner-cross,outer+cross,Color(tint,0.88),2.2,true)
			draw_line(inner+cross,outer-cross,Color(tint,0.88),2.2,true)
		elif variant == "comet":
			draw_line(inner-direction*radius*0.13,outer,Color(tint,0.9),2.5,true)
		else:
			draw_circle(outer,2.5,Color(tint,0.9))
