Warning: truncated output (original token count: 28459)
Total output lines: 2823

extends Control

const Visual = preload("res://ui/royal_visual.gd")
const OnlineClient = preload("res://online/client.gd")
const OnlinePanel = preload("res://online/panel.gd")
const VoiceSession = preload("res://online/voice_session.gd")
const VoiceControls = preload("res://ui/city_voice_controls.gd")
var voice_session: Node
var medallion_texture: Texture2D
const Cosmetics = preload("res://ui/cosmetics.gd")
const ChatStyles = preload("res://ui/chat_styles.gd")
const TapSparks = preload("res://ui/tap_sparks.gd")
var owned_cosmetics: Dictionary = {}
var equipped_cosmetics: Dictionary = Cosmetics.DEFAULTS.duplicate()
const TapReference = preload("res://ui/tap_reference.gd")
const BUILDING_TYPES = ["Жилой дом","Школа","Парк","Больница","Дорога","Мечеть","Магазин","Стадион","Мост","Деловой центр"]
const BUILDING_PAYMENT = 100
var tap_reference: Control
var selected_building = ""
var building_funds: Dictionary = {}
var quick_voice: PanelContainer
var quick_voice_city = ""
var quick_voice_theme = -1
var chat_shortcut: Button
var dedicated_voice_page = false
const ChatArt = preload("res://ui/chat_art.gd")
const START_ART = preload("res://ui/start_landscape.svg")
const Emblems = preload("res://ui/player_emblems.gd")
const Characters = preload("res://ui/character_avatars.gd")
var display_font: Font
var online_client: Node

const GOLD = Color("#eac477")
const GREEN = Color("#123e31")
const CITIES = ["Грозный","Урус-Мартан","Аргун","Гудермес","Шали","Ачхой-Мартан","Курчалой","Серноводское","Шатой","Ойсхара"]
const CITY_IDS = {"Грозный":"grozny","Урус-Мартан":"urus_martan","Аргун":"argun","Гудермес":"gudermes","Шали":"shali","Ачхой-Мартан":"achkhoy_martan","Курчалой":"kurchaloy","Серноводское":"sernovodskoye","Шатой":"shatoy","Ойсхара":"oyskhara"}
const TABS = ["Карта","Город","Задания","Тапалка","Рейтинг","Настройки","Ещё"]
const ICONS = ["◆","▥","☷","✦","★","⚙","•••"]
const STAGES = ["Руины","Расчистка","Фундамент","Первые дома","Новые улицы","Инфраструктура","Школы","Парки","Больницы","Жилые кварталы","Деловой центр","Транспорт","Промышленность","Культура","Высотки","Умный город","Чистая энергия","Наука","Мегаполис","Город будущего"]
var city = ""
var coins = 0
var taps = 0
var contribution = 0
var power = 1
var capacity = 400
var energy = 400.0
var managers = 0
var regen = 3
var stage = 1
var claimed: Array = []
var day = ""
var daily_taps = 0
var daily_spent = 0
var music_on = true
var sound_on = true
var current = 3
var root: VBoxContainer
var body: VBoxContainer
var hud: Label
var meter: ProgressBar
var energy_label: Label
var nav: HBoxContainer
var tap_btn: Button
var elapsed = 0.0
var passive = 0.0
var toast: Label
var audio: AudioStreamPlayer
const AUDIO_SETTINGS = "user://audio_settings.json"
var music_foreground = true
var music_check_clock = 0.0
var click_audio: AudioStreamPlayer
var stage_meter: ProgressBar
var stage_label: Label
var boost_until = 0
var achievements: Array = []
var buildings: Dictionary = {}
var last_saved = 0
var theme_index = 0
var building_group = 0
var boost_label: Label
var scroll_view: ScrollContainer
var shade_layer: ColorRect
var city_art: TextureRect
var nickname = ""
var vibration = true
var daily_builds = 0
var daily_reward_day = ""
var notice_until = 0
var refresh_clock = 0.0
var manager_level = 1
var old_nickname = ""
var renamed_at = 0
var weekly_taps = 0
var week_key = 0
var weekly_claimed = false
var selected_map_city = ""
var combo = 0
var last_tap_ms = 0
var building_income = 0
var milestones: Array = []
var volume = 65
var total_earned = 0
var total_spent = 0
var quest_filter = 0
var preview_stage = 0
var critical_level = 0
var critical_hits = 0
var profile_hud: Label
var profile_return_tab = 6
var profile_avatar: TextureRect
var tap_sparks: Control
var profile_detail_hud: Label
var rank_filter = 0
var nav_shell: PanelContainer
var screen_fade: Tween
var last_click_sound = -1000
var background_pattern: TextureRect
var map_marker_layer: Control
var effects_count = 0
var paused_at = 0
var effects_enabled = true
var header_panel: PanelContainer
var SAVE_FILE = ""
var SAVE_BACKUP = ""
var SAVE_TEMP = ""
var game_unlocked = false
var login_busy = false
var city_choice_busy = false
var city_choice_grid: GridContainer
var city_name_input: LineEdit
var server_city_name = ""
var server_city_level = 0
var server_city_points = 0
var server_progress_ok = false
var server_progress_busy = false
var server_progress_clock = 0.0
var server_progress_label: Label
var city_archive: Dictionary = {}
var transfer_busy = false
var wizard_step = 0
var wizard_name = ""
var wizard_city = ""
var wizard_avatar = ""
var wizard_choices: Array = []
var wizard_city_index = 0
var wizard_status: Label
var wizard_next: Button
var wizard_previous: Button
var wizard_loading = false
var wizard_card: VBoxContainer
var wizard_active = false
var wizard_city_touch = Vector2.ZERO
var name_change_busy = false
var avatar_id = ""
var avatar_candidate = ""
var avatar_gender = "m"
var avatar_age_group = 0
var avatar_busy = false
var avatar_selector: VBoxContainer
var avatar_grid: GridContainer
var avatar_gender_row: HBoxContainer
var avatar_age_row: HBoxContainer
var avatar_status: Label
var last_haptic_ms = -1000
var energy_refill_button: Button
var boost_buy_button: Button
var login_status: Label
var login_button: Button
var login_timer: Timer
const PALETTES = [Color("#123e31"),Color("#243e63"),Color("#53302e")]
const ACCENTS = [Color("#eac477"),Color("#a8d7ff"),Color("#f4bd9b")]

func _ready():
	if ResourceLoader.exists("res://ui/fonts/vozrozhdenie_display.ttf"):
		display_font = load("res://ui/fonts/vozrozhdenie_display.ttf") as Font
	online_client = OnlineClient.new()
	add_child(online_client)
	voice_session = VoiceSession.new()
	add_child(voice_session)
	voice_session.configure(online_client)
	var bg = TextureRect.new()
	city_art = bg
	bg.texture = load("res://assets/ui/city_panorama.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade = ColorRect.new()
	shade_layer = shade
	shade.color = Color(PALETTES[theme_index].r*0.25,PALETTES[theme_index].g*0.25,PALETTES[theme_index].b*0.25,0.65)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_pattern = texture_view("res://assets/ui/ornament_texture.png",Vector2.ZERO)
	add_child(background_pattern)
	background_pattern.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background_pattern.modulate.a = 0.18
	root = VBoxContainer.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 20
	root.offset_right = -20
	root.offset_top = 30
	root.offset_bottom = -18
	root.add_theme_constant_override("separation",8)
	var header = PanelContainer.new()
	header_panel = header
	header.add_theme_stylebox_override("panel",ornate_style())
	root.add_child(header)
	var header_row = HBoxContainer.new()
	header_row.add_theme_constant_override("separation",10)
	header.add_child(header_row)
	var identity = PanelContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(identity)
	var identity_row = HBoxContainer.new()
	identity_row.add_theme_constant_override("separation",10)
	identity.add_child(identity_row)
	profile_avatar = Emblems.view("",70)
	identity_row.add_child(profile_avatar)
	var profile_column = VBoxContainer.new()
	profile_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	profile_column.add_theme_constant_override("separation",1)
	identity_row.add_child(profile_column)
	profile_hud = label("",22)
	profile_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	profile_hud.autowrap_mode = TextServer.AUTOWRAP_OFF
	profile_hud.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	profile_hud.clip_text = true
	profile_column.add_child(profile_hud)
	profile_detail_hud = label("",16,GOLD)
	profile_detail_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	profile_detail_hud.autowrap_mode = TextServer.AUTOWRAP_OFF
	profile_detail_hud.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	profile_detail_hud.clip_text = true
	profile_column.add_child(profile_detail_hud)
	var profile_hit = button("",func(): open_profile(current),1,18)
	profile_hit.tooltip_text = "Профиль"
	for state in ["normal","hover","pressed","hover_pressed"]:
		profile_hit.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	identity.add_child(profile_hit)
	var wallet = PanelContainer.new()
	wallet.add_theme_stylebox_override("panel",ChatArt.surface("dark"))
	wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(wallet)
	var wallet_row = HBoxContainer.new()
	wallet.add_child(wallet_row)
	wallet_row.add_child(texture_view("res://ui/icons/coin.svg",Vector2(30,30)))
	hud = label("0",24,GOLD)
	hud.autowrap_mode = TextServer.AUTOWRAP_OFF
	apply_display_font(hud)
	wallet_row.add_child(hud)
	chat_shortcut = icon_button("","chat",online_page.bind("chat"),56,20)
	chat_shortcut.tooltip_text = "Чат города"
	chat_shortcut.custom_minimum_size.x = 56
	chat_shortcut.size_flags_horizontal = Control.SIZE_SHRINK_END
	header_row.add_child(chat_shortcut)
	var bell = icon_button("","calendar",notifications_page,56,20)
	bell.custom_minimum_size.x = 56
	if theme_index == 0:
		ChatArt.decorate(bell,"dark")
	bell.size_flags_horizontal = Control.SIZE_SHRINK_END
	header_row.add_child(bell)
	var scroll = ScrollContainer.new()
	scroll_view = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",8)
	scroll.add_child(body)
	toast = label("",22,GOLD)
	root.add_child(toast)
	toast.hide()
	nav = HBoxContainer.new()
	nav.add_theme_constant_override("separation",3)
	nav_shell = PanelContainer.new()
	nav_shell.add_theme_stylebox_override("panel",style(Color("#061b20f5"),22,1))
	root.add_child(nav_shell)
	nav_shell.add_child(nav)
	click_audio = AudioStreamPlayer.new()
	add_child(click_audio)
	click_audio.stream = make_click()
	click_audio.volume_db = -15
	audio = AudioStreamPlayer.new()
	add_child(audio)
	if VisualPreview.web():
		music_on = false
		sound_on = false
	else:
		load_audio_settings()
		setup_music()
		sync_music()
	if VisualPreview.active():
		city = "Урус-Мартан"
		nickname = "Предпросмотр"
		avatar_id = "m_22_25_1"
		profile_avatar.texture = Characters.texture(avatar_id)
		coins = 10000
		game_unlocked = true
		show_screen(3)
		if VisualPreview.web():
			add_child(VisualPreview.new())
		return
	login_screen()
	login_timer = Timer.new()
	login_timer.wait_time = 1.0
	login_timer.timeout.connect(check_login_callback)
	add_child(login_timer)
	login_timer.start()
	await restore_login()

func start_background():
	city_art.self_modulate = Color.WHITE
	city_art.texture = START_ART
	shade_layer.color = Color(0.01,0.07,0.05,0.08)
	background_pattern.modulate.a = 0.035

func start_spacer(height: float, expand: bool = false):
	var spacer = Control.new()
	spacer.custom_minimum_size.y = height
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)

