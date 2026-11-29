extends PanelContainer

const Art = preload("res://ui/chat_art.gd")
var session: Node
var host: Control
var city_name = ""
var city_id = ""
var state_label: Label
var count_label: Label
var join_button: Button
var mic_button: Button
var speaker_button: Button
var leave_button: Button
var hint: Label
var clock = 0.0

func configure(owner: Control, controller: Node, name: String, id: String):
	host = owner
	session = controller
	city_name = name
	city_id = id
	add_theme_stylebox_override("panel",Art.surface("frame") if host.theme_index == 0 else host.ornate_style())
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation",4)
	add_child(stack)
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation",6)
	stack.add_child(top)
	var title = host.label("Голосовой чат города",18,Color("#eac477"))
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	count_label = host.label("—",17,Color("#eac477"))
	count_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	count_label.custom_minimum_size.x = 60
	top.add_child(count_label)
	state_label = host.label("",16,Color("#a8bfb6"))
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	stack.add_child(state_label)
	var actions = HBoxContainer.new()
	actions.add_theme_constant_override("separation",5)
	stack.add_child(actions)
	join_button = control_button("Войти",join_pressed,"headphones","gold",actions)
	mic_button = control_button("Микр. выкл.",session.toggle_mic,"mic","dark",actions)
	speaker_button = control_button("Звук вкл.",session.toggle_speaker,"volume","dark",actions)
	leave_button = control_button("Выйти",session.leave,"leave","red",actions)
	hint = host.label("",15,Color("#c1cdbf"))
	stack.add_child(hint)
	update_controls()

func control_button(title: String, action: Callable, icon_name: String, kind: String, parent: Control) -> Button:
	var b = host.button(title,action,50,16)
	b.custom_minimum_size.x = 0
	b.clip_text = true
	if host.theme_index == 0:
		Art.decorate(b,kind)
	var image: Texture2D
	if icon_name == "mic":
		image = load("res://ui/icons/mic.svg")
	elif icon_name == "volume":
		image = Art.icon("headphones")
	else:
		image = Art.icon(icon_name)
	Art.button_icon(b,image,22)
	parent.add_child(b)
	return b

func join_pressed():
	session.join(city_id)
	update_controls()

func _process(delta):
	clock += delta
	if clock >= 0.15 and is_instance_valid(session):
		clock = 0.0
		update_controls()

func update_controls():
	if not is_instance_valid(session) or not is_instance_valid(state_label):
		return
	var ready = session.available()
	var connected = session.connected()
	var active = session.active()
	var correct_city = session.room_city == city_id
	var can_talk = connected and correct_city
	var mic_on = can_talk and session.mic_enabled()
	var muted = can_talk and session.speaker_muted()
	var phase = session.phase
	var state_text = "Не подключён"
	if not ready:
		state_text = "Голосовой чат недоступен в этой сборке"
	elif phase == "error":
		state_text = session.error
	elif connected:
		state_text = "● В голосовом чате • "+city_name if correct_city else "Подключена другая голосовая комната"
	elif phase == "disconnecting":
		state_text = "Отключение…"
	elif active:
		state_text = "Подключение…"
	if state_label.text != state_text:
		state_label.text = state_text
	state_label.add_theme_color_override("font_color",Color("#7bdca1") if can_talk else Color("#ffb9a2") if phase == "error" else Color("#a8bfb6"))
	count_label.text = "%d чел." % session.participants() if can_talk else "—"
	join_button.visible = not connected
	join_button.disabled = not ready or active or city_id.is_empty()
	mic_button.visible = connected
	mic_button.disabled = not can_talk or session.mic_busy()
	mic_button.text = "Микр. вкл." if mic_on else "Микр. выкл."
	speaker_button.visible = connected
	speaker_button.disabled = not can_talk or session.speaker_busy() or not session.bridge.has_method("setVoiceSpeakerMuted")
	speaker_button.text = "Звук выкл." if muted else "Звук вкл."
	leave_button.visible = active
	leave_button.disabled = phase == "disconnecting"
	hint.visible = can_talk and not bool(session.bridge.hasMicPermission())
	hint.text = "Для разговора разрешите микрофон и нажмите кнопку ещё раз." if hint.visible else ""
