extends Control

const FONT = preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")
const INK := Color("#edf5fb")
const MUTED := Color("#9badbd")
const CYAN := Color("#60dff7")
const GOLD := Color("#ffcf66")
const RED := Color("#ff9191")
const GREEN := Color("#8de8b0")
const MAP = preload("res://assets/tapper_backgrounds/graphite_city_v1.webp")
const MOUNTAIN = preload("res://assets/tapper_backgrounds/winter_gorge.webp")
var gloss: Shader = null

class Trend extends Control:
	var lines: Array = []
	var axis_font: Font
	func _draw() -> void:
		var frame := Rect2(50,13,maxf(size.x-62,1),maxf(size.y-36,1))
		var maximum := 1.0
		for values in lines:
			for value in values:
				maximum = maxf(maximum,float(value))
		maximum = ceilf(maximum/4.0)*4.0
		for i in range(5):
			var y := frame.position.y + frame.size.y * float(i) / 4.0
			draw_line(Vector2(frame.position.x,y),Vector2(frame.end.x,y),Color("#334754"),1,true)
			if axis_font != null:
				draw_string(axis_font,Vector2(0,y+4),str(roundi(maximum*float(4-i)/4.0)),HORIZONTAL_ALIGNMENT_RIGHT,43,15,Color("#9badbd"))
		for i in range(9):
			var x := frame.position.x + frame.size.x * float(i) / 8.0
			draw_line(Vector2(x,frame.position.y),Vector2(x,frame.end.y),Color("#24343f"),1,true)
		for s in range(lines.size()):
			var values: Array = lines[s]
			if values.size() < 2:
				continue
			var color := Color("#60dff7") if s == 0 else Color("#ffcf66")
			var points := PackedVector2Array()
			for i in range(values.size()):
				points.append(Vector2(lerpf(frame.position.x,frame.end.x,float(i)/float(values.size()-1)),frame.end.y-frame.size.y*0.88*float(values[i])/maximum))
			var area := points.duplicate()
			area.append(Vector2(frame.end.x,frame.end.y+1))
			area.append(Vector2(frame.position.x,frame.end.y+1))
			draw_colored_polygon(area,Color(color,0.12))
			draw_polyline(points,color,2.4,true)
			draw_circle(points[-1],3.7,color,true,-1,true)

var body: VBoxContainer
var top: VBoxContainer
var scroll: ScrollContainer
var toast: Label
var tabs_row: HBoxContainer
var owner_tag: Label
var title_label: Label
var overlay: PanelContainer

func build_frame() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 140
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color("#070d12")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := TextureRect.new()
	paper.texture = MAP
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	paper.modulate = Color(0.23,0.29,0.36,0.46)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shell := MarginContainer.new()
	for side in ["top","left","right","bottom"]:
		shell.add_theme_constant_override("margin_"+side,14)
	add_child(shell)
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := column(shell,10)
	var masthead := PanelContainer.new()
	masthead.add_theme_stylebox_override("panel",plate(Color("#0c141bf5"),Color("#263742"),12,8))
	layout.add_child(masthead)
	masthead.custom_minimum_size.y = 105
	var art := TextureRect.new()
	var crop := AtlasTexture.new()
	crop.atlas = MOUNTAIN
	var texture_size := MOUNTAIN.get_size()
	crop.region = Rect2(texture_size*Vector2(0.04,0.23),texture_size*Vector2(0.92,0.21))
	art.texture = crop
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.modulate = Color(0.65,0.77,0.87,0.54)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	masthead.add_child(art,false,Node.INTERNAL_MODE_FRONT)
	art.hide()
	masthead.resized.connect(func():
		art.size = Vector2(masthead.size.x*0.54,masthead.size.y)
		art.position.x = masthead.size.x-art.size.x
		art.show())
	var header := pair(masthead,10)
	var brand := column(header,3)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption("Возрождение ЧР",brand,31)
	caption("Панель управления игрой",brand,20,MUTED)
	var close := push("×",header,queue_free,48,"quiet",36)
	close.custom_minimum_size.x = 62
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.accessibility_name = "Закрыть управление игрой"
	top = column(layout,8)
	var title_line := pair(top,10)
	title_label = caption("",title_line,39)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	owner_tag = badge("◆  Владелец",title_line,GOLD)
	tabs_row = pair(top,8)
	toast = caption("",layout,19,GOLD,true)
	toast.hide()
	scroll = ScrollContainer.new()
	scroll.name = "AdminPageScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	body = column(scroll,9)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func erase(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func plate(fill: Color, stroke: Color, radius: int = 13, pad: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = stroke
	s.set_border_width_all(1)
	s.border_width_top = 2
	s.border_width_bottom = 2
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.shadow_color = Color("#00000068")
	s.shadow_size = 4
	s.shadow_offset = Vector2(0,2)
	return s