func login_screen():
	clear()
	header_panel.hide()
	nav_shell.hide()
	start_background()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	start_spacer(18)
	var logo = texture_view("res://assets/ui/tap_medallion.png",Vector2(0,150))
	body.add_child(logo)
	var title = display_label("ВОЗРОЖДЕНИЕ",45,Color("#ffe1a0"))
	body.add_child(title)
	body.add_child(display_label("ЧЕЧЕНСКАЯ РЕСПУБЛИКА",22,Color("#f0d7a3")))
	var caption = label("Вместе строим будущее",22,Color("#e4ebdf"))
	caption.add_theme_constant_override("outline_size",3)
	caption.add_theme_color_override("font_outline_color",Color("#103628"))
	body.add_child(caption)
	start_spacer(160,true)
	var entry = PanelContainer.new()
	entry.add_theme_stylebox_override("panel",ornate_style())
	body.add_child(entry)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	entry.add_child(column)
	column.add_child(display_label("НАЧНИ СВОЙ ПУТЬ",27,GOLD))
	column.add_child(label("Выбери город, развивай его вместе с другими игроками и поднимайся в рейтинге.",20))
	login_button = button("Войти через Google",launch_google,76,25)
	ChatArt.decorate(login_button,"gold")
	login_button.icon = preload("res://ui/icons/google_signin.svg")
	login_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	login_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	login_button.expand_icon = true
	login_button.add_theme_constant_override("icon_max_width",32)
	column.add_child(login_button)
	login_status = label("Проверяем сохранённый аккаунт…",18,Color("#d0dfd5"))
	column.add_child(login_status)
	var retry = button("Повторить подключение",restore_login,48,18)
	ChatArt.decorate(retry,"dark")
	column.add_child(retry)
	var privacy = button("Политика конфиденциальности",open_privacy,45,17)
	for state in ["normal","pressed","hover","focus"]:
		privacy.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	column.add_child(privacy)
	body.add_child(label("Для входа нужен интернет",16,Color("#c1cdbf")))
	start_spacer(18)

func open_privacy():
	OS.shell_open("https://james95vu-ui.github.io/Ai/#privacy")

func launch_google():
	if game_unlocked or login_busy:
		return
	var result = online_client.begin_google()
	login_status.text = "Завершите вход в браузере. Игра откроется автоматически." if result.ok else str(result.error)

func check_login_callback():
	if not game_unlocked and not login_busy and online_client.has_google_callback():
		await restore_login()

func restore_login():
	if game_unlocked or login_busy:
		return
	login_busy = true
	login_button.disabled = true
	login_status.text = "Подключаем аккаунт…"
	var result = await online_client.ensure_session()
	if not result.ok:
		login_busy = false
		login_button.disabled = false
		login_status.text = str(result.get("error","Не удалось войти"))
		return
	var account_id = str(online_client.user_id)
	if account_id.is_empty():
		login_busy = false
		login_button.disabled = false
		login_status.text = "Не удалось определить аккаунт"
		return
	SAVE_FILE = "user://player_"+account_id+".json"
	SAVE_BACKUP = "user://player_"+account_id+".backup.json"
	SAVE_TEMP = "user://player_"+account_id+".tmp.json"
	load_game()
	await restore_server_name()
	var avatar_result = await online_client.call_rpc("game_my_avatar")
	if avatar_result.ok:
		var saved_avatar = str(avatar_result.get("data",""))
		avatar_id = saved_avatar if Characters.valid(saved_avatar) else ""
	var membership_result = await online_client.call_rpc("city_my_progress")
	if not membership_result.ok or not membership_result.data is Array:
		login_busy = false
		login_button.disabled = false
		login_status.text = "Не удалось проверить город. Повторите подключение."
		return
	if not membership_result.data.is_empty():
		var saved_city = str(membership_result.data[0].get("city_name",""))
		if saved_city not in CITIES:
			login_busy = false
			login_button.disabled = false
			login_status.text = "Неизвестный город аккаунта"
			return
		if saved_city != city:
			archive_and_switch_city(saved_city)
	elif not city.is_empty():
		archive_and_switch_city("")
	login_busy = false
	profile_avatar.texture = Characters.texture(avatar_id,account_id)
	game_unlocked = true
	login_timer.stop()
	paused_at = 0
	var offline_seconds = clampi(int(Time.get_unix_time_from_system())-last_saved,0,3600) if last_saved > 0 else 0
	var offline_reward = offline_seconds*passive_income()
	coins += offline_reward
	total_earned += offline_reward
	energy = minf(capacity,energy+offline_seconds*regen)
	header_panel.add_theme_stylebox_override("panel",ornate_style())
	header_panel.show()
	load_audio_settings()
	update_music_volume()
	sync_music()
	if city == "" or not Characters.valid(avatar_id):
		onboard()
	else:
		nav_shell.show()
		show_screen(3)
		refresh_server_city()
		if offline_reward > 0:
			notify("Офлайн-доход: +%d монет" % offline_reward)
	save_game()


func restore_server_name():
	var result = await online_client.call_rpc("game_my_nickname")
	if not result.ok:
		return
	if result.data is Array and not result.data.is_empty():
		var entry: Dictionary = result.data[0]
		nickname = str(entry.get("nickname",nickname))
		old_nickname = str(entry.get("old_nickname","")) if entry.get("old_nickname") != null else ""
		# Server enforces the weekly limit; local timestamp is only a display hint.
		if old_nickname.is_empty():
			renamed_at = 0
		elif entry.get("old_name_expires_at") != null:
			var expires = str(entry.get("old_name_expires_at")).left(19)
			renamed_at = int(Time.get_unix_time_from_datetime_string(expires))-259200
	elif not city.is_empty() and nickname.length() >= 2:
		await online_client.call_rpc("game_set_nickname",{"p_nickname":nickname})

func apply_display_font(control: Control):
	if display_font == null:
		return
	var value = str(control.get("text"))
	for character in value:
		if character != "\n" and not display_font.has_char(character.unicode_at(0)):
			return
	control.add_theme_font_override("font",display_font)

func display_label(t: String, sz: int = 30, color: Color = GOLD) -> Label:
	var l = label(t,sz,color)
	apply_display_font(l)
	l.add_theme_color_override("font_outline_color",Color("#102219"))
	l.add_theme_constant_override("outline_size",2)
	return l

func label(t: String, sz: int = 26, color: Color = Color.WHITE) -> Label:
	var l = Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",ACCENTS[theme_index] if color == GOLD else color)
	return l

func texture_view(path: String, minimum: Vector2) -> TextureRect:
	var image = TextureRect.new()
	image.texture = load(path)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = minimum
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image

func ornate_style() -> StyleBoxTexture:
	var frame = StyleBoxTexture.new()
	frame.texture = load("res://ui/frame_%d.svg" % theme_index)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		frame.set_texture_margin(side,28)
		frame.set_content_margin(side,15)
	return frame

func format_number(value: int) -> String:
	var raw = str(value)
	var result = ""
	for i in range(raw.length()):
		if i > 0 and (raw.length()-i)%3 == 0:
			result += " "
		result += raw.substr(i,1)
	return result

func style(color: Color, radius: int = 18, border: int = 2) -> StyleBoxFlat:
	return Visual.panel(color,ACCENTS[theme_index],radius,border)


func button(t: String, action: Callable, h: int = 70, sz: int = 25) -> Button:
	var b = Button.new()
	b.text = t
	b.custom_minimum_size.y = h
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",sz)
	b.add_theme_color_override("font_color",ACCENTS[theme_index])
	b.add_theme_stylebox_override("normal",style(PALETTES[theme_index]))
	b.add_theme_stylebox_override("hover",style(PALETTES[theme_index].lightened(0.15)))
	b.add_theme_stylebox_override("pressed",style(Color("#715321")))
	b.add_theme_stylebox_override("disabled",style(Color("#142329"),12,1))
	b.add_theme_color_override("font_disabled_color",Color("#8b9b93"))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	# A screen change can remove the pressed button from the tree.
	b.pressed.connect(action, CONNECT_DEFERRED)
	return b

