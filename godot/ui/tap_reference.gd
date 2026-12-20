extends Control

const NavigationArt = preload("res://ui/navigation_art.gd")
const GameAppearance = preload("res://ui/game_appearance.gd")
const ICON_CELLS = [0, 1, 2, 3, 3, 4, 5, 6, 7, 19, 9, 8, 7, 1, 10, 11, 6, 7, 12, 16, 17, 13, 14, 3]
const SPARKS = preload("res://ui/tap_sparks.gd")
const Cosmetics = preload("res://ui/cosmetics.gd")
const PlayerRanks = preload("res://ui/player_ranks.gd")
const Characters = preload("res://ui/character_avatars.gd")
const ART_SIZE = Vector2(853, 1188)
const TAP_RECT = Rect2(238,533,377,377)
const MEDALLION_SCALE := 1.1
const REWARD_STRIP_RECT := Rect2(26,906,801,82)
const HUD_METRIC_SIZE := Vector2(202,88)
const HUD_ICE := Color("#a2e4fb")
const CHAT_BOTTOM := 1151.0
const CHAT_OPEN_HEIGHT := 296.0
const CHAT_TOP := CHAT_BOTTOM - CHAT_OPEN_HEIGHT
const BALANCE_MEDALLION_GAP := 30.0
const MEDALLION_INCOME_GAP := 28.0
const IVORY = Color("#f5f4fa")
const VIOLET = Color("#a178f5")
const MUTED = Color("#bfc1cc")
const UI_ICONS = "res://assets/redesign/icons/"
const GOLD = Color("#ffda72")
const HUD_ICONS = preload("res://assets/ui/compact_hud/split-hud-icons.svg")
const COMPACT_WORKER = preload("res://assets/ui/compact_hud/reference-worker.webp")
const COMPACT_IVORY = Color("#fff1d2")

var game
var artwork: Control
var header_layer: Control
var profile_header_layer: Control
var background_image: TextureRect
var placing_header := false
var header_portrait: TextureRect
var header_avatar_holder: Control
var header_avatar_diameter := 92.0
var header_avatar_id := "uninitialized"
var header_frame_id := ""
static var panel_appearances: Dictionary = {}
static var glass_highlight_shader: Shader
var screen_font: Font = preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")
var headline_font: Font = preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")
var fields: Dictionary = {}
var rank_meter: ProgressBar
var rank_icon: TextureRect
var balance_icon: TextureRect
var medallion: TextureRect
var boost_countdown: Panel
var boost_countdown_text: Label
var boost_end_sound: AudioStreamPlayer
var boost_rhythm: AudioStreamPlayer
var shown_boost_deadline := 0
var last_boost_second := -1
var combo_meter: Control
var combo_burst: Control
var medallion_material: ShaderMaterial
var tilt_tween: Tween
var tilt_direction := Vector2.ZERO
var shown_rank := -1
var build_meter: ProgressBar
var contribute_button: Button
var centre_section: Control
var balance_section: Control
var income_section: Control
var bottom_section: Control
var active_section: Control

func configure(host: Control):
	game = host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = preload("res://ui/visual_refresh/theme.tres")
	background_image = TextureRect.new()
	game.appearance.apply_panorama(background_image)
	background_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(background_image)
	background_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameAppearance.backdrop(self)
	artwork = Control.new()
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(artwork)
	header_layer = Control.new()
	header_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_layer.size = ART_SIZE
	artwork.add_child(header_layer)
	placing_header = true
	setup_tapper_header()
	placing_header = false
	profile_header_layer = Control.new()
	profile_header_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	profile_header_layer.size = ART_SIZE
	artwork.add_child(profile_header_layer)
	var tapper_header_layer := header_layer
	header_layer = profile_header_layer
	placing_header = true
	setup_profile_header()
	placing_header = false
	header_layer = tapper_header_layer
	profile_header_layer.hide()
	centre_section = Control.new()
	centre_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	artwork.add_child(centre_section)
	active_section = centre_section
	setup_medallion()
	bottom_section = Control.new()
	bottom_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	artwork.add_child(bottom_section)
	active_section = bottom_section
	setup_home_chat()
	active_section = null
	resized.connect(resize_scene)
	update_values()
	resize_scene()