func column(parent: Node, gap: int = 8) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation",gap)
	parent.add_child(node)
	return node

func pair(parent: Node, gap: int = 9) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation",gap)
	parent.add_child(node)
	return node

func slab(parent: Node, fill := Color("#14212bf4"), stroke := Color("#3d505e"), padding: int = 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel",plate(fill,stroke,13,padding))
	parent.add_child(p)
	add_gloss(p)
	return p

func add_gloss(panel: PanelContainer) -> void:
	if gloss == null:
		gloss = Shader.new()
		gloss.code = """shader_type canvas_item;
render_mode unshaded;
uniform vec2 box_size = vec2(100.0);
void fragment() {
	vec2 p = abs((UV-0.5)*box_size)-box_size*0.5+vec2(11.0);
	float d = length(max(p,0.0))+min(max(p.x,p.y),0.0)-11.0;
	float edge = 1.0-smoothstep(-1.0,0.0,d);
	float shine = 0.095*pow(1.0-UV.y,1.8);
	vec3 rgb = mix(vec3(0.13,0.24,0.34),vec3(0.75,0.88,0.96),1.0-UV.y);
	COLOR = vec4(rgb,(shine+0.07*UV.y*UV.y)*edge);
}"""
	var holder := Node2D.new()
	panel.add_child(holder,false,Node.INTERNAL_MODE_FRONT)
	var sheen := ColorRect.new()
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheen.material = ShaderMaterial.new()
	sheen.material.shader = gloss
	holder.add_child(sheen)
	sheen.position = Vector2(2,2)
	var fit := func():
		sheen.size = (panel.size-Vector2(4,4)).max(Vector2.ONE)
		sheen.material.set_shader_parameter("box_size",sheen.size)
	panel.resized.connect(fit)
	fit.call()

func card(parent: Node, fill := Color("#14212bf4"), stroke := Color("#3d505e"), padding: int = 12) -> VBoxContainer:
	var p := slab(parent,fill,stroke,padding)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return column(p,6)

func caption(value: String, parent: Node, points: int = 23, color := INK, wrap := false) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_override("font",FONT)
	l.add_theme_font_size_override("font_size",points)
	l.add_theme_color_override("font_color",color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if wrap else TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = not wrap
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func badge(value: String, parent: Node, color := CYAN) -> Label:
	var box := slab(parent,Color(color,0.12),Color(color,0.6),7)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := caption(value,box,17,color)
	label.clip_text = false
	label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	return label

func glyph(key: String, parent: Node, n: int = 29, color := CYAN) -> void:
	if key.is_empty():
		return
	var asset := "res://assets/redesign/icons/"+key+".svg"
	if not ResourceLoader.exists(asset):
		return
	var icon := TextureRect.new()
	icon.texture = load(asset)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(n,n)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.modulate = color
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)

func push(value: String, parent: Node, callback: Callable, height: int = 59, kind: String = "quiet", points: int = 22, key: String = "") -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = height
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_override("font",FONT)
	b.add_theme_font_size_override("font_size",points)
	b.add_theme_constant_override("icon_max_width",28)
	b.add_theme_constant_override("h_separation",9)
	var edge := Color("#465b67")
	var fill := Color("#1b2933")
	var ink := INK
	match kind:
		"active":
			edge = CYAN
			fill = Color("#103948")
		"danger":
			edge = Color("#cf626d")
			fill = Color("#49252d")
			ink = RED
		"amber":
			edge = GOLD
			fill = Color("#3d3422")
			ink = GOLD
	for state in ["normal","hover","pressed","disabled","focus"]:
		if state == "focus":
			b.add_theme_stylebox_override(state,plate(Color.TRANSPARENT,Color(edge,0.65),13,10))
		else:
			var state_fill := fill if state == "normal" else fill.lightened(0.12)
			b.add_theme_stylebox_override(state,plate(state_fill if state != "disabled" else Color("#1b2430"),edge if state != "disabled" else Color("#354651"),13,10))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,ink)
	b.add_theme_color_override("font_disabled_color",MUTED)
	if not key.is_empty() and ResourceLoader.exists("res://assets/redesign/icons/"+key+".svg"):
		b.icon = load("res://assets/redesign/icons/"+key+".svg")
		b.expand_icon = true
	b.disabled = not callback.is_valid()
	if callback.is_valid():
		b.pressed.connect(callback)
	parent.add_child(b)
	return b