func icon_button(t: String, icon_name: String, action: Callable, h: int = 88, sz: int = 18) -> Button:
	var b = button(t,action,h,sz)
	b.icon = load("res://ui/icons/%s.svg" % icon_name)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width",44)
	return b

func card(t: String, detail: String) -> VBoxContainer:
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel",ChatArt.surface("frame") if theme_index == 0 else style(Color(PALETTES[theme_index].r*0.35,PALETTES[theme_index].g*0.35,PALETTES[theme_index].b*0.35,0.94)))
	body.add_child(p)
	var v = VBoxContainer.new()
	p.add_child(v)
	v.add_child(display_label(t,25,GOLD))
	if detail != "":
		v.add_child(label(detail,23))
	return v

func clear():
	root.show()
	header_panel.show()
	if is_instance_valid(tap_reference):
		remove_child(tap_reference)
		tap_reference.queue_free()
		tap_reference = null
	server_progress_label = null
	dedicated_voice_page = false
	tap_sparks = null
	body.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	meter = null
	stage_meter = null
	stage_label = null
	boost_label = null
	if is_instance_valid(scroll_view):
		scroll_view.scroll_vertical = 0
	energy_label = null
	tap_btn = null
	energy_refill_button = null
	boost_buy_button = null

func onboard():
	wizard_active = true
	wizard_step = 0
	wizard_name = nickname if nickname != "Игрок" else ""
	wizard_avatar = avatar_id if Characters.valid(avatar_id) else ""
	wizard_city = ""
	wizard_choices = []
	wizard_city_index = 0
	render_wizard()

func render_wizard():
	clear()
	start_background()
	city_art.texture = load("res://assets/ui/city_panorama.png")
	shade_layer.color = Color(0.01,0.07,0.05,0.78)
	header_panel.hide()
	nav_shell.hide()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",12)
	var logo_path = "res://ui/launcher_approved.png" if ResourceLoader.exists("res://ui/launcher_approved.png") else "res://ui/tap_medallion.svg"
	var logo = texture_view(logo_path,Vector2(0,112))
	body.add_child(logo)
	body.add_child(label("Возрождение ЧР",36,GOLD))
	body.add_child(label("Создай героя и выбери свой путь",20,Color("#e2ddc7")))
	var steps = HBoxContainer.new()
	steps.add_theme_constant_override("separation",5)
	body.add_child(steps)
	for i in range(4):
		var tile = button("%d  %s" % [i+1,["Имя","Герой","Город","Старт"][i]],wizard_jump.bind(i),48,16)
		tile.clip_text = true
		tile.disabled = i > wizard_step or wizard_loading
		ChatArt.decorate(tile,"gold" if i == wizard_step else "dark")
		steps.add_child(tile)
	wizard_card = card(["Уникальное имя","Создай персонажа","Выбери город","Всё готово"][wizard_step],"")
	wizard_card.add_theme_constant_override("separation",12)
	match wizard_step:
		0:
			wizard_card.add_child(label("Это имя увидят другие игроки. От 2 до 30 символов.",19))
			var field = LineEdit.new()
			city_name_input = field
			field.placeholder_text = "Имя игрока"
			field.text = wizard_name
			field.max_length = 30
			field.custom_minimum_size.y = 76
			field.add_theme_stylebox_override("normal",ChatArt.surface("dark"))
			field.add_theme_stylebox_override("focus",ChatArt.surface("gold"))
			field.add_theme_font_size_override("font_size",27)
			field.text_changed.connect(func(value): wizard_name = value.strip_edges())
			field.text_submitted.connect(func(_value): wizard_continue())
			wizard_card.add_child(field)
		1:
			wizard_card.add_child(label("Выбери образ героя. Возраст относится только к персонажу.",18))
			build_avatar_selector(wizard_card)
		2:
			wizard_card.add_child(label("Смена города откроется после достижения им 5-го уровня.",18))
			city_choice_grid = GridContainer.new()
			city_choice_grid.columns = 1
			wizard_card.add_child(city_choice_grid)
			render_wizard_city()
		3:
			wizard_card.add_child(Characters.view(wizard_avatar,wizard_name,190))
			wizard_card.add_child(label(wizard_name,30,GOLD))
			wizard_card.add_child(label("Возраст героя: "+Characters.age_text(wizard_avatar),20))
			wizard_card.add_child(city_emblem(wizard_city,94))
			wizard_card.add_child(label(wizard_city,26,GOLD))
			wizard_card.add_child(label("Подтверди выбор и начни развивать город.",19))
	wizard_status = label("",18,Color("#e7d7ad"))
	wizard_card.add_child(wizard_status)
	var filler = Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(filler)
	var buttons = HBoxContainer.new()
	buttons.add_theme_constant_override("separation",10)
	body.add_child(buttons)
	wizard_previous = button("‹ Назад",wizard_jump.bind(wizard_step-1),68,22)
	wizard_previous.visible = wizard_step > 0
	ChatArt.decorate(wizard_previous,"dark")
	buttons.add_child(wizard_previous)
	wizard_next = button("Начать игру" if wizard_step == 3 else "Продолжить ›",wizard_continue,76,23)
	ChatArt.decorate(wizard_next,"gold")
	buttons.add_child(wizard_next)
	if wizard_step == 2 and wizard_choices.is_empty():
		load_wizard_cities()
	if effects_enabled:
		if is_instance_valid(screen_fade):
			screen_fade.kill()
		body.modulate.a = 0.35
		screen_fade = create_tween()
		screen_fade.tween_property(body,"modulate:a",1.0,0.23)

func wizard_jump(target: int):
	if wizard_loading or target < 0 or target >= wizard_step:
		return
	if wizard_step == 1:
		wizard_avatar = avatar_candidate
	wizard_step = target
	render_wizard()

func wizard_lock(locked: bool, message: String = ""):
	wizard_loading = locked
	city_choice_busy = locked
	if is_instance_valid(wizard_next):
		wizard_next.disabled = locked
	if is_instance_valid(wizard_previous):
		wizard_previous.disabled = locked
	if is_instance_valid(wizard_status):
		wizard_status.text = message
	if wizard_step == 0 and is_instance_valid(city_name_input):
		city_name_input.editable = not locked

func wizard_continue():
	if wizard_loading or not wizard_active:
		return
	match wizard_step:
		0:
			wizard_name = wizard_name.strip_edges()
			if wizard_name.length() < 2:
				wizard_status.text = "Введите имя от 2 символов"
				return
			wizard_lock(true,"Проверяем уникальность имени…")
			var result = await online_client.call_rpc("game_check_nickname",{"p_nickname":wizard_name})
			wizard_lock(false)
			if not result.ok:
				wizard_status.text = str(result.get("error","Не удалось проверить имя"))
				return
			if result.data != true:
				wizard_status.text = "Имя уже занято. Выбери другое."
				return
		1:
			if not Characters.valid(avatar_candidate):
				wizard_status.text = "Выбери один из пяти портретов"
				return
			wizard_avatar = avatar_candidate
		2:
			if wizard_city.is_empty() or wizard_city not in wizard_choices:
				load_wizard_cities()
				return
		3:
			wizard_lock(true,"Сохраняем персонажа и город…")
			var result = await online_client.call_rpc("game_finish_registration",{"p_nickname":wizard_name,"p_avatar_id":wizard_avatar,"p_city_id":city_server_id(wizard_city)})
			wizard_lock(false)
			if not result.ok:
				wizard_status.text = str(result.get("error","Не удалось завершить регистрацию"))
				return
			nickname = wizard_name
			avatar_id = wizard_avatar
			archive_and_switch_city(wizard_city)
			server_city_name = city
			wizard_active = false
			profile_avatar.texture = Characters.texture(avatar_id,str(online_client.user_id))
			save_game()
			header_panel.show()
			nav_shell.show()
			show_screen(3)
			refresh_server_city()
			return
	wizard_step += 1
	render_wizard()

func load_wizard_cities():
	if wizard_loading or wizard_step != 2:
		return
	wizard_lock(true,"Проверяем города…")
	var result = await online_client.call_rpc("city_my_progress")
	wizard_lock(false)
	if not result.ok:
		wizard_status.text = str(result.get("error","Нет связи. Нажми «Продолжить», чтобы повторить."))
		return
	server_city_name = ""
	if result.data is Array and not result.data.is_empty():
		server_city_name = str(result.data[0].get("city_name",""))
	wizard_choices = CITIES.duplicate() if server_city_name.is_empty() else [server_city_name]
	wizard_city_index = maxi(0,wizard_choices.find(wizard_city))
	wizard_city = str(wizard_choices[wizard_city_index])
	render_wizard_city()

func city_emblem(n: String, diameter: int) -> TextureRect:
	# Original game emblems, not official municipal coats of arms.
	return Emblems.view(city_server_id(n),diameter,maxi(0,CITIES.find(n)))