func setup_header():
	placing_header = true
	panel(Rect2(28, 34, 968, 112), reference_panel("header"))
	var avatar_frame := circle_style()
	avatar_frame.bg_color = Color(0, 0, 0, 0)
	avatar_frame.set_border_width_all(0)
	avatar_frame.set_corner_radius_all(12)
	var avatar_panel := panel(Rect2(56, 51, 82, 82), avatar_frame)
	header_avatar_diameter = 98.0
	header_avatar_holder = Control.new()
	header_avatar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_panel.add_child(header_avatar_holder)
	header_avatar_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header_avatar_holder.offset_left = -8
	header_avatar_holder.offset_top = -8
	header_avatar_holder.offset_right = 8
	header_avatar_holder.offset_bottom = 8
	update_header_portrait()
	field("player", Rect2(151, 42, 188, 32), 27, IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	field("city", Rect2(151, 76, 110, 28), 21, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	field("level", Rect2(260, 76, 83, 28), 21, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	hit(Rect2(48, 42, 292, 88), "Профиль", game.open_profile.bind(3))

	panel(Rect2(354, 52, 1, 80), divider_style())
	panel(Rect2(378, 52, 266, 80), reference_panel("header_hud"))
	texture_at(load(UI_ICONS+"coin.svg"), Rect2(397, 59, 31, 31))
	var shared_super_icon := texture_at(load(UI_ICONS+"coin.svg"), Rect2(397, 96, 31, 31))
	shared_super_icon.modulate = VIOLET
	text_at("Монеты", Rect2(440, 57, 86, 31), 19, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	text_at("Супермонеты", Rect2(440, 94, 86, 31), 19, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	field("coins", Rect2(526, 55, 105, 34), 28, Color("#ffda72"), HORIZONTAL_ALIGNMENT_RIGHT)
	field("super_coins", Rect2(526, 92, 105, 34), 26, VIOLET, HORIZONTAL_ALIGNMENT_RIGHT)
	var wallet_divider := panel(Rect2(392, 91, 238, 1), divider_style())
	wallet_divider.modulate.a = 0.6

	panel(Rect2(663, 52, 1, 80), divider_style())
	texture_at(load(UI_ICONS+"income.svg"), Rect2(683, 65, 43, 44))
	field("income", Rect2(731, 68, 92, 40), 27, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	panel(Rect2(832, 52, 1, 80), divider_style())
	texture_at(load(UI_ICONS+"text-chat.svg"), Rect2(855, 65, 49, 50))
	hit(Rect2(847, 52, 60, 80), "Чат города", game.online_page.bind("chat"))
	texture_at(preload("res://assets/redesign/icons/bell.svg"), Rect2(921,65,48,50)).modulate = GOLD
	hit(Rect2(913, 52, 63, 80), "Уведомления", game.notifications_page)

	placing_header = false

func update_header_portrait():
	var avatar_id: String = game.avatar_id
	var frame_id: String = game.equipped_cosmetics.frame
	if not is_instance_valid(header_avatar_holder) or (avatar_id == header_avatar_id and frame_id == header_frame_id):
		return
	for child in header_avatar_holder.get_children():
		header_avatar_holder.remove_child(child)
		child.queue_free()
	var portrait_holder: Control = game.cosmetic_portrait(header_avatar_diameter)
	header_avatar_holder.add_child(portrait_holder)
	portrait_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header_portrait = portrait_holder.get_child(0) as TextureRect
	header_avatar_id = avatar_id
	header_frame_id = frame_id

func setup_tapper_header():
	setup_compact_toolbar()
	var summary := split_glass_panel(Rect2(22,112,389,185),25)
	summary.name = "CompactHUD"

	header_avatar_holder = Control.new()
	header_avatar_holder.name = "CompactProfilePortrait"
	header_avatar_diameter = 146.0
	place(header_avatar_holder,Rect2(27,128,header_avatar_diameter,header_avatar_diameter))
	update_header_portrait()
	field("player",Rect2(183,127,211,40),32,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
	texture_at(hud_icon(8),Rect2(183,170,28,30)).name = "HudCityPin"
	field("city",Rect2(220,166,179,35),23,Color("#b7cce3"),HORIZONTAL_ALIGNMENT_LEFT)
	rank_icon = texture_at(null,Rect2(182,211,34,32))
	field("rank",Rect2(220,199,177,51),23,IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	rank_meter = meter(Rect2(183,263,211,14))
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#13243c")
	track.border_color = Color("#69acc58c")
	track.set_border_width_all(2)
	track.set_corner_radius_all(8)
	rank_meter.add_theme_stylebox_override("background",track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#a263e7")
	fill.set_corner_radius_all(8)
	rank_meter.add_theme_stylebox_override("fill",fill)
	hit(Rect2(176,119,226,81),"Профиль",open_compact_profile)
	hit(Rect2(176,201,226,82),"Звания",game.open_tapper_ranks)
	hit(Rect2(24,119,152,165),"Профиль игрока",open_compact_profile).name = "CompactProfileAction"

	compact_metric(Vector2(419,112),"Баланс","personal_summary",4)
	compact_metric(Vector2(629,112),"Энергия","energy",5)
	compact_metric(Vector2(419,209),"Доход в час","income",6)
	compact_metric(Vector2(629,209),"Супермонеты","top_rank",7)
	hit(Rect2(Vector2(629,112),HUD_METRIC_SIZE),"Запас энергии",game.energy_page)

	field("notice",Rect2(26,302,535,36),18,GOLD,HORIZONTAL_ALIGNMENT_LEFT)

func open_compact_profile() -> void:
	game.open_profile(int(game.current))

func split_glass_panel(rect: Rect2, radius: int = 22, toolbar: bool = false) -> Panel:
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#0d283baa") if toolbar else Color("#15364ecc")
	surface.border_color = Color("#73b0ca32") if toolbar else Color("#71afce88")
	surface.set_border_width_all(1 if toolbar else 2)
	surface.set_corner_radius_all(radius)
	surface.shadow_color = Color("#03152765")
	surface.shadow_size = 5
	var plate := panel(rect,surface)
	add_live_reflection(plate,radius)
	return plate

static func add_live_reflection(plate: Control, radius: int, strength: float = 1.0) -> void:
	if not is_instance_valid(glass_highlight_shader):
		glass_highlight_shader = Shader.new()
		glass_highlight_shader.code = """
			shader_type canvas_item;
			uniform vec2 card_size;
			uniform float radius = 22.0;
			uniform float strength = 1.0;
			uniform int appearance = 0;
			void fragment() {
				float corner = min(radius,min(card_size.x,card_size.y)*0.5);
				vec2 q = abs((UV-0.5)*card_size) - card_size*0.5 + corner;
				float edge = length(max(q,0.0)) + min(max(q.x,q.y),0.0) - corner;
				float top_light = 0.19*pow(1.0-UV.y,3.0);
				float rim = 0.07*exp(-abs(edge+3.0)*0.22);
				float phase = TIME * (appearance == 1 ? 0.54 : 0.94);
				float axis = UV.x + (UV.y-0.5)*0.38;
				float center = 0.5 + 0.58*sin(phase);
				float band = exp(-12.0*(axis-center)*(axis-center));
				float hue = 0.5 + 0.5*sin(phase+axis*4.4);
				vec3 glass;
				float shine = top_light+rim+band*(0.16+0.12*(1.0-UV.y));
				if (appearance == 1) {
					float pearl = 0.5 + 0.5 * sin(axis * 5.2 + TIME * 0.72);
					glass = mix(vec3(1.0,0.81,0.55),vec3(0.64,0.82,1.0),pearl);
					glass = mix(glass,vec3(1.0,0.98,0.92),band * 0.85);
					shine = 0.32 + top_light + rim + band * 0.23;
				} else {
					glass = mix(vec3(0.43,0.46,0.50),vec3(0.79,0.83,0.86),hue);
					shine *= 0.33;
				}
				COLOR = vec4(glass,strength*shine*(1.0-smoothstep(-1.5,0.0,edge)));
			}"""
	var reflection := ColorRect.new()
	reflection.name = "LiveReflection"
	reflection.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var light := ShaderMaterial.new()
	light.shader = glass_highlight_shader
	light.set_shader_parameter("radius",float(radius))
	light.set_shader_parameter("strength",strength)
	reflection.material = light
	# A CanvasItem, not a Control, keeps the reflection out of container layout.
	var layer := Node2D.new()
	layer.name = "ReflectionLayer"
	plate.add_child(layer,false,Node.INTERNAL_MODE_FRONT)
	layer.add_child(reflection)
	var fit := func() -> void:
		reflection.size = plate.size
		light.set_shader_parameter("card_size",plate.size)
	fit.call()
	plate.resized.connect(fit)

static func add_glass_region(host: Control, bounds: Rect2, radius: int) -> void:
	var area := Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.position = bounds.position
	area.size = bounds.size
	host.add_child(area)
	add_live_reflection(area,radius,0.56)

func compact_rule(rect: Rect2, color: Color) -> void:
	var line := ColorRect.new()
	line.color = color
	place(line,rect)

static func hud_icon(index: int) -> AtlasTexture:
	var art := AtlasTexture.new()
	art.atlas = HUD_ICONS
	art.region = Rect2((index % 4)*64,floori(index/4.0)*64,64,64)
	art.filter_clip = true
	return art

func compact_metric(origin: Vector2, caption: String, key: String, icon: int) -> void:
	var tile := split_glass_panel(Rect2(origin,HUD_METRIC_SIZE))
	tile.name = "HudMetric_" + key
	texture_at(hud_icon(icon),Rect2(origin+Vector2(13,11),Vector2(47,47))).name = "HudGlyph_" + key
	text_at(caption,Rect2(origin+Vector2(70,10),Vector2(122,28)),19,Color("#bdd9ed"),HORIZONTAL_ALIGNMENT_LEFT)
	field(key,Rect2(origin+Vector2(67,38),Vector2(127,41)),31,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)

func setup_profile_header():
	setup_compact_toolbar()

func setup_compact_toolbar():
	var strip := split_glass_panel(Rect2(15,18,823,68),18,true)
	strip.name = "TapperToolbar"
	compact_rule(Rect2(110,33,1.5,39),Color("#8ec1d58a"))
	var logo := texture_at(preload("res://assets/redesign/icons/city-silhouette.svg"),Rect2(134,24,90,54))
	logo.set_meta("theme_ink",true)
	text_at("Возрождение ЧР",Rect2(241,29,359,47),32,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
	var close_icon := texture_at(hud_icon(0),Rect2(45,28,48,48))
	close_icon.name = "TapperCloseIcon"
	close_icon.set_meta("theme_ink",true)
	hit(Rect2(39,20,56,66),"На главный экран или выход",game.handle_close_button).name = "TapperClose"
	place_corner_actions()

func place_corner_actions() -> void:
	var labels := ["Чат города","Уведомления","Настройки"]
	var keys := ["TapperChat","TapperNotifications","TapperSettings"]
	var actions: Array[Callable] = [game.online_page.bind("chat"),game.notifications_page,game.show_screen.bind(5)]
	for index in range(3):
		var x := 663.0 + index*57.0
		var art := texture_at(hud_icon(index+1),Rect2(x,28,48,48))
		art.name = keys[index] + "Icon"
		art.set_meta("theme_ink",true)
		var action := hit(Rect2(x-6,20,56,66),labels[index],actions[index])
		action.name = keys[index]
		if index == 1:
			var dot: Panel = game.add_reward_dot(action,game.transfer_notice_unread,12.0,2.0,8.0)
			dot.name = "TransferNoticeDot"

func set_transfer_notice_dot(unread: bool) -> void:
	for dot in find_children("TransferNoticeDot","Panel",true,false):
		dot.visible = unread

func add_admin_shortcut() -> void:
	if header_layer.has_node("TapperAdmin"):
		return
	placing_header = true
	var bounds := Rect2(572,303,256,38)
	panel(bounds,reference_panel())
	text_at("Управление игрой",bounds,20,GOLD)
	var shortcut := hit(bounds,"Управление игрой",game.open_tapper_admin)
	shortcut.name = "TapperAdmin"
	placing_header = false

func set_profile_mode(enabled: bool):
	if is_instance_valid(profile_header_layer):
		profile_header_layer.visible = enabled
	if is_instance_valid(header_layer):
		header_layer.visible = not enabled
	if is_instance_valid(background_image):
		background_image.visible = not enabled

func setup_medallion():
	balance_section = Control.new()
	balance_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre_section.add_child(balance_section)
	active_section = balance_section
	balance_icon = reference_icon(7,Rect2(227,416,90,90))
	field("coins",Rect2(316,414,544,93),76,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
	active_section = centre_section
	var tap_rect := scaled_medallion_rect(TAP_RECT)
	medallion = texture_at(Cosmetics.medallion_texture(game.equipped_cosmetics.tap),tap_rect)
	medallion_material = ShaderMaterial.new()
	medallion_material.shader = preload("res://ui/tap_medallion_tilt.gdshader")
	medallion_material.set_shader_parameter("half_size",tap_rect.size*0.5)
	medallion.material = medallion_material
	setup_boost_countdown()
	game.tap_btn = hit(tap_rect,"Заработать личные монеты",game.tap)
	game.tap_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	# Render the tap on press, before the pointer moves or the button is released.
	game.tap_btn.pressed.disconnect(game.tap)
	game.tap_btn.pressed.connect(game.tap)
	var sparks = SPARKS.new()
	sparks.variant = game.equipped_cosmetics.tap
	game.tap_btn.add_child(sparks)
	sparks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.tap_sparks = sparks
	combo_meter = preload("res://ui/tap_combo_meter.gd").new()
	combo_meter.name = "TapComboMeter"
	combo_meter.z_index = 2
	centre_section.add_child(combo_meter)
	combo_burst = preload("res://ui/tap_combo_burst.gd").new()
	combo_burst.name = "TapComboBurst"
	combo_burst.z_index = 3
	centre_section.add_child(combo_burst)
	combo_meter.multiplier_reached.connect(show_combo_multiplier)

	income_section = Control.new()
	income_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre_section.add_child(income_section)
	active_section = income_section
	var strip := split_glass_panel(REWARD_STRIP_RECT,21)
	strip.name = "TapRewardStrip"
	texture_at(hud_icon(5),Rect2(69,919,52,52)).name = "TapPowerIcon"
	field("power",Rect2(135,912,275,68),30,IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	compact_rule(Rect2(427,919,1.5,55),Color("#dcbb77b8"))
	texture_at(hud_icon(9),Rect2(466,918,52,54)).name = "TapChestIcon"
	field("chest",Rect2(531,912,277,68),30,IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	hit(Rect2(429,906,398,82),"Сундук за тапы",game.open_chest_page).name = "TapChestAction"

func setup_boost_countdown() -> void:
	var appearance := neutral_hud_panel(12)
	appearance.bg_color = Color("#10192bee")
	appearance.border_color = Color("#d5a755bb")
	var plate := Rect2(0,0,390,42)
	boost_countdown = panel(plate,appearance)
	boost_countdown.name = "TapBoostCountdown"
	boost_countdown.hide()
	var previous := active_section
	active_section = boost_countdown
	boost_countdown_text = make_caption(Rect2(7,0,376,42),21,GOLD,HORIZONTAL_ALIGNMENT_CENTER,true)
	boost_countdown_text.name = "Time"
	active_section = previous

func update_boost_countdown(now: int = int(Time.get_unix_time_from_system())) -> void:
	var known: bool = game.server_manager_income_active and game.personal_server_boost_fresh
	var deadline: int = int(game.boost_until) if known else 0
	var left := maxi(0,deadline-now)
	sync_boost_rhythm(left > 0)
	if left == last_boost_second and (left == 0 or deadline == shown_boost_deadline):
		return
	var was_visible := boost_countdown.visible
	if left > 0:
		shown_boost_deadline = deadline
		boost_countdown_text.text = "×2  ДВОЙНАЯ НАГРАДА  %d:%02d" % [floori(left/60.0),left%60]
		boost_countdown_text.add_theme_color_override("font_color",Color("#ffac7e") if left <= 5 else GOLD)
		game.appearance.apply_node(boost_countdown_text)
	else:
		var expired := known and shown_boost_deadline > 0 and now >= shown_boost_deadline
		shown_boost_deadline = 0
		if expired and is_visible_in_tree() and game.sound_on and game.effects_volume > 0:
			play_boost_end_sound()
	last_boost_second = left
	boost_countdown.visible = left > 0
	if was_visible != boost_countdown.visible:
		resize_scene()

func sync_boost_rhythm(active: bool) -> void:
	if not active or not is_visible_in_tree() or not game.sound_on or game.effects_volume <= 0:
		if is_instance_valid(boost_rhythm) and boost_rhythm.playing:
			boost_rhythm.stop()
		return
	if not is_instance_valid(boost_rhythm):
		boost_rhythm = AudioStreamPlayer.new()
		boost_rhythm.name = "TapBoostRhythm"
		add_child(boost_rhythm)
		var pulse := AudioStreamWAV.new()
		pulse.format = AudioStreamWAV.FORMAT_16_BITS
		pulse.mix_rate = 22050
		pulse.loop_mode = AudioStreamWAV.LOOP_FORWARD
		pulse.loop_end = pulse.mix_rate*2
		var samples := PackedByteArray()
		samples.resize(pulse.loop_end*2)
		for beat in range(2):
			var pitch := 640.0 if beat == 0 else 480.0
			for i in range(ceili(pulse.mix_rate*0.12)):
				var t := float(i)/pulse.mix_rate
				var phase := TAU*pitch*t
				var envelope := sin(PI*t/0.12)*exp(-17.0*t)
				var tone := sin(phase)+0.4*sin(phase*1.5)
				samples.encode_s16((beat*pulse.mix_rate+i)*2,roundi(tone*envelope*11500.0))
		pulse.data = samples
		boost_rhythm.stream = pulse
	boost_rhythm.volume_db = linear_to_db(float(game.effects_volume)/100.0)-14.0
	if not boost_rhythm.playing:
		boost_rhythm.play()

func play_boost_end_sound() -> void:
	if not is_instance_valid(boost_end_sound):
		boost_end_sound = AudioStreamPlayer.new()
		boost_end_sound.name = "TapBoostEndSound"
		add_child(boost_end_sound)
		var chime := AudioStreamWAV.new()
		chime.format = AudioStreamWAV.FORMAT_16_BITS
		chime.mix_rate = 22050
		var samples := PackedByteArray()
		samples.resize(2*ceili(0.27*chime.mix_rate))
		for i in range(samples.size()/2):
			var t := float(i)/chime.mix_rate
			var sample := 0.0
			for note in range(2):
				var age := t - note*0.075
				if age < 0.0:
					continue
				var pitch := 880.0 if note == 0 else 587.33
				var phase := TAU*pitch*age
				var envelope := minf(1.0,age/0.009) * exp(-24.0*age)
				sample += (sin(phase)+0.22*sin(phase*2.0))*envelope
			samples.encode_s16(i*2,roundi(sample*8500.0))
		chime.data = samples
		boost_end_sound.stream = chime
	boost_end_sound.volume_db = linear_to_db(float(game.effects_volume)/100.0)-6.0
	boost_end_sound.play()

func show_combo_multiplier(step: int, tint: Color) -> void:
	if game.effects_enabled:
		combo_burst.play(step,tint)

func scaled_medallion_rect(rect: Rect2) -> Rect2:
	var scaled_size := rect.size * MEDALLION_SCALE
	return Rect2(rect.get_center() - scaled_size * 0.5, scaled_size)

func pulse_medallion(viewport_position: Vector2) -> void:
	var hit_position := centre_section.get_global_transform_with_canvas().affine_inverse()*viewport_position
	var half_size := medallion.size*0.5
	var direction := ((hit_position-medallion.position-half_size)/half_size).limit_length()
	if tilt_tween != null:
		tilt_tween.kill()
	tilt_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tilt_tween.tween_method(set_medallion_tilt,tilt_direction,direction,0.045)
	tilt_tween.tween_method(set_medallion_tilt,direction,Vector2.ZERO,0.18)

func show_tap_feedback(viewport_position: Vector2, amount: int, critical: bool, pending := false) -> Label:
	pulse_medallion(viewport_position)
	var hit_position := centre_section.get_global_transform_with_canvas().affine_inverse()*viewport_position
	var reward := Label.new()
	reward.name = "TapReward%d" % game.taps
	reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reward.add_theme_font_override("font",headline_font)
	reward.add_theme_font_size_override("font_size",52 if critical else 43)
	reward.add_theme_color_override("font_color",combo_meter.feedback_color())
	reward.add_theme_color_override("font_outline_color",Color("#11101c"))
	reward.add_theme_constant_override("outline_size",7)
	reward.text = "+"+game.format_number(amount)
	reward.z_index = 4
	if pending:
		reward.self_modulate.a = 0.65
	centre_section.add_child(reward)
	reward.size = Vector2(220,62)
	reward.position = hit_position-Vector2(110,44)
	var motion := reward.create_tween().set_parallel(true)
	motion.tween_property(reward,"position:y",reward.position.y-130.0,0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(reward,"modulate:a",0.0,0.26).set_delay(0.34)
	motion.chain().tween_callback(reward.queue_free)
	return reward

func set_medallion_tilt(direction: Vector2):
	tilt_direction = direction
	medallion_material.set_shader_parameter("press_direction",direction)

func setup_home_chat():
	var chat = preload("res://ui/home_chat.gd").new()
	chat.name = "HomeChat"
	chat.position = Vector2(25, CHAT_TOP)
	chat.size = Vector2(803, CHAT_OPEN_HEIGHT)
	bottom_section.add_child(chat)
	chat.setup(game)
	add_live_reflection(chat,24,0.83)

func setup_construction():
	panel(Rect2(25,1053,803,127))
	texture_at(preload("res://assets/redesign/restoration_layers/stage_07.webp"),Rect2(47,1066,160,103))
	text_at("Строительство:",Rect2(229,1061,400,38),31,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
	field("building",Rect2(229,1097,380,37),30,GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	build_meter = meter(Rect2(229,1140,447,17))
	field("build_progress",Rect2(689,1126,72,41),25)
	field("contribute",Rect2(618,1074,135,45),21,GOLD)
	contribute_button = hit(Rect2(612,1068,153,56),"Внести монеты",game.fund_selected_building)
	text_at("›",Rect2(759,1061,61,103),58)
	hit(Rect2(765,1054,62,124),"Выбрать другую стройку",game.show_building_picker)
	hit(Rect2(25,1053,584,127),"Строительство",game.show_building_picker)

func resize_scene():
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var available := maxf(1.0,size.y - game.nav_space.custom_minimum_size.y)
	var factor := minf(size.x / ART_SIZE.x, available / ART_SIZE.y)
	artwork.scale = Vector2.ONE * factor
	artwork.position.x = (size.x - ART_SIZE.x * factor) / 2.0
	var viewport_size := get_viewport_rect().size
	var hud_scale := minf(viewport_size.x / 853.0, viewport_size.y / 1672.0)
	header_layer.position.y = (float(game.root.offset_top) - 20.0 * hud_scale) / factor
	profile_header_layer.position.y = header_layer.position.y
	var extra := maxf(0.0,available / factor - ART_SIZE.y)
	centre_section.position.y = extra * 0.51
	bottom_section.position.y = extra
	var growth := minf(96.0,extra * 0.29)
	var expanded := scaled_medallion_rect(TAP_RECT.grow(growth*0.5))
	# Keep the balance and income attached to the medallion and reserve room for chat.
	var chat_top := CHAT_TOP + bottom_section.position.y - centre_section.position.y
	var last_medallion_y := chat_top - REWARD_STRIP_RECT.size.y - MEDALLION_INCOME_GAP - 14.0
	expanded.position.y -= maxf(0.0,expanded.end.y - last_medallion_y)
	var coin_label: Label = fields.coins
	var balance_bottom := maxf(coin_label.position.y + coin_label.size.y,balance_icon.position.y + balance_icon.size.y)
	var balance_gap := BALANCE_MEDALLION_GAP + (34.0 if boost_countdown.visible else 0.0)
	balance_section.position.y = expanded.position.y - balance_bottom - balance_gap
	boost_countdown.position = Vector2(expanded.get_center().x - boost_countdown.size.x * 0.5,expanded.position.y - boost_countdown.size.y - 9.0)
	income_section.position.y = expanded.end.y + MEDALLION_INCOME_GAP - REWARD_STRIP_RECT.position.y
	medallion.position = expanded.position
	medallion.size = expanded.size
	combo_burst.position = expanded.position
	combo_burst.size = expanded.size
	combo_meter.position = Vector2(minf(expanded.end.x + 23.0,ART_SIZE.x - combo_meter.size.x - 18.0),expanded.get_center().y - combo_meter.size.y * 0.5)
	medallion_material.set_shader_parameter("half_size",expanded.size*0.5)
	game.tap_btn.position = expanded.position
	game.tap_btn.size = expanded.size

func place(control: Control, rect: Rect2):
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(active_section):
		active_section.add_child(control)
	elif placing_header:
		header_layer.add_child(control)
	else:
		artwork.add_child(control)
	control.position = rect.position
	control.size = rect.size

func panel(rect: Rect2, appearance: StyleBox = null) -> Panel:
	var node := Panel.new()
	node.add_theme_stylebox_override("panel", reference_panel() if appearance == null else appearance)
	place(node, rect)
	return node

func neutral_hud_panel(radius: int) -> StyleBoxFlat:
	var appearance := StyleBoxFlat.new()
	appearance.bg_color = Color("#171717cc")
	appearance.border_color = Color("#dedede55")
	appearance.set_border_width_all(1)
	appearance.set_corner_radius_all(radius)
	return appearance

func circle_style() -> StyleBoxFlat:
	var appearance := StyleBoxFlat.new()
	appearance.bg_color = Color("#20212c")
	appearance.border_color = Color("#efc04a")
	appearance.set_border_width_all(2)
	appearance.set_corner_radius_all(40)
	return appearance

func divider_style() -> StyleBoxFlat:
	var appearance := StyleBoxFlat.new()
	appearance.bg_color = Color("#454754")
	return appearance

func reference_panel(kind: String = "button") -> StyleBoxFlat:
	if panel_appearances.has(kind):
		return panel_appearances[kind]
	var appearance := StyleBoxFlat.new()
	appearance.bg_color = Color("#1c1e29f5")
	appearance.border_color = Color("#424552")
	appearance.set_border_width_all(2)
	appearance.set_corner_radius_all(23)
	if kind == "header":
		appearance.bg_color = Color("#141620")
		appearance.set_corner_radius_all(26)
	elif kind == "header_hud":
		appearance.bg_color = Color("#232532")
		appearance.set_corner_radius_all(16)
	elif kind == "stage":
		appearance.border_color = Color("#5a516b")
	elif kind == "chat":
		appearance.bg_color = Color("#1a1b26f5")
	panel_appearances[kind] = appearance
	return appearance

func reference_icon(index: int, rect: Rect2) -> TextureRect:
	var icons := {0:"calendar", 2:"tasks", 4:"upgrades", 5:"friends", 7:"coin", 8:"tap", 9:"build", 19:"text-chat", 20:"profile"}
	var asset: Texture2D = load(UI_ICONS+"%s.svg" % icons[index]) if icons.has(index) else NavigationArt.icon(ICON_CELLS[index])
	var icon := texture_at(asset, rect)
	if index in [3, 9]:
		icon.modulate = GOLD
	return icon

func texture_at(texture: Texture2D, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place(image, rect)
	return image

func text_at(value: String, rect: Rect2, font_size: int, color: Color = IVORY, alignment: int = HORIZONTAL_ALIGNMENT_CENTER, bold: bool = false) -> Label:
	var caption := make_caption(rect, font_size, color, alignment, bold)
	var width := caption.get_theme_font("font").get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if width > rect.size.x - 4:
		caption.add_theme_font_size_override("font_size", maxi(1, floori(font_size * (rect.size.x - 4) / width)))
	caption.text = value
	return caption

func field(key: String, rect: Rect2, font_size: int, color: Color = IVORY, alignment: int = HORIZONTAL_ALIGNMENT_CENTER, bold: bool = false):
	var caption := make_caption(rect, font_size, color, alignment, bold)
	caption.set_meta("preferred_font_size", font_size)
	if key in ["player", "coins", "super_coins", "taps", "income", "stage_name"]:
		caption.add_theme_font_override("font", headline_font)
	fields[key] = caption

func fitted_field(key: String, value: String):
	var caption: Label = fields[key]
	if key == "rank":
		fit_compact_rank(caption,value)
		return
	if caption.text == value:
		return
	var preferred_size: int = caption.get_meta("preferred_font_size")
	var font := caption.get_theme_font("font")
	var measured := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, preferred_size).x
	var fitted_size := preferred_size
	if measured > caption.size.x - 6:
		var min_size := 9 if key in ["personal_summary","energy","income","top_rank"] else preferred_size - 8
		fitted_size = maxi(min_size, floori(preferred_size * (caption.size.x - 6) / measured))
	caption.add_theme_font_size_override("font_size", fitted_size)
	caption.text = value

func fit_compact_rank(caption: Label, title: String) -> void:
	if caption.get_meta("full_rank_title","") == title:
		return
	caption.set_meta("full_rank_title",title)
	var face := caption.get_theme_font("font")
	var width := caption.size.x - 6.0
	var text := title
	var points := int(caption.get_meta("preferred_font_size"))
	var measured := face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	if measured > width:
		points = floori(points*width/measured)
	if points < 18 and " " in title:
		var words := title.split(" ",false)
		var best := INF
		for i in range(1,words.size()):
			var first := " ".join(words.slice(0,i))
			var second := " ".join(words.slice(i))
			var widest := maxf(face.get_string_size(first,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x,face.get_string_size(second,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)
			if widest < best:
				best = widest
				text = first + "\n" + second
		points = clampi(floori(18.0*width/maxf(best,1.0)),10,20)
		while points > 10 and 2.0*face.get_height(points) + 2.0 > caption.size.y:
			points -= 1
	caption.add_theme_constant_override("line_spacing",0)
	caption.add_theme_font_size_override("font_size",maxi(10,points))
	caption.text = text

func make_caption(rect: Rect2, font_size: int, color: Color, alignment: int, bold: bool = false) -> Label:
	var caption: Label = game.label("", font_size, color)
	caption.add_theme_font_override("font", headline_font if bold else screen_font)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.clip_text = true
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.horizontal_alignment = alignment
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_constant_override("outline_size", 3)
	caption.add_theme_color_override("font_outline_color", Color("#10111a"))
	place(caption, rect)
	return caption

func hit(rect: Rect2, title: String, action: Callable) -> Button:
	var control: Button = game.button("", action, 1, 19)
	control.custom_minimum_size = Vector2.ZERO
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		control.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus_style := StyleBoxFlat.new()
	focus_style.draw_center = false
	focus_style.border_color = GOLD
	focus_style.set_border_width_all(2)
	focus_style.set_corner_radius_all(10)
	control.add_theme_stylebox_override("focus", focus_style)
	control.accessibility_name = title
	place(control, rect)
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	return control

func meter(rect: Rect2) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#181a25")
	track.border_color = Color("#59596a")
	track.set_border_width_all(1)
	track.set_corner_radius_all(14)
	bar.add_theme_stylebox_override("background", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = VIOLET
	fill.set_corner_radius_all(10)
	bar.add_theme_stylebox_override("fill", fill)
	place(bar, rect)
	return bar

func update_values():
	update_boost_countdown()
	update_header_portrait()
	fitted_field("player",game.nickname if not game.nickname.is_empty() and not VisualPreview.active() else "Игрок")
	fitted_field("city",game.city)
	update_balance_values()
	fitted_field("income",game.display_hourly_income())

	fitted_field("power","+"+game.format_number(game.tap_reward())+" за нажатие")
	fitted_field("energy","%s / %s" % [game.format_number(int(game.energy)),game.format_number(game.capacity)])
	var rank: int = game.personal_wallet_current_rank()
	if rank != shown_rank:
		shown_rank = rank
		rank_icon.texture = compact_rank_texture(rank)
	fitted_field("rank",PlayerRanks.NAMES[rank])
	update_supercoin_card()
	var progress: Array = game.rank_progress_values(rank)
	rank_meter.max_value = progress[1]
	rank_meter.value = progress[0]
	update_construction()

func update_balance_values():
	if not fields.has("coins") or not is_instance_valid(fields.coins):
		return
	var pending: int = game.tap_preview_count()
	fitted_field("coins",game.tapper_balance_display_text())
	fields.coins.add_theme_color_override("font_color",GOLD if pending > 0 else IVORY)
	game.appearance.apply_node(fields.coins)
	center_balance_group()
	var chest_progress: int = game.tap_chest_progress()
	var chest_label := "Сундук за тапы"
	if chest_progress >= 1000:
		chest_label = "Открыть сундук"
	elif chest_progress >= 0:
		chest_label = "%s / 1 000 тапов" % game.format_number(chest_progress)
	fitted_field("chest",chest_label)
	update_compact_balance(true)
	fitted_field("notice",game.current_notice())

func center_balance_group():
	var balance: Label = fields.coins
	var balance_width := balance.get_theme_font("font").get_string_size(
		balance.text,HORIZONTAL_ALIGNMENT_LEFT,-1,balance.get_theme_font_size("font_size")
	).x
	var group_width := balance_icon.size.x + 12.0 + balance_width
	var group_left := (ART_SIZE.x - group_width) * 0.5
	balance_icon.position.x = group_left
	balance_icon.position.y = balance.position.y + (balance.size.y - balance_icon.size.y) * 0.5
	balance.position.x = group_left + balance_icon.size.x + 12.0

func update_compact_balance(preview: bool = false) -> void:
	if not fields.has("personal_summary"):
		return
	var balance: String = game.tapper_balance_display_text() if preview else game.personal_wallet_display_text()
	fitted_field("personal_summary",game.compact_balance(balance))
	fields.personal_summary.accessibility_name = balance
	var pending: bool = preview and game.tap_preview_count() > 0
	fields.personal_summary.add_theme_color_override("font_color",GOLD if pending else COMPACT_IVORY)
	game.appearance.apply_node(fields.personal_summary)

func compact_rank_texture(index: int) -> Texture2D:
	if PlayerRanks.NAMES[index] == "Инженер":
		return hud_icon(10)
	return COMPACT_WORKER if PlayerRanks.NAMES[index] == "Рабочий" else PlayerRanks.texture(index)

func update_supercoin_card() -> void:
	if fields.has("top_rank"):
		var exact: String = game.display_super_balance()
		fitted_field("top_rank",game.compact_balance(exact))
		fields.top_rank.accessibility_name = exact

func update_construction():
	if not fields.has("building") or not fields.has("build_progress") or not fields.has("contribute"):
		return
	if not is_instance_valid(build_meter) or not is_instance_valid(contribute_button):
		return
	var key: String = game.selected_building
	if key.is_empty():
		fitted_field("building", "Выберите стройку")
		build_meter.value = 0
		fields.build_progress.text = "—"
		fields.contribute.text = "—"
		contribute_button.disabled = true
		return

	fitted_field("building", game.building_name(key))
	var completed: bool = game.building_level(key) >= 10
	var payment: int = game.next_building_payment(key)
	build_meter.value = game.building_completion(key)
	fields.build_progress.text = "%d%%" % roundi(game.building_completion(key))
	fitted_field("contribute","Готово" if completed else ("◆ Внести %s" % game.format_number(payment) if payment > 0 else "Нет супермонет"))
	contribute_button.disabled = payment <= 0 or completed
