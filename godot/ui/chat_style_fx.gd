extends Control

var style_id: String
var accent: Color
var phase := 0.0

func play(id: String, color: Color):
	style_id = id
	accent = color
	var tween = create_tween()
	tween.tween_method(update_phase,0.0,1.0,0.66)
	tween.tween_callback(queue_free)

func update_phase(value: float):
	phase = value
	queue_redraw()

func _draw():
	var opacity = sin(PI*phase)
	var ink = Color(accent,opacity)
	var bottom = size.y+4
	match style_id:
		"chat_gold":
			var x = lerpf(-12,size.x,phase)
			draw_line(Vector2(x,bottom),Vector2(minf(x+34,size.x+8),bottom),ink,3,true)
		"chat_ice":
			var x = lerpf(size.x,0,phase)
			for i in range(3):
				draw_circle(Vector2(x+i*8,bottom),2.4-i*0.45,Color(ink,opacity*(1.0-i*0.23)),true)
		"chat_tower":
			var mark = Vector2(-9,3+phase*10)
			draw_line(mark,mark+Vector2(0,12),ink,4,true)
			draw_line(mark+Vector2(-3,0),mark+Vector2(3,0),ink,2,true)
		"chat_fire":
			for i in range(4):
				var x = size.x*(0.24+i*0.18) + sin(phase*PI+i)*6
				draw_circle(Vector2(x,bottom-phase*5),1.6+i*0.35,ink,true)