func render_wizard_city():
	if not is_instance_valid(city_choice_grid):
		return
	clear_avatar_row(city_choice_grid)
	if wizard_choices.is_empty():
		city_choice_grid.add_child(label("Загрузка городов…",20))
		return
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	city_choice_grid.add_child(row)
	var prev = button("‹",wizard_city_move.bind(-1),100,30)
	prev.custom_minimum_size.x = 48
	prev.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	prev.disabled = wizard_city_index == 0
	ChatArt.decorate(prev)
	row.add_child(prev)
	var tile = PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel",ChatArt.surface("gold"))
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.gui_input.connect(wizard_city_gesture)
	row.add_child(tile)
	var v = VBoxContainer.new()
	tile.add_child(v)
	v.add_child(city_emblem(wizard_city,120))
	v.add_child(label(wizard_city,27,GOLD))
	v.add_child(label("Твой город" if not server_city_name.is_empty() else "Выбран для начала игры",18))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in v.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var next = button("›",wizard_city_move.bind(1),100,30)
	next.custom_minimum_size.x = 48
	next.size_flags_horizontal = Control.SIZE_SHRINK_END
	next.disabled = wizard_city_index >= wizard_choices.size()-1
	ChatArt.decorate(next)
	row.add_child(next)
	city_choice_grid.add_child(label("%d / %d" % [wizard_city_index+1,wizard_choices.size()],18,GOLD))
	if wizard_choices.size() == 1:
		city_choice_grid.add_child(label("Город уже закреплён за аккаунтом.",18))

func wizard_city_gesture(event: InputEvent):
	if wizard_loading:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			wizard_city_touch = event.position
		else:
			var movement = event.position-wizard_city_touch
			if absf(movement.x) >= 55.0 and absf(movement.x) > absf(movement.y)*1.5:
				wizard_city_move.call_deferred(1 if movement.x < 0 else -1)

func wizard_city_move(direction: int):
	if wizard_loading or wizard_choices.is_empty():
		return
	wizard_city_index = clampi(wizard_city_index+direction,0,wizard_choices.size()-1)
	wizard_city = str(wizard_choices[wizard_city_index])
	render_wizard_city()

func build_avatar_selector(parent: Control):
	avatar_candidate = wizard_avatar if wizard_active and Characters.valid(wizard_avatar) else (avatar_id if Characters.valid(avatar_id) else "")
	if not avatar_candidate.is_empty():
		var parts = avatar_candidate.split("_")
		avatar_gender = parts[0]
		avatar_age_group = Characters.GROUPS.find(parts[1]+"_"+parts[2])
	else:
		avatar_gender = "m"
		avatar_age_group = 0
	avatar_selector = VBoxContainer.new()
	avatar_selector.add_theme_constant_override("separation",7)
	parent.add_child(avatar_selector)
	avatar_gender_row = HBoxContainer.new()
	avatar_selector.add_child(avatar_gender_row)
	avatar_age_row = HBoxContainer.new()
	avatar_selector.add_child(avatar_age_row)
	avatar_grid = GridContainer.new()
	avatar_grid.columns = 5
	avatar_grid.add_theme_constant_override("h_separation",7)
	avatar_grid.add_theme_constant_override("v_separation",7)
	var portraits = ScrollContainer.new()
	portraits.custom_minimum_size.y = 180
	portraits.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	portraits.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	avatar_selector.add_child(portraits)
	avatar_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portraits.add_child(avatar_grid)
	avatar_status = label("",18,GOLD)
	avatar_selector.add_child(avatar_status)
	render_avatar_options()

func clear_avatar_row(node: Control):
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func render_avatar_options():
	if not is_instance_valid(avatar_selector):
		return
	clear_avatar_row(avatar_gender_row)
	clear_avatar_row(avatar_age_row)
	clear_avatar_row(avatar_grid)
	for gender in ["m","f"]:
		var title = "Мужской" if gender == "m" else "Женский"
		var b = button(title,set_avatar_gender.bind(gender),54,20)
		ChatArt.decorate(b,"gold" if gender == avatar_gender else "dark")
		avatar_gender_row.add_child(b)
	for index in range(Characters.GROUPS.size()):
		var b = button(Characters.AGE_NAMES[index],set_avatar_age.bind(index),52,17)
		b.custom_minimum_size.x = 0
		b.clip_text = true
		ChatArt.decorate(b,"gold" if index == avatar_age_group else "dark")
		avatar_age_row.add_child(b)
	for slot in range(1,6):
		var id = Characters.id_for(avatar_gender,avatar_age_group,slot)
		var b = button("✓ Выбран" if id == avatar_candidate else str(slot),choose_avatar.bind(id),158,18)
		b.custom_minimum_size.x = 120
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.icon = Characters.texture(id,id)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width",115)
		ChatArt.decorate(b,"gold" if id == avatar_candidate else "dark")
		avatar_grid.add_child(b)
	avatar_status.text = "Выберите один из пяти аватаров" if avatar_candidate.is_empty() else "Аватар выбран • "+Characters.age_text(avatar_candidate)

func set_avatar_gender(value: String):
	if city_choice_busy or avatar_busy or value == avatar_gender:
		return
	avatar_gender = value
	avatar_candidate = ""
	render_avatar_options()

func set_avatar_age(value: int):
	if city_choice_busy or avatar_busy or value == avatar_age_group:
		return
	avatar_age_group = value
	avatar_candidate = ""
	render_avatar_options()

func choose_avatar(value: String):
	if city_choice_busy or avatar_busy or not Characters.valid(value):
		return
	avatar_candidate = value
	render_avatar_options()

func avatar_page():
	clear()
	body.add_child(display_label("ВЫБОР АВАТАРА",30,GOLD))
	body.add_child(label("Возраст относится только к персонажу игры.",18))
	build_avatar_selector(body)
	body.add_child(game_button("Сохранить аватар","person",save_avatar_from_profile,74,22,true))
	body.add_child(button("Назад",profile_page))

func save_avatar_from_profile():
	if avatar_busy or not Characters.valid(avatar_candidate):
		notify("Выберите аватар")
		return
	var candidate = avatar_candidate
	var origin = avatar_selector
	avatar_busy = true
	var result = await online_client.call_rpc("game_set_avatar",{"p_avatar_id":candidate})
	avatar_busy = false
	if not result.ok:
		notify(str(result.get("error","Не удалось сохранить аватар")))
		return
	avatar_id = candidate
	profile_avatar.texture = Characters.texture(avatar_id,str(online_client.user_id))
	save_game()
	if is_instance_valid(origin) and origin.is_inside_tree() and not origin.is_queued_for_deletion():
		profile_page()
	notify("Аватар сохранён")

func city_server_id(n: String) -> String:
	return str(CITY_IDS.get(n,""))

func show_screen(i: int):
	if wizard_active or transfer_busy or not game_unlocked or city.is_empty() or i < 0 or i >= TABS.size():
		return
	body.add_theme_constant_override("separation",8)
	nav_shell.add_theme_stylebox_override("panel",ChatArt.surface("frame") if theme_index == 0 else style(Color("#061b20f5"),22,1))
	header_panel.add_theme_stylebox_override("panel",ornate_style())
	current = i
	clear()
	header_panel.visible = i not in [1,2]
	for c in nav.get_children():
		nav.remove_child(c)
		c.queue_free()
	for k in range(7):
		var b = button(TABS[k] if k != 3 else "",show_screen.bind(k),82,13 if k == 5 else 16)
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_END
		b.icon = load("res://nav_%d.svg" % k)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width",38)
		b.custom_minimum_size.x = 0
		if k == 3:
			b.custom_minimum_size = Vector2(82,96)
			b.size_flags_stretch_ratio = 1.22
			b.icon = circular_medallion()
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
			b.add_theme_constant_override("icon_max_width",90)
			for state in ["normal","pressed","hover","focus"]:
				b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
			b.tooltip_text = "Тапалка"
			b.modulate = Color.WHITE if k == i else Color(0.85,0.87,0.82)
		elif theme_index == 0:
			b.add_theme_stylebox_override("normal",ChatArt.surface("gold") if k == i else StyleBoxEmpty.new())
		elif k == i:
			b.add_theme_stylebox_override("normal",style(PALETTES[theme_index].lightened(0.15),18,2))
		else:
			b.add_theme_stylebox_override("normal",style(Color("#071b20"),12,0))
		nav.add_child(b)
	if i == 1:
		preview_stage = stage
	city_art.texture = load("res://assets/ui/green_texture.png") if theme_index == 0 else load("res://assets/ui/city_panorama.png")
	city_art.self_modulate = Color(0.56,0.57,0.53) if i == 3 and theme_index == 0 else Color.WHITE
	var shade_color: Color = PALETTES[theme_index]*0.25
	shade_layer.color = Color(shade_color.r,shade_color.g,shade_color.b,0.16 if i == 3 else 0.90)
	background_pattern.modulate.a = 0.0 if i == 3 else 0.12
	if is_instance_valid(screen_fade):
		screen_fade.kill()
	body.modulate.a = 1.0
	if effects_enabled:
		body.modulate.a = 0.70
		screen_fade = create_tween()
		screen_fade.tween_property(body,"modulate:a",1.0,0.18)
	if i not in [1,3]:
		var heading = PanelContainer.new()
		heading.add_theme_stylebox_override("panel",reference_frame("header_frame") if i == 2 else ornate_style())
		heading.add_child(label(TABS[i],32,Color("#fff6dc")) if i == 2 else display_label(TABS[i],30,GOLD))
		body.add_child(heading)
	match i:
		0: map_page()
		1: city_page()
		2: quests_page()
		3: tap_page()
		4: ranking_page()
		5: settings_page()
		6: more_page()
	refresh()

func circular_medallion() -> Texture2D:
	if medallion_texture != null:
		return medallion_texture
	var source = load("res://assets/ui/tap_medallion_glow.png") as Tex…8459 tokens truncated… прогресс и онлайн-рейтинг пока не синхронизированы.")
	body.add_child(button("Политика конфиденциальности",open_privacy,60,20))
	body.add_child(button("Назад",show_screen.bind(5)))


func toggle_effects():
	effects_enabled = not effects_enabled
	save_game()
	show_screen(5)

func change_theme(i: int):
	theme_index = i
	if is_instance_valid(shade_layer):
		shade_layer.color = Color(PALETTES[i].r*0.25,PALETTES[i].g*0.25,PALETTES[i].b*0.25,0.65)
	header_panel.add_theme_stylebox_override("panel",ornate_style())
	hud.add_theme_color_override("font_color",ACCENTS[i])
	toast.add_theme_color_override("font_color",ACCENTS[i])
	save_game()
	show_screen(5)