func section(value: String, parent: Node, key := "") -> void:
	var row := pair(parent)
	glyph(key,row,25)
	caption(value,row,27).size_flags_horizontal = Control.SIZE_EXPAND_FILL

func metric(parent: Node, name: String, value: String, key: String, color := CYAN, compact := false) -> void:
	var box := card(parent,Color("#15212bf8"))
	var row := pair(box,12)
	if not compact:
		glyph(key,row,52,color)
	var info := column(row,3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if compact:
		var head := pair(info,6)
		glyph(key,head,21,color)
		caption(name,head,17,MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		caption(name,info,23,INK)
	var amount := caption(value,info,32 if compact else 36,color)
	amount.custom_minimum_size.y = 43 if compact else 55
	row.custom_minimum_size.y = 75 if compact else 103

func tile(parent: Node, title: String, action: Callable, key: String, kind := "quiet") -> Button:
	var button := push(title+"    ›",parent,action,66,kind,23,key)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return button

func entry(parent: Node, name: String, detail: String, action: Callable = Callable(), key: String = "", color := INK) -> void:
	var c := card(parent)
	if action.is_valid():
		var b := push(name+"    ›",c,action,43,"quiet",23,key)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	else:
		var r := pair(c)
		glyph(key,r,26)
		caption(name,r,23,color).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not detail.is_empty():
		caption(detail,c,19,MUTED,true)

func field(parent: Node, placeholder: String, value: String = "", length: int = 1000) -> LineEdit:
	var control := LineEdit.new()
	control.placeholder_text = placeholder
	control.text = value
	control.max_length = length
	control.custom_minimum_size.y = 58
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.add_theme_font_override("font",FONT)
	control.add_theme_font_size_override("font_size",21)
	control.add_theme_color_override("font_color",INK)
	control.add_theme_color_override("font_placeholder_color",MUTED)
	control.add_theme_stylebox_override("normal",plate(Color("#0c151d"),Color("#3d505e")))
	control.add_theme_stylebox_override("focus",plate(Color("#101e26"),CYAN))
	parent.add_child(control)
	return control

func pick(parent: Node, choices: Array) -> OptionButton:
	var control := OptionButton.new()
	for value in choices:
		control.add_item(str(value))
	control.custom_minimum_size.y = 57
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.add_theme_font_override("font",FONT)
	control.add_theme_font_size_override("font_size",21)
	for state in ["normal","hover","pressed","focus"]:
		control.add_theme_stylebox_override(state,plate(Color("#14212b"),Color("#48616f")))
	parent.add_child(control)
	return control

func count_field(parent: Node, value: int, maximum: int, minimum: int = 0) -> SpinBox:
	var control := SpinBox.new()
	control.custom_minimum_size.y = 57
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.min_value = minimum
	control.max_value = maximum
	control.step = 1
	control.value = value
	var line := control.get_line_edit()
	line.add_theme_font_override("font",FONT)
	line.add_theme_font_size_override("font_size",22)
	line.add_theme_color_override("font_color",GOLD)
	line.add_theme_stylebox_override("normal",plate(Color("#0c151d"),Color("#3d505e")))
	parent.add_child(control)
	return control

func graph(parent: Node, title: String, legend: String, lines: Array, sample_axis := false) -> void:
	var box := card(parent,Color("#101b24"))
	caption(title,box,24)
	caption(legend,box,18,MUTED,true)
	var trend := Trend.new()
	trend.lines = lines
	trend.axis_font = FONT
	trend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trend.custom_minimum_size.y = 214
	box.add_child(trend)
	var labels := pair(box)
	for label in (["Ранние","","Замеры","","Последний"] if sample_axis else ["−24 ч","−18 ч","−12 ч","−6 ч","Сейчас"]):
		var l := caption(label,labels,15,MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if lines.is_empty():
		caption("Данные пока недоступны",box,17,MUTED,true)
