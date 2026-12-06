extends PanelContainer

const Art = preload("res://ui/chat_art.gd")
const IconArt = preload("res://ui/icon_art.gd")
var session: Node
var host: Control
var city_name = ""
var city_id = ""
var compact = true
var state_label: Label
var count_label: Label
var title_label: Label
var join_button: Button
var chat_button: Button
var mic_button: Button
var speaker_button: Button
var leave_button: Button
var hint: Label
var actions: HBoxContainer
var clock = 0.0
var signature = ""

func configure(owner: Control, controller: Node, name: String, id: String, compact_mode: bool = true):
	host = owner
	session = controller
	city_name = name
	city_id = id
	compact = compact_mode
	add_theme_stylebox_override("panel",Art.surface("frame") if host.theme_index == 0 else host.ornate_style())
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation",4)
	add_child(stack)
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation",7)
	stack.add_child(top)
	var symbol = TextureRect.new()
	symbol.texture = IconArt.badge(Art.icon("headphones"))
	symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	symbol.custom_minimum_size = Vector2(30,30)
	symbol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(symbol)
	var details = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation",0)
	top.add_child(details)
	title_label = host.label("Голосовой чат",19,Color("#eac477"))
	title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.clip_text = true
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	details.add_child(title_label)
	state_label = host.label("",16,Color("#a8bfb6"))
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	details.add_child(state_label)
	count_label = host.label("—",17,Color("#eac477"))
	count_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(count_label)
	join_button = control_button("Войти",join_pressed,"headphones","gold",top)
	join_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	join_button.custom_minimum_size.x = 94
	chat_button = control_button("",open_chat,"chat","dark",top)
	chat_button.custom_minimum_size.x = 48
	chat_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	chat_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chat_button.tooltip_text = "Открыть полный чат города"
	actions = HBoxContainer.new()
	actions.add_theme_constant_override("separation",6)
	stack.add_child(actions)
	mic_button = control_button("Микр. выкл.",toggle_mic,"mic_off","dark",actions)
	speaker_button = control_button("Звук вкл.",toggle_speaker,"volume","dark",actions)
	leave_button = control_button("Выйти",leave_pressed,"leave","red",actions)
	hint = host.label("",15,Color("#c1cdbf"))
	stack.add_child(hint)
	update_controls()

func control_button(title: String, action: Callable, icon_name: String, kind: String, parent: Control) -> Button:
	var b = host.button(title,action,48,16)
	b.custom_minimum_size.x = 0
	b.clip_text = true
	if host.theme_index == 0:
		Art.decorate(b,kind)
	Art.button_icon(b,Art.icon(icon_name),23)
	parent.add_child(b)
	return b

func join_pressed():
	session.join(city_id)
	update_controls()

func leave_pressed():
	session.leave()
	update_controls()

func toggle_mic():
	if host.microphone_enabled:
		session.toggle_mic()
	update_controls()

func toggle_speaker():
	session.toggle_speaker()
	update_controls()

func open_chat():
	host.online_page("chat")

func _process(delta):
	if not is_visible_in_tree():
		return
	clock += delta
	if clock >= 0.2 and is_instance_valid(session):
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
	var mic_wait = can_talk and session.mic_busy()
	var speaker_wait = can_talk and session.speaker_busy()
	var phase = session.phase
	var allowed = can_talk and bool(session.bridge.hasMicPermission())
	var mic_available: bool = host.microphone_enabled and session.can_publish
	var count = session.participants() if can_talk else 0
	var speaking = session.speaking_count() if can_talk else 0
	var seconds = session.duration_seconds() if can_talk else 0
	var key = JSON.stringify([ready,phase,session.error,correct_city,mic_on,muted,mic_wait,speaker_wait,allowed,mic_available,count,speaking,seconds])
	if key == signature:
		return
	signature = key
	var state_text = city_name+" • Не подключён"
	if not ready:
		state_text = "Голосовой чат недоступен в этой сборке"
	elif phase == "error":
		state_text = session.error
	elif connected:
		state_text = "● В эфире • %02d:%02d" % [int(seconds/60.0),seconds%60] if correct_city else "Подключена другая голосовая комната"
	elif phase == "reconnecting":
		state_text = "Восстанавливаем связь…"
	elif phase == "disconnecting":
		state_text = "Отключение…"
	elif active:
		state_text = "Подключение…"
	state_label.text = state_text
	state_label.add_theme_color_override("font_color",Color("#7bdca1") if can_talk else Color("#ffb9a2") if phase == "error" else Color("#a8bfb6"))
	count_label.visible = can_talk
	count_label.text = "%d чел." % count
	join_button.visible = not active
	join_button.text = "Повторить" if phase == "error" else "Войти"
	join_button.disabled = not ready or active or city_id.is_empty()
	chat_button.visible = compact
	actions.visible = active
	mic_button.visible = connected
	mic_button.disabled = not can_talk or mic_wait or not mic_available
	mic_button.text = "Включаем…" if mic_wait and not mic_on else ("Выключаем…" if mic_wait else ("Микр. вкл." if mic_on else "Микр. выкл."))
	mic_button.icon = IconArt.badge(Art.icon("mic" if mic_on else "mic_off"))
	mic_button.tooltip_text = "Выключить микрофон" if mic_on else "Включить микрофон"
	speaker_button.visible = connected
	speaker_button.disabled = not can_talk or speaker_wait or not session.bridge.has_method("setVoiceSpeakerMuted")
	speaker_button.text = "Звук выкл." if muted else "Звук вкл."
	speaker_button.icon = IconArt.badge(Art.icon("volume_off" if muted else "volume"))
	speaker_button.tooltip_text = "Включить звук собеседников" if muted else "Отключить звук собеседников"
	if host.theme_index == 0:
		Art.decorate(mic_button,"gold" if mic_on else "dark")
		Art.decorate(speaker_button,"dark" if muted else "gold")
	leave_button.visible = active
	leave_button.text = "Отмена" if not connected and phase != "reconnecting" else "Выйти"
	leave_button.disabled = phase == "disconnecting"
	hint.visible = can_talk and (not mic_available or not allowed or speaking > 0 or muted or not compact)
	if not host.microphone_enabled:
		hint.text = "Микрофон выключен в настройках."
	elif not session.can_publish:
		hint.text = "Микрофон ограничен модератором."
	elif can_talk and not allowed:
		hint.text = "Для разговора разрешите микрофон. При необходимости войдите снова."
	elif muted:
		hint.text = "Звук собеседников выключен"
	elif speaking > 0:
		hint.text = "▂ ▅ ▃  Сейчас говорят: %d" % speaking
	else:
		hint.text = "Микрофон включается только по вашему нажатию."