func more_page():
	var account_card = card("Аккаунт",city+" • "+nickname)
	var actions = HBoxContainer.new()
	account_card.add_child(actions)
	actions.add_child(game_button("Онлайн-профиль","person",online_page.bind("account"),75,18,true))
	actions.add_child(game_button("Подключение","shield",online_page.bind("connect"),75,18))
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	body.add_child(grid)
	grid.add_child(game_button("Профиль","person",open_profile.bind(6),126,22))
	grid.add_child(game_button("Чат города","chat",online_page.bind("chat"),126,22))
	grid.add_child(game_button("Голосовой чат","mic",online_page.bind("voice"),126,22))
	grid.add_child(game_button("Мэр города","crown",online_page.bind("mayor"),126,22))
	grid.add_child(game_button("Сервисы","more",services_page,126,22))
	grid.add_child(game_button("Админ-панель","shield",online_page.bind("admin"),126,22))

func open_profile(return_tab: int):
	profile_return_tab = return_tab
	profile_page()

func profile_page():
	clear()
	var shell = PanelContainer.new()
	shell.add_theme_stylebox_override("panel",ornate_style())
	body.add_child(shell)
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation",7)
	shell.add_child(stack)
	stack.add_child(cosmetic_portrait(148))
	var name_label = label(nickname if nickname != "" else "Игрок",29,GOLD)
	if equipped_cosmetics.name != Cosmetics.DEFAULTS.name:
		Cosmetics.style_name(name_label,equipped_cosmetics.name)
	stack.add_child(name_label)
	stack.add_child(label(city+" • Уровень "+str(player_level()),21))
	stack.add_child(label("Возраст персонажа: "+Characters.age_text(avatar_id),18))
	var progress = ProgressBar.new()
	var level = player_level()
	var previous_goal = 15*(level-1)*(level-1)
	var next_goal = 15*level*level
	progress.max_value = next_goal-previous_goal
	progress.value = clampi(taps-previous_goal,0,next_goal-previous_goal)
	progress.show_percentage = false
	progress.custom_minimum_size.y = 18
	progress.add_theme_stylebox_override("fill",style(Color("#36bd72"),9,0))
	progress.add_theme_stylebox_override("background",style(Color("#09191c"),9,1))
	stack.add_child(progress)
	stack.add_child(label("До следующего уровня: "+format_number(maxi(0,next_goal-taps))+" нажатий",17))
	if old_nickname != "" and int(Time.get_unix_time_from_system())-renamed_at < 259200:
		card("Старое имя",old_nickname)
	var shop = game_button("Магазин оформления","gift",cosmetics_page,76,21,true)
	shop.name = "CosmeticsShop"
	body.add_child(shop)
	var stats = GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation",8)
	stats.add_theme_constant_override("v_separation",8)
	body.add_child(stats)
	profile_stat(stats,"Вклад",format_number(contribution),"city")
	profile_stat(stats,"Нажатия",format_number(taps),"energy")
	profile_stat(stats,"Баланс",format_number(coins),"coin")
	profile_stat(stats,"Менеджеры",str(managers),"person")
	body.add_child(game_button("Изменить аватар" if Characters.valid(avatar_id) else "Выбрать аватар","person",avatar_page,76,21))
	body.add_child(game_button("Изменить имя","person",rename_page,76,21))
	body.add_child(game_button("Подробная статистика","trophy",statistics_page,76,21))
	body.add_child(button("Назад",show_screen.bind(profile_return_tab)))

func cosmetic_portrait(diameter: int, frame_id: String = "") -> Control:
	var selected = equipped_cosmetics.frame if frame_id.is_empty() else frame_id
	return Cosmetics.portrait(Characters.view(avatar_id,str(online_client.user_id),0),diameter,selected,effects_enabled)

func cosmetics_page(group: String = "frame"):
	clear()
	var title_row = HBoxContainer.new()
	title_row.add_theme_constant_override("separation",8)
	body.add_child(title_row)
	var back = button("‹",profile_page,56,30)
	back.custom_minimum_size.x = 48
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.tooltip_text = "Вернуться в профиль"
	ChatArt.decorate(back,"dark")
	title_row.add_child(back)
	var title_panel = PanelContainer.new()
	title_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_panel.custom_minimum_size.y = 94
	title_panel.add_theme_stylebox_override("panel",reference_frame("header_frame") if theme_index == 0 else ornate_style())
	title_row.add_child(title_panel)
	var title_text = display_label("Магазин\nоформления",34,GOLD)
	title_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_panel.add_child(title_text)
	var wallet = PanelContainer.new()
	wallet.name = "ShopPersonalBalance"
	wallet.custom_minimum_size = Vector2(98,54)
	wallet.add_theme_stylebox_override("panel",reference_frame("header_frame") if theme_index == 0 else ornate_style())
	title_row.add_child(wallet)
	var wallet_row = HBoxContainer.new()
	wallet_row.add_theme_constant_override("separation",5)
	wallet_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wallet.add_child(wallet_row)
	wallet_row.add_child(label("●",20,GOLD))
	wallet_row.add_child(label(format_number(coins),16,Color.WHITE))
	var hero_frame = PanelContainer.new()
	hero_frame.add_theme_stylebox_override("panel",reference_frame("header_frame") if theme_index == 0 else ornate_style())
	hero_frame.custom_minimum_size.y = 220
	body.add_child(hero_frame)
	var hero = TextureRect.new()
	hero_frame.add_child(hero)
	hero.texture = load("res://assets/ui/shop_city_strip.webp")
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero.custom_minimum_size.y = 205
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation",5)
	body.add_child(tabs)
	for key in Cosmetics.GROUPS:
		var primary_selected = key == group or (key == "tap" and group in ["chat","chat_bg"])
		var icon = "crown" if key == "frame" else ("sparkles" if key == "tap" else "idcard")
		var tab = game_button(Cosmetics.GROUPS[key],"gift",cosmetics_page.bind(key),64,18,primary_selected)
		ChatArt.button_icon(tab,ChatArt.icon(icon),27)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.name = "CosmeticGroup_"+key
		tabs.add_child(tab)
	if group in ["tap","chat","chat_bg"]:
		var effect_tabs = HBoxContainer.new()
		effect_tabs.add_theme_constant_override("separation",5)
		body.add_child(effect_tabs)
		for key in Cosmetics.EFFECT_GROUPS:
			var tab = game_button(Cosmetics.EFFECT_GROUPS[key],"gift",cosmetics_page.bind(key),48,15,key == group)
			ChatArt.button_icon(tab,ChatArt.icon("sparkles" if key == "tap" else "chat"),18)
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tab.name = "CosmeticSubgroup_"+key
			effect_tabs.add_child(tab)
	for id in Cosmetics.ITEMS:
		var item: Dictionary = Cosmetics.ITEMS[id]
		if item.group != group:
			continue
		var shell = PanelContainer.new()
		shell.add_theme_stylebox_override("panel",reference_frame("header_frame") if theme_index == 0 else ornate_style())
		shell.custom_minimum_size.y = 190
		body.add_child(shell)
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		shell.add_child(row)
		if group == "frame":
			row.add_child(cosmetic_portrait(156,id))
		elif group == "tap":
			var effect = TapSparks.new()
			effect.variant = id
			effect.custom_minimum_size = Vector2(100,100)
			row.add_child(effect)
			if effects_enabled:
				effect.burst(false)
				var timer = Timer.new()
				timer.wait_time = 1.15
				timer.autostart = true
				timer.timeout.connect(effect.burst.bind(false))
				effect.add_child(timer)
		elif group == "name":
			var sample = label("Аа",33,item.color)
			sample.custom_minimum_size.x = 94
			Cosmetics.style_name(sample,id)
			row.add_child(sample)
		var content = VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(content)
		var title = label(item.title,28)
		title.add_theme_font_size_override("font_size",28)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		content.add_child(title)
		var detail = label(item.detail,19,GOLD)
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		content.add_child(detail)
		if group in ["chat","chat_bg"]:
			var bubble = PanelContainer.new()
			bubble.add_theme_stylebox_override("panel",ChatArt.surface("own"))
			content.add_child(bubble)
			if group == "chat_bg":
				ChatStyles.apply_background(bubble,id)
			var example = label("Сегодня строим городской парк!",21)
			example.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			bubble.add_child(example)
			if group == "chat":
				ChatStyles.apply(bubble,example,id,effects_enabled)
		var equipped = equipped_cosmetics[group] == id
		var owned = item.price == 0 or owned_cosmetics.has(id)
		var text = "✓ Выбрано" if equipped else ("Бесплатно" if item.price == 0 else ("Применить" if owned else format_number(item.price)))
		var action = button(text,equip_cosmetic.bind(id),50,20)
		if item.price > 0 and not owned:
			action.icon = load("res://ui/icons/coin.svg")
			action.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			action.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
			action.expand_icon = true
			action.add_theme_constant_override("icon_max_width",23)
		action.name = "Cosmetic_"+id
		action.disabled = equipped or (not owned and coins < item.price)
		if theme_index == 0:
			ChatArt.decorate(action,"gold" if not action.disabled else "dark")
		# Keep prices legible when a cosmetic is locked by its coin cost.
		if action.disabled:
			action.add_theme_color_override("font_disabled_color",Color("#ffe09a"))
		content.add_child(action)
	var fairness = CenterContainer.new()
	fairness.name = "CosmeticsFairnessNote"
	fairness.custom_minimum_size.y = 32
	var fairness_text = label("◇  Только оформление — без бонусов к городу",14,GOLD)
	fairness.add_child(fairness_text)
	body.add_child(fairness)

