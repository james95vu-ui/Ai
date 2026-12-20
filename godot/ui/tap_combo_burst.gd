extends Control

const FONT = preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")
const DURATION := 0.60
var elapsed := DURATION
var tint := Color.WHITE
var caption := Label.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.name = "ComboMultiplierValue"
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font",FONT)
	caption.add_theme_font_size_override("font_size",70)
	caption.add_theme_color_override("font_outline_color",Color("#160f21"))
	caption.add_theme_constant_override("outline_size",10)
	add_child(caption)
	hide()
	set_process(false)

func play(step: int, color: Color) -> void:
	tint = color
	elapsed = 0.0
	caption.text = "×1,%d" % step
	caption.add_theme_color_override("font_color",tint)
	show()
	set_process(true)
	_process(0.0)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		hide()
		set_process(false)
		return
	var t := elapsed / DURATION
	caption.size = Vector2(260,100)
	caption.pivot_offset = caption.size * 0.5
	caption.position = Vector2((size.x - caption.size.x)*0.5,26.0-42.0*ease(t,0.55))
	caption.scale = Vector2.ONE*(0.78+0.29*smoothstep(0.0,0.18,t)-0.07*smoothstep(0.2,0.6,t))
	caption.modulate.a = 1.0-smoothstep(0.55,1.0,t)
	queue_redraw()

func _draw() -> void:
	var t := elapsed / DURATION
	var wave := ease(t,0.6)
	var origin := size*0.5
	var radius := minf(size.x,size.y)*(0.425+0.14*wave)
	var alpha := 1.0-smoothstep(0.16,0.85,t)
	var ring := Color(tint,alpha*0.90)
	draw_arc(origin,radius,0.0,TAU,82,ring,5.0-2.0*wave,true)
	draw_arc(origin,radius+8.0,0.0,TAU,82,Color(tint,alpha*0.28),7.0,true)
	for i in range(10):
		var direction := Vector2.from_angle(TAU*float(i)/10.0+0.14)
		draw_line(origin+direction*(radius+6),origin+direction*(radius+18+15*wave),ring,3.0,true)
