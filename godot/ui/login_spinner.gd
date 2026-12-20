extends Control

const GOLD := Color("#ffe4ac")
var phase := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(32,32)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_running(false)

func set_running(running: bool) -> void:
	if running and not visible:
		phase = -PI * 0.5
	visible = running
	set_process(running)
	queue_redraw()

func _process(delta: float) -> void:
	phase = fposmod(phase + TAU * delta, TAU)
	queue_redraw()

func _draw() -> void:
	var pivot := size * 0.5
	var radius := 0.35 * minf(size.x,size.y)
	if radius < 1.0:
		return
	draw_arc(pivot,radius,0.0,TAU,32,Color(GOLD,0.23),2.5,true)
	for i in range(12):
		var start := phase - 2.95 + float(i) * 0.246
		draw_arc(pivot,radius,start,start+0.29,4,Color(GOLD,0.16+0.84*float(i)/11.0),3.0,true)
	draw_circle(pivot+Vector2.from_angle(phase)*radius,1.8,GOLD,true,-1.0,true)