func equip_cosmetic(id: String):
	if not game_unlocked or transfer_busy or not Cosmetics.ITEMS.has(id):
		return
	var item: Dictionary = Cosmetics.ITEMS[id]
	var previous: String = equipped_cosmetics[item.group]
	if previous == id:
		return
	var price: int = 0 if owned_cosmetics.has(id) else item.price
	if coins < price:
		notify("Недостаточно личных монет")
		return
	coins -= price
	total_spent += price
	if price > 0:
		owned_cosmetics[id] = true
	equipped_cosmetics[item.group] = id
	if not save_game() and (not VisualPreview.active() or not SAVE_FILE.is_empty()):
		coins += price
		total_spent -= price
		if price > 0:
			owned_cosmetics.erase(id)
		equipped_cosmetics[item.group] = previous
		notify("Не удалось сохранить покупку")
		return
	if price > 0:
		notify("Покупка сохранена")
	cosmetics_page(item.group)
	refresh()

func load_cosmetics(data: Dictionary):
	owned_cosmetics.clear()
	equipped_cosmetics = Cosmetics.DEFAULTS.duplicate()
	var owned = data.get("owned_cosmetics",[])
	if owned is Array:
		for id in owned:
			if id is String and Cosmetics.ITEMS.has(id) and Cosmetics.ITEMS[id].price > 0:
				owned_cosmetics[id] = true
	var equipped = data.get("equipped_cosmetics",{})
	if equipped is Dictionary:
		for group in Cosmetics.DEFAULTS:
			var id = equipped.get(group,"")
			if owned_cosmetics.has(id) and Cosmetics.ITEMS[id].group == group:
				equipped_cosmetics[group] = id

func profile_stat(parent: Control, title: String, value: String, icon_name: String):
	var shell = PanelContainer.new()
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.add_theme_stylebox_override("panel",ChatArt.surface("bubble") if theme_index == 0 else ornate_style())
	parent.add_child(shell)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation",3)
	shell.add_child(column)
	column.add_child(texture_view("res://ui/icons/%s.svg" % icon_name,Vector2(0,48)))
	column.add_child(display_label(value,29,GOLD))
	column.add_child(label(title,18))

func services_page():
	clear()
	body.add_child(button("Менеджеры",manager_page))
	body.add_child(button("Улучшения энергии",energy_page))
	body.add_child(button("Ускорители",boost_page))
	body.add_child(button("Назад",show_screen.bind(6)))

func community_page(title: String):
	clear()
	card(title,"Недоступно без серверного подключения")
	body.add_child(button("Назад",show_screen.bind(6)))


func statistics_page(from_tap: bool = false):
	clear()
	card("Личные монеты",format_number(coins))
	card("Всего нажатий",format_number(taps))
	card("Доход от нажатий и пассивный доход",str(total_earned))
	card("Всего потрачено",str(total_spent))
	card("Критические удары",str(critical_hits))
	card("Доход в секунду",str(passive_income()))
	body.add_child(button("Назад",show_screen.bind(3) if from_tap else profile_page))

func rename_page():
	clear()
	body.add_child(label("Смена имени",34,GOLD))
	body.add_child(label("Имя меняется для игры и чатов. Сервер разрешает изменение раз в неделю.",18))
	var field = LineEdit.new()
	field.text = nickname
	field.max_length = 30
	field.custom_minimum_size.y = 70
	body.add_child(field)
	body.add_child(button("Сохранить",func(): rename_player(field.text,field)))
	body.add_child(button("Назад",profile_page))

func rename_player(value: String, origin: LineEdit):
	if name_change_busy:
		return
	var now = int(Time.get_unix_time_from_system())
	value = value.strip_edges()
	if value.length() < 2 or value == nickname:
		notify("Введите новое имя от 2 символов")
		return
	name_change_busy = true
	origin.editable = false
	var result = await online_client.call_rpc("game_set_nickname",{"p_nickname":value})
	name_change_busy = false
	if not result.ok:
		if is_instance_valid(origin):
			origin.editable = true
		notify(str(result.get("error","Не удалось изменить имя")))
		return
	old_nickname = nickname
	nickname = value
	renamed_at = now
	save_game()
	if is_instance_valid(origin) and origin.is_inside_tree() and not origin.is_queued_for_deletion():
		profile_page()
	refresh()

func manager_page():
	clear()
	body.add_child(display_label("Менеджеры",36,GOLD))
	var cost = 0 if managers == 0 else managers*managers*10000
	body.add_child(texture_view("res://ui/manager_emblem.svg",Vector2(0,160)))
	if player_level() < 10:
		card("Менеджеры закрыты","Достигните 10 уровня • сейчас %d" % player_level())
		body.add_child(button("Назад",show_screen.bind(3)))
		return
	card("Автоматический доход","%d менеджеров • +%d монет/с" % [managers,managers*5*manager_level])
	body.add_child(game_button("Получить первого бесплатно" if managers == 0 else "Нанять • %s монет" % format_number(cost),"person",buy.bind("manager"),82,23,true))
	card("Обучение менеджеров","Уровень %d • доход каждого %d/с" % [manager_level,manager_level*5])
	var train = game_button("Обучить • %s монет" % format_number(manager_level*15000),"coin",train_manager,78,22)
	train.disabled = managers == 0
	body.add_child(train)
	body.add_child(button("Назад",show_screen.bind(3)))

func train_manager():
	var cost = manager_level*15000
	if managers == 0 or coins < cost:
		notify("Нужен менеджер и %d монет" % cost)
		return
	check_day()
	coins -= cost
	daily_spent += cost
	total_spent += cost
	manager_level += 1
	save_game()
	manager_page()

func tap():
	if transfer_busy or not game_unlocked or paused_at > 0 or not is_instance_valid(tap_btn) or not tap_btn.is_inside_tree() or tap_btn.is_queued_for_deletion():
		return
	if energy < 1:
		notify("Недостаточно энергии")
		return
	check_day()
	energy -= 1
	var now_ms = Time.get_ticks_msec()
	if vibration and now_ms-last_haptic_ms >= 55 and Engine.has_singleton("CityVoice"):
		var bridge = Engine.get_singleton("CityVoice")
		if is_instance_valid(bridge) and bridge.has_method("tapHaptic"):
			last_haptic_ms = now_ms
			bridge.tapHaptic()
	# Sound is rate-limited to avoid rapid playback restarts.
	if sound_on and is_instance_valid(click_audio) and click_audio.stream != null and now_ms-last_click_sound >= 65:
		last_click_sound = now_ms
		click_audio.play()
	combo = mini(50,combo+1) if now_ms-last_tap_ms < 700 else 1
	last_tap_ms = now_ms
	var earned = tap_reward()
	var critical = false
	if randf() < critical_level*0.02:
		earned *= 2
		critical_hits += 1
		critical = true
	coins += earned
	total_earned += earned
	taps += 1
	daily_taps += 1
	weekly_taps += 1
	if effects_enabled:
		spawn_tap_reward(earned, critical)
		if is_instance_valid(tap_sparks):
			tap_sparks.burst(critical)

	refresh()

