extends Control

var coins: int = 0
var energy: float = 400
var capacity: int = 400
var power: int = 1
var city: String = ""
var screen: VBoxContainer
var hud: Label
var meter: ProgressBar
var nav: HBoxContainer
var current: int = 3
var tap_button: Button
var names = ["Карта", "Город", "Задания", "Тапалка", "Рейтинг", "Настройки", "Ещё"]

func _ready():
	load_game()
	var bg = ColorRect.new()
	bg.color = Color("#071d19")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var root = VBoxContainer.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 18
	root.offset_right = -18
	root.offset_top = 30
	root.offset_bottom = -22
	root.add_theme_constant_override("separation", 16)
	hud = Label.new()
	hud.add_theme_font_size_override("font_size", 28)
	hud.modulate = Color("#f6d58a")
	root.add_child(hud)
	screen = VBoxContainer.new()
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.add_theme_constant_override("separation", 18)
	root.add_child(screen)
	nav = HBoxContainer.new()
	root.add_child(nav)
	for i in range(names.size()):
		var b = make_button("◎" if i == 3 else names[i], 76)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(show_screen.bind(i))
		nav.add_child(b)
	if city.is_empty():
		onboard()
	else:
		show_screen(3)
	update_hud()

func make_button(title: String, height: int = 60) -> Button:
	var b = Button.new()
	b.text = title
	b.custom_minimum_size.y = height
	b.add_theme_font_size_override("font_size", 25)
	for state in ["normal", "hover", "pressed"]:
		var style = StyleBoxFlat.new()
		style.bg_color = Color("#184936") if state != "pressed" else Color("#92672d")
		style.border_color = Color("#d6af60")
		style.set_border_width_all(2)
		style.set_corner_radius_all(18)
		b.add_theme_stylebox_override(state, style)
	return b

func clear_screen():
	for child in screen.get_children():
		screen.remove_child(child)
		child.queue_free()
	meter = null
	tap_button = null

func title(text: String):
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 38)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	screen.add_child(l)

func onboard():
	clear_screen()
	nav.hide()
	title("Возрождение")
	title("Выбери свой город")
	for n in ["Грозный", "Урус-Мартан", "Аргун"]:
		var b = make_button(n)
		b.pressed.connect(select_city.bind(n))
		screen.add_child(b)

func select_city(n: String):
	city = n
	save_game()
	nav.show()
	show_screen(3)

func show_screen(i: int):
	current = i
	clear_screen()
	title(names[i])
	if i == 3:
		meter = ProgressBar.new()
		meter.max_value = capacity
		meter.custom_minimum_size.y = 42
		screen.add_child(meter)
		var center = CenterContainer.new()
		center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		screen.add_child(center)
		tap_button = make_button("+" + str(power) + " монет", 260)
		tap_button.custom_minimum_size.x = 260
		for state in ["normal", "hover", "pressed"]:
			var style = StyleBoxFlat.new()
			style.bg_color = Color("#d5a74d") if state != "pressed" else Color("#a97a32")
			style.border_color = Color("#fff0b0")
			style.set_border_width_all(6)
			style.set_corner_radius_all(130)
			tap_button.add_theme_stylebox_override(state, style)
		tap_button.add_theme_color_override("font_color", Color("#30220e"))
		center.add_child(tap_button)
		tap_button.pressed.connect(tap)
		var upgrade = make_button("Улучшить нажатие")
		upgrade.pressed.connect(upgrade_power)
		screen.add_child(upgrade)
		var reserve = make_button("Запас энергии +20")
		reserve.pressed.connect(upgrade_energy)
		screen.add_child(reserve)
	elif i == 1:
		var texture = load("res://city.jpg")
		if texture:
			var art = TextureRect.new()
			art.texture = texture
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			art.size_flags_vertical = Control.SIZE_EXPAND_FILL
			screen.add_child(art)
	else:
		title("Раздел в разработке")
	update_hud()

func tap():
	if energy < 1:
		return
	energy -= 1
	coins += power
	if is_instance_valid(tap_button):
		tap_button.pivot_offset = tap_button.size / 2
		tap_button.scale = Vector2(0.94, 0.94)
		create_tween().tween_property(tap_button, "scale", Vector2.ONE, 0.13)
	save_game()
	update_hud()

func upgrade_power():
	var cost = power * 100
	if coins >= cost:
		coins -= cost
		power += 1
		save_game()
		show_screen(3)

func upgrade_energy():
	if coins >= capacity:
		coins -= capacity
		capacity += 20
		save_game()
		show_screen(3)

func _process(delta):
	energy = minf(capacity, energy + delta * 2.5)
	if is_instance_valid(meter):
		meter.value = energy

func update_hud():
	hud.text = city + "    |    " + str(coins) + " монет"
	if is_instance_valid(meter):
		meter.value = energy

func save_game():
	var f = FileAccess.open("user://prototype.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"city":city,"coins":coins,"power":power,"capacity":capacity,"energy":energy}))

func load_game():
	if not FileAccess.file_exists("user://prototype.json"):
		return
	var f = FileAccess.open("user://prototype.json", FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		city = str(d.get("city",""))
		coins = int(d.get("coins",0))
		power = int(d.get("power",1))
		capacity = int(d.get("capacity",400))
		energy = float(d.get("energy",capacity))