func remember_tap_position(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap_btn.set_meta("reward_origin", event.position)
	elif event is InputEventScreenTouch and event.pressed:
		tap_btn.set_meta("reward_origin", event.position)

func spawn_tap_reward(earned: int, critical: bool):
	if not is_instance_valid(tap_btn):
		return
	var reward_color: Color = Cosmetics.ITEMS[equipped_cosmetics.tap].color
	var floating = label(("+%d" % earned), 44 if critical else 36, reward_color.lightened(0.3) if critical else reward_color)
	floating.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floating.autowrap_mode = TextServer.AUTOWRAP_OFF
	floating.add_theme_constant_override("outline_size", 7)
	floating.add_theme_color_override("font_outline_color", Color("#40250d"))
	floating.z_index = 30
	var active_rewards = 0
	for child in tap_btn.get_children():
		if child.is_in_group("floating_tap_reward"):
			active_rewards += 1
			if active_rewards > 40:
				child.queue_free()
	if active_rewards > 40:
		floating.free()
		return
	tap_btn.add_child(floating)
	floating.add_to_group("floating_tap_reward")
	floating.size = Vector2(180, 62)
	var origin: Vector2 = tap_btn.get_meta("reward_origin", tap_btn.get_local_mouse_position())
	if tap_btn.has_meta("reward_origin"):
		tap_btn.remove_meta("reward_origin")
	if not Rect2(Vector2.ZERO, tap_btn.size).has_point(origin):
		origin = tap_btn.size * 0.5
	floating.position = origin - floating.size * 0.5
	var motion = floating.create_tween().set_parallel(true)
	motion.tween_property(floating, "position", floating.position + Vector2(randf_range(-42, 42), -190), 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(floating, "modulate:a", 0.0, 0.40).set_delay(0.55)
	motion.chain().tween_callback(floating.queue_free)
	if not tap_btn.has_meta("reward_pulse") or not is_instance_valid(tap_btn.get_meta("reward_pulse")) or not tap_btn.get_meta("reward_pulse").is_running():
		tap_btn.pivot_offset = tap_btn.size * 0.5
		var pulse = tap_btn.create_tween()
		tap_btn.set_meta("reward_pulse", pulse)
		pulse.tween_property(tap_btn, "scale", Vector2(0.95, 0.95), 0.045)
		pulse.tween_property(tap_btn, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func tap_reward() -> int:
	var amount = power+int(power*combo/100.0)
	return amount*2 if int(Time.get_unix_time_from_system()) < boost_until else amount

func stage_progress() -> float:
	var floor_goal = (stage-1)*(stage-1)*2500
	return 100.0 if stage == 20 else clampf(100.0*(contribution-floor_goal)/float(stage_goal()-floor_goal),0,100)

func advance():
	while stage < 20 and contribution >= stage_goal():
		stage += 1
		notify("Новый этап города: "+STAGES[stage-1])

func buy(kind: String):
	check_day()
	if kind not in ["power","energy","regen","critical","manager"]:
		return
	var cost = 0
	match kind:
		"power": cost = power*100
		"energy": cost = capacity
		"regen": cost = regen*500
		"critical":
			if critical_level >= 15:
				return
			cost = (critical_level+1)*2000
		"manager":
			if player_level() < 10:
				notify("Менеджеры открываются на 10 уровне")
				return
			cost = 0 if managers == 0 else managers*managers*10000
	if coins < cost:
		notify("Нужно %d монет" % cost)
		return
	coins -= cost
	daily_spent += cost
	total_spent += cost
	match kind:
		"power": power += 1
		"energy": capacity += 50
		"regen": regen += 1
		"critical": critical_level += 1
		"manager": managers += 1
	save_game()
	if kind == "manager":
		manager_page()
	elif kind == "energy" or kind == "regen":
		energy_page()
	elif kind == "critical":
		critical_page()
	else:
		show_screen(3)
	refresh()

func claim_weekly():
	check_day()
	if weekly_claimed or weekly_taps < 15000:
		return
	weekly_claimed = true
	coins += 25000
	save_game()
	show_screen(2)

func claim_daily():
	check_day()
	if daily_reward_day == day:
		return
	daily_reward_day = day
	coins += 250
	save_game()
	show_screen(2)

func claim(id: int, reward: int):
	check_day()
	var goals = [100,500,2000,1000,10000,10]
	if id < 0 or id >= goals.size():
		return
	if (daily_taps if id < 3 else (daily_builds if id == 5 else daily_spent)) < goals[id]:
		notify("Задание ещё не выполнено")
		show_screen(2)
		return
	if id in claimed:
		return
	claimed.append(id)
	coins += reward
	save_game()
	show_screen(2)

func check_day():
	var week = int(floor((Time.get_unix_time_from_system()+259200.0)/604800.0))
	if week != week_key:
		week_key = week
		weekly_taps = 0
		weekly_claimed = false
	var today = Time.get_date_string_from_system()
	if today != day:
		day = today
		daily_taps = 0
		daily_spent = 0
		daily_builds = 0
		claimed.clear()

func setup_music():
	if not is_instance_valid(audio):
		return
	for path in ["res://music.ogg","res://music.wav"]:
		if ResourceLoader.exists(path):
			var track = load(path) as AudioStream
			if track != null:
				audio.stream = track
				break
	if audio.stream is AudioStreamOggVorbis:
		var ogg = audio.stream as AudioStreamOggVorbis
		ogg.loop = true
	elif audio.stream is AudioStreamWAV:
		var wav = audio.stream as AudioStreamWAV
		wav.loop_begin = 0
		wav.loop_end = int(round(wav.get_length()*wav.mix_rate))
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	if audio.stream == null:
		push_warning("Background soundtrack is missing")
		return
	audio.finished.connect(sync_music)
	update_music_volume()

func load_audio_settings():
	if not FileAccess.file_exists(AUDIO_SETTINGS):
		return
	var f = FileAccess.open(AUDIO_SETTINGS,FileAccess.READ)
	if f == null:
		return
	var settings = JSON.parse_string(f.get_as_text())
	f.close()
	if settings is Dictionary:
		music_on = bool(settings.get("music",music_on))
		volume = clampi(int(settings.get("volume",volume)),0,100)

func save_audio_settings():
	if VisualPreview.web():
		return
	var f = FileAccess.open(AUDIO_SETTINGS,FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"music":music_on,"volume":volume}))
		f.close()

func update_music_volume():
	if is_instance_valid(audio):
		audio.volume_db = -80.0 if volume == 0 else linear_to_db(volume/100.0)-12.0

func voice_uses_audio() -> bool:
	if not Engine.has_singleton("CityVoice"):
		return false
	var bridge = Engine.get_singleton("CityVoice")
	if bridge == null or not bridge.has_method("getVoiceState"):
		return false
	return str(bridge.getVoiceState()) in ["connecting","connected","reconnecting"]

func sync_music():
	if not is_instance_valid(audio) or audio.stream == null:
		return
	if not music_on:
		audio.stop()
		audio.stream_paused = false
		return
	if not music_foreground or voice_uses_audio():
		if audio.playing:
			audio.stream_paused = true
		return
	audio.stream_paused = false
	if not audio.playing:
		audio.play()

func change_volume(value: float):
	volume = clampi(int(value),0,100)
	update_music_volume()
	save_audio_settings()

func toggle_vibration():
	vibration = not vibration
	save_game()
	show_screen(5)

func toggle_music():
	music_on = not music_on
	save_audio_settings()
	sync_music()
	save_game()
	show_screen(5)

func toggle_sound():
	sound_on = not sound_on
	save_game()
	show_screen(5)

func notify(t: String):
	toast.text = t
	toast.show()
	notice_until = Time.get_ticks_msec()+3000

func refresh():
	if not is_instance_valid(hud):
		return
	hud.text = format_number(coins)
	if is_instance_valid(profile_hud):
		profile_hud.text = nickname if nickname != "" else "Игрок"
	if is_instance_valid(profile_detail_hud):
		profile_detail_hud.text = "%s • Ур. %d" % [city if city != "" else "Выбор города",player_level()]
	if is_instance_valid(stage_label):
		stage_label.text = "Личный этап %d / 20 • %s" % [stage,STAGES[stage-1]]
	if is_instance_valid(stage_meter):
		stage_meter.value = stage_progress()
	if Time.get_ticks_msec()-last_tap_ms >= 700:
		combo = 0
	if is_instance_valid(tap_reference):
		tap_reference.update_values()
	if is_instance_valid(boost_label):
		var remaining = maxi(0,boost_until-int(Time.get_unix_time_from_system()))
		boost_label.text = "Двойной доход: %d сек" % remaining if remaining > 0 else "Ускоритель не активен"
	if is_instance_valid(meter):
		meter.value = energy
	if is_instance_valid(energy_label):
		energy_label.text = "Энергия  %d / %d" % [int(energy),capacity]
	if is_instance_valid(energy_refill_button):
		energy_refill_button.disabled = energy >= capacity or coins < capacity*2
	if is_instance_valid(boost_buy_button):
		boost_buy_button.disabled = coins < 500 or int(Time.get_unix_time_from_system()) < boost_until

func update_quick_voice():
	if not is_instance_valid(voice_session) or not is_instance_valid(root):
		return
	var show_panel = game_unlocked and not city.is_empty() and not dedicated_voice_page and voice_session.active()
	if not show_panel:
		if is_instance_valid(quick_voice):
			quick_voice.hide()
		return
	if not is_instance_valid(quick_voice) or quick_voice_city != city or quick_voice_theme != theme_index:
		if is_instance_valid(quick_voice):
			root.remove_child(quick_voice)
			quick_voice.queue_free()
		quick_voice = VoiceControls.new()
		root.add_child(quick_voice)
		root.move_child(quick_voice,header_panel.get_index()+1)
		quick_voice.configure(self,voice_session,city,city_server_id(city))
		quick_voice_city = city
		quick_voice_theme = theme_index
	quick_voice.show()

func _process(delta):
	update_quick_voice()
	music_check_clock += delta
	if music_check_clock >= 0.3:
		music_check_clock = 0.0
		sync_music()
	if not game_unlocked or paused_at > 0 or wizard_active or transfer_busy or city.is_empty():
		return
	server_progress_clock += delta
	if server_progress_clock >= 15.0:
		server_progress_clock = 0.0
		refresh_server_city()
	energy = minf(capacity,energy+delta*regen)
	passive += delta
	if passive >= 1:
		var seconds = int(passive)
		passive -= seconds
		coins += passive_income()*seconds
		total_earned += passive_income()*seconds
	elapsed += delta
	if elapsed >= 5:
		elapsed = 0
		save_game()
	if is_instance_valid(toast) and Time.get_ticks_msec() >= notice_until:
		toast.text = ""
		toast.hide()
	refresh_clock += delta
	if refresh_clock >= 0.1 and is_instance_valid(hud):
		refresh_clock = 0.0
		refresh()

func _notification(what):
	if what == NOTIFICATION_APPLICATION_PAUSED:
		music_foreground = false
		sync_music()
		save_audio_settings()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		music_foreground = true
		sync_music()
	if not game_unlocked:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(hud):
		paused_at = Time.get_ticks_msec()
		save_game()
	elif what == NOTIFICATION_APPLICATION_RESUMED and paused_at > 0 and is_instance_valid(hud):
		var seconds = clampi(int((Time.get_ticks_msec()-paused_at)/1000.0),0,3600)
		paused_at = 0
		var reward = seconds*passive_income()
		coins += reward
		total_earned += reward
		energy = minf(capacity,energy+seconds*regen)
		check_day()
		save_game()
		if reward > 0:
			notify("Офлайн-доход: +"+format_number(reward))
		refresh()

func update_server_progress_label():
	if not is_instance_valid(server_progress_label):
		return
	if not server_progress_ok:
		server_progress_label.text = "Общий уровень: нет подтверждённых данных"
	elif server_city_name != city:
		server_progress_label.text = "Город аккаунта отличается. Проверь профиль."
	else:
		server_progress_label.text = "Общий уровень: %d / 20 • %s" % [server_city_level,"Переезд открыт" if server_city_level >= 5 else "Переезд с 5-го"]

func refresh_server_city():
	if server_progress_busy or city.is_empty() or transfer_busy or wizard_active:
		return
	server_progress_busy = true
	var origin = city
	var result = await online_client.call_rpc("city_my_progress")
	server_progress_busy = false
	if origin != city or transfer_busy:
		return
	server_progress_ok = result.ok and result.data is Array and not result.data.is_empty()
	if server_progress_ok:
		var row: Dictionary = result.data[0]
		server_city_name = str(row.get("city_name",""))
		if server_city_name != city:
			if is_instance_valid(voice_session):
				voice_session.leave()
			if server_city_name in CITIES:
				archive_and_switch_city(server_city_name)
				save_game()
				show_screen(3)
				return
		server_city_level = int(row.get("city_level",1))
		server_city_points = int(row.get("total_contribution",0))
	update_server_progress_label()

func transfer_page(target: String = ""):
	if transfer_busy:
		return
	clear()
	body.add_child(label("Переезд в другой город",32,GOLD))
	var page = card("Текущий город",city)
	page.add_child(city_emblem(city,100))
	var status_text = label("Проверяем уровень города на сервере…",20)
	page.add_child(status_text)
	var selection = VBoxContainer.new()
	body.add_child(selection)
	body.add_child(button("Назад к городу",show_screen.bind(1)))
	var result = await online_client.call_rpc("city_my_progress")
	if not is_instance_valid(page) or not page.is_inside_tree() or page.is_queued_for_deletion():
		return
	if not result.ok or not result.data is Array or result.data.is_empty():
		status_text.text = "Нет подтверждённых данных города. Попробуйте снова."
		selection.add_child(button("Повторить проверку",transfer_page.bind(target),64,20))
		return
	var info: Dictionary = result.data[0]
	var level = int(info.get("city_level",1))
	if str(info.get("city_name","")) != city:
		status_text.text = "Город аккаунта отличается от локального. Перезапустите игру."
		return
	var points = int(info.get("total_contribution",0))
	status_text.text = "Общий уровень %d / 20" % level
	if level < 5:
		page.add_child(label("До 5-го уровня: %s из %s очков" % [format_number(points),format_number(250000)],18))
		var bar = ProgressBar.new()
		bar.max_value = 250000
		bar.value = mini(points,250000)
		bar.show_percentage = false
		bar.custom_minimum_size.y = 24
		page.add_child(bar)
		selection.add_child(label("🔒 Переезд пока закрыт. Развивайте город вместе с жителями.",20))
		selection.add_child(button("Вернуться к тапалке",show_screen.bind(3),70,22))
		return
	selection.add_child(label("Переезд открыт. Монеты, имя, герой и личные улучшения сохраняются. Постройки и вклад остаются в прежнем городе.",19))
	var choices = CITIES if target.is_empty() else [target]
	for n in choices:
		if n == city:
			continue
		var b = game_button(n,"city",confirm_transfer.bind(n),78,22)
		b.icon = Emblems.portrait(city_server_id(n),maxi(0,CITIES.find(n)))
		b.add_theme_constant_override("icon_max_width",55)
		selection.add_child(b)
	if not target.is_empty():
		selection.add_child(button("Все города",transfer_page.bind(""),65,20))

func confirm_transfer(target: String):
	if transfer_busy or target == city or city_server_id(target).is_empty():
		return
	var dialog = ConfirmationDialog.new()
	dialog.title = "Подтвердите переезд"
	dialog.dialog_text = "Переехать из "+city+" в "+target+"? Вклад и здания останутся в прежнем городе. Для следующего переезда новый город должен достичь 5-го уровня."
	dialog.ok_button_text = "Переехать"
	dialog.cancel_button_text = "Отмена"
	add_child(dialog)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		perform_transfer(target))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(530,250))

func archive_and_switch_city(target: String):
	if target == city:
		return
	if not city.is_empty():
		city_archive[city] = {"contribution":contribution,"stage":stage,"buildings":buildings.duplicate(true),"building_funds":building_funds.duplicate(true),"selected_building":selected_building,"milestones":milestones.duplicate()}
	var record: Dictionary = city_archive.get(target,{})
	city = target
	contribution = int(record.get("contribution",0))
	stage = clampi(int(record.get("stage",1)),1,20)
	buildings = record.get("buildings",{}).duplicate(true)
	load_building_selection(record)
	milestones = record.get("milestones",[]).duplicate()
	building_income = 0
	for value in buildings.values():
		building_income += clampi(int(value),0,10)
	preview_stage = stage
	building_group = 0
	server_progress_ok = false
	server_city_name = target
	server_city_level = 0
	server_city_points = 0

func perform_transfer(target: String):
	if transfer_busy:
		return
	transfer_busy = true
	save_game()
	if is_instance_valid(voice_session):
		voice_session.leave()
	var result = await online_client.call_rpc("city_transfer",{"p_city_id":city_server_id(target)})
	transfer_busy = false
	if not result.ok:
		notify(str(result.get("error","Не удалось переехать")))
		return
	archive_and_switch_city(target)
	save_game()
	show_screen(3)
	refresh_server_city()
	notify("Вы переехали в "+city)

func save_game() -> bool:
	if not game_unlocked or wizard_active or SAVE_FILE == "" or city == "":
		return false
	var f = FileAccess.open(SAVE_TEMP,FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"city":city,"city_archive":city_archive,"coins":coins,"taps":taps,"contribution":contribution,"power":power,"capacity":capacity,"energy":energy,"regen":regen,"managers":managers,"stage":stage,"day":day,"daily_taps":daily_taps,"daily_spent":daily_spent,"claimed":claimed,"music":music_on,"sound":sound_on,"buildings":buildings,"building_funds":building_funds,"selected_building":selected_building,"achievements":achievements,"boost_until":boost_until,"theme_index":theme_index,"nickname":nickname,"avatar_id":avatar_id,"manager_level":manager_level,"milestones":milestones,"volume":volume,"total_earned":total_earned,"total_spent":total_spent,"critical_level":critical_level,"critical_hits":critical_hits,"old_nickname":old_nickname,"renamed_at":renamed_at,"weekly_taps":weekly_taps,"week_key":week_key,"weekly_claimed":weekly_claimed,"vibration":vibration,"daily_builds":daily_builds,"daily_reward_day":daily_reward_day,"last_saved":int(Time.get_unix_time_from_system()),"effects_enabled":effects_enabled,"owned_cosmetics":owned_cosmetics.keys(),"equipped_cosmetics":equipped_cosmetics}))
	f.flush()
	var write_error = f.get_error()
	f.close()
	if write_error != OK:
		return false
	if FileAccess.file_exists(SAVE_FILE):
		var existing = read_save(SAVE_FILE)
		if not existing.is_empty():
			if DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_FILE),ProjectSettings.globalize_path(SAVE_BACKUP)) != OK:
				return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE_TEMP),ProjectSettings.globalize_path(SAVE_FILE)) != OK:
		push_warning("Could not replace save file")
		return false
	return true

func load_building_selection(data: Dictionary):
	var saved_funds = data.get("building_funds",{})
	building_funds = saved_funds.duplicate(true) if saved_funds is Dictionary else {}
	var saved_key = str(data.get("selected_building",""))
	selected_building = saved_key if valid_building(saved_key) else ""

func read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f = FileAccess.open(path,FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary and str(parsed.get("city","")) in CITIES:
		return parsed
	return {}

func load_game():
	var d = read_save(SAVE_FILE)
	if d.is_empty():
		d = read_save(SAVE_BACKUP)
	if d.is_empty():
		return
	city = str(d.get("city",""))
	var archive = d.get("city_archive",{})
	city_archive = archive if archive is Dictionary else {}
	load_cosmetics(d)
	coins = maxi(0,int(d.get("coins",0)))
	taps = int(d.get("taps",0))
	contribution = int(d.get("contribution",0))
	power = maxi(1,int(d.get("power",1)))
	capacity = maxi(400,int(d.get("capacity",400)))
	energy = clampf(float(d.get("energy",capacity)),0,capacity)
	regen = maxi(1,int(d.get("regen",3)))
	managers = int(d.get("managers",0))
	stage = clampi(int(d.get("stage",1)),1,20)
	day = str(d.get("day",""))
	daily_taps = int(d.get("daily_taps",0))
	daily_spent = int(d.get("daily_spent",0))
	claimed = d.get("claimed",[])
	music_on = bool(d.get("music",true))
	sound_on = bool(d.get("sound",true))
	buildings = d.get("buildings",{})
	load_building_selection(d)
	building_income = 0
	for value in buildings.values():
		building_income += clampi(int(value),0,10)
	milestones = d.get("milestones",[])
	volume = clampi(int(d.get("volume",65)),0,100)
	total_earned = int(d.get("total_earned",0))
	total_spent = int(d.get("total_spent",0))
	critical_level = clampi(int(d.get("critical_level",0)),0,15)
	critical_hits = int(d.get("critical_hits",0))
	achievements = d.get("achievements",[])
	boost_until = int(d.get("boost_until",0))
	last_saved = int(d.get("last_saved",0))
	theme_index = clampi(int(d.get("theme_index",0)),0,2)
	nickname = str(d.get("nickname","Игрок"))
	var saved_avatar = str(d.get("avatar_id",""))
	avatar_id = saved_avatar if Characters.valid(saved_avatar) else ""
	manager_level = maxi(1,int(d.get("manager_level",1)))
	old_nickname = str(d.get("old_nickname",""))
	renamed_at = int(d.get("renamed_at",0))
	weekly_taps = int(d.get("weekly_taps",0))
	week_key = int(d.get("week_key",0))
	weekly_claimed = bool(d.get("weekly_claimed",false))
	vibration = bool(d.get("vibration",true))
	effects_enabled = bool(d.get("effects_enabled",true))
	daily_builds = int(d.get("daily_builds",0))
	daily_reward_day = str(d.get("daily_reward_day",""))
	check_day()
