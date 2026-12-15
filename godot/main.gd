extends Control

const Visual = preload("res://ui/royal_visual.gd")
const IconArt = preload("res://ui/icon_art.gd")
const OnlineClient = preload("res://online/client.gd")
const OnlinePanel = preload("res://online/panel.gd")
const Cosmetics = preload("res://ui/cosmetics.gd")
const ChatTextDecoration = preload("res://ui/chat_text_decoration.gd")
const TapSparks = preload("res://ui/tap_sparks.gd")
const CoinHunterGame = preload("res://ui/coin_hunter_game.gd")
const TowerGuardGame = preload("res://ui/tower_guard_game.gd")
var owned_cosmetics: Dictionary = {}
var equipped_cosmetics: Dictionary = Cosmetics.DEFAULTS.duplicate()
const TapReference = preload("res://ui/tap_reference.gd")
const NavigationArt = preload("res://ui/navigation_art.gd")
const BUILDING_TYPES = ["Жилой дом","Школа","Парк","Больница","Дорога","Мечеть","Магазин","Стадион","Мост","Деловой центр"]
const BUILDING_PAYMENT = 100
const MAX_SIMULTANEOUS_TAP_TOUCHES = 5
const FEATURED_TASK_ID = 8
const FEATURED_TASK_GOAL = 1000
const FEATURED_TASK_REWARD = 3000
const WEEKLY_TAP_REWARD = 12000
const OFFLINE_CAP_SECONDS = 2 * 60 * 60
const OFFLINE_ENERGY_CAP_SECONDS = 8 * 60 * 60
const Economy = preload("res://economy.gd")
const BOOST_DURATION_SECONDS = 60
const LEVEL_COIN_REWARD = 100
const MAX_PLAYER_LEVEL = 20
var tap_reference: Control
var coin_hunter_overlay: Control
var tower_guard_overlay: Control
var selected_building = ""
var building_funds: Dictionary = {}
var active_tap_touches: Dictionary = {}
var chat_shortcut: Button
var dedicated_chat_page = false
var text_chat_enabled = true
const ChatArt = preload("res://ui/chat_art.gd")
const START_ART = preload("res://ui/start_landscape.svg")
const Emblems = preload("res://ui/player_emblems.gd")
const Characters = preload("res://ui/character_avatars.gd")
const PlayerRanks = preload("res://ui/player_ranks.gd")
var display_font: Font
var construction_presence := preload("res://online/construction_presence.gd").new()
var online_client: Node

const GOLD = Color("#eac477")
const GREEN = Color("#123e31")
const CITIES = ["Грозный","Урус-Мартан","Аргун","Гудермес","Шали","Ачхой-Мартан","Курчалой","Серноводское","Шатой","Ойсхара"]
const CITY_IDS = {"Грозный":"grozny","Урус-Мартан":"urus_martan","Аргун":"argun","Гудермес":"gudermes","Шали":"shali","Ачхой-Мартан":"achkhoy_martan","Курчалой":"kurchaloy","Серноводское":"sernovodskoye","Шатой":"shatoy","Ойсхара":"oyskhara"}
const TABS = ["Карта","Город","Задания","Тапалка","Рейтинг","Настройки","Ещё","Улучшения","Профиль"]
const NAV_TABS = [3, 7, 1, 2, 8]
const NAV_LABELS = ["Тапалка", "Улучшения", "Города", "Задания", "Магазин"]
const NAV_ICONS = ["tap", "upgrades", "cities", "tasks", "gift"]
const REDESIGN_ASSETS = "res://assets/redesign/"
const CONSTRUCTION_ART = preload("res://assets/redesign/ui/construction-cards.webp")
const CONSTRUCTION_CELLS = {0: Vector2i(0,1), 2: Vector2i(1,1), 4: Vector2i(0,0), 5: Vector2i(1,0)}
const ICONS = ["◆","▥","☷","✦","★","⚙","•••"]
const STAGES = ["Руины","Расчистка","Фундамент","Первые дома","Новые улицы","Инфраструктура","Школы","Парки","Больницы","Жилые кварталы","Деловой центр","Транспорт","Промышленность","Культура","Высотки","Умный город","Чистая энергия","Наука","Мегаполис","Город будущего"]
var city = ""
var coins = 0
var super_coins := 0
var earned_coins := 0
var taps = 0
var level_rewarded := 1
var level_progress_start := 0
var awarding_level_rewards := false
var contribution = 0
var power = 1
var reserve_level := 1
var capacity: int:
	get: return Economy.reserve(reserve_level)
var energy = 400.0
var energy_refills := 0
const ConstructionRules = preload("res://construction_rules.gd")
const ConstructionPage = preload("res://ui/construction_page.gd")
const ChestPage = preload("res://ui/chest_page.gd")
var construction_state: Dictionary = ConstructionRules.empty_state()
var managers = 0
var regen = 3
var stage = 1
var claimed: Array = []
var day = ""
var daily_taps = 0
var daily_spent = 0
var daily_contributions = 0
var daily_invites = 0
var daily_boosts = 0
var completed_tasks_total := 0
var music_on = true
var sound_on = true
var daily_notifications_enabled = true
var city_notifications_enabled = true
var effects_volume = 50
var current = 3
var root: VBoxContainer
var body: VBoxContainer
var hud: Label
var super_hud: Label
var income_hud: Label
var settings_overlay: Control
var meter: ProgressBar
var energy_label: Label
var nav: HBoxContainer
var tap_btn: Button
var elapsed = 0.0
var passive = 0.0
var notice_text := ""
var audio: AudioStreamPlayer
const AUDIO_SETTINGS = "user://audio_settings.json"
const GAMEPLAY_SETTINGS = "user://gameplay_settings.json"
var music_foreground = true
var music_check_clock = 0.0
var click_audio: AudioStreamPlayer
var stage_meter: ProgressBar
var stage_label: Label
var boost_until = 0
var achievements: Array = []
var buildings: Dictionary = {}
var last_saved = 0
const theme_index = 0
var building_group = 0
var upgrade_buttons: Dictionary[String, Button] = {}
var development_purchase_buttons: Dictionary[int, Button] = {}
var refill_price_label: Label
var boost_label: Label
var boost_timer_progress: ProgressBar
var critical_level_progress: ProgressBar
var critical_buy_button: Button
var critical_price_caption: Label
var manager_hire_button: Button
var manager_training_button: Button
var scroll_view: ScrollContainer
var scroll_touch_active := false
var scroll_touch_dragging := false
var scroll_touch_start := Vector2.ZERO
var scroll_mouse_active := false
var scroll_mouse_dragging := false
var scroll_mouse_start := Vector2.ZERO
var scroll_drag_blocked_buttons: Array[BaseButton] = []
var shade_layer: ColorRect
var city_art: TextureRect
var minigame_backdrop_active := false
var minigame_backdrop_previous_texture: Texture2D
var minigame_backdrop_previous_tint := Color.WHITE
var minigame_backdrop_previous_shade := Color.WHITE
var energy_backdrop_active := false
var energy_backdrop_previous_color := Color("#071120")
var energy_page_active := false
var nickname = ""
var nickname_change_allowed := true
var nickname_next_change_epoch := 0
var rename_overlay: Control
var rename_name_field: LineEdit
var rename_status_label: Label
var rename_save_button: Button
var vibration = true
var daily_builds = 0
var daily_reward_day = ""
var notice_until = 0
var refresh_clock = 0.0
var manager_level = 1
var passive_upgrade_level := 0
var development_levels: Array[int] = [0, 0, 0, 0]
var development_income_fraction := 0.0
var exit_confirm_until := 0
var rank_page_open := false
var rank_detail_progress: ProgressBar
var rank_detail_percent: Label
var rank_remaining_coins: Label
var upgrades_rank_progress: ProgressBar
var upgrades_rank_title: Label
var upgrades_rank_badge: TextureRect
var upgrade_stats: Array[Label] = []
var upgrade_bold := SystemFont.new()
const UPGRADE_LIMITS = {"income":20,"power":50,"energy":30,"regen":30,"critical":15}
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
var volume = 50
var earned_rank := 0
var restoration_stage := 0
var restoration_work := 0
const RESTORATION_GOALS := [5, 8, 12, 16, 20]
const RESTORATION_STAGE_NAMES := ["Расчистка", "Фундамент", "Каменная кладка", "Кровля", "Последние штрихи"]
var announced_rank := 0
var rank_dialog: Control
var total_spent = 0
var quest_filter = 0
var preview_stage = 0
var critical_level = 0
var critical_hits = 0
var profile_hud: Label
var profile_return_tab = 6
var shop_return_screen := 3
var shop_screen_open := false
var shop_currency_font: FontVariation
var shop_currency_labels: Dictionary = {}
var shop_price_buttons: Array[Button] = []
var shop_last_coins := -1
var shop_last_super_coins := -1
var shop_last_wallet_display := ""
var shop_backdrop_blur: ColorRect
var shop_preview_layer: Control
var shop_preview_status: Label
var shop_preview_item_id := ""
var profile_avatar: TextureRect
var tap_sparks: Control
var profile_detail_hud: Label
var profile_player_level_label: Label
var profile_balance_value: Label
var profile_earned_value: Label
var rank_filter = 0
var nav_shell: PanelContainer
var nav_space: Control
var overlay_close_button: Button
var nav_layout_scale := 1.0
var screen_fade: Tween
var last_click_sound = -1000
var map_marker_layer: Control
var effects_count = 0
var paused_at = 0
var effects_enabled = true
var header_panel: PanelContainer
var shared_hud: Control
var SAVE_FILE = ""
var SAVE_BACKUP = ""
var SAVE_TEMP = ""
var CLOUD_SYNC_FILE = ""
var cloud_revision := 0
var cloud_dirty := false
var cloud_sync_busy := false
var cloud_sync_clock := 0.0
var cloud_sync_warning_shown := false
var cloud_conflict_deferred := false
var cloud_conflict_dialog: CanvasLayer
var home_chat_overlay: CanvasLayer
var game_unlocked = false
var server_manager_income_active := false
var personal_wallet_status := "local"
var personal_wallet_balance: int = 0
var personal_wallet_balance_fresh := false
var personal_wallet_account_id := ""
var personal_wallet_request_generation := 0
var personal_wallet_status_clock := 0.0
var personal_wallet_status_busy := false
var personal_wallet_status_label: Label
var personal_gift_pending_account := ""
var personal_gift_pending_recipient := ""
var personal_gift_pending_amount := -1
var personal_gift_pending_nonce := ""
var personal_gift_busy := false
var personal_material_market_fresh := false
var personal_material_market_busy := false
var personal_material_quantity := 0
var personal_material_offers: Array[Dictionary] = []
var personal_material_market_state: Dictionary = {}
var personal_material_market_generation := 0
var personal_coin_cosmetics_fresh := false
var personal_coin_cosmetics_account_id := ""
var personal_coin_cosmetics_catalog: Dictionary = {}
var personal_coin_cosmetics_owned: Dictionary = {}
var personal_coin_cosmetics_equipped: Dictionary = {"world":"daylight"}
var personal_coin_cosmetic_busy := false
var cosmetics_current_group := ""
var personal_ordinary_manager_account_id := ""
var personal_ordinary_manager_fresh := false
var personal_ordinary_manager_status := "not_loaded"
var personal_ordinary_manager_count := 0
var personal_ordinary_manager_confirmed_taps := 0
var personal_ordinary_manager_next_price := 0
var personal_ordinary_manager_hourly_rate := 0
var personal_ordinary_manager_pending_action := ""
var personal_ordinary_manager_claimable := 0
var personal_ordinary_manager_busy := false
var personal_ordinary_manager_nonces: Dictionary = {}
var personal_upgrade_levels: Dictionary = {"energy": 1, "regen": 1}
var personal_upgrade_levels_fresh := false
var personal_energy_fresh := false
var personal_energy_snapshot_revision := 0
var personal_energy_status_request := 0
var personal_energy_refill_price := -1
var personal_server_boost_fresh := false
var personal_server_boost_cost := -1
var personal_server_tap_achievements_fresh := false
var personal_server_confirmed_taps := 0
var personal_server_tap_achievements_claimed: Array[int] = []
var personal_server_tap_achievement_busy := false
var personal_server_daily_task_fresh := false
var personal_server_daily_login_claimed := false
var personal_server_daily_period := ""
var personal_server_daily_period_ends_at := ""
var personal_server_daily_claim_busy := false
var personal_server_periodic_tasks_fresh := false
var personal_server_daily_confirmed_taps := 0
var personal_server_weekly_confirmed_taps := 0
var personal_server_daily_boost_count := 0
var personal_server_daily_taps_claimed := false
var personal_server_daily_boost_claimed := false
var personal_server_weekly_taps_claimed := false
var personal_server_week_start := ""
var personal_server_week_ends_at := ""
var personal_server_periodic_task_claim_busy := false
var personal_server_coin_hunter_status_fresh := false
var personal_server_coin_hunter_enabled := false
var personal_server_coin_hunter_runs_today := 0
var personal_server_coin_hunter_claimed := false
var personal_server_coin_hunter_reward := 0
var personal_server_coin_hunter_claim_busy := false
var personal_server_tower_guard_status_fresh := false
var personal_server_tower_guard_enabled := false
var personal_server_tower_guard_claimed := false
var personal_server_tower_guard_qualified_today := 0
var personal_server_tower_guard_reward := 0
var personal_server_tower_guard_claim_busy := false
var personal_server_tower_guard_start_busy := false
var personal_server_tower_guard_start_nonce := ""
var personal_server_tower_guard_nonce_account := ""
var personal_server_reward_rank_index := -1
var personal_server_current_rank_index := -1
var personal_server_reward_multiplier := 1
var personal_server_reward_source := ""
var personal_server_reward_amounts: Dictionary = {}
var personal_upgrade_busy := false
var personal_upgrade_nonces: Dictionary = {}
var personal_upgrade_status_label: Label
var personal_income_upgrade_level := 0
var personal_income_upgrade_rate := 0
var personal_income_upgrade_claimable := 0
var personal_income_upgrade_price := 3600
var personal_income_upgrade_fresh := false
var personal_income_upgrade_busy := false
var personal_income_upgrade_status_busy := false
var personal_income_upgrade_clock := 0.0
var personal_income_upgrade_generation := 0
var pending_local_offline_reward := 0
var confirmed_tap_nonce := ""
var confirmed_tap_nonce_account := ""
var confirmed_tap_busy := false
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
var page_back_action = Callable()
var back_swipe_start := Vector2.ZERO
var back_swipe_index := -1
var back_swipe_direction := 0.0
var silent_connect_busy = false
const PALETTES = [Color("#123e31"),Color("#243e63"),Color("#53302e")]
const ACCENTS = [Color("#eac477"),Color("#a8d7ff"),Color("#f4bd9b")]

func _ready():
	get_tree().set_quit_on_go_back(false)
	if ResourceLoader.exists("res://ui/fonts/vozrozhdenie_display.ttf"):
		display_font = load("res://ui/fonts/vozrozhdenie_display.ttf") as Font
	online_client = OnlineClient.new()
	add_child(online_client)
	construction_presence.client = online_client
	add_child(construction_presence)
	var bg = TextureRect.new()
	city_art = bg
	bg.texture = load(REDESIGN_ASSETS+"ui/tapper-background.webp")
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
	var header_style = ornate_style()
	header_style.set_content_margin(SIDE_TOP,7)
	header_style.set_content_margin(SIDE_BOTTOM,7)
	header.add_theme_stylebox_override("panel",header_style)
	root.add_child(header)
	var header_row = HBoxContainer.new()
	header_row.add_theme_constant_override("separation",6)
	header.add_child(header_row)
	var identity = PanelContainer.new()
	identity.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(identity)
	header_separator(header_row)
	var identity_row = HBoxContainer.new()
	identity_row.add_theme_constant_override("separation",10)
	identity.add_child(identity_row)
	var avatar_frame = PanelContainer.new()
	avatar_frame.custom_minimum_size = Vector2(70,70)
	avatar_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	avatar_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var avatar_style = StyleBoxFlat.new()
	avatar_style.bg_color = Color("#041a13")
	avatar_style.border_color = ACCENTS[theme_index]
	avatar_style.set_border_width_all(3)
	avatar_style.set_corner_radius_all(12)
	avatar_style.set_content_margin_all(0)
	avatar_frame.add_theme_stylebox_override("panel",avatar_style)
	identity_row.add_child(avatar_frame)
	profile_avatar = Emblems.view("",70)
	profile_avatar.custom_minimum_size = Vector2(60,60)
	profile_avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	profile_avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar_frame.add_child(profile_avatar)
	var profile_column = VBoxContainer.new()
	profile_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	profile_column.add_theme_constant_override("separation",1)
	identity_row.add_child(profile_column)
	profile_hud = label("",26)
	profile_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	profile_hud.autowrap_mode = TextServer.AUTOWRAP_OFF
	profile_hud.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	profile_hud.clip_text = true
	profile_column.add_child(profile_hud)
	profile_detail_hud = label("",18,GOLD)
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
	wallet.add_theme_stylebox_override("panel",Visual.panel(Color("#08281d"),Color("#a98243"),14,1))
	wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wallet.custom_minimum_size.x = 220
	header_row.add_child(wallet)
	var wallet_rows = VBoxContainer.new()
	wallet_rows.add_theme_constant_override("separation",1)
	wallet.add_child(wallet_rows)
	var coin_row = HBoxContainer.new()
	coin_row.add_theme_constant_override("separation",5)
	wallet_rows.add_child(coin_row)
	coin_row.add_child(resource_icon(REDESIGN_ASSETS+"icons/coin.svg",Vector2(32,32)))
	var coin_caption = label("Монеты",15,Color("#e8dcc0"))
	coin_caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	coin_caption.custom_minimum_size.x = 50
	coin_caption.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	coin_caption.clip_text = true
	coin_row.add_child(coin_caption)
	hud = label("0",20,GOLD)
	hud.autowrap_mode = TextServer.AUTOWRAP_OFF
	apply_display_font(hud)
	hud.custom_minimum_size.x = 78
	hud.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	coin_row.add_child(hud)
	personal_wallet_status_label = label("Локальный баланс сохранения",11,Color("#9daeb9"))
	personal_wallet_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wallet_rows.add_child(personal_wallet_status_label)
	var super_row = HBoxContainer.new()
	super_row.add_theme_constant_override("separation",5)
	wallet_rows.add_child(super_row)
	var super_icon = resource_icon(REDESIGN_ASSETS+"icons/coin.svg",Vector2(29,29))
	super_icon.modulate = Color("#a178f5")
	super_row.add_child(super_icon)
	var super_caption = label("Супермонеты",14,Color("#d0c3f5"))
	super_caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	super_caption.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	super_caption.clip_text = true
	super_row.add_child(super_caption)
	super_hud = label("0",18,Color("#c5a5ff"))
	super_hud.autowrap_mode = TextServer.AUTOWRAP_OFF
	apply_display_font(super_hud)
	super_hud.custom_minimum_size.x = 68
	super_hud.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	super_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	super_row.add_child(super_hud)
	var wallet_separator = ColorRect.new()
	wallet_separator.color = Color("#c89e4a")
	wallet_separator.custom_minimum_size = Vector2(1,64)
	wallet_separator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wallet_separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(wallet_separator)
	var income_panel = PanelContainer.new()
	income_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	income_panel.custom_minimum_size.x = 145
	income_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(income_panel)
	var income_line = HBoxContainer.new()
	income_line.add_theme_constant_override("separation",5)
	income_line.alignment = BoxContainer.ALIGNMENT_CENTER
	income_panel.add_child(income_line)
	income_line.add_child(resource_icon(REDESIGN_ASSETS+"icons/income.svg",Vector2(36,36)))
	income_hud = label("+0 /с",20,GOLD)
	income_hud.custom_minimum_size.x = 78
	income_hud.autowrap_mode = TextServer.AUTOWRAP_OFF
	income_hud.clip_text = true
	apply_display_font(income_hud)
	income_line.add_child(income_hud)
	var income_separator = ColorRect.new()
	income_separator.color = Color("#c89e4a")
	income_separator.custom_minimum_size = Vector2(1,64)
	income_separator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	income_separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(income_separator)
	chat_shortcut = icon_button("","chat",online_page.bind("chat"),52,20)
	chat_shortcut.tooltip_text = "Чат города"
	chat_shortcut.custom_minimum_size = Vector2(44,52)
	chat_shortcut.size_flags_horizontal = Control.SIZE_SHRINK_END
	chat_shortcut.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	header_row.add_child(chat_shortcut)
	var bell = icon_button("","calendar",notifications_page,52,20)
	bell.icon = NavigationArt.icon(12)
	bell.add_theme_constant_override("icon_max_width",40)
	bell.custom_minimum_size = Vector2(44,52)
	if theme_index == 0:
		ChatArt.decorate(bell,"dark")
	bell.size_flags_horizontal = Control.SIZE_SHRINK_END
	bell.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	header_row.add_child(bell)
	header_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	header_panel.custom_minimum_size.y = 80
	header_row.hide()
	build_shared_hud()
	var scroll = ScrollContainer.new()
	scroll_view = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	body = VBoxContainer.new()
	body.resized.connect(update_shop_layout,CONNECT_DEFERRED)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",8)
	scroll.add_child(body)
	nav = HBoxContainer.new()
	nav.add_theme_constant_override("separation", 0)
	nav_space = Control.new()
	nav_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(nav_space)
	nav_shell = PanelContainer.new()
	nav_shell.add_theme_stylebox_override("panel", NavigationArt.panel())
	nav_shell.z_index = 50
	add_child(nav_shell)
	nav_shell.add_child(nav)
	for index in range(NAV_TABS.size()):
		nav.add_child(make_navigation_button(index))
	update_navigation_bounds()
	resized.connect(update_navigation_bounds)
	resized.connect(update_shop_layout)
	click_audio = AudioStreamPlayer.new()
	add_child(click_audio)
	click_audio.stream = make_click()
	click_audio.volume_db = -15
	update_effects_volume()
	audio = AudioStreamPlayer.new()
	add_child(audio)
	if VisualPreview.web():
		music_on = false
		sound_on = false
	else:
		load_audio_settings()
		setup_music()
		sync_music()
	load_gameplay_settings()
	if VisualPreview.active():
		city = "Урус-Мартан"
		nickname = "Игрок"
		avatar_id = "m_22_25_1"
		profile_avatar.texture = null
		coins = 30000000
		earned_coins = coins
		super_coins = 10000
		earned_rank = PlayerRanks.index_for(coins)
		announced_rank = earned_rank
		game_unlocked = true
		show_screen(3)
		if VisualPreview.web():
			add_child(VisualPreview.new())
		return
	var resumed_local_game = false
	var cached_account_id = str(online_client.user_id)
	if set_account_save_paths(cached_account_id):
		load_server_manager_income_activation(cached_account_id)
		load_game()
		var startup_offline_seconds := clampi(int(Time.get_unix_time_from_system())-last_saved,0,OFFLINE_CAP_SECONDS) if last_saved > 0 else 0
		var startup_offline_reward := construction_offline_income(startup_offline_seconds) + offline_development_reward(startup_offline_seconds)
		pending_local_offline_reward = startup_offline_reward
		if not cached_account_id.is_empty():
			await bootstrap_clean_owner_wallet(cached_account_id)
			await refresh_personal_wallet_status(cached_account_id)
		if not city.is_empty() and Characters.valid(avatar_id):
			if personal_wallet_status == "local" and pending_local_offline_reward > 0:
				credit_coins(pending_local_offline_reward)
				pending_local_offline_reward = 0

			var startup_energy_seconds = clampi(int(Time.get_unix_time_from_system())-last_saved,0,OFFLINE_ENERGY_CAP_SECONDS) if last_saved > 0 else 0
			energy = minf(capacity,energy+startup_energy_seconds*energy_regen_per_second())
			game_unlocked = true
			profile_avatar.texture = null
			show_screen(3)
			if startup_offline_reward > 0 and personal_wallet_status == "local":
				notify("Офлайн-доход: +"+format_number(startup_offline_reward))
			if personal_wallet_status != "offline_unknown":
				save_game()
			resumed_local_game = true
	var has_saved_session = not online_client.refresh_token.is_empty() or online_client.has_google_callback()
	if not resumed_local_game:
		if has_saved_session:
			connection_check_screen()
		else:
			login_screen()
	login_timer = Timer.new()
	login_timer.wait_time = 1.0
	login_timer.timeout.connect(check_login_callback)
	add_child(login_timer)
	login_timer.start()
	if resumed_local_game:
		call_deferred("refresh_cached_session")
	elif has_saved_session:
		await restore_login()
		if not game_unlocked:
			var auth_message = login_status.text if is_instance_valid(login_status) else "Не удалось восстановить аккаунт"
			login_screen()
			login_status.text = auth_message

func set_account_save_paths(account_id: String) -> bool:
	if not OnlineClient.valid_account_id(account_id):
		return false
	SAVE_FILE = "user://player_"+account_id+".json"
	SAVE_BACKUP = "user://player_"+account_id+".backup.json"
	SAVE_TEMP = "user://player_"+account_id+".tmp.json"
	CLOUD_SYNC_FILE = "user://player_"+account_id+".sync.json"
	cloud_revision = 0
	cloud_dirty = false
	var sync_file := FileAccess.open(CLOUD_SYNC_FILE,FileAccess.READ)
	if sync_file:
		var sync_data = JSON.parse_string(sync_file.get_as_text())
		sync_file.close()
		if sync_data is Dictionary:
			cloud_revision = saved_int(sync_data.get("revision"),0,0)
	return true

func _exit_tree():
	# These caches outlive controls and hold renderer resources until cleared.
	IconArt.badges.clear()
	IconArt.tile_style = null
	ChatArt.icons.clear()
	ChatArt.styles.clear()
	ChatArt.cached_panorama = null
	Emblems.cache.clear()
	Characters.cache.clear()
	Characters.default_portrait = null
	Characters.portrait_material = null
	NavigationArt.textures.clear()
	TapReference.panel_appearances.clear()

func bootstrap_clean_owner_wallet(account_id: String) -> void:
	if VisualPreview.active() or account_id.is_empty() or account_id != str(online_client.user_id):
		return
	await online_client.call_rpc("game_bootstrap_clean_owner_wallet_v1")

func refresh_cached_session():
	if silent_connect_busy or not game_unlocked or str(online_client.user_id).is_empty():
		return
	silent_connect_busy = true
	var result = await online_client.ensure_session()
	if result.ok:
		await refresh_personal_wallet_status(str(online_client.user_id))
		var had_local_save := not read_save(SAVE_FILE).is_empty()
		await initialize_cloud_save(had_local_save)
		await restore_server_name()
		await refresh_server_city()
		var avatar_result = await online_client.call_rpc("game_my_avatar")
		if avatar_result.ok:
			var saved_avatar = str(avatar_result.get("data",""))
			if Characters.valid(saved_avatar):
				avatar_id = saved_avatar
				profile_avatar.texture = null
				save_game()
	silent_connect_busy = false

func start_background():
	city_art.self_modulate = Color.WHITE
	city_art.texture = START_ART
	shade_layer.color = Color(0.01,0.07,0.05,0.08)

func redesigned_background(city_name: String = "") -> Texture2D:
	if not city_name.is_empty():
		var panorama_path := REDESIGN_ASSETS+"city_panoramas/%s.webp" % city_server_id(city_name)
		if ResourceLoader.exists(panorama_path):
			return load(panorama_path)
	return load(REDESIGN_ASSETS+"ui/tapper-background.webp")

func start_spacer(height: float, expand: bool = false):
	var spacer = Control.new()
	spacer.custom_minimum_size.y = height
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)

func connection_check_screen():
	game_unlocked = false
	clear()
	set_header_visible(false)
	set_navigation_visible(false)
	start_background()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",12)
	start_spacer(0,true)
	body.add_child(texture_view(REDESIGN_ASSETS+"icons/city-silhouette.svg",Vector2(0,132)))
	body.add_child(display_label("ВОЗРОЖДЕНИЕ",38,Color("#ffe1a0")))
	login_status = label("Восстанавливаем аккаунт…",20,Color("#e4ebdf"))
	body.add_child(login_status)
	start_spacer(0,true)

func login_screen():
	game_unlocked = false
	clear()
	set_header_visible(false)
	set_navigation_visible(false)
	start_background()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	start_spacer(18)
	var logo = texture_view(REDESIGN_ASSETS+"icons/city-silhouette.svg",Vector2(0,150))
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
	login_button.icon = IconArt.badge(preload("res://ui/icons/google_signin.svg"))
	login_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	login_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	login_button.expand_icon = true
	login_button.add_theme_constant_override("icon_max_width",32)
	column.add_child(login_button)
	login_status = label("Войдите через Google, чтобы начать игру.",18,Color("#d0dfd5"))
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

func open_online_google_login() -> void:
	if VisualPreview.active() or login_busy or silent_connect_busy:
		notify("Дождитесь проверки подключения.")
		return
	if is_instance_valid(cloud_conflict_dialog):
		return
	if game_unlocked and personal_wallet_status != "offline_unknown" and SAVE_FILE != "" and city != "":
		if not save_game():
			notify("Не удалось сохранить игру. Повторите попытку.")
			return
	login_screen()
	login_status.text = "Нажмите «Вход через Google». Откроется браузер."
	if is_instance_valid(login_timer):
		login_timer.start()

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

func set_login_ui(busy: bool, message: String):
	if is_instance_valid(login_button):
		login_button.disabled = busy
	if is_instance_valid(login_status):
		login_status.text = message

func restore_login():
	if game_unlocked or login_busy:
		return
	login_busy = true
	set_login_ui(true,"Подключаем аккаунт…")
	var result = await online_client.ensure_session(true)
	if not result.ok:
		login_busy = false
		set_login_ui(false,str(result.get("error","Не удалось войти")))
		return
	var account_id = str(online_client.user_id)
	if not set_account_save_paths(account_id):
		login_busy = false
		set_login_ui(false,"Не удалось определить аккаунт")
		return
	load_server_manager_income_activation(account_id)
	await bootstrap_clean_owner_wallet(account_id)
	var local_save_exists := not read_save(SAVE_FILE).is_empty()
	load_game()
	await restore_server_name()
	var avatar_result = await online_client.call_rpc("game_my_avatar")
	if avatar_result.ok:
		var saved_avatar = str(avatar_result.get("data",""))
		avatar_id = saved_avatar if Characters.valid(saved_avatar) else ""
	var manager_income_status: Dictionary = await online_client.call_rpc("game_personal_manager_income_status_v1")
	await apply_personal_wallet_status(manager_income_status, account_id)
	await initialize_cloud_save(local_save_exists)
	var membership_result = await online_client.call_rpc("city_my_progress")
	if not membership_result.ok or not membership_result.data is Array:
		login_busy = false
		set_login_ui(false,"Не удалось проверить город. Повторите подключение.")
		return
	if not membership_result.data.is_empty():
		var saved_city = str(membership_result.data[0].get("city_name",""))
		if saved_city not in CITIES:
			login_busy = false
			set_login_ui(false,"Неизвестный город аккаунта")
			return
		if saved_city != city:
			archive_and_switch_city(saved_city)
	elif not city.is_empty():
		archive_and_switch_city("")
	login_busy = false
	profile_avatar.texture = null
	game_unlocked = true
	login_timer.stop()
	paused_at = 0
	var offline_seconds = clampi(int(Time.get_unix_time_from_system())-last_saved,0,OFFLINE_CAP_SECONDS) if last_saved > 0 else 0
	var offline_reward = construction_offline_income(offline_seconds) + offline_development_reward(offline_seconds)
	if personal_wallet_status == "local":
		credit_coins(offline_reward)
	elif personal_wallet_status == "offline_unknown":
		pending_local_offline_reward = offline_reward
	else:
		pending_local_offline_reward = 0

	var offline_energy_seconds = clampi(int(Time.get_unix_time_from_system())-last_saved,0,OFFLINE_ENERGY_CAP_SECONDS) if last_saved > 0 else 0
	energy = minf(capacity,energy+offline_energy_seconds*energy_regen_per_second())
	header_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	load_audio_settings()
	update_music_volume()
	sync_music()
	if city == "" or not Characters.valid(avatar_id):
		onboard()
	else:
		set_navigation_visible(true)
		show_screen(3)
		refresh_server_city()
		if offline_reward > 0 and personal_wallet_status == "local":
			notify("Офлайн-доход: +%d монет" % offline_reward)
	if personal_wallet_status != "offline_unknown":
		save_game()

func restore_server_name():
	var result = await online_client.call_rpc("game_my_nickname")
	if not result.ok:
		return
	if result.data is Array and not result.data.is_empty():
		var entry: Dictionary = result.data[0]
		nickname = str(entry.get("nickname",nickname))
		old_nickname = str(entry.get("old_nickname","")) if entry.get("old_nickname") != null else ""
		nickname_change_allowed = bool(entry.get("can_change",true))
		nickname_next_change_epoch = server_timestamp_epoch(entry.get("next_change_at"))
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

func build_shared_hud():
	shared_hud = TapReference.new()
	shared_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shared_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shared_hud.z_index = 60
	add_child(shared_hud)
	shared_hud.set("game", self)
	shared_hud.theme = preload("res://ui/visual_refresh/theme.tres")
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.size = Vector2(853, 1188)
	shared_hud.add_child(layer)
	shared_hud.set("header_layer", layer)
	shared_hud.set("placing_header", true)
	shared_hud.call("setup_tapper_header")
	shared_hud.set("placing_header", false)
	var profile_layer := Control.new()
	profile_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	profile_layer.size = Vector2(853, 1188)
	shared_hud.add_child(profile_layer)
	shared_hud.set("profile_header_layer", profile_layer)
	shared_hud.set("header_layer", profile_layer)
	shared_hud.set("placing_header", true)
	shared_hud.call("setup_profile_header")
	shared_hud.set("placing_header", false)
	shared_hud.set("header_layer", layer)
	profile_layer.hide()
	if header_panel.get_child_count() > 0:
		header_panel.get_child(0).hide()
	header_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	resized.connect(update_shared_hud_bounds)
	update_shared_hud_bounds()
	update_shared_hud_values()

func update_shared_hud_bounds():
	if not is_instance_valid(shared_hud):
		return
	var layer: Control = shared_hud.get("header_layer")
	if not is_instance_valid(layer):
		return
	var viewport_size := shared_hud.size
	var content_scale := minf(viewport_size.x / 853.0, viewport_size.y / 1672.0)
	var header_height := 0.0 if shop_screen_open else (83.0 if current == 8 else (310.0 if current == 7 and not rank_page_open else 410.0))
	header_panel.custom_minimum_size.y = ceilf(header_height * content_scale)
	layer.scale = Vector2.ONE * content_scale
	var top_edge := root.offset_top
	layer.position = Vector2((viewport_size.x - 853.0 * content_scale) * 0.5, top_edge - 20.0 * content_scale)
	var profile_layer: Control = shared_hud.get("profile_header_layer")
	if is_instance_valid(profile_layer):
		profile_layer.scale = Vector2.ONE * content_scale
		profile_layer.position = layer.position

func update_shared_hud_values():
	if not is_instance_valid(shared_hud):
		return
	var fields: Dictionary = shared_hud.get("fields")
	if not fields.has("player"):
		return
	shared_hud.call("set_profile_mode", current == 8 and not shop_screen_open)
	shared_hud.call("fitted_field", "player", nickname if not nickname.is_empty() and not VisualPreview.active() else "Игрок")
	shared_hud.call("fitted_field", "city", city)
	shared_hud.call("update_header_portrait")
	shared_hud.call("fitted_field", "energy", "%s / %s" % [format_number(int(energy)),format_number(capacity)])
	shared_hud.call("fitted_field", "income", display_hourly_income())
	var rank := personal_wallet_current_rank()
	fields.top_rank.add_theme_color_override("font_color",PlayerRanks.COLORS[rank])
	fields.rank.add_theme_color_override("font_color",PlayerRanks.COLORS[rank])
	shared_hud.call("fitted_field", "top_rank", PlayerRanks.NAMES[rank])
	shared_hud.call("fitted_field", "rank", PlayerRanks.NAMES[rank]+" ›")
	shared_hud.call("fitted_field", "notice", current_notice())
	var rank_icon: TextureRect = shared_hud.get("rank_icon")
	var top_rank_icon: TextureRect = shared_hud.get("top_rank_icon")
	if is_instance_valid(rank_icon):
		rank_icon.texture = PlayerRanks.texture(rank)
	if is_instance_valid(top_rank_icon):
		top_rank_icon.texture = PlayerRanks.texture(rank)
	var rank_meter: ProgressBar = shared_hud.get("rank_meter")
	if is_instance_valid(rank_meter):
		var progress := rank_progress_values(rank)
		rank_meter.max_value = progress[1]
		rank_meter.value = progress[0]
	shared_hud.call("set_coin_wallet_mode", uses_coin_wallet(), current == 7 and not rank_page_open)

func set_header_visible(value: bool):
	if is_instance_valid(header_panel):
		header_panel.visible = value
	if is_instance_valid(shared_hud):
		shared_hud.visible = value
func header_separator(parent: HBoxContainer):
	var separator = ColorRect.new()
	separator.color = Color("#c89e4a")
	separator.custom_minimum_size = Vector2(1,64)
	separator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(separator)

func texture_view(path: String, minimum: Vector2) -> TextureRect:
	var image = TextureRect.new()
	image.texture = load(path)
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = minimum
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image

func resource_icon(path: String, minimum: Vector2) -> TextureRect:
	var image := texture_view(path,minimum)
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return image

func icon_view(path: String, minimum: Vector2) -> TextureRect:
	var rect := texture_view(path,minimum)
	rect.texture = IconArt.badge(rect.texture)
	return rect

func ornate_style() -> StyleBoxTexture:
	var frame = StyleBoxTexture.new()
	frame.texture = load("res://ui/frame_0.svg")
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
	b.add_theme_constant_override("outline_size",2)
	b.add_theme_color_override("font_outline_color",Color("#071b15"))
	for state in ["normal","hover","pressed","disabled","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.add_theme_color_override("font_disabled_color",Color("#8b9b93"))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	# A screen change can remove the pressed button from the tree.
	if t.to_lower().contains("назад"):
		page_back_action = action
	wire_button_feedback(b)
	b.pressed.connect(action, CONNECT_DEFERRED)
	return b

func wire_button_feedback(b: Button):
	b.button_down.connect(button_press_feedback.bind(b))
	b.button_up.connect(button_release_feedback.bind(b))

func button_press_feedback(b: Button):
	if not is_instance_valid(b) or b.disabled:
		return
	b.pivot_offset = b.size * 0.5
	var navigation_visual := b.get_node_or_null("NavVisual") as Control
	if is_instance_valid(navigation_visual):
		var pressed_scale := Vector2(0.94, 0.94)
		scale_navigation_visual(navigation_visual,pressed_scale,0.055,Tween.TRANS_QUAD)
	elif b != tap_btn:
		var tween = create_tween()
		tween.tween_property(b,"scale",Vector2(0.965,0.965),0.055).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# The tap medallion has its own circular pulse in TapSparks.
	if b != tap_btn and not is_instance_valid(navigation_visual) and b.get_theme_stylebox("pressed") is StyleBoxEmpty:
		var flash = b.get_node_or_null("FeedbackOverlay") as Panel
		if not is_instance_valid(flash):
			flash = Panel.new()
			flash.name = "FeedbackOverlay"
			flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var flash_style = StyleBoxFlat.new()
			flash_style.bg_color = Color(1.0,0.73,0.27,0.15)
			flash_style.border_color = Color(1.0,0.82,0.43,0.9)
			flash_style.set_border_width_all(2)
			flash_style.set_corner_radius_all(12)
			flash.add_theme_stylebox_override("panel",flash_style)
			b.add_child(flash)
			flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		flash.modulate.a = 1.0
		flash.show()
		var flash_tween = create_tween()
		flash_tween.tween_property(flash,"modulate:a",0.0,0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		flash_tween.tween_callback(flash.hide)
	var now_ms = Time.get_ticks_msec()
	if sound_on and is_instance_valid(click_audio) and click_audio.stream != null and now_ms-last_click_sound >= 55:
		last_click_sound = now_ms
		click_audio.play()

func button_release_feedback(b: Button):
	if not is_instance_valid(b):
		return
	b.pivot_offset = b.size * 0.5
	var navigation_visual := b.get_node_or_null("NavVisual") as Control
	if is_instance_valid(navigation_visual):
		scale_navigation_visual(navigation_visual,Vector2.ONE,0.095,Tween.TRANS_QUAD)
		return
	var tween = create_tween()
	tween.tween_property(b,"scale",Vector2.ONE,0.095).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func icon_button(t: String, icon_name: String, action: Callable, h: int = 88, sz: int = 18) -> Button:
	var b = button(t,action,h,sz)
	var redesign_names = {"city":"cities","person":"profile","chat":"text-chat","gear":"settings","trophy":"coin-growth","pin":"cities","shield":"build","crown":"city-silhouette","more":"settings"}
	var redesign_path = REDESIGN_ASSETS+"icons/%s.svg" % redesign_names.get(icon_name,icon_name)
	b.icon = load(redesign_path) if ResourceLoader.exists(redesign_path) else load(REDESIGN_ASSETS+"icons/build.svg")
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
	close_settings()
	close_rename_dialog()
	close_shop_item_preview()
	if minigame_backdrop_active:
		if is_instance_valid(city_art):
			city_art.texture = minigame_backdrop_previous_texture
			city_art.self_modulate = minigame_backdrop_previous_tint
		if is_instance_valid(shade_layer):
			shade_layer.material = null
			shade_layer.color = minigame_backdrop_previous_shade
		minigame_backdrop_active = false
	shop_currency_labels.clear()
	shop_price_buttons.clear()
	shop_last_coins = -1
	shop_last_super_coins = -1
	energy_page_active = false
	root.offset_top = 30
	upgrade_stats.clear()
	rank_page_open = false
	rank_detail_progress = null
	rank_detail_percent = null
	rank_remaining_coins = null
	page_back_action = Callable()
	active_tap_touches.clear()
	clear_overlay_close_button()
	if is_instance_valid(shade_layer) and energy_backdrop_active:
		shade_layer.material = null
		shade_layer.color = energy_backdrop_previous_color
		energy_backdrop_active = false
	root.show()
	set_header_visible(true)
	if is_instance_valid(tap_reference):
		remove_child(tap_reference)
		tap_reference.queue_free()
		tap_reference = null
	server_progress_label = null
	dedicated_chat_page = false
	tap_sparks = null
	profile_balance_value = null
	profile_earned_value = null
	body.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	meter = null
	stage_meter = null
	stage_label = null
	upgrade_buttons.clear()
	development_purchase_buttons.clear()
	refill_price_label = null
	boost_label = null
	boost_timer_progress = null
	critical_level_progress = null
	critical_buy_button = null
	critical_price_caption = null
	manager_hire_button = null
	manager_training_button = null
	if is_instance_valid(scroll_view):
		scroll_view.scroll_vertical = 0
	energy_label = null
	tap_btn = null
	energy_refill_button = null
	boost_buy_button = null

func clear_overlay_close_button():
	if is_instance_valid(overlay_close_button):
		overlay_close_button.queue_free()
	overlay_close_button = null

func show_overlay_close_button(action: Callable):
	clear_overlay_close_button()
	overlay_close_button = button("×",action,58,32)
	overlay_close_button.custom_minimum_size = Vector2(58,58)
	overlay_close_button.size = Vector2(58,58)
	overlay_close_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	overlay_close_button.position = Vector2(16,16)
	overlay_close_button.z_index = 80
	overlay_close_button.add_theme_color_override("font_color",Color("#f6fbff"))
	var close_style := StyleBoxFlat.new()
	close_style.bg_color = Color("#123a25e8")
	close_style.border_color = Color("#e9c85d")
	close_style.set_border_width_all(2)
	close_style.set_corner_radius_all(16)
	close_style.shadow_color = Color("#e8ae3d88")
	close_style.shadow_size = 5
	for state in ["normal","hover","pressed","focus"]:
		overlay_close_button.add_theme_stylebox_override(state,close_style)
	add_child(overlay_close_button)

func onboard():
	wizard_active = true
	wizard_step = 0
	wizard_name = nickname if nickname != "Предпросмотр" else ""
	wizard_avatar = avatar_id if Characters.valid(avatar_id) else ""
	wizard_city = ""
	wizard_choices = []
	wizard_city_index = 0
	render_wizard()

func render_wizard():
	clear()
	start_background()
	city_art.texture = redesigned_background(wizard_city if not wizard_city.is_empty() else city)
	shade_layer.color = Color(0.01,0.07,0.05,0.78)
	set_header_visible(false)
	set_navigation_visible(false)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",12)
	var logo_path = "res://ui/launcher_approved.png" if ResourceLoader.exists("res://ui/launcher_approved.png") else REDESIGN_ASSETS+"icons/city-silhouette.svg"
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
	wizard_previous = null
	wizard_next = button("Начать игру" if wizard_step == 3 else "Продолжить ›",wizard_continue,76,23)
	ChatArt.decorate(wizard_next,"gold")
	buttons.add_child(wizard_next)
	show_overlay_close_button(handle_back_action)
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
			profile_avatar.texture = null
			save_game()
			set_header_visible(true)
			set_navigation_visible(true)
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
	tile.theme = preload("res://ui/visual_refresh/theme.tres")
	tile.add_theme_stylebox_override("panel",profile_card_style(true))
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
	profile_avatar.texture = null
	save_game()
	if is_instance_valid(origin) and origin.is_inside_tree() and not origin.is_queued_for_deletion():
		profile_page()
	notify("Аватар сохранён")

func set_navigation_visible(value: bool):
	nav_shell.visible = value
	if is_instance_valid(nav_space):
		nav_space.visible = value

func city_server_id(n: String) -> String:
	return str(CITY_IDS.get(n,""))

func show_screen(i: int):
	if wizard_active or transfer_busy or not game_unlocked or city.is_empty() or i < 0 or i >= TABS.size():
		return
	if i == 5:
		settings_page()
		return
	remove_shop_backdrop_blur()
	if i == 3 and i == current and is_instance_valid(tap_reference) and is_instance_valid(tap_btn) and tap_btn.is_inside_tree():
		return
	body.add_theme_constant_override("separation",5 if i == 5 else 8)
	if is_instance_valid(scroll_view):
		scroll_view.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	header_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	shop_screen_open = false
	current = i
	clear()
	update_shared_hud_bounds()
	set_header_visible(true)
	update_navigation_bounds()
	if i == 1:
		preview_stage = stage
	var world_id: String = cosmetic_equipped_id("world")
	var world_item: Dictionary = Cosmetics.ITEMS.get(world_id,{})
	city_art.texture = Cosmetics.background_texture(world_id)
	city_art.visible = true
	city_art.self_modulate = world_item.get("tint",Color.WHITE)
	var shade_color: Color = PALETTES[theme_index]*0.25
	shade_layer.color = Color("#071120a8") if i == 8 else (Color("#091322bf") if i in [2,7] else Color(shade_color.r,shade_color.g,shade_color.b,0.16 if i == 3 else (0.10 if i == 5 else 0.58)))
	if is_instance_valid(screen_fade):
		screen_fade.kill()
	body.modulate.a = 1.0
	if effects_enabled and i != 1:
		body.modulate.a = 0.70
		screen_fade = create_tween()
		screen_fade.tween_property(body,"modulate:a",1.0,0.18)
	if i not in [1,2,3,7,8]:
		if i == 5:
			var title_gap := Control.new()
			title_gap.custom_minimum_size.y = 6
			title_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			body.add_child(title_gap)
		var heading = PanelContainer.new()
		var title_style = NavigationArt.panel() if i == 2 else ornate_style()
		if i == 5:
			title_style.set_content_margin(SIDE_TOP,8)
			title_style.set_content_margin(SIDE_BOTTOM,8)
		heading.add_theme_stylebox_override("panel",title_style)
		heading.add_child(label(TABS[i],32,Color("#fff6dc")) if i == 2 else display_label(TABS[i],36 if i == 5 else 30,GOLD))
		if i == 5:
			heading.custom_minimum_size.x = 360
			heading.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(heading)
	match i:
		0: map_page()
		1: open_construction_page() # City construction
		2: quests_page()
		3: tap_page()
		4: ranking_page()
		5: settings_page()
		6: more_page()
		7: upgrades_page()
		8: open_profile(3)
	refresh()

func update_navigation_bounds():
	var viewport_size := get_viewport_rect().size
	nav_layout_scale = viewport_size.x / 853.0
	var bar_size := Vector2(841.0,120.0) * nav_layout_scale
	var bar_top := viewport_size.y - 18.0 - bar_size.y
	nav_shell.add_theme_stylebox_override("panel",NavigationArt.bottom_bar())
	nav_shell.position = Vector2((viewport_size.x - bar_size.x) * 0.5, bar_top)
	nav_shell.size = bar_size
	# Reserve only the navigation bar's actual height; the previous extra inset
	# left an invisible dead strip that clipped shop cards above the bar.
	nav_space.custom_minimum_size.y = bar_size.y
	for index in range(nav.get_child_count()):
		var selected: bool = (NAV_TABS[index] == current and (index != NAV_TABS.size()-1 or shop_screen_open)) or (NAV_TABS[index] == 1 and current in [0,4]) or (index == NAV_TABS.size()-1 and current in [5,6])
		set_navigation_selected(nav.get_child(index) as Button, selected)

func make_navigation_button(index: int) -> Button:
	var navigation_action: Callable = open_bottom_shop if index == NAV_TABS.size() - 1 else show_screen.bind(NAV_TABS[index])
	var tab := button("", navigation_action, 0, 9)
	tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.tooltip_text = NAV_LABELS[index]
	tab.add_theme_stylebox_override("focus", NavigationArt.selection(true))
	var visual := Control.new()
	visual.name = "NavVisual"
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.add_child(visual)
	visual.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var lens := Panel.new()
	lens.name = "SelectionLens"
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.add_theme_stylebox_override("panel", NavigationArt.selection(true))
	visual.add_child(lens)
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var icon := TextureRect.new()
	icon.name = "TabIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = load(REDESIGN_ASSETS+"icons/%s.svg" % NAV_ICONS[index])
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	visual.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var caption := label(NAV_LABELS[index], 19)
	caption.name = "Caption"
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	visual.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_reward_dot(visual,false,14.0,8.0,5.0)
	return tab

func add_reward_dot(parent: Control, shown: bool, dot_size: float = 14.0, inset_right: float = 7.0, inset_top: float = 5.0) -> Panel:
	var dot := Panel.new()
	dot.name = "RewardDot"
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_style := StyleBoxFlat.new()
	dot_style.bg_color = Color("#f04452")
	dot_style.border_color = Color("#ffe7df")
	dot_style.set_border_width_all(1)
	dot_style.set_corner_radius_all(roundi(dot_size * 0.5))
	dot.add_theme_stylebox_override("panel",dot_style)
	parent.add_child(dot)
	dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dot.offset_left = -(inset_right + dot_size)
	dot.offset_right = -inset_right
	dot.offset_top = inset_top
	dot.offset_bottom = inset_top + dot_size
	dot.visible = shown
	return dot

func task_category_has_reward(category: int) -> bool:
	match category:
		0:
			if server_manager_income_active:
				return (personal_server_daily_task_fresh and not personal_server_daily_login_claimed) \
					or (personal_server_periodic_tasks_fresh and ((personal_server_daily_confirmed_taps >= FEATURED_TASK_GOAL and not personal_server_daily_taps_claimed) \
					or (personal_server_daily_boost_count >= 1 and not personal_server_daily_boost_claimed)))
			return daily_reward_day != day \
				or (daily_taps >= FEATURED_TASK_GOAL and FEATURED_TASK_ID not in claimed) \
				or (daily_contributions >= 1 and 9 not in claimed) \
				or (daily_invites >= 1 and 10 not in claimed) \
				or (daily_boosts >= 1 and 11 not in claimed)
		1:
			if server_manager_income_active:
				return personal_server_periodic_tasks_fresh and personal_server_weekly_confirmed_taps >= 15000 and not personal_server_weekly_taps_claimed
			return weekly_taps >= 15000 and not weekly_claimed
		2:
			if server_manager_income_active:
				if not personal_server_tap_achievements_fresh:
					return false
				for goal in [100,1000,10000,50000,100000]:
					if personal_server_confirmed_taps >= goal and goal not in personal_server_tap_achievements_claimed:
						return true
				return false
			for goal in [100,1000,10000,50000,100000]:
				if taps >= goal and goal not in achievements:
					return true
	return false

func has_claimable_city_reward() -> bool:
	for milestone in [5,10,15,20]:
		if stage >= milestone and milestone not in milestones:
			return true
	return false

func update_reward_indicators():
	if not is_instance_valid(nav):
		return
	for index in range(nav.get_child_count()):
		var tab := nav.get_child(index) as Button
		var visual := tab.get_node_or_null("NavVisual") as Control
		if visual == null:
			continue
		var dot := visual.get_node_or_null("RewardDot") as Panel
		if dot == null:
			continue
		if index == 2:
			dot.visible = has_claimable_city_reward()
		elif index == 3:
			dot.visible = task_category_has_reward(0) or task_category_has_reward(1) or task_category_has_reward(2)
		else:
			dot.visible = false

func set_navigation_selected(tab: Button, selected: bool):
	var visual := tab.get_node("NavVisual") as Control
	var lens := visual.get_node("SelectionLens") as Panel
	lens.visible = selected
	visual.z_index = 1 if selected else 0
	var half_size := Vector2(79, 58) * nav_layout_scale
	visual.offset_left = -half_size.x
	visual.offset_right = half_size.x
	visual.offset_top = -half_size.y
	visual.offset_bottom = half_size.y
	visual.pivot_offset = half_size
	var tint := Color("#ffcf64") if selected else Color("#dedede")
	var icon := visual.get_node("TabIcon") as TextureRect
	icon.offset_left = -24.0 * nav_layout_scale
	icon.offset_right = 24.0 * nav_layout_scale
	icon.offset_top = -40.0 * nav_layout_scale
	icon.offset_bottom = 8.0 * nav_layout_scale
	icon.modulate = tint
	var caption := visual.get_node("Caption") as Label
	caption.offset_bottom = -25.0 * nav_layout_scale
	caption.add_theme_font_size_override("font_size", roundi(25.0 * nav_layout_scale))
	caption.add_theme_color_override("font_color", tint)

func scale_navigation_visual(visual: Control, target: Vector2, duration: float, transition: Tween.TransitionType):
	if visual.has_meta("nav_scale_tween"):
		var previous := visual.get_meta("nav_scale_tween") as Tween
		if is_instance_valid(previous):
			previous.kill()
		visual.remove_meta("nav_scale_tween")
	if duration <= 0.0 or not effects_enabled:
		visual.scale = target
		return
	var tween := visual.create_tween()
	visual.set_meta("nav_scale_tween",tween)
	tween.tween_property(visual,"scale",target,duration).set_trans(transition).set_ease(Tween.EASE_OUT)

func uploaded_button_style(kind: String) -> StyleBoxTexture:
	var box = StyleBoxTexture.new()
	box.texture = load("res://assets/ui/button_%s_reference.png" % kind)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		box.set_texture_margin(side,12)
		box.set_content_margin(side,8)
	return box

func reference_frame(asset: String) -> StyleBoxTexture:
	if theme_index != 0:
		return ornate_style()
	var frame = StyleBoxTexture.new()
	frame.texture = load("res://assets/ui/%s.png" % asset)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		var horizontal = side in [SIDE_LEFT,SIDE_RIGHT]
		frame.set_texture_margin(side,33 if horizontal else 23)
		frame.set_content_margin(side,30 if horizontal else 12)
	return frame

func game_button(title: String, icon_name: String, action: Callable, height: int, font_size: int, featured: bool = false) -> Button:
	var b = icon_button(title,icon_name,action,height,font_size)
	b.clip_text = true
	b.custom_minimum_size.x = 0
	return b

func tap_page():
	root.hide()
	tap_reference = TapReference.new()
	add_child(tap_reference)
	tap_reference.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap_reference.configure(self)
	set_header_visible(false)

func exit_game():
	save_game()
	get_tree().quit()

func uses_coin_wallet() -> bool:
	return current == 7 or rank_page_open or energy_page_active

func handle_close_button():
	if current != 3 or not is_instance_valid(tap_reference):
		exit_confirm_until = 0
		handle_back_action()
		return
	var now := Time.get_ticks_msec()
	if now > exit_confirm_until:
		exit_confirm_until = now + 1800
		notify("Нажмите «Х» ещё раз, чтобы выйти")
		return
	exit_confirm_until = 0
	exit_game()

func copy_game_invite():
	DisplayServer.clipboard_set("Возрождение ЧР — https://james95vu-ui.github.io/Ai/")
	check_day()
	daily_invites = maxi(daily_invites,1)
	save_game()
	notify("Ссылка на игру скопирована")

func launch_coin_hunter():
	open_native_coin_hunter()

func open_native_coin_hunter():
	if is_instance_valid(coin_hunter_overlay):
		return
	var game := CoinHunterGame.new() as Control
	coin_hunter_overlay = game
	game.call("configure",self)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.z_index = 100
	game.connect("close_requested",close_native_coin_hunter)
	get_tree().root.add_child(game)
	root.hide()
	set_navigation_visible(false)

func close_native_coin_hunter():
	if is_instance_valid(coin_hunter_overlay):
		coin_hunter_overlay.queue_free()
	coin_hunter_overlay = null
	root.show()
	set_navigation_visible(true)
	open_mini_games_page()

func new_personal_request_uuid() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 15) | 64
	bytes[8] = (bytes[8] & 63) | 128
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0,8),hex.substr(8,4),hex.substr(12,4),hex.substr(16,4),hex.substr(20)]

func start_personal_tower_guard_task() -> void:
	var account_id := str(online_client.user_id)
	if personal_server_tower_guard_start_busy or not personal_server_tower_guard_status_fresh or not personal_server_tower_guard_enabled or personal_server_tower_guard_claimed or personal_wallet_status != "server" or not personal_wallet_balance_fresh or account_id.is_empty() or account_id != personal_wallet_account_id:
		return
	if personal_server_tower_guard_nonce_account != account_id:
		personal_server_tower_guard_nonce_account = account_id
		personal_server_tower_guard_start_nonce = ""
	if personal_server_tower_guard_start_nonce.is_empty():
		personal_server_tower_guard_start_nonce = new_personal_request_uuid()
	var nonce := personal_server_tower_guard_start_nonce
	personal_server_tower_guard_start_busy = true
	var request_started := Time.get_ticks_msec()
	var response: Dictionary = await online_client.call_rpc("game_personal_tower_guard_wave_start_v2",{"p_request":nonce})
	var rtt_ms := maxi(0,Time.get_ticks_msec()-request_started)
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		personal_server_tower_guard_start_busy = false
		if account_id != str(online_client.user_id):
			personal_server_tower_guard_start_nonce = ""
			personal_server_tower_guard_nonce_account = str(online_client.user_id)
		return
	personal_server_tower_guard_start_busy = false
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		personal_server_tower_guard_status_fresh = false
		notify("Не удалось связаться с сервером Tower Guard. Повтори запуск: будет использован тот же запрос; локальной награды нет.")
		await refresh_personal_tower_guard_task_status(account_id)
		show_screen(2)
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled",false)) or str(data.get("status","")) != "active" or not data.get("wave") is Array or data.wave.size() != 4 or str(data.get("challenge_id","")).is_empty():
		personal_server_tower_guard_start_nonce = ""
		personal_server_tower_guard_status_fresh = false
		notify("Сервер не выдал активную волну Tower Guard. Награда не начислена.")
		await refresh_personal_tower_guard_task_status(account_id)
		show_screen(2)
		return
	personal_server_tower_guard_start_nonce = ""
	var game := TowerGuardGame.new() as Control
	tower_guard_overlay = game
	game.call("configure",self)
	game.call("configure_server_task",self,data,account_id,rtt_ms)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.z_index = 100
	game.connect("close_requested",close_tower_guard)
	get_tree().root.add_child(game)
	root.hide()
	set_navigation_visible(false)

func complete_personal_tower_guard_task(data: Dictionary, account_id: String) -> void:
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	if not bool(data.get("enabled",false)) or not bool(data.get("finished",false)):
		personal_server_tower_guard_status_fresh = false
		return
	if data.has("balance"):
		personal_wallet_balance = int(data.balance)
		personal_wallet_balance_fresh = true
		personal_wallet_request_generation += 1
		update_personal_wallet_hud()
	if bool(data.get("claimed",false)):
		personal_server_tower_guard_claimed = true
		personal_server_tower_guard_status_fresh = true
		personal_server_tower_guard_reward = int(data.get("reward_coins",personal_server_tower_guard_reward))
		if bool(data.get("replayed",false)):
			notify("Результат волны и серверная выплата уже подтверждены.")
		else:
			notify("Волна пройдена: +%s монет" % format_number(int(data.get("reward_coins",0))))
	else:
		personal_server_tower_guard_status_fresh = false
		if bool(data.get("already_claimed",false)):
			notify("Награда за сегодняшнюю волну уже получена.")
		else:
			notify("Волна не пройдена. Сервер не начислил награду.")
	await refresh_personal_tower_guard_task_status(account_id)
	show_screen(2)

func launch_tower_guard():
	if is_instance_valid(tower_guard_overlay):
		return
	var game := TowerGuardGame.new() as Control
	tower_guard_overlay = game
	game.call("configure",self)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.z_index = 100
	game.connect("close_requested",close_tower_guard)
	get_tree().root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.hide()
	set_navigation_visible(false)

func close_tower_guard():
	if is_instance_valid(tower_guard_overlay):
		tower_guard_overlay.queue_free()
	tower_guard_overlay = null
	root.show()
	set_navigation_visible(true)
	open_mini_games_page()

func open_mini_games_page():
	clear()
	set_header_visible(true)
	if is_instance_valid(city_art) and is_instance_valid(shade_layer):
		minigame_backdrop_previous_texture = city_art.texture
		minigame_backdrop_previous_tint = city_art.self_modulate
		minigame_backdrop_previous_shade = shade_layer.color
		city_art.texture = load(REDESIGN_ASSETS+"minigames/tower-guard-night.png") as Texture2D
		city_art.self_modulate = Color.WHITE
		city_art.visible = true
		shade_layer.material = null
		shade_layer.color = Color(0.015,0.04,0.075,0.43)
		minigame_backdrop_active = true
	body.add_theme_constant_override("separation",11)
	var masthead := PanelContainer.new()
	masthead.add_theme_stylebox_override("panel",minigame_frame(Color("#b99552"),Color("#101a29")))
	body.add_child(masthead)
	var masthead_stage := Control.new()
	masthead_stage.custom_minimum_size.y = 82
	masthead_stage.clip_contents = true
	masthead.add_child(masthead_stage)
	var masthead_art := TextureRect.new()
	var masthead_source := load(REDESIGN_ASSETS+"minigames/tower-guard-night.png") as Texture2D
	var masthead_crop := AtlasTexture.new()
	masthead_crop.atlas = masthead_source
	masthead_crop.region = Rect2(0,80,masthead_source.get_width(),520)
	masthead_art.texture = masthead_crop
	masthead_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	masthead_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	masthead_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	masthead_stage.add_child(masthead_art)
	var masthead_shade := ColorRect.new()
	masthead_shade.color = Color(0.015,0.035,0.07,0.48)
	masthead_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	masthead_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	masthead_stage.add_child(masthead_shade)
	var title := upgrade_heading("МИНИ-ИГРЫ",32)
	title.name = "MiniGamesPageTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color",Color("#f4d18a"))
	title.anchor_left = 0.0
	title.anchor_right = 1.0
	title.offset_left = 0.0
	title.offset_top = 7.0
	title.offset_right = 0.0
	title.offset_bottom = 44.0
	masthead_stage.add_child(title)
	var title_rule := ColorRect.new()
	title_rule.color = Color("#d0a955")
	title_rule.anchor_left = 0.5
	title_rule.anchor_right = 0.5
	title_rule.offset_left = -38.0
	title_rule.offset_top = 47.0
	title_rule.offset_right = 38.0
	title_rule.offset_bottom = 48.0
	title_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	masthead_stage.add_child(title_rule)
	var subtitle := label("ДВА ИСПЫТАНИЯ · ОДНА ЛЕТОПИСЬ РЕКОРДОВ",12,Color("#8fd8d0"))
	subtitle.anchor_left = 0.0
	subtitle.anchor_right = 1.0
	subtitle.offset_left = 0.0
	subtitle.offset_top = 51.0
	subtitle.offset_right = 0.0
	subtitle.offset_bottom = 72.0
	masthead_stage.add_child(subtitle)
	var ranking_card := PanelContainer.new()
	ranking_card.add_theme_stylebox_override("panel",minigame_frame(Color("#d6b66e"),Color("#101c2e")))
	body.add_child(ranking_card)
	var ranking_content := VBoxContainer.new()
	ranking_content.add_theme_constant_override("separation",7)
	ranking_card.add_child(ranking_content)
	var ranking_heading := HBoxContainer.new()
	ranking_heading.alignment = BoxContainer.ALIGNMENT_CENTER
	ranking_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ranking_heading.add_theme_constant_override("separation",8)
	var ranking_icon := texture_view(REDESIGN_ASSETS+"icons/coin-growth.svg",Vector2(27,27))
	ranking_icon.modulate = Color("#f4c968")
	ranking_heading.add_child(ranking_icon)
	var ranking_title := upgrade_heading("ЗАЛ СЛАВЫ",20)
	ranking_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	ranking_title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ranking_title.add_theme_color_override("font_color",Color("#f4d18a"))
	ranking_heading.add_child(ranking_title)
	ranking_content.add_child(ranking_heading)
	var ranking_caption := label("СУММА РЕКОРДОВ В ОБЕИХ ИГРАХ",10,Color("#9fc9d0"))
	ranking_content.add_child(ranking_caption)
	var ranking_rows := VBoxContainer.new()
	ranking_rows.add_theme_constant_override("separation",5)
	ranking_content.add_child(ranking_rows)
	var ranking_status := label("Загружаем рейтинг…",14,Color("#b9d6dc"))
	ranking_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ranking_content.add_child(ranking_status)
	_load_minigame_total_ranking(ranking_rows,ranking_status)
	_add_minigame_card(
		"Охотник за монетами", "Собирай монеты и уворачивайся от преград.",
		REDESIGN_ASSETS+"minigames/coin-hunter-caucasus.png", REDESIGN_ASSETS+"icons/coin.svg",
		Color("#e9b955"), "ИГРАТЬ", launch_coin_hunter, "АРКАДА · 01"
	)
	_add_minigame_card(
		"Щит хребта", "Отбивай рунические обломки и береги купол крепости.",
		REDESIGN_ASSETS+"minigames/tower-guard-night.png", REDESIGN_ASSETS+"icons/city-silhouette.svg",
		Color("#50d5ca"), "НАЧАТЬ ЗАЩИТУ", launch_tower_guard, "ОБОРОНА · 02"
	)

func minigame_frame(accent: Color, fill: Color) -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = fill
	frame.border_color = accent.darkened(0.25)
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(20)
	frame.shadow_color = Color(accent.r,accent.g,accent.b,0.12)
	frame.shadow_size = 7
	frame.set_content_margin(SIDE_LEFT,12)
	frame.set_content_margin(SIDE_TOP,11)
	frame.set_content_margin(SIDE_RIGHT,12)
	frame.set_content_margin(SIDE_BOTTOM,11)
	return frame

func _add_minigame_card(title: String, description: String, art_path: String, icon_path: String, accent: Color, action_text: String, action: Callable, tag: String) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",minigame_frame(accent,Color("#0d1929")))
	body.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",9)
	card.add_child(content)
	var banner := Control.new()
	banner.custom_minimum_size = Vector2(0,112)
	banner.clip_contents = true
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(banner)
	var art := TextureRect.new()
	var art_source := load(art_path) as Texture2D
	var art_crop := AtlasTexture.new()
	art_crop.atlas = art_source
	var crop_top := 360.0 if art_path.contains("coin-hunter") else 80.0
	var crop_height := 420.0 if art_path.contains("coin-hunter") else 520.0
	art_crop.region = Rect2(0.0,crop_top,float(art_source.get_width()),crop_height)
	art.texture = art_crop
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	banner.add_child(art)
	var shade := ColorRect.new()
	shade.color = Color(0.015,0.04,0.075,0.28)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	banner.add_child(shade)
	var badge := label(tag,10,Color("#f2d48f"))
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_color_override("font_color",accent.lightened(0.22))
	badge.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	badge.offset_left = 12
	badge.offset_top = -27
	badge.offset_right = -8
	banner.add_child(badge)
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation",10)
	content.add_child(info_row)
	var icon := texture_view(icon_path,Vector2(42,42))
	icon.modulate = accent
	info_row.add_child(icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation",2)
	info_row.add_child(info)
	var heading := upgrade_heading(title,23)
	heading.add_theme_color_override("font_color",Color("#f4edda"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(heading)
	var detail := label(description,14,Color("#afc4ce"))
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(detail)
	var play := button(action_text,action,48,16)
	var normal := upgrade_cyan_button() if accent.g > accent.r else upgrade_gold_button()
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover.bg_color.lightened(0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = pressed.bg_color.darkened(0.12)
	for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
		play.add_theme_stylebox_override(state,normal)
	play.add_theme_stylebox_override("hover",hover)
	play.add_theme_stylebox_override("pressed",pressed)
	play.add_theme_stylebox_override("hover_pressed",pressed)
	play.add_theme_color_override("font_color",Color("#09202b") if accent.g > accent.r else Color("#2b2009"))
	play.add_theme_color_override("font_hover_color",Color("#09202b") if accent.g > accent.r else Color("#2b2009"))
	play.add_theme_color_override("font_pressed_color",Color("#09202b") if accent.g > accent.r else Color("#2b2009"))
	play.add_theme_font_override("font",upgrade_bold)
	content.add_child(play)

func _load_minigame_total_ranking(rows: VBoxContainer, status: Label) -> void:
	if not is_instance_valid(rows) or not is_instance_valid(status):
		return
	var data: Array = []
	if VisualPreview.active():
		var coin_best := 0
		var tower_best := 0
		var coin_save := ConfigFile.new()
		if coin_save.load("user://coin_hunter.cfg") == OK:
			coin_best = int(coin_save.get_value("game","best",0))
		var tower_save := ConfigFile.new()
		if tower_save.load("user://tower_guard.cfg") == OK:
			tower_best = int(tower_save.get_value("game","best",0))
		data = [{"rank":1,"nickname":"Игрок","total_score":coin_best+tower_best,"coin_hunter_score":coin_best,"tower_guard_score":tower_best,"avatar_id":avatar_id}]
		status.text = "Тестовый профиль"
	else:
		var response: Dictionary = await online_client.call_rpc("game_minigames_ranking_v1",{"p_limit":10})
		if not is_instance_valid(rows) or not is_instance_valid(status):
			return
		if not response.get("ok",false) or not response.get("data") is Array:
			status.text = "Рейтинг временно недоступен"
			return
		data = response.data
	if data.is_empty():
		status.text = "Пока нет результатов — установи первый рекорд!"
		return
	if not VisualPreview.active():
		status.queue_free()
	for i in range(mini(data.size(),10)):
		var entry: Dictionary = data[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",9)
		var panel := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#302718") if i == 0 else (Color("#172b39") if i < 3 else Color("#111e30"))
		style.border_color = Color("#ba9651") if i == 0 else (Color("#386071") if i < 3 else Color("#283c51"))
		style.set_border_width_all(1)
		style.set_corner_radius_all(10)
		style.set_content_margin(SIDE_LEFT,8)
		style.set_content_margin(SIDE_TOP,5)
		style.set_content_margin(SIDE_RIGHT,8)
		style.set_content_margin(SIDE_BOTTOM,5)
		panel.add_theme_stylebox_override("panel",style)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_child(row)
		var place := Label.new()
		place.text = "%02d" % int(entry.get("rank",i+1))
		place.custom_minimum_size.x = 34
		place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		place.add_theme_color_override("font_color",Color("#f3ca69") if i == 0 else Color("#c4d2df"))
		place.add_theme_font_size_override("font_size",15)
		row.add_child(place)
		var avatar := TextureRect.new()
		avatar.custom_minimum_size = Vector2(30,30)
		avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		avatar.texture = Characters.texture(str(entry.get("avatar_id","")),str(entry.get("nickname","")))
		row.add_child(avatar)
		var name_column := VBoxContainer.new()
		name_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_column.add_theme_constant_override("separation",0)
		var player_name := label(str(entry.get("nickname","Игрок")),14,Color("#edf3f4"))
		player_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_column.add_child(player_name)
		var breakdown := label("Монеты %d  ·  Башня %d" % [int(entry.get("coin_hunter_score",0)),int(entry.get("tower_guard_score",0))],10,Color("#a8c5cf"))
		name_column.add_child(breakdown)
		row.add_child(name_column)
		var record := label(str(entry.get("total_score",0)),16,Color("#f2ce7e"))
		record.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		record.custom_minimum_size.x = 42
		row.add_child(record)
		rows.add_child(panel)

func open_tapper_ranks():
	profile_return_tab = 3
	ranks_page()

func income_page():
	clear()
	if server_manager_income_active:
		if personal_income_upgrade_fresh:
			card("Автоматический доход", "%s монет в час · уровень %d/20" % [format_number(personal_income_upgrade_rate),personal_income_upgrade_level])
			if personal_income_upgrade_level == 0:
				body.add_child(label("Доход ещё не куплен. Первый уровень за %s монет даёт 3 600 монет в час." % format_number(personal_income_upgrade_price),17,Color("#f0bd72")))
				if personal_wallet_balance_fresh and personal_wallet_balance < personal_income_upgrade_price:
					body.add_child(label("Для покупки не хватает %s личных монет." % format_number(personal_income_upgrade_price-personal_wallet_balance),17,Color("#f0bd72")))
			else:
				body.add_child(label("Пока игра открыта, сервер переводит доход в кошелёк примерно каждые 30 секунд. Вне игры копится до двух часов.",17,Color("#bfc1cc")))
				if personal_income_upgrade_claimable > 0:
					body.add_child(label("Накоплено к зачислению: %s монет." % format_number(personal_income_upgrade_claimable),17,Color("#bfc1cc")))
		else:
			body.add_child(label("Сервер пока не подтвердил уровень дохода. Начисления из старого сохранения не используются.",17,Color("#f0bd72")))
		body.add_child(game_button("Открыть улучшения","coin-growth",show_screen.bind(7),62,20,true))
		body.add_child(game_button("Доход менеджеров","person",manager_page,62,20))
		body.add_child(label("Доход менеджеров забирается отдельно кнопкой в их разделе.",16,Color("#bfc1cc")))
		return

	card("Доход города","+%s монет/час" % format_number(total_income_per_hour()))
	body.add_child(game_button("Выбрать стройку","city",show_building_picker,82,21,true))
	body.add_child(game_button("Менеджеры","person",manager_page,82,21))

func boost_page():
	set_header_visible(true)
	clear()
	body.add_theme_constant_override("separation",13)
	upgrade_bold.font_names = PackedStringArray(["Segoe UI","Roboto","Noto Sans","DejaVu Sans"])
	upgrade_bold.font_weight = 700
	var title := upgrade_heading("Улучшения",40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	body.add_child(label("Усиливайте нажатия и повышайте шанс критического удара",19,Color("#bfc1cc")))
	add_upgrade_tabs("Бусты")
	var remaining := maxi(0,boost_until-int(Time.get_unix_time_from_system()))
	var boost_disabled := (personal_wallet_status != "server" or not personal_wallet_balance_fresh or not personal_server_boost_fresh or remaining > 0 or personal_wallet_balance < boost_cost()) if server_manager_income_active else (remaining > 0 or coins < boost_cost())
	var boost_card := add_boost_card(
		"Двойная награда","coin-growth","Удваивает награду за нажатие на 60 секунд",
		"Осталось %d сек" % remaining if remaining > 0 else "Готов к активации",
		format_number(boost_cost())+" монет","Активен" if remaining > 0 else "Активировать",
		activate_boost,boost_disabled,remaining,BOOST_DURATION_SECONDS
	)
	boost_label = boost_card["status"]
	boost_buy_button = boost_card["button"]
	boost_timer_progress = boost_card["progress"]
	var critical_cost := upgrade_cost("critical")
	var critical_chance: int = critical_level*2
	var critical_card := add_boost_card(
		"Критический удар","tap","При срабатывании нажатие приносит двойную награду",
		"Уровень 15 / 15 · шанс 30% · максимум" if critical_level >= 15 else "Уровень %d / 15 · шанс %d%% → %d%%" % [critical_level,critical_chance,mini(30,critical_chance+2)],
		"МАКСИМУМ" if critical_level >= 15 else format_number(critical_cost)+" монет","Улучшить",buy.bind("critical"),
		critical_level >= 15 or coins < critical_cost,critical_level,15
	)
	critical_level_progress = critical_card["progress"]
	critical_buy_button = critical_card["button"]
	critical_price_caption = critical_card["price"]
	refresh()

func add_boost_card(title: String, icon_name: String, detail: String, status_text: String, price_text: String, action_text: String, callback: Callable, disabled: bool, progress_value: float = -1.0, progress_max: float = 0.0) -> Dictionary:
	var shell := PanelContainer.new()
	shell.custom_minimum_size.y = 150
	shell.add_theme_stylebox_override("panel",NavigationArt.panel(true))
	body.add_child(shell)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	shell.add_child(row)
	var icon := texture_view(REDESIGN_ASSETS+"icons/%s.svg" % icon_name,Vector2(66,66))
	icon.modulate = Color("#f1cb75")
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var divider := ColorRect.new()
	divider.color = Color("#756845")
	divider.custom_minimum_size.x = 1
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(divider)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(info)
	info.add_theme_constant_override("separation",3)
	info.add_child(upgrade_heading(title,22))
	var description := label(detail,16,Color("#cbd2dc"))
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(description)
	var status := label(status_text,16,Color("#e8c86c"))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	info.add_child(status)
	var progress := ProgressBar.new()
	progress.custom_minimum_size.y = 8
	progress.show_percentage = false
	progress.max_value = maxf(progress_max,1.0)
	progress.value = maxf(progress_value,0.0)
	progress.visible = progress_max > 0 and (progress_value > 0 or progress_max == 15)
	progress.add_theme_stylebox_override("background",profile_progress_style(Color("#343841"),5))
	progress.add_theme_stylebox_override("fill",profile_progress_style(Color("#e0b448"),5))
	info.add_child(progress)
	var action_column := VBoxContainer.new()
	action_column.custom_minimum_size.x = 150
	action_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action_column.alignment = BoxContainer.ALIGNMENT_CENTER
	action_column.add_theme_constant_override("separation",5)
	row.add_child(action_column)
	var price := upgrade_heading(price_text,16)
	price.name = "BoostPrice"
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price.autowrap_mode = TextServer.AUTOWRAP_OFF
	price.add_theme_color_override("font_color",Color("#f1cb75"))
	action_column.add_child(price)
	var action_button := button(action_text,callback,46,16)
	action_button.custom_minimum_size.x = 142
	action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_button.disabled = disabled
	action_button.add_theme_font_override("font",upgrade_bold)
	action_button.add_theme_stylebox_override("normal",upgrade_gold_button())
	action_button.add_theme_color_override("font_color",Color("#251a05"))
	action_column.add_child(action_button)
	return {"status":status,"button":action_button,"progress":progress,"price":price}

func notifications_page():
	if city == "":
		return
	check_day()
	clear()
	card("Уведомления","Локальные события")
	card("Город","Этап %d / 20" % stage)
	card("Ежедневный подарок","Уже получен" if daily_reward_day == day else "Доступен")
	body.add_child(button("Открыть задания",open_quests.bind(0)))


func energy_regen_per_second() -> float:
	return Economy.regeneration(upgrade_level("regen"))

func energy_rate_text(rate: float) -> String:
	return ("%.2f" % rate).rstrip("0").rstrip(".").replace(".",",")

func energy_page():
	set_header_visible(true)
	upgrade_bold.font_names = PackedStringArray(["Segoe UI","Roboto","Noto Sans","DejaVu Sans"])
	upgrade_bold.font_weight = 700
	clear()
	energy_page_active = true
	if is_instance_valid(shade_layer):
		energy_backdrop_previous_color = shade_layer.color
		energy_backdrop_active = true
		var backdrop_shader := Shader.new()
		backdrop_shader.code = """
		shader_type canvas_item;
		void fragment() {
			float glow = exp(-distance(UV, vec2(0.5, 0.22)) * 5.2) * 0.13;
			float low_glow = exp(-distance(UV, vec2(0.15, 0.92)) * 5.0) * 0.045;
			vec3 top = vec3(0.020, 0.048, 0.090);
			vec3 bottom = vec3(0.025, 0.066, 0.105);
			vec3 base = mix(top, bottom, smoothstep(0.0, 1.0, UV.y));
			base += vec3(0.0, 0.13, 0.17) * glow;
			base += vec3(0.0, 0.07, 0.10) * low_glow;
			COLOR = vec4(base, 0.62);
		}
		"""
		var backdrop_material := ShaderMaterial.new()
		backdrop_material.shader = backdrop_shader
		shade_layer.material = backdrop_material
		shade_layer.color = Color.WHITE
	body.add_theme_constant_override("separation",12)
	var title := upgrade_heading("Энергия",40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	body.add_child(label("Расходуйте запас на нажатия и пополняйте его со временем",21,Color("#bfc1cc")))
	var reserve := PanelContainer.new()
	reserve.custom_minimum_size.y = 136
	reserve.add_theme_stylebox_override("panel",NavigationArt.panel(true))
	body.add_child(reserve)
	var reserve_content := VBoxContainer.new()
	reserve_content.add_theme_constant_override("separation",7)
	reserve.add_child(reserve_content)
	var reserve_row := HBoxContainer.new()
	reserve_row.add_theme_constant_override("separation",10)
	reserve_content.add_child(reserve_row)
	var energy_icon := texture_view(REDESIGN_ASSETS+"icons/energy.svg",Vector2(42,42))
	energy_icon.modulate = Color("#f4bd45")
	reserve_row.add_child(energy_icon)
	var reserve_info := VBoxContainer.new()
	reserve_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reserve_row.add_child(reserve_info)
	reserve_info.add_child(upgrade_heading("Запас энергии",23))
	energy_label = upgrade_heading("",23)
	energy_label.add_theme_color_override("font_color",Color("#f4bd45"))
	energy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	reserve_info.add_child(energy_label)
	meter = ProgressBar.new()
	meter.max_value = capacity
	meter.show_percentage = false
	meter.custom_minimum_size.y = 14
	meter.add_theme_stylebox_override("fill",style(Color("#9b69eb"),7,0))
	meter.add_theme_stylebox_override("background",style(Color("#39404d"),7,0))
	reserve_content.add_child(meter)
	var seconds_per_energy := 1.0/energy_regen_per_second()
	var rate := label("Восстановление: +%s энергии/с  ·  1 энергия за %s с" % [energy_rate_text(energy_regen_per_second()),energy_rate_text(seconds_per_energy)],18,Color("#c5a5ff"))
	reserve_content.add_child(rate)
	personal_upgrade_status_label = label("Server-owned levels are loading" if server_manager_income_active else "Energy levels are saved in the local profile",15,Color("#9daeb9"))
	reserve_content.add_child(personal_upgrade_status_label)
	var capacity_level := upgrade_level("energy")
	var regen_level := upgrade_level("regen")
	upgrade_buttons["energy"] = add_economy_action_card("Максимум энергии","energy",upgrade_preview("energy"),upgrade_price_text("energy"),"Увеличить",buy.bind("energy"),capacity_level >= UPGRADE_LIMITS.energy,capacity_level,UPGRADE_LIMITS.energy,true)
	upgrade_buttons["regen"] = add_economy_action_card("Регенерация","boost",upgrade_preview("regen"),upgrade_price_text("regen"),"Улучшить",buy.bind("regen"),regen_level >= UPGRADE_LIMITS.regen,regen_level,UPGRADE_LIMITS.regen,true)
	energy_refill_button = add_economy_action_card("Быстрое пополнение","coin-growth","Цена зависит от недостающей энергии",format_number(energy_refill_cost()),"Пополнить",refill_energy,energy >= capacity,-1,0,true)
	refresh()

func energy_refill_cost() -> int:
	if server_manager_income_active:
		return personal_energy_refill_price
	var missing := maxi(0, ceili(capacity - energy))
	return ceili(missing * Economy.tap_value(power) * 0.4 * (1.0 + mini(energy_refills, 25) * 0.01))

func refill_energy():
	if server_manager_income_active:
		await refill_personal_server_energy()
		return
	if reject_local_personal_transaction("Покупка энергии за локальные монеты"):
		return
	var cost := energy_refill_cost()
	if energy >= capacity or coins < cost:
		notify("Энергия полная или недостаточно монет")
		return
	check_day()
	coins -= cost
	daily_spent += cost
	total_spent += cost
	energy_refills += 1
	energy = capacity
	save_game()
	energy_page()

func refill_personal_server_energy() -> void:
	var account_id := str(online_client.user_id)
	if not server_manager_income_active or personal_wallet_status != "server" or not personal_wallet_balance_fresh or not personal_energy_fresh or account_id != personal_wallet_account_id:
		return
	if personal_energy_refill_price <= 0 or energy >= capacity:
		return
	var nonce := ensure_personal_upgrade_nonce(account_id, "energy_refill")
	var response: Dictionary = await online_client.call_rpc("game_personal_energy_refill_v1", {"p_request":nonce})
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	if not response.get("ok", false) or not response.get("data") is Dictionary:
		personal_energy_fresh = false
		personal_wallet_balance_fresh = false
		personal_wallet_status = "offline_active"
		update_personal_wallet_hud()
		refresh()
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled", false)) or not data.has("balance") or not apply_personal_energy_state(data):
		personal_energy_fresh = false
		personal_wallet_balance_fresh = false
		personal_wallet_status = "offline_active"
		refresh()
		return
	personal_wallet_balance = int(data.balance)
	personal_wallet_balance_fresh = true
	personal_wallet_status = "server"
	clear_personal_upgrade_nonce(account_id, "energy_refill", nonce)
	update_personal_wallet_hud()
	refresh()

func upgrades_page():
	set_header_visible(true)
	body.add_theme_constant_override("separation",13)
	upgrade_bold.font_names = PackedStringArray(["Segoe UI","Roboto","Noto Sans","DejaVu Sans"])
	upgrade_bold.font_weight = 700
	var title := upgrade_heading("Улучшения",40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	body.add_child(label("Прокачивайте параметры и увеличивайте доход",21,Color("#bfc1cc")))
	add_upgrade_rank_progress()
	add_upgrade_tabs("Основные")
	var projects_button := button("Проекты возрождения  ›", restoration_page, 52, 20)
	projects_button.add_theme_stylebox_override("normal", NavigationArt.panel(true))
	body.add_child(projects_button)

	add_upgrade_card("Доход в час","coin-growth",upgrade_preview("income"),"income")
	add_upgrade_card("Монеты за нажатие","tap",upgrade_preview("power"),"power")
	add_upgrade_card("Максимум энергии","energy",upgrade_preview("energy"),"energy")
	add_upgrade_card("Скорость восстановления","boost",upgrade_preview("regen"),"regen")

func restoration_page():
	set_header_visible(true)
	clear()
	body.add_theme_constant_override("separation", 12)
	upgrade_bold.font_names = PackedStringArray(["Segoe UI", "Roboto", "Noto Sans", "DejaVu Sans"])
	upgrade_bold.font_weight = 700
	var heading := upgrade_heading("Улучшения", 40)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(heading)
	add_upgrade_tabs("")
	var title := upgrade_heading("Проекты возрождения", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	var art := texture_view("res://assets/redesign/project-tower.jpg", Vector2(0, 170))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	body.add_child(art)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", NavigationArt.panel(true))
	body.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)
	content.add_child(upgrade_heading("Возрождение башни", 27))
	if earned_rank < 6:
		content.add_child(label("Откроется после звания «Предприниматель»", 19, Color("#dbe7f3")))
		return
	if restoration_stage >= RESTORATION_GOALS.size():
		content.add_child(label("Башня восстановлена! Все награды получены.", 20, Color("#f4cb70")))
		return
	var goal: int = RESTORATION_GOALS[restoration_stage]
	content.add_child(label("Этап %d / %d · %s" % [restoration_stage + 1, RESTORATION_GOALS.size(), RESTORATION_STAGE_NAMES[restoration_stage]], 19, Color("#e9dfbf")))
	content.add_child(label("Выполнено работ: %d / %d" % [restoration_work, goal], 18, Color("#dbe7f3")))
	var bar := ProgressBar.new()
	bar.max_value = goal
	bar.value = restoration_work
	bar.show_percentage = false
	bar.custom_minimum_size.y = 16
	bar.add_theme_stylebox_override("fill", style(Color("#d6a440"), 8, 0))
	bar.add_theme_stylebox_override("background", style(Color("#39404d"), 8, 0))
	content.add_child(bar)
	content.add_child(label("Награда за этап: %d супермонет" % ((restoration_stage + 1) * 10), 18, Color("#dbe7f3")))
	var work_button := button("Работать  ·  100 энергии  ·  +1 работа", restoration_do_work.bind(false), 54, 19)
	work_button.add_theme_stylebox_override("normal", upgrade_gold_button())
	content.add_child(work_button)
	if goal - restoration_work >= 4:
		var team_button := button("Бригада  ·  350 энергии  ·  +4 работы", restoration_do_work.bind(true), 54, 19)
		team_button.add_theme_stylebox_override("normal", NavigationArt.panel(true))
		content.add_child(team_button)
	body.add_child(label("Работы расходуют энергию; монеты сохраняются.", 17, Color("#bfc1cc")))

func restoration_do_work(team: bool = false):
	if earned_rank < 6 or restoration_stage >= RESTORATION_GOALS.size():
		return
	if team and RESTORATION_GOALS[restoration_stage] - restoration_work < 4:
		return
	var cost := 350 if team else 100
	if energy < cost:
		notify("Недостаточно энергии для работы")
		return
	energy -= cost
	restoration_work += 4 if team else 1
	if restoration_work >= RESTORATION_GOALS[restoration_stage]:
		super_coins += (restoration_stage + 1) * 10
		notify("Этап завершён! Получено %d супермонет" % ((restoration_stage + 1) * 10))
		restoration_stage += 1
		restoration_work = 0
	save_game()
	var previous_scroll := scroll_view.scroll_vertical if is_instance_valid(scroll_view) else 0
	restoration_page()
	if is_instance_valid(scroll_view):
		scroll_view.set_deferred("scroll_vertical", previous_scroll)
	refresh()

func add_upgrade_rank_progress():
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	row.custom_minimum_size.y = 75
	body.add_child(row)
	upgrades_rank_badge = PlayerRanks.badge(personal_wallet_current_rank(),66)
	row.add_child(upgrades_rank_badge)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation",5)
	row.add_child(details)
	upgrades_rank_title = upgrade_heading("",23)
	upgrades_rank_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	details.add_child(upgrades_rank_title)
	upgrades_rank_progress = ProgressBar.new()
	upgrades_rank_progress.custom_minimum_size.y = 18
	upgrades_rank_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upgrades_rank_progress.show_percentage = false
	upgrades_rank_progress.add_theme_stylebox_override("fill",style(Color("#9b69eb"),9,0))
	upgrades_rank_progress.add_theme_stylebox_override("background",style(Color("#39404d"),9,0))
	details.add_child(upgrades_rank_progress)
	update_upgrade_rank_progress()

func update_upgrade_rank_progress():
	if not is_instance_valid(upgrades_rank_progress) or not is_instance_valid(upgrades_rank_title) or not is_instance_valid(upgrades_rank_badge):
		return
	var index := personal_wallet_current_rank()
	upgrades_rank_badge.texture = PlayerRanks.texture(index)
	upgrades_rank_title.text = PlayerRanks.NAMES[index]+" ›"
	if index + 1 >= PlayerRanks.THRESHOLDS.size():
		upgrades_rank_progress.max_value = 1
		upgrades_rank_progress.value = 1
		return
	var values := rank_progress_values(index)
	upgrades_rank_progress.max_value = values[1]
	upgrades_rank_progress.value = values[0]

func add_upgrade_tabs(selected: String):
	var sections := HBoxContainer.new()
	sections.add_theme_constant_override("separation",7)
	body.add_child(sections)
	for entry in [["Основные",show_screen.bind(7)],["Строительство",development_building_page],["Менеджеры",manager_page],["Бусты",boost_page]]:
		sections.add_child(upgrade_section_button(entry[0],entry[1],entry[0] == selected,17 if entry[0] == "Строительство" else 19))

func upgrade_section_button(caption: String, action: Callable, active: bool, font_size: int = 19) -> Button:
	var tab := button(caption,action,54,font_size)
	tab.clip_text = true
	tab.add_theme_font_override("font",upgrade_bold)
	tab.add_theme_stylebox_override("normal",upgrade_gold_button() if active else NavigationArt.panel(true))
	tab.add_theme_color_override("font_color",Color("#251a05") if active else Color("#d7d4df"))
	return tab

func add_upgrades_header():
	var brand := HBoxContainer.new()
	brand.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(brand)
	var mark := texture_view(REDESIGN_ASSETS+"icons/city-silhouette.svg",Vector2(83,66))
	mark.modulate = Color("#4ae9ff")
	brand.add_child(mark)
	var wordmark := VBoxContainer.new()
	wordmark.add_theme_constant_override("separation",0)
	brand.add_child(wordmark)
	var brand_title := upgrade_heading("Возрождение ЧР",33)
	brand_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	wordmark.add_child(brand_title)
	var brand_caption := label("Восстановим города вместе!",20,Color("#d4e4ee"))
	brand_caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	wordmark.add_child(brand_caption)

	var person_row := HBoxContainer.new()
	person_row.add_theme_constant_override("separation",12)
	body.add_child(person_row)
	var avatar := cosmetic_portrait(64)
	person_row.add_child(avatar)
	var person := VBoxContainer.new()
	person.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	person_row.add_child(person)
	person.add_child(upgrade_heading(nickname if not nickname.is_empty() else "Игрок",24))
	var city_caption := label(city,19,Color("#d4e4ee"))
	city_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	person.add_child(city_caption)
	var invite := button("Пригласить друзей",copy_game_invite,48,19)
	invite.add_theme_stylebox_override("normal",NavigationArt.panel())
	invite.add_theme_color_override("font_color",Color("#edf7ff"))
	invite.size_flags_horizontal = Control.SIZE_SHRINK_END
	invite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	person_row.add_child(invite)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation",10)
	body.add_child(stats)
	for entry in [["Энергия","energy"],["Баланс","coin"],["Доход в час","upgrades"]]:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel",NavigationArt.panel())
		stats.add_child(tile)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",7)
		tile.add_child(row)
		row.add_child(texture_view(REDESIGN_ASSETS+"icons/%s.svg" % entry[1],Vector2(44,48)))
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var caption := label(entry[0],17,Color("#d4e4ee"))
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(caption)
		var value := upgrade_heading("",23)
		value.autowrap_mode = TextServer.AUTOWRAP_OFF
		value.clip_text = true
		info.add_child(value)
		upgrade_stats.append(value)

func upgrade_heading(text: String, font_size: int) -> Label:
	if upgrade_bold.font_names.is_empty():
		upgrade_bold.font_names = PackedStringArray(["Roboto","Noto Sans","Segoe UI","Arial","DejaVu Sans"])
		upgrade_bold.font_weight = 700
	var heading := label(text,font_size,Color("#f6fbff"))
	heading.add_theme_font_override("font",upgrade_bold)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return heading

func upgrade_cyan_button() -> StyleBoxFlat:
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#22d5ef")
	surface.border_color = Color("#77f4ff")
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(26)
	return surface

func upgrade_gold_button() -> StyleBoxFlat:
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#f4bd45")
	surface.border_color = Color("#ffe18a")
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(24)
	surface.shadow_color = Color("#e9a92655")
	surface.shadow_size = 5
	return surface

func upgrade_level(kind: String) -> int:
	if server_manager_income_active and kind in ["energy", "regen"]:
		return int(personal_upgrade_levels.get(kind, 1))
	if server_manager_income_active and kind == "income":
		return personal_income_upgrade_level
	match kind:
		"income": return passive_upgrade_level
		"power": return power
		"energy": return reserve_level
		"regen": return maxi(1,regen-2)
		"critical": return critical_level
	return 0

func upgrade_price_text(kind: String) -> String:
	if upgrade_level(kind) >= UPGRADE_LIMITS[kind]:
		return "Максимум"
	return format_number(upgrade_cost(kind))

func value_preview(before: int, after: int, unit: String) -> String:
	if before == after:
		return "%s %s" % [format_number(before), unit]
	return "%s → %s %s" % [format_number(before), format_number(after), unit]

func upgrade_preview(kind: String) -> String:
	var level := upgrade_level(kind)
	var next := maxi(level, mini(UPGRADE_LIMITS[kind], level + 1))
	if kind == "income" and server_manager_income_active:
		var current_rate := Economy.stepped_reward(level,5) * 3600
		var next_rate := Economy.stepped_reward(next,5) * 3600
		return value_preview(current_rate,next_rate,"монет/ч")
	match kind:
		"income":
			var gain := Economy.stepped_reward(next, 5) - Economy.stepped_reward(level, 5)
			return value_preview(total_income_per_hour(), total_income_per_hour() + 3600 * gain, "монет/ч")
		"power": return value_preview(Economy.tap_value(level), Economy.tap_value(next), "за нажатие")
		"energy": return value_preview(Economy.reserve(level), Economy.reserve(next), "энергии")
		"regen":
			var rate := energy_rate_text(Economy.regeneration(level))
			if next != level:
				rate += " → " + energy_rate_text(Economy.regeneration(next))
			return rate + " энергии/с"
	return ""

func add_upgrade_card(title: String, icon_name: String, detail: String, kind: String):
	var shell := PanelContainer.new()
	shell.custom_minimum_size.y = 140
	shell.add_theme_stylebox_override("panel",NavigationArt.panel(true))
	body.add_child(shell)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	shell.add_child(row)
	var icon := texture_view(REDESIGN_ASSETS+"icons/%s.svg" % icon_name,Vector2(100,91))
	icon.modulate = Color("#f1cb75")
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var divider := ColorRect.new()
	divider.color = Color("#655a77")
	divider.custom_minimum_size = Vector2(1,92)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(divider)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(info)
	info.add_child(upgrade_heading(title,24))
	var description := label(detail,18,Color("#dbe7f3"))
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(description)
	var level := upgrade_level(kind)
	var limit: int = UPGRADE_LIMITS[kind]
	var level_caption := label("Ур. %d / %d" % [level,limit],18,Color("#edf7ff"))
	level_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(level_caption)
	var progress := ProgressBar.new()
	progress.max_value = limit
	progress.value = level
	progress.custom_minimum_size.y = 12
	progress.show_percentage = false
	progress.add_theme_stylebox_override("fill",style(Color("#9b69eb"),7,0))
	progress.add_theme_stylebox_override("background",style(Color("#39404d"),7,0))
	info.add_child(progress)

	var action := VBoxContainer.new()
	action.custom_minimum_size.x = 166
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(action)
	var maxed := level >= limit
	var price_row := HBoxContainer.new()
	price_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action.add_child(price_row)
	if not maxed:
		price_row.add_child(texture_view(REDESIGN_ASSETS+"icons/coin.svg",Vector2(29,29)))
	var price := upgrade_heading("Максимум" if maxed else format_number(upgrade_cost(kind)),23)
	price.autowrap_mode = TextServer.AUTOWRAP_OFF
	price_row.add_child(price)
	var purchase := button("Улучшить",buy.bind(kind,true),50,21)
	purchase.name = "Upgrade_"+kind
	purchase.disabled = not upgrade_available(kind)
	upgrade_buttons[kind] = purchase
	purchase.add_theme_font_override("font",upgrade_bold)
	purchase.add_theme_stylebox_override("normal",upgrade_gold_button())
	purchase.add_theme_color_override("font_color",Color("#251a05"))
	action.add_child(purchase)

func upgrade_back():
	show_screen(7 if current == 7 else 3)

func player_level() -> int:
	return clampi(maxi(level_rewarded,earned_level()),1,MAX_PLAYER_LEVEL)

func earned_level() -> int:
	return clampi(1 + int(sqrt(float(maxi(0,earned_coins))/10000.0)),1,MAX_PLAYER_LEVEL)

func achievement_super_reward(goal: int) -> int:
	if goal <= 100:
		return 1
	return maxi(1,int(goal/1000))

func award_level_rewards():
	if personal_wallet_blocks_local_economy():
		return
	if awarding_level_rewards:
		return
	awarding_level_rewards = true
	var reached_level := earned_level()
	var normal_reward := 0
	var premium_reward := 0
	while level_rewarded < reached_level:
		level_rewarded = mini(level_rewarded + 1,MAX_PLAYER_LEVEL)
		normal_reward += level_rewarded*LEVEL_COIN_REWARD
		premium_reward += level_rewarded
	if normal_reward > 0:
		credit_coins(normal_reward,false)
		super_coins += premium_reward
		level_progress_start = earned_coins
		notify("Новый уровень %d! +%s монет и +%s супермонет" % [reached_level,format_number(normal_reward),format_number(premium_reward)])
		celebrate_city_progress()
	awarding_level_rewards = false
	if level_rewarded < earned_level():
		award_level_rewards()

func make_click() -> AudioStreamWAV:
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var bytes = PackedByteArray()
	bytes.resize(2200)
	for i in range(1100):
		var t = float(i)/22050.0
		var sample = int(sin(TAU*180.0*t)*exp(-t*85.0)*10000.0)
		bytes.encode_s16(i*2,sample)
	stream.data = bytes
	return stream

func passive_income() -> int:
	return manager_income_per_second() + building_income + Economy.stepped_reward(passive_upgrade_level, 5)

func manager_income_per_second(count: int = -1, training: int = -1) -> int:
	if server_manager_income_active and count < 0 and training < 0:
		return 0
	var manager_count: int = managers if count < 0 else count
	var training_level: int = manager_level if training < 0 else training
	var specialists := ConstructionRules.team_rate(construction_state) if count < 0 and training < 0 and not server_manager_income_active else 0
	return manager_count * Economy.manager_rate(training_level) + specialists

func load_server_manager_income_activation(account_id: String) -> void:
	server_manager_income_active = false
	personal_wallet_account_id = account_id
	personal_material_market_fresh = false
	personal_material_market_busy = false
	personal_material_quantity = 0
	personal_material_offers.clear()
	personal_material_market_state.clear()
	personal_material_market_generation += 1
	clear_personal_coin_cosmetics(account_id)
	clear_personal_ordinary_manager_state(account_id)
	personal_wallet_balance = 0
	personal_wallet_balance_fresh = false
	personal_energy_fresh = false
	personal_energy_refill_price = -1
	personal_server_boost_fresh = false
	personal_server_boost_cost = -1
	personal_server_tap_achievements_fresh = false
	personal_server_confirmed_taps = 0
	personal_server_tap_achievements_claimed.clear()
	personal_server_tap_achievement_busy = false
	personal_server_daily_task_fresh = false
	personal_server_daily_login_claimed = false
	personal_server_daily_period = ""
	personal_server_daily_period_ends_at = ""
	personal_server_daily_claim_busy = false
	personal_server_periodic_tasks_fresh = false
	personal_server_daily_confirmed_taps = 0
	personal_server_weekly_confirmed_taps = 0
	personal_server_daily_boost_count = 0
	personal_server_daily_taps_claimed = false
	personal_server_daily_boost_claimed = false
	personal_server_weekly_taps_claimed = false
	personal_server_week_start = ""
	personal_server_week_ends_at = ""
	personal_server_reward_rank_index = -1
	personal_server_current_rank_index = -1
	personal_server_reward_multiplier = 1
	personal_server_reward_source = ""
	personal_server_reward_amounts.clear()
	personal_server_periodic_task_claim_busy = false
	personal_upgrade_levels = {"energy": 1, "regen": 1}
	personal_upgrade_levels_fresh = false
	personal_upgrade_busy = false
	personal_income_upgrade_level = 0
	personal_income_upgrade_rate = 0
	personal_income_upgrade_claimable = 0
	personal_income_upgrade_price = 3600
	personal_income_upgrade_fresh = false
	personal_income_upgrade_busy = false
	personal_income_upgrade_status_busy = false
	personal_income_upgrade_clock = 0.0
	personal_income_upgrade_generation += 1
	personal_wallet_status = "local" if account_id.is_empty() else "offline_unknown"
	personal_wallet_request_generation += 1
	personal_wallet_status_busy = false
	load_confirmed_tap_nonce(account_id)
	if account_id.is_empty() or VisualPreview.active():
		return
	var config := ConfigFile.new()
	if config.load("user://personal_manager_income_mode.cfg") == OK:
		server_manager_income_active = bool(config.get_value("accounts", account_id, false))
		if server_manager_income_active:
			personal_wallet_status = "offline_active"

func remember_server_manager_income_activation(enabled: bool) -> void:
	server_manager_income_active = enabled
	if enabled and personal_wallet_status != "server":
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
	elif not enabled and personal_wallet_status in ["offline_active", "offline_unknown", "checking"]:
		personal_wallet_status = "local"
		personal_wallet_balance_fresh = false
	if VisualPreview.active() or not OnlineClient.valid_account_id(str(online_client.user_id)):
		return
	var config := ConfigFile.new()
	config.load("user://personal_manager_income_mode.cfg")
	config.set_value("accounts", str(online_client.user_id), enabled)
	config.save("user://personal_manager_income_mode.cfg")

func personal_wallet_blocks_local_economy() -> bool:
	return server_manager_income_active or personal_wallet_status in ["checking", "offline_active", "offline_unknown"]

func apply_personal_energy_state(data: Dictionary) -> bool:
	if not data.has("energy") or not data.has("capacity") or not data.has("refill_price") or not data.has("refill_count"):
		return false
	var next_capacity := int(data.capacity)
	var next_energy := float(data.energy)
	var next_price := int(data.refill_price)
	if next_capacity < 400 or next_capacity > 100000 or next_capacity != capacity or next_energy < 0.0 or next_energy > float(next_capacity) or next_price < 0:
		return false
	if data.has("rate") and not is_equal_approx(float(data.rate), energy_regen_per_second()):
		return false
	personal_energy_snapshot_revision += 1
	energy = next_energy
	personal_energy_refill_price = next_price
	energy_refills = maxi(0, int(data.refill_count))
	personal_energy_fresh = true
	if data.has("boost_seconds_remaining") and data.has("boost_cost"):
		var boost_seconds := maxi(0, int(data.boost_seconds_remaining))
		personal_server_boost_cost = int(data.boost_cost)
		personal_server_boost_fresh = personal_server_boost_cost >= 0
		boost_until = int(Time.get_unix_time_from_system()) + boost_seconds
		var boost_nonce_key := str(online_client.user_id) + ":tap_boost"
		if bool(data.get("boost_active", false)) and personal_upgrade_nonces.has(boost_nonce_key):
			clear_personal_upgrade_nonce(str(online_client.user_id), "tap_boost", str(personal_upgrade_nonces[boost_nonce_key]))
	return true

func reject_local_personal_transaction(action: String) -> bool:
	if not personal_wallet_blocks_local_economy():
		return false
	notify(action + " недоступно для серверного кошелька. Старый локальный остаток сохранён отдельно.")
	return true

func personal_wallet_display_text() -> String:
	if personal_wallet_status == "local":
		return format_number(coins)
	if personal_wallet_balance_fresh and personal_wallet_status == "server":
		return format_number(personal_wallet_balance)
	return "—"

func personal_wallet_status_text() -> String:
	match personal_wallet_status:
		"local": return "Локальный баланс сохранения"
		"server": return "Личные монеты · сервер"
		"offline_active": return "Серверный кошелёк · нет связи; локальный остаток сохранён"
		"checking": return "Проверка серверного кошелька…"
		"offline_unknown": return "Нет связи с сервером; личные операции приостановлены"
		_: return ""

func cosmetic_uses_personal_coins(id: String) -> bool:
	return Cosmetics.ITEMS.has(id) and str(Cosmetics.ITEMS[id].get("currency","super_coins")) == "coins"

func personal_coin_cosmetics_ready() -> bool:
	var account_id := str(online_client.user_id)
	return personal_wallet_status == "server" and personal_wallet_balance_fresh and personal_coin_cosmetics_fresh \
		and not account_id.is_empty() and personal_coin_cosmetics_account_id == account_id and personal_wallet_account_id == account_id

func personal_coin_cosmetic_catalog_matches(id: String) -> bool:
	if not Cosmetics.ITEMS.has(id) or not cosmetic_uses_personal_coins(id):
		return id == "daylight"
	return personal_coin_cosmetics_catalog.has(id) and int(personal_coin_cosmetics_catalog[id]) == int(Cosmetics.ITEMS[id].price)

func cosmetic_is_owned(id: String) -> bool:
	if not Cosmetics.ITEMS.has(id):
		return false
	if int(Cosmetics.ITEMS[id].price) <= 0:
		return true
	if cosmetic_uses_personal_coins(id) and personal_wallet_blocks_local_economy():
		return personal_coin_cosmetics_ready() and personal_coin_cosmetics_owned.has(id)
	return owned_cosmetics.has(id)

func cosmetic_equipped_id(group: String) -> String:
	var local_id := str(equipped_cosmetics.get(group,Cosmetics.DEFAULTS.get(group,"")))
	if group == "world" and personal_wallet_blocks_local_economy():
		if cosmetic_uses_personal_coins(local_id):
			return str(personal_coin_cosmetics_equipped.get("world","daylight")) if personal_coin_cosmetics_ready() else "daylight"
		if personal_coin_cosmetics_ready():
			var server_id := str(personal_coin_cosmetics_equipped.get("world","daylight"))
			if cosmetic_uses_personal_coins(server_id) and personal_coin_cosmetics_owned.has(server_id):
				return server_id
	return local_id

func cosmetic_is_equipped(id: String) -> bool:
	if not Cosmetics.ITEMS.has(id):
		return false
	var group := str(Cosmetics.ITEMS[id].group)
	if cosmetic_uses_personal_coins(id) and personal_wallet_blocks_local_economy():
		return personal_coin_cosmetics_ready() and str(personal_coin_cosmetics_equipped.get(group,"")) == id
	return cosmetic_equipped_id(group) == id

func clear_personal_coin_cosmetics(account_id: String) -> void:
	personal_coin_cosmetics_fresh = false
	personal_coin_cosmetics_account_id = account_id
	personal_coin_cosmetics_catalog.clear()
	personal_coin_cosmetics_owned.clear()
	personal_coin_cosmetics_equipped = {"world":"daylight"}

func clear_personal_ordinary_manager_state(account_id: String) -> void:
	personal_ordinary_manager_account_id = account_id
	personal_ordinary_manager_fresh = false
	personal_ordinary_manager_status = "not_loaded"
	personal_ordinary_manager_count = 0
	personal_ordinary_manager_confirmed_taps = 0
	personal_ordinary_manager_next_price = 0
	personal_ordinary_manager_hourly_rate = 0
	personal_ordinary_manager_pending_action = ""
	personal_ordinary_manager_claimable = 0
	personal_ordinary_manager_busy = false

func personal_ordinary_manager_ready() -> bool:
	var account_id := str(online_client.user_id)
	return server_manager_income_active and personal_wallet_status == "server" and personal_wallet_balance_fresh \
		and personal_ordinary_manager_fresh and not account_id.is_empty() \
		and personal_ordinary_manager_account_id == account_id and personal_wallet_account_id == account_id

func refresh_personal_ordinary_manager_status(account_id: String) -> void:
	if account_id.is_empty() or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id \
		or personal_wallet_status != "server" or not server_manager_income_active:
		return
	var request_generation := personal_wallet_request_generation
	var response: Dictionary = await online_client.call_rpc("game_personal_ordinary_managers_status_v1")
	if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id) \
		or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		personal_ordinary_manager_fresh = false
		personal_ordinary_manager_status = "network_error"
		update_personal_ordinary_manager_panel()
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled",false)):
		personal_ordinary_manager_fresh = false
		personal_ordinary_manager_status = str(data.get("error","server_mode_unavailable"))
		update_personal_ordinary_manager_panel()
		return
	var count := int(data.get("manager_count",-1))
	var taps := int(data.get("confirmed_taps",-1))
	var price := int(data.get("next_price",-1))
	var rate := int(data.get("hourly_rate",-1))
	var claimable := int(data.get("claimable",-1))
	var balance: Variant = data.get("balance",null)
	var expected_price := (count+1)*(count+1)*10000 if count >= 0 and count < 10 else 0
	if str(data.get("source","")) != "server_ordinary_manager_pool_v1" or count < 0 or count > 10 \
		or taps < 0 or rate != count*120 or price != expected_price or claimable < 0 \
		or not (balance is int or balance is float) or int(balance) < 0:
		personal_ordinary_manager_fresh = false
		personal_ordinary_manager_status = "invalid_server_response"
		update_personal_ordinary_manager_panel()
		return
	personal_ordinary_manager_account_id = account_id
	personal_ordinary_manager_count = count
	personal_ordinary_manager_confirmed_taps = taps
	personal_ordinary_manager_next_price = price
	personal_ordinary_manager_hourly_rate = rate
	personal_ordinary_manager_claimable = claimable
	personal_wallet_balance = int(balance)
	personal_wallet_balance_fresh = true
	personal_ordinary_manager_fresh = true
	personal_ordinary_manager_status = "ready"
	update_personal_wallet_hud()
	update_personal_ordinary_manager_panel()

func personal_ordinary_manager_saved_nonce(account_id: String, action: String) -> String:
	if account_id.is_empty():
		return ""
	if VisualPreview.active():
		return str(personal_ordinary_manager_nonces.get(account_id+":"+action,""))
	var config := ConfigFile.new()
	if config.load("user://personal_ordinary_manager_requests.ini") != OK:
		return ""
	var saved: Variant = config.get_value(account_id,"requests",{})
	var value: String = str(saved.get(action,"")) if saved is Dictionary else ""
	return value if OnlineClient.valid_account_id(value) else ""

func personal_ordinary_manager_request_nonce(account_id: String, action: String) -> String:
	var request_key := account_id+":"+action
	if VisualPreview.active():
		var preview_nonce := str(personal_ordinary_manager_nonces.get(request_key,""))
		if preview_nonce.is_empty():
			preview_nonce = new_personal_request_uuid()
			personal_ordinary_manager_nonces[request_key] = preview_nonce
		return preview_nonce
	var config := ConfigFile.new()
	config.load("user://personal_ordinary_manager_requests.ini")
	var saved_value: Variant = config.get_value(account_id,"requests",{})
	var requests: Dictionary = saved_value if saved_value is Dictionary else {}
	var nonce := str(requests.get(action,""))
	if nonce.is_empty() or not OnlineClient.valid_account_id(nonce):
		nonce = new_personal_request_uuid()
		requests[action] = nonce
		config.set_value(account_id,"requests",requests)
		if config.save("user://personal_ordinary_manager_requests.ini") != OK:
			return ""
	return nonce

func clear_personal_ordinary_manager_request(account_id: String, action: String) -> void:
	var request_key := account_id+":"+action
	personal_ordinary_manager_nonces.erase(request_key)
	if VisualPreview.active():
		return
	var config := ConfigFile.new()
	if config.load("user://personal_ordinary_manager_requests.ini") != OK:
		return
	var saved_value: Variant = config.get_value(account_id,"requests",{})
	if not saved_value is Dictionary:
		return
	var requests: Dictionary = saved_value
	requests.erase(action)
	if requests.is_empty():
		config.erase_section(account_id)
	else:
		config.set_value(account_id,"requests",requests)
	config.save("user://personal_ordinary_manager_requests.ini")

func perform_personal_ordinary_manager_action(action: String) -> void:
	var account_id := str(online_client.user_id)
	if action not in ["hire","claim"] or personal_ordinary_manager_busy or not server_manager_income_active or account_id != personal_wallet_account_id:
		return
	if not personal_ordinary_manager_pending_action.is_empty() and personal_ordinary_manager_pending_action != action:
		return
	var has_pending := not personal_ordinary_manager_saved_nonce(account_id,action).is_empty()
	if not has_pending:
		if not personal_ordinary_manager_ready():
			return
		if action == "hire" and (personal_ordinary_manager_count >= 10 or personal_ordinary_manager_confirmed_taps < 1000 \
			or personal_wallet_balance < personal_ordinary_manager_next_price):
			return
		if action == "claim" and personal_ordinary_manager_claimable <= 0:
			return
	var nonce := personal_ordinary_manager_request_nonce(account_id,action)
	if nonce.is_empty():
		notify("Не удалось сохранить запрос. Списания не было.")
		return
	personal_ordinary_manager_pending_action = action
	personal_ordinary_manager_busy = true
	update_personal_ordinary_manager_panel()
	var request_generation := personal_wallet_request_generation
	refresh()
	var response: Dictionary = await online_client.call_rpc("game_personal_ordinary_managers_action_v1",{
		"p_action":action,"p_request":nonce
	})
	personal_ordinary_manager_busy = false
	if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id) \
		or account_id != personal_wallet_account_id:
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		personal_ordinary_manager_status = "action_unconfirmed"
		notify("Ответ не получен. Проверь прошлый запрос перед новым наймом.")
		update_personal_ordinary_manager_panel()
		return
	var data: Dictionary = response.data
	var count := int(data.get("manager_count",-1))
	var taps := int(data.get("confirmed_taps",-1))
	var rate := int(data.get("hourly_rate",-1))
	var claimable := int(data.get("claimable",-1))
	var balance: Variant = data.get("balance",null)
	var charged := int(data.get("charged",-1))
	var amount := int(data.get("amount",-1))
	var action_is_valid := str(data.get("action","")) == action and str(data.get("request","")) == nonce
	var fields_are_valid := action_is_valid and count >= 0 and count <= 10 and taps >= 0 \
		and rate == count*120 and claimable >= 0 and charged >= 0 and amount >= 0 \
		and (balance is int or balance is float) and int(balance) >= 0 \
		and str(data.get("source","server_ordinary_manager_pool_v1")) == "server_ordinary_manager_pool_v1"
	if action == "hire":
		fields_are_valid = fields_are_valid and int(data.get("price",-1)) == charged and charged > 0 \
			and int(data.get("manager_count_after",-1)) >= 1
	else:
		fields_are_valid = fields_are_valid and charged == 0
	if not bool(data.get("enabled",false)) or not fields_are_valid:
		personal_ordinary_manager_status = "invalid_server_response"
		notify("Не удалось подтвердить результат. Проверь тот же запрос повторно.")
		update_personal_ordinary_manager_panel()
		return
	personal_ordinary_manager_count = count
	personal_ordinary_manager_confirmed_taps = taps
	personal_ordinary_manager_next_price = (count+1)*(count+1)*10000 if count < 10 else 0
	personal_ordinary_manager_hourly_rate = rate
	personal_ordinary_manager_claimable = claimable
	personal_wallet_balance = int(balance)
	personal_wallet_balance_fresh = true
	personal_wallet_status = "server"
	personal_ordinary_manager_fresh = true
	personal_ordinary_manager_account_id = account_id
	personal_ordinary_manager_status = "ready"
	clear_personal_ordinary_manager_request(account_id,action)
	personal_ordinary_manager_pending_action = ""
	update_personal_wallet_hud()
	if action == "hire":
		notify("Менеджер нанят.")
	else:
		notify("Зачислено %s монет от менеджеров." % format_number(amount))
	update_personal_ordinary_manager_panel()
	refresh()

func apply_personal_coin_cosmetics_data(data: Dictionary, account_id: String) -> bool:
	if account_id.is_empty() or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return false
	if not bool(data.get("enabled",false)) or not data.has("balance") or not data.get("catalog") is Array \
		or not data.get("owned") is Array or not data.get("equipped") is Dictionary:
		return false
	var catalog: Dictionary = {}
	for row in data.catalog:
		if not row is Dictionary:
			return false
		var id := str(row.get("id",""))
		if not Cosmetics.ITEMS.has(id) or not cosmetic_uses_personal_coins(id) or str(row.get("group","")) != str(Cosmetics.ITEMS[id].group):
			return false
		catalog[id] = int(row.get("price",-1))
	for id in ["night_grozny","dawn_argun","world_alpine_valley"]:
		if not catalog.has(id) or int(catalog[id]) != int(Cosmetics.ITEMS[id].price):
			return false
	var owned: Dictionary = {}
	for owned_value in data.owned:
		var id := str(owned_value)
		if not catalog.has(id):
			return false
		owned[id] = true
	var equipped_data: Dictionary = data.equipped
	var equipped_id := str(equipped_data.get("world","daylight"))
	if equipped_id != "daylight" and not owned.has(equipped_id):
		return false
	var balance_value: Variant = data.balance
	if not (balance_value is int or balance_value is float) or int(balance_value) < 0:
		return false
	personal_coin_cosmetics_catalog = catalog
	personal_coin_cosmetics_owned = owned
	personal_coin_cosmetics_equipped = {"world":equipped_id}
	personal_coin_cosmetics_account_id = account_id
	personal_wallet_balance = int(balance_value)
	personal_wallet_balance_fresh = true
	personal_coin_cosmetics_fresh = true
	update_personal_wallet_hud()
	refresh()
	return true

func refresh_personal_coin_cosmetics_status(account_id: String) -> void:
	clear_personal_coin_cosmetics(account_id)
	if account_id.is_empty() or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	var request_generation := personal_wallet_request_generation
	var response: Dictionary = await online_client.call_rpc("game_personal_coin_cosmetics_status_v1")
	if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		return
	apply_personal_coin_cosmetics_data(response.data,account_id)
	if shop_screen_open:
		call_deferred("refresh_open_cosmetic_page")

func personal_coin_cosmetic_request_nonce(account_id: String, action: String, id: String) -> String:
	var config := ConfigFile.new()
	config.load("user://personal_coin_cosmetic_requests.ini")
	var request_key := action+":"+id
	var saved_value: Variant = config.get_value(account_id,"requests",{})
	var requests: Dictionary = saved_value if saved_value is Dictionary else {}
	var nonce := str(requests.get(request_key,""))
	if nonce.is_empty() or not OnlineClient.valid_account_id(nonce):
		nonce = new_personal_request_uuid()
		requests[request_key] = nonce
		config.set_value(account_id,"requests",requests)
		if config.save("user://personal_coin_cosmetic_requests.ini") != OK:
			return ""
	return nonce

func clear_personal_coin_cosmetic_request(account_id: String, action: String, id: String) -> void:
	var config := ConfigFile.new()
	if config.load("user://personal_coin_cosmetic_requests.ini") != OK:
		return
	var saved_value: Variant = config.get_value(account_id,"requests",{})
	if not saved_value is Dictionary:
		return
	var requests: Dictionary = saved_value
	requests.erase(action+":"+id)
	if requests.is_empty():
		config.erase_section(account_id)
	else:
		config.set_value(account_id,"requests",requests)
	config.save("user://personal_coin_cosmetic_requests.ini")

func perform_personal_coin_cosmetic_action(action: String, id: String) -> Dictionary:
	var account_id := str(online_client.user_id)
	var clearing_default := action == "equip" and id == "daylight"
	if personal_coin_cosmetic_busy or not personal_coin_cosmetics_ready() or (not clearing_default and not personal_coin_cosmetic_catalog_matches(id)):
		return {"ok":false,"error":"server cosmetic status is unavailable"}
	if action not in ["purchase","equip"]:
		return {"ok":false,"error":"invalid cosmetic action"}
	var nonce := personal_coin_cosmetic_request_nonce(account_id,action,id)
	if nonce.is_empty():
		notify("Не удалось сохранить ключ безопасного повтора. Покупка не отправлена.")
		return {"ok":false,"error":"request nonce could not be saved"}
	personal_coin_cosmetic_busy = true
	var request_generation := personal_wallet_request_generation
	var response: Dictionary = await online_client.call_rpc("game_personal_coin_cosmetic_action_v1",{
		"p_action":action,"p_item":id,"p_request":nonce
	})
	personal_coin_cosmetic_busy = false
	if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return {"ok":false,"error":"account changed"}
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		notify("Сервер не подтвердил действие с оформлением. Проверьте связь и повторите тот же запрос.")
		return {"ok":false,"error":str(response.get("error","server request failed"))}
	var result: Dictionary = response.data
	if str(result.get("action","")) != action or str(result.get("item","")) != id or not result.has("charged") or not apply_personal_coin_cosmetics_data(result,account_id):
		notify("Ответ сервера не совпал с запросом. Данные оформления не обновлены.")
		return {"ok":false,"error":"invalid server cosmetic response"}
	clear_personal_coin_cosmetic_request(account_id,action,id)
	return {"ok":true,"data":result}

func refresh_open_cosmetic_page() -> void:
	if shop_screen_open and not cosmetics_current_group.is_empty():
		cosmetics_page(cosmetics_current_group)

func apply_personal_wallet_status(response: Dictionary, account_id: String) -> void:
	if account_id.is_empty() or str(online_client.user_id) != account_id or personal_wallet_account_id != account_id:
		return
	if response.get("ok", false) and response.get("data") is Dictionary:
		var data: Dictionary = response.data
		var enabled := bool(data.get("enabled", false))
		remember_server_manager_income_activation(enabled)
		personal_wallet_status = "server" if enabled else "local"
		personal_wallet_balance_fresh = enabled and data.has("balance")
		if personal_wallet_balance_fresh:
			personal_wallet_balance = int(data.balance)
		if enabled:
			pending_local_offline_reward = 0
			await refresh_personal_energy_upgrade_status(account_id)
			await refresh_server_super_coins(account_id)
			await refresh_personal_coin_cosmetics_status(account_id)
			await refresh_personal_ordinary_manager_status(account_id)
			await refresh_personal_income_upgrade_status(account_id)
			await refresh_personal_tap_achievements_status(account_id)
			await refresh_personal_daily_tasks_status(account_id)
		elif pending_local_offline_reward > 0:
			var deferred_reward := pending_local_offline_reward
			pending_local_offline_reward = 0
			credit_coins(deferred_reward)
			personal_upgrade_levels_fresh = false
		else:
			personal_upgrade_levels_fresh = false
	else:
		personal_wallet_balance_fresh = false
		personal_upgrade_levels_fresh = false
		personal_wallet_status = "offline_active" if server_manager_income_active else "offline_unknown"
	update_personal_wallet_hud()
	refresh()

var legacy_super_retired := false
var server_super_ready := false
var server_super_balance: int = 0

func display_super_balance() -> String:
	if server_super_ready or legacy_super_retired:
		return format_number(server_super_balance) if server_super_ready else "—"
	return format_number(super_coins)

func refresh_server_super_coins(account_id: String) -> void:
	if VisualPreview.active() or not server_manager_income_active or account_id != str(online_client.user_id):
		return
	var response: Dictionary = await online_client.call_rpc("game_city_super_exchange_status_v1")
	if response.get("ok",false) and response.get("data") is Dictionary:
		apply_server_super_coins(response.data,account_id)

func apply_server_super_coins(data: Dictionary, account_id: String) -> void:
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or not data.get("enabled",false):
		return
	if data.has("super_balance"):
		server_super_balance = str(data.super_balance).to_int()
		server_super_ready = true
	if data.get("legacy_retired",false) and not legacy_super_retired:
		var old_save := read_save(SAVE_FILE)
		var filename: String = SAVE_FILE + ".legacy-super-before-reset.json"
		if not old_save.is_empty() and not FileAccess.file_exists(filename):
			if DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_FILE),ProjectSettings.globalize_path(filename)) != OK:
				return
		legacy_super_retired = true
		super_coins = 0
		if game_unlocked:
			save_game()
	if is_instance_valid(super_hud):
		super_hud.text = display_super_balance()


func refresh_personal_wallet_status(expected_account: String = "") -> void:
	var account_id := expected_account if not expected_account.is_empty() else str(online_client.user_id)
	if account_id.is_empty() or not OnlineClient.valid_account_id(account_id):
		personal_wallet_status = "local"
		personal_wallet_account_id = ""
		clear_personal_coin_cosmetics("")
		clear_personal_ordinary_manager_state("")
		personal_wallet_balance_fresh = false
		personal_upgrade_levels_fresh = false
		update_personal_wallet_hud()
		return
	if personal_wallet_account_id != account_id or personal_coin_cosmetics_account_id != account_id:
		clear_personal_coin_cosmetics(account_id)
		clear_personal_ordinary_manager_state(account_id)
	personal_wallet_account_id = account_id
	if personal_wallet_status_busy:
		return
	personal_wallet_status_busy = true
	personal_wallet_request_generation += 1
	var request_generation := personal_wallet_request_generation
	if personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		personal_wallet_status = "checking" if not server_manager_income_active else "offline_active"
		personal_wallet_balance_fresh = false
	update_personal_wallet_hud()
	var response: Dictionary = await online_client.call_rpc("game_personal_manager_income_status_v1")
	if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id):
		return
	personal_wallet_status_busy = false
	await apply_personal_wallet_status(response, account_id)

func refresh_personal_tap_achievements_status(account_id: String) -> void:
	personal_server_tap_achievements_fresh = false
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	var request_generation := personal_wallet_request_generation
	var response: Dictionary = await online_client.call_rpc("game_personal_tap_achievements_status_v1")
	if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	if not response.get("ok", false) or not response.get("data") is Dictionary:
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled", false)) or not data.has("balance") or not data.has("confirmed_taps") or not data.get("claimed_goals") is Array or not data.has("attained_rank_index") or not data.has("current_rank_index") or not data.has("reward_multiplier"):
		return
	personal_server_reward_rank_index = clampi(int(data.attained_rank_index),0,10)
	personal_server_current_rank_index = clampi(int(data.current_rank_index),0,10)
	personal_server_reward_multiplier = clampi(int(data.reward_multiplier),1,11)
	personal_server_reward_source = str(data.get("reward_source","highest_server_attained_rank"))
	var goals: Array[int] = []
	for goal_value in data.claimed_goals:
		var goal := int(goal_value)
		if goal in [100, 1000, 10000, 50000, 100000] and goal not in goals:
			goals.append(goal)
	personal_wallet_balance = int(data.balance)
	personal_wallet_balance_fresh = true
	personal_server_confirmed_taps = maxi(0, int(data.confirmed_taps))
	personal_server_tap_achievements_claimed = goals
	personal_server_tap_achievements_fresh = true
	update_personal_wallet_hud()

func refresh_personal_daily_tasks_status(account_id: String) -> void:
	personal_server_daily_task_fresh = false
	personal_server_periodic_tasks_fresh = false
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	var request_generation := personal_wallet_request_generation
	await refresh_personal_coin_hunter_task_status(account_id,request_generation)
	if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	await refresh_personal_tower_guard_task_status(account_id,request_generation)
	if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	var response: Dictionary = await online_client.call_rpc("game_personal_periodic_tap_tasks_status_v1")
	if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	if not response.get("ok", false) or not response.get("data") is Dictionary:
		return
	var data: Dictionary = response.data
	var required_fields := ["balance","day_start","day_ends_at","week_start","week_ends_at","confirmed_taps_today","confirmed_taps_week","boosts_today","daily_login_claimed","daily_taps_claimed","daily_boost_claimed","weekly_taps_claimed","attained_rank_index","current_rank_index","reward_multiplier","reward_source","daily_login_reward","daily_taps_reward","daily_boost_reward","weekly_taps_reward"]
	if not bool(data.get("enabled", false)):
		return
	for field in required_fields:
		if not data.has(field):
			return
	personal_server_reward_rank_index = clampi(int(data.attained_rank_index),0,10)
	personal_server_current_rank_index = clampi(int(data.current_rank_index),0,10)
	personal_server_reward_multiplier = clampi(int(data.reward_multiplier),1,11)
	personal_server_reward_source = str(data.reward_source)
	personal_server_reward_amounts = {"daily_login":int(data.daily_login_reward),"daily_confirmed_taps_1000":int(data.daily_taps_reward),"daily_boost":int(data.daily_boost_reward),"weekly_confirmed_taps_15000":int(data.weekly_taps_reward)}
	personal_wallet_balance = int(data.balance)
	personal_wallet_balance_fresh = true
	personal_server_daily_period = str(data.day_start)
	personal_server_daily_period_ends_at = str(data.day_ends_at)
	personal_server_daily_login_claimed = bool(data.daily_login_claimed)
	personal_server_daily_task_fresh = true
	personal_server_week_start = str(data.week_start)
	personal_server_week_ends_at = str(data.week_ends_at)
	personal_server_daily_confirmed_taps = maxi(0,int(data.confirmed_taps_today))
	personal_server_weekly_confirmed_taps = maxi(0,int(data.confirmed_taps_week))
	personal_server_daily_boost_count = maxi(0,int(data.boosts_today))
	personal_server_daily_taps_claimed = bool(data.daily_taps_claimed)
	personal_server_daily_boost_claimed = bool(data.daily_boost_claimed)
	personal_server_weekly_taps_claimed = bool(data.weekly_taps_claimed)
	personal_server_periodic_tasks_fresh = true
	update_personal_wallet_hud()

func refresh_personal_tower_guard_task_status(account_id: String, request_generation: int = -1) -> void:
	personal_server_tower_guard_status_fresh = false
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	var generation := personal_wallet_request_generation if request_generation < 0 else request_generation
	var response: Dictionary = await online_client.call_rpc("game_personal_tower_guard_task_status_v2")
	if generation != personal_wallet_request_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		return
	var data: Dictionary = response.data
	for field in ["enabled","balance","period_start","claimed","qualified_waves_today","reward","attained_rank_index","reward_multiplier"]:
		if not data.has(field):
			return
	personal_server_tower_guard_enabled = bool(data.enabled)
	personal_server_tower_guard_claimed = bool(data.claimed)
	personal_server_tower_guard_qualified_today = maxi(0,int(data.qualified_waves_today))
	personal_server_tower_guard_reward = maxi(0,int(data.reward))
	personal_server_reward_rank_index = clampi(int(data.attained_rank_index),0,10)
	personal_server_reward_multiplier = clampi(int(data.reward_multiplier),1,11)
	personal_server_reward_source = str(data.get("reward_source","highest_server_attained_rank"))
	personal_server_reward_amounts["tower_guard_daily_wave"] = personal_server_tower_guard_reward
	personal_wallet_balance = int(data.balance)
	personal_wallet_balance_fresh = true
	personal_server_tower_guard_status_fresh = true
	update_personal_wallet_hud()

func refresh_personal_coin_hunter_task_status(account_id: String, request_generation: int = -1) -> void:
	personal_server_coin_hunter_status_fresh = false
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	var generation := personal_wallet_request_generation if request_generation < 0 else request_generation
	var response: Dictionary = await online_client.call_rpc("game_personal_coin_hunter_tasks_status_v2")
	if generation != personal_wallet_request_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		return
	var data: Dictionary = response.data
	if not data.has("enabled") or not data.has("balance"):
		return
	personal_server_coin_hunter_enabled = bool(data.enabled)
	personal_server_coin_hunter_runs_today = maxi(0,int(data.get("qualified_runs_today",0)))
	personal_server_coin_hunter_claimed = bool(data.get("claimed",false))
	personal_server_coin_hunter_reward = maxi(0,int(data.get("reward",0)))
	if data.has("attained_rank_index"):
		personal_server_reward_rank_index = clampi(int(data.attained_rank_index),0,10)
		personal_server_reward_multiplier = clampi(int(data.get("reward_multiplier",personal_server_reward_rank_index+1)),1,11)
		personal_server_reward_amounts["coin_hunter_daily_run"] = personal_server_coin_hunter_reward
	personal_wallet_balance = int(data.balance)
	personal_wallet_balance_fresh = true
	personal_server_coin_hunter_status_fresh = true
	update_personal_wallet_hud()

func apply_personal_energy_upgrade_levels(levels: Dictionary) -> bool:
	if not levels.has("energy") or not levels.has("regen"):
		return false
	var energy_level := int(levels.energy)
	var regen_level := int(levels.regen)
	if energy_level < 1 or energy_level > UPGRADE_LIMITS.energy or regen_level < 1 or regen_level > UPGRADE_LIMITS.regen:
		return false
	personal_upgrade_levels = {"energy": energy_level, "regen": regen_level}
	personal_upgrade_levels_fresh = true
	# These are a runtime cache of server-owned levels, never an input to purchase authorization.
	reserve_level = energy_level
	regen = regen_level + 2
	energy = minf(energy, capacity)
	return true

func refresh_personal_energy_upgrade_status(account_id: String) -> void:
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	personal_energy_status_request += 1
	var status_request := personal_energy_status_request
	var snapshot_revision := personal_energy_snapshot_revision
	var response: Dictionary = await online_client.call_rpc("game_personal_energy_upgrade_status_v1")
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or status_request != personal_energy_status_request or snapshot_revision != personal_energy_snapshot_revision:
		return
	if not response.get("ok", false) or not response.get("data") is Dictionary:
		personal_upgrade_levels_fresh = false
		if is_instance_valid(personal_upgrade_status_label):
			personal_upgrade_status_label.text = "Серверные уровни не получены; покупки отключены"
		refresh()
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled", false)) or not data.has("levels") or not data.levels is Dictionary:
		personal_upgrade_levels_fresh = false
		if is_instance_valid(personal_upgrade_status_label):
			personal_upgrade_status_label.text = "Серверные уровни недоступны; покупки отключены"
		refresh()
		return
	if apply_personal_energy_upgrade_levels(data.levels):
		var energy_response: Dictionary = await online_client.call_rpc("game_personal_energy_status_v1")
		if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or status_request != personal_energy_status_request or snapshot_revision != personal_energy_snapshot_revision:
			return
		if not energy_response.get("ok", false) or not energy_response.get("data") is Dictionary:
			personal_energy_fresh = false
			personal_wallet_balance_fresh = false
			personal_wallet_status = "offline_active"
			refresh()
			return
		var energy_data: Dictionary = energy_response.data
		if not bool(energy_data.get("enabled", false)) or int(energy_data.get("balance", -1)) < 0 or not apply_personal_energy_state(energy_data):
			personal_energy_fresh = false
			personal_wallet_balance_fresh = false
			personal_wallet_status = "offline_active"
			refresh()
			return
		personal_wallet_balance = int(energy_data.balance)
		personal_wallet_balance_fresh = true
		personal_wallet_status = "server"
		if is_instance_valid(personal_upgrade_status_label):
			personal_upgrade_status_label.text = "Уровень и списание подтверждаются сервером"
	else:
		personal_upgrade_levels_fresh = false
		if is_instance_valid(personal_upgrade_status_label):
			personal_upgrade_status_label.text = "Ответ сервера содержит неверные уровни; покупки отключены"
			refresh()
	refresh()

func refresh_personal_income_upgrade_status(account_id: String) -> void:
	if personal_income_upgrade_busy or personal_income_upgrade_status_busy:
		return
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	personal_income_upgrade_status_busy = true
	personal_income_upgrade_generation += 1
	var request_generation := personal_income_upgrade_generation
	var response: Dictionary = await online_client.call_rpc("game_personal_income_upgrade_status_v1")
	if request_generation == personal_income_upgrade_generation:
		personal_income_upgrade_status_busy = false
	if request_generation != personal_income_upgrade_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		personal_income_upgrade_fresh = false
		update_personal_wallet_hud()
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled",false)) or str(data.get("source","")) != "server_personal_income_upgrade_v1":
		personal_income_upgrade_fresh = false
		update_personal_wallet_hud()
		return
	var level := int(data.get("level",-1))
	var rate := int(data.get("income_per_hour",-1))
	var balance := int(data.get("balance",-1))
	var claimable := int(data.get("claimable",-1))
	var price := int(data.get("next_price",-1))
	var expected_price := Economy.price(Economy.BASE_PRICES.income,level) if level >= 0 and level < UPGRADE_LIMITS.income else 0
	if level < 0 or level > UPGRADE_LIMITS.income or rate != Economy.stepped_reward(level,5)*3600 or balance < 0 or claimable < 0 or price != expected_price:
		personal_income_upgrade_fresh = false
		update_personal_wallet_hud()
		return
	personal_income_upgrade_level = level
	personal_income_upgrade_rate = rate
	personal_income_upgrade_claimable = claimable
	personal_income_upgrade_price = price
	personal_income_upgrade_fresh = true
	personal_wallet_balance = balance
	personal_wallet_balance_fresh = true
	if claimable > 0 and level > 0:
		personal_income_upgrade_clock = maxf(personal_income_upgrade_clock,30.0)
	update_personal_wallet_hud()
	if current == 7 or current == 3:
		refresh()

func perform_personal_income_upgrade_action(action: String) -> void:
	var account_id := str(online_client.user_id)
	if action not in ["purchase","settle"] or not server_manager_income_active:
		return
	if personal_income_upgrade_busy or personal_income_upgrade_status_busy or not personal_income_upgrade_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh or not personal_upgrade_account_current():
		return
	if action == "purchase" and (personal_income_upgrade_level >= UPGRADE_LIMITS.income or personal_wallet_balance < personal_income_upgrade_price):
		return
	personal_income_upgrade_busy = true
	personal_income_upgrade_generation += 1
	var request_generation := personal_income_upgrade_generation
	var nonce_kind := "income_upgrade_purchase" if action == "purchase" else "income_upgrade_settle"
	var nonce := ensure_personal_upgrade_nonce(account_id,nonce_kind)
	if nonce.is_empty():
		personal_income_upgrade_busy = false
		return
	var response: Dictionary = await online_client.call_rpc("game_personal_income_upgrade_action_v1",{"p_action":action,"p_request":nonce})
	if request_generation != personal_income_upgrade_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	personal_income_upgrade_busy = false
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		personal_income_upgrade_fresh = false
		personal_wallet_balance_fresh = false
		personal_wallet_status = "offline_active"
		update_personal_wallet_hud()
		refresh()
		return
	var data: Dictionary = response.data
	var level := int(data.get("level",-1))
	var rate := int(data.get("income_per_hour",-1))
	var balance := int(data.get("balance",-1))
	var claimable := int(data.get("claimable",-1))
	var price := int(data.get("next_price",-1))
	var expected_price := Economy.price(Economy.BASE_PRICES.income,level) if level >= 0 and level < UPGRADE_LIMITS.income else 0
	if not bool(data.get("enabled",false)) or str(data.get("source","")) != "server_personal_income_upgrade_v1" or level < 0 or level > UPGRADE_LIMITS.income or rate != Economy.stepped_reward(level,5)*3600 or balance < 0 or claimable < 0 or price != expected_price:
		personal_income_upgrade_fresh = false
		personal_wallet_balance_fresh = false
		personal_wallet_status = "offline_active"
		update_personal_wallet_hud()
		refresh()
		return
	personal_income_upgrade_level = level
	personal_income_upgrade_rate = rate
	personal_income_upgrade_claimable = claimable
	personal_income_upgrade_price = price
	personal_income_upgrade_fresh = true
	personal_wallet_balance = balance
	personal_wallet_balance_fresh = true
	personal_wallet_status = "server"
	personal_income_upgrade_clock = 0.0
	clear_personal_upgrade_nonce(account_id,nonce_kind,nonce)
	update_personal_wallet_hud()
	refresh()

func update_personal_income_upgrade_tick(delta: float) -> void:
	if not server_manager_income_active or personal_wallet_status != "server" or not personal_income_upgrade_fresh or personal_income_upgrade_level <= 0 or personal_income_upgrade_busy or personal_income_upgrade_status_busy:
		return
	personal_income_upgrade_clock += delta
	if personal_income_upgrade_clock >= 30.0:
		personal_income_upgrade_clock = 0.0
		call_deferred("perform_personal_income_upgrade_action","settle")

func update_personal_wallet_hud() -> void:
	if is_instance_valid(hud):
		hud.text = personal_wallet_display_text()
	if is_instance_valid(personal_upgrade_status_label) and personal_wallet_blocks_local_economy() and not personal_upgrade_levels_fresh:
		personal_upgrade_status_label.text = "Серверные уровни не загружены; покупки отключены"
	if is_instance_valid(personal_wallet_status_label):
		personal_wallet_status_label.text = personal_wallet_status_text()
		personal_wallet_status_label.add_theme_color_override("font_color", Color("#f0bd72") if personal_wallet_blocks_local_economy() else Color("#9daeb9"))

func load_confirmed_tap_nonce(account_id: String) -> void:
	confirmed_tap_nonce_account = account_id
	confirmed_tap_nonce = ""
	if account_id.is_empty() or VisualPreview.active():
		return
	var config := ConfigFile.new()
	if config.load("user://confirmed_tap_nonce.cfg") == OK:
		confirmed_tap_nonce = str(config.get_value("accounts", account_id, ""))

func save_confirmed_tap_nonce(value: String) -> void:
	if VisualPreview.active() or confirmed_tap_nonce_account.is_empty():
		return
	var config := ConfigFile.new()
	config.load("user://confirmed_tap_nonce.cfg")
	config.set_value("accounts", confirmed_tap_nonce_account, value)
	config.save("user://confirmed_tap_nonce.cfg")

func ensure_confirmed_tap_nonce(account_id: String) -> String:
	if confirmed_tap_nonce_account != account_id:
		load_confirmed_tap_nonce(account_id)
	if confirmed_tap_nonce.is_empty():
		var bytes := Crypto.new().generate_random_bytes(16)
		bytes[6] = (bytes[6] & 15) | 64
		bytes[8] = (bytes[8] & 63) | 128
		var hex := bytes.hex_encode()
		confirmed_tap_nonce = "%s-%s-%s-%s-%s" % [hex.substr(0,8),hex.substr(8,4),hex.substr(12,4),hex.substr(16,4),hex.substr(20)]
		save_confirmed_tap_nonce(confirmed_tap_nonce)
	return confirmed_tap_nonce

const CONFIRMED_TAP_QUEUE_LIMIT := 8
const CONFIRMED_TAP_MIN_SEND_GAP_MS := 225
var confirmed_tap_queue: Array[Vector2] = []
var confirmed_tap_draining := false
var confirmed_tap_next_send_ms := 0

func queue_confirmed_tap(viewport_position: Vector2) -> void:
	if not personal_energy_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		notify("Сначала восстановите связь с серверным кошельком.")
		return
	if confirmed_tap_queue.size() >= CONFIRMED_TAP_QUEUE_LIMIT:
		return
	if effects_enabled and is_instance_valid(tap_reference) and is_instance_valid(tap_btn):
		var hit := viewport_position
		if hit == Vector2.INF:
			hit = tap_btn.get_global_transform_with_canvas()*(tap_btn.size*0.5)
		tap_reference.pulse_medallion(hit)
	confirmed_tap_queue.append(viewport_position)
	if confirmed_tap_draining:
		return
	confirmed_tap_draining = true
	var account := str(online_client.user_id)
	var city_before: String = city
	while not confirmed_tap_queue.is_empty():
		var delay := confirmed_tap_next_send_ms - Time.get_ticks_msec()
		if delay > 0:
			await get_tree().create_timer(float(delay)/1000.0).timeout
		if account != str(online_client.user_id) or city != city_before or not game_unlocked or paused_at > 0 or current != 3:
			break
		if not personal_energy_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
			break
		var point: Vector2 = confirmed_tap_queue.pop_front()
		confirmed_tap_next_send_ms = Time.get_ticks_msec() + CONFIRMED_TAP_MIN_SEND_GAP_MS
		await submit_confirmed_tap(point, true)
		# An uncertain response keeps its original nonce; wait for another deliberate tap.
		if not confirmed_tap_nonce.is_empty():
			break
	confirmed_tap_queue.clear()
	confirmed_tap_draining = false


func submit_confirmed_tap(viewport_position: Vector2 = Vector2.INF, already_pulsed := false) -> void:
	if confirmed_tap_busy:
		return
	var account_id := str(online_client.user_id)
	var city_id := city_server_id(city)
	if not server_manager_income_active or personal_wallet_status != "server" or not personal_wallet_balance_fresh or not personal_energy_fresh:
		notify("Серверный личный кошелёк недоступен. Повторите подключение; локальный баланс не используется.")
		return
	if city_id.is_empty() or account_id != personal_wallet_account_id:
		notify("Не удалось проверить аккаунт и город для серверного тапа.")
		return
	confirmed_tap_busy = true
	var nonce := ensure_confirmed_tap_nonce(account_id)
	var response: Dictionary = await online_client.call_rpc("city_record_confirmed_tap_v3", {"p_city_id":city_id,"p_request":nonce})
	confirmed_tap_busy = false
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	if not response.get("ok", false) or not response.get("data") is Array or response.data.is_empty() or not response.data[0] is Dictionary:
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
		personal_energy_fresh = false
		await refresh_personal_wallet_status(account_id)
		update_personal_wallet_hud()
		notify("Тап не подтверждён сервером. Повторите: запрос сохранён, старый баланс не показан.")
		return
	var result: Dictionary = response.data[0]
	if str(result.get("wallet_path", "")) != "bigint" or not result.has("wallet_balance"):
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
		personal_energy_fresh = false
		await refresh_personal_wallet_status(account_id)
		update_personal_wallet_hud()
		notify("Сервер не подтвердил bigint-кошелёк. Личные монеты не начислены локально.")
		return
	if not result.has("energy") or not result.has("capacity") or not result.has("energy_rate") or not result.has("refill_count") or not result.has("refill_price"):
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
		personal_energy_fresh = false
		update_personal_wallet_hud()
		call_deferred("refresh_personal_wallet_status", account_id)
		return
	personal_wallet_balance = int(result.wallet_balance)
	if server_super_ready and not result.get("replayed",false):
		server_super_balance += 1
	elif result.get("replayed",false):
		refresh_server_super_coins.call_deferred(account_id)
	personal_wallet_balance_fresh = true
	personal_wallet_status = "server"
	# Ignore any older background status response that began before this accepted operation.
	personal_wallet_request_generation += 1
	personal_wallet_status_busy = false
	if not apply_personal_energy_state({"energy":result.energy,"capacity":result.capacity,"rate":result.energy_rate,
		"refill_count":result.refill_count,"refill_price":result.refill_price}):
		personal_energy_fresh = false
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
		return
	check_day()
	taps = int(result.get("taps", taps+1))
	personal_server_confirmed_taps = maxi(personal_server_confirmed_taps, taps)
	personal_ordinary_manager_confirmed_taps = maxi(personal_ordinary_manager_confirmed_taps, taps)
	if server_manager_income_active and not personal_server_tap_achievements_fresh:
		call_deferred("refresh_personal_tap_achievements_status", account_id)
	daily_taps += 1
	weekly_taps += 1
	combo = mini(50, combo+1) if Time.get_ticks_msec()-last_tap_ms < 700 else 1
	last_tap_ms = Time.get_ticks_msec()
	confirmed_tap_nonce = ""
	save_confirmed_tap_nonce("")
	if effects_enabled:
		var tap_position := viewport_position
		if tap_position == Vector2.INF and is_instance_valid(tap_btn):
			tap_position = tap_btn.get_global_transform_with_canvas()*(tap_btn.size*0.5)
		if is_instance_valid(tap_reference):
			tap_reference.show_tap_feedback(tap_position, 20, false, not already_pulsed)
		if is_instance_valid(tap_sparks):
			tap_sparks.burst(false)
	refresh()

func manager_hire_cost() -> int:
	if managers == 0:
		return 0
	return Economy.price(3600 * Economy.manager_rate(manager_level), managers - 1)

func manager_training_cost() -> int:
	var gain := Economy.manager_rate(manager_level + 1) - Economy.manager_rate(manager_level)
	return Economy.price(3600 * maxi(managers, 1) * gain, manager_level - 1)

func development_income_per_hour() -> int:
	var total := 0
	for i in range(development_levels.size()):
		total += Economy.development_rate(i, development_levels[i])
	return total

func display_hourly_income() -> String:
	if not personal_wallet_blocks_local_economy():
		return "+"+format_number(total_income_per_hour())
	if personal_wallet_status != "server" or not personal_income_upgrade_fresh or not personal_ordinary_manager_fresh:
		return "—"
	return "+"+format_number(personal_income_upgrade_rate+personal_ordinary_manager_hourly_rate)

func total_income_per_hour() -> int:
	return passive_income() * 3600 + development_income_per_hour()

func rank_progress_values(index: int) -> Array:
	if index + 1 >= PlayerRanks.THRESHOLDS.size():
		return [1, 1]
	var threshold: int = PlayerRanks.THRESHOLDS[index + 1]
	return [clampi(personal_wallet_current_balance(),0,threshold),threshold]

func personal_wallet_current_balance() -> int:
	if personal_wallet_status == "local":
		return coins
	if personal_wallet_status == "server" and personal_wallet_balance_fresh:
		return personal_wallet_balance
	return 0

func personal_wallet_current_rank() -> int:
	var current_rank := PlayerRanks.index_for(personal_wallet_current_balance())
	if personal_wallet_status == "local":
		return maxi(current_rank, earned_rank)
	return current_rank

func offline_development_reward(seconds: int) -> int:
	return floori(float(seconds) * float(development_income_per_hour()) / 3600.0)

func stage_goal() -> int:
	return stage*stage*2500

func boost_cost() -> int:
	if server_manager_income_active:
		return personal_server_boost_cost
	return Economy.tap_value(power) * 24

func activate_boost():
	if server_manager_income_active:
		await activate_personal_server_tap_boost()
		return
	if reject_local_personal_transaction("Покупка ускорения за локальные монеты"):
		return
	if int(Time.get_unix_time_from_system()) < boost_until:
		notify("Ускорение уже активно")
		return
	var cost := boost_cost()
	if coins < cost:
		notify("Нужно %s монет" % format_number(cost))
		return
	check_day()
	coins -= cost
	daily_spent += cost
	total_spent += cost
	boost_until = int(Time.get_unix_time_from_system())+BOOST_DURATION_SECONDS
	daily_boosts += 1
	save_game()
	notify("Двойная награда активирована")
	refresh()

func activate_personal_server_tap_boost() -> void:
	var account_id := str(online_client.user_id)
	if personal_wallet_status != "server" or not personal_wallet_balance_fresh or not personal_energy_fresh or not personal_server_boost_fresh or account_id != personal_wallet_account_id:
		return
	if boost_until > int(Time.get_unix_time_from_system()) or personal_server_boost_cost <= 0 or personal_wallet_balance < personal_server_boost_cost:
		return
	var nonce := ensure_personal_upgrade_nonce(account_id, "tap_boost")
	var response: Dictionary = await online_client.call_rpc("game_personal_tap_boost_v1", {"p_request":nonce})
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	if not response.get("ok", false) or not response.get("data") is Dictionary:
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
		personal_energy_fresh = false
		personal_server_boost_fresh = false
		update_personal_wallet_hud()
		refresh()
		await refresh_personal_wallet_status(account_id)
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled", false)) or not data.has("balance") or not data.has("boost_active") or not apply_personal_energy_state(data):
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
		personal_energy_fresh = false
		personal_server_boost_fresh = false
		refresh()
		return
	personal_wallet_balance = int(data.balance)
	personal_wallet_balance_fresh = true
	personal_wallet_status = "server"
	clear_personal_upgrade_nonce(account_id, "tap_boost", nonce)
	update_personal_wallet_hud()
	refresh()

func stage_texture(index: int = 0, target_city: String = "") -> Texture2D:
	var number = clampi(stage if index == 0 else index,1,20)
	var city_name = city if target_city.is_empty() else target_city
	var panorama := load(REDESIGN_ASSETS+"city_panoramas/%s.webp" % city_server_id(city_name)) as Texture2D
	var layer := load(REDESIGN_ASSETS+"restoration_layers/stage_%02d.webp" % number) as Texture2D
	var scene := panorama.get_image()
	var foreground := layer.get_image()
	scene.convert(Image.FORMAT_RGBA8)
	foreground.convert(Image.FORMAT_RGBA8)
	scene.blend_rect(foreground,Rect2i(Vector2i.ZERO,foreground.get_size()),Vector2i(120,scene.get_height()-foreground.get_height()))
	return ImageTexture.create_from_image(scene)

func city_page():
	if preview_stage < 1:
		preview_stage = stage
	var title_panel = PanelContainer.new()
	title_panel.name = "CityStagePlaque"
	title_panel.add_theme_stylebox_override("panel",reference_frame("header_frame") if theme_index == 0 else ornate_style())
	body.add_child(title_panel)
	title_panel.add_child(display_label(city.to_upper(),27,GOLD))
	var stage_frame = PanelContainer.new()
	stage_frame.name = "CityLandscapeFrame"
	stage_frame.add_theme_stylebox_override("panel",ChatArt.surface("frame") if theme_index == 0 else ornate_style())
	body.add_child(stage_frame)
	var scene = VBoxContainer.new()
	scene.add_theme_constant_override("separation",0)
	stage_frame.add_child(scene)
	var art = TextureRect.new()
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var stage_art = stage_texture(preview_stage)
	var crop = AtlasTexture.new()
	crop.atlas = stage_art
	var art_size = stage_art.get_size()
	crop.region = Rect2(0,art_size.y*0.04,art_size.x,art_size.y*0.96)
	art.texture = crop
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size.y = clampf(size.y*0.29,220,360)
	scene.add_child(art)
	var stage_name = display_label(("ЭТАП %d / 20  •  %s" % [preview_stage,STAGES[preview_stage-1]]).to_upper(),19,GOLD)
	scene.add_child(stage_name)
	if preview_stage > stage:
		scene.add_child(label("Предпросмотр • этап ещё закрыт",16,Color("#d4c3a0")))
	var stage_row = HBoxContainer.new()
	stage_row.add_theme_constant_override("separation",6)
	body.add_child(stage_row)
	var previous = button("‹",preview_city.bind(-1),106,28)
	previous.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	previous.custom_minimum_size.x = 40
	previous.disabled = preview_stage <= 1
	if theme_index == 0:
		ChatArt.decorate(previous)
	stage_row.add_child(previous)
	var start = clampi(preview_stage-1,1,18)
	for index in range(start,start+3):
		var tile = button(str(index),select_preview.bind(index),106,18)
		tile.clip_text = true
		tile.icon = load(REDESIGN_ASSETS+"map_markers/stage_%02d.webp" % index)
		tile.expand_icon = true
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		tile.add_theme_constant_override("icon_max_width",110)
		ChatArt.decorate(tile,"gold" if index == preview_stage else "dark")
		stage_row.add_child(tile)
	var next = button("›",preview_city.bind(1),106,28)
	next.size_flags_horizontal = Control.SIZE_SHRINK_END
	next.custom_minimum_size.x = 40
	next.disabled = preview_stage >= 20
	if theme_index == 0:
		ChatArt.decorate(next)
	stage_row.add_child(next)
	var invest_btn = game_button("ОТКРЫТЬ СТРОИТЕЛЬСТВО","city",building_page,64,21,true)
	invest_btn.name = "BuildingPicker"
	body.add_child(invest_btn)
	var progress_card = card("ВКЛАД В ВОЗРОЖДЕНИЕ",format_number(contribution)+" личных монет")
	progress_card.name = "CityContributionPanel"
	server_progress_label = label("",18,GOLD)
	progress_card.add_child(server_progress_label)
	update_server_progress_label()
	refresh_server_city()
	stage_label = label("",20,GOLD)
	progress_card.add_child(stage_label)
	stage_meter = ProgressBar.new()
	stage_meter.max_value = 100
	stage_meter.custom_minimum_size.y = 20
	stage_meter.add_theme_stylebox_override("fill",style(Color("#36bd72"),8,0))
	progress_card.add_child(stage_meter)
	var stat_row = HBoxContainer.new()
	stat_row.add_theme_constant_override("separation",6)
	body.add_child(stat_row)
	for stat in [["ДОХОД", "+%d/с" % building_income],["ПОСТРОЕК", "%d / 100" % buildings.size()],["ЭТАП", "%d / 20" % stage]]:
		var chip = PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_stylebox_override("panel",ChatArt.surface("bubble") if theme_index == 0 else style(Color("#082721"),14,1))
		stat_row.add_child(chip)
		var chip_text = VBoxContainer.new()
		chip.add_child(chip_text)
		chip_text.add_child(label(stat[0],13,GOLD))
		chip_text.add_child(display_label(stat[1],19,Color.WHITE))
	body.add_child(game_button("ЧАТ ГОРОДА","chat",online_page.bind("chat_rooms"),54,17))
	body.add_child(display_label("НАГРАДЫ ЗА ЭТАПЫ",22,GOLD))
	var rewards = GridContainer.new()
	rewards.columns = 2
	body.add_child(rewards)
	for milestone in [5,10,15,20]:
		var status = "Получено" if milestone in milestones else ("Забрать" if stage >= milestone else "Закрыто")
		var reward_button = game_button("Этап %d\n%s • %d" % [milestone,status,milestone*1000],"gift",claim_milestone.bind(milestone),100,18,stage >= milestone and milestone not in milestones)
		reward_button.disabled = stage < milestone or milestone in milestones
		if stage >= milestone and milestone not in milestones:
			add_reward_dot(reward_button,true,13.0,8.0,6.0)
		rewards.add_child(reward_button)
	body.add_child(game_button("Все этапы","city",stage_list_page,68,20))
	body.add_child(game_button("Переезд в другой город","pin",transfer_page,68,20))

func select_preview(index: int):
	preview_stage = clampi(index,1,20)
	clear()
	city_page()
	refresh()

func stage_list_page():
	clear()
	for k in range(20):
		body.add_child(button("%02d • %s • %s" % [k+1,STAGES[k],"Завершено" if k+1 < stage else ("Текущий" if k+1 == stage else "Закрыто")],select_preview.bind(k+1),65,20))


func preview_city(direction: int):
	preview_stage = clampi(preview_stage+direction,1,20)
	clear()
	city_page()
	refresh()

func claim_milestone(goal: int):
	if reject_local_personal_transaction("Milestone coin reward"):
		return
	if stage < goal or goal in milestones or goal not in [5,10,15,20]:
		return
	milestones.append(goal)
	credit_coins(goal*1000)
	save_game()
	show_screen(1)

func development_building_page():
	set_header_visible(true)
	clear()
	body.add_theme_constant_override("separation",13)
	upgrade_bold.font_names = PackedStringArray(["Segoe UI","Roboto","Noto Sans","DejaVu Sans"])
	upgrade_bold.font_weight = 700
	var title := upgrade_heading("Улучшения",40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	body.add_child(label("Прокачивайте параметры и увеличивайте доход",21,Color("#bfc1cc")))
	add_upgrade_tabs("Строительство")
	development_upgrade_cards()


var city_snapshots = preload("res://online/read_snapshots.gd").new()

func city_snapshot_scope() -> String:
	var account := str(online_client.user_id)
	return "" if account.is_empty() else JSON.stringify([account, city])

func city_snapshot(method: String) -> Dictionary:
	city_snapshots.for_scope(city_snapshot_scope())
	return city_snapshots.peek(method)

func city_snapshot_fresh(method: String) -> bool:
	city_snapshots.for_scope(city_snapshot_scope())
	return city_snapshots.fresh(method)

func read_city_snapshot(method: String, force := false) -> Dictionary:
	var scope := city_snapshot_scope()
	city_snapshots.for_scope(scope)
	var same_scope := func() -> bool: return is_inside_tree() and city_snapshot_scope() == scope
	return await city_snapshots.read(method, online_client.call_rpc, same_scope, force)

func clear_city_snapshots() -> void:
	city_snapshots.invalidate()


func open_construction_page(initial: String = "shift") -> void:
	set_header_visible(true)
	clear()
	body.add_theme_constant_override("separation", 10)
	var page := ConstructionPage.new()
	page.game = self
	page.screen = initial
	body.add_child(page)
	page_back_action = page.back_to_plan
	page.render()

func open_chest_page() -> void:
	remove_shop_backdrop_blur()
	shop_screen_open = false
	current = 2
	clear()
	set_header_visible(true)
	update_navigation_bounds()
	body.add_theme_constant_override("separation", 12)
	var page := ChestPage.new()
	page.name = "PersonalChestPage"
	page.game = self
	body.add_child(page)
	page_back_action = show_screen.bind(2)

func purchase_construction_specialist(id: int, expected_level: int, expected_price: int) -> void:
	if not game_unlocked or transfer_busy or ConstructionRules.manager_stage(id) < 0:
		return
	if reject_local_personal_transaction("Локальная покупка специалиста"):
		return
	var current_level := ConstructionRules.level(construction_state, id)
	var price := ConstructionRules.hire_price(construction_state.specialists.size() + int(managers)) if current_level == 0 else ConstructionRules.next_upgrade_price(id, current_level)
	if expected_level != current_level or expected_price != price or price < 0:
		notify("Цена или уровень изменились. Проверьте предложение.")
		return
	if current_level > 0 and current_level >= ConstructionRules.rank_cap(coins):
		notify("Улучшение недоступно при текущем звании.")
		return
	if coins < price:
		notify("Недостаточно личных монет.")
		return
	check_day()
	coins -= price
	daily_spent += price
	total_spent += price
	construction_state.specialists[str(id)] = current_level + 1
	save_game()

func construction_offline_income(seconds: int) -> int:
	if seconds <= 0:
		return 0
	var now := int(Time.get_unix_time_from_system())
	var reward := seconds * passive_income()
	if not server_manager_income_active:
		reward += ConstructionRules.completed_during_absence_income(construction_state, now - seconds, seconds)
	ConstructionRules.advance_owned(construction_state, now)
	return reward

func building_page(from_upgrades: bool = false):
	building_page_legacy(from_upgrades)

func building_page_legacy(from_upgrades: bool = false):
	set_header_visible(true)
	clear()
	body.add_theme_constant_override("separation",10)
	var page_title := upgrade_heading("Улучшения" if from_upgrades else "Строительство",40 if from_upgrades else 38)
	page_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(page_title)
	if from_upgrades:
		body.add_child(label("Развивайте город и увеличивайте доход",21,Color("#bfc1cc")))
		var tabs_gap := Control.new()
		tabs_gap.custom_minimum_size.y = 8
		tabs_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(tabs_gap)
		add_upgrade_tabs("Строительство")
		var cards_gap := Control.new()
		cards_gap.custom_minimum_size.y = 16
		cards_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(cards_gap)
		development_upgrade_cards()
		return
	body.add_child(label("Развивайте районы и восстанавливайте город",19,Color("#bfc1cc")))
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation",8)
	body.add_child(tabs)
	var previous = game_button("‹","pin",change_group.bind(-1),50,22)
	previous.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	previous.custom_minimum_size.x = 64
	previous.disabled = building_group == 0
	tabs.add_child(previous)
	var district = display_label("РАЙОН %d / 10" % (building_group+1),21,GOLD)
	district.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	district.autowrap_mode = TextServer.AUTOWRAP_OFF
	tabs.add_child(district)
	var next = game_button("›","pin",change_group.bind(1),50,22)
	next.size_flags_horizontal = Control.SIZE_SHRINK_END
	next.custom_minimum_size.x = 64
	next.disabled = building_group == 9
	tabs.add_child(next)
	var complete = 0
	var levels = 0
	for i in range(building_group*10,building_group*10+10):
		var lv = int(buildings.get(str(i),0))
		levels += lv
		if lv > 0:
			complete += 1
	var district_panel = PanelContainer.new()
	district_panel.name = "DistrictProgressPanel"
	district_panel.custom_minimum_size.y = 92
	district_panel.add_theme_stylebox_override("panel",NavigationArt.panel(true))
	body.add_child(district_panel)
	var district_summary = VBoxContainer.new()
	district_summary.add_theme_constant_override("separation",5)
	district_panel.add_child(district_summary)
	district_summary.add_child(label("РАЗВИТИЕ РАЙОНА",15,Color("#f4bd45")))
	district_summary.add_child(display_label("Объектов %d / 10  ·  уровней %d / 100" % [complete,levels],17,Color.WHITE))
	var district_income = ProgressBar.new()
	district_income.max_value = 100
	district_income.value = levels
	district_income.show_percentage = false
	district_income.custom_minimum_size.y = 10
	district_income.add_theme_stylebox_override("fill",style(Color("#9b69eb"),5,0))
	district_income.add_theme_stylebox_override("background",style(Color("#39404d"),5,0))
	district_summary.add_child(district_income)
	for i in range(building_group*10,building_group*10+10):
		var key = str(i)
		var lv = int(buildings.get(key,0))
		var panel = PanelContainer.new()
		panel.add_theme_stylebox_override("panel",NavigationArt.panel(true))
		panel.custom_minimum_size.y = 128
		body.add_child(panel)
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		panel.add_child(row)
		var picture = TextureRect.new()
		if CONSTRUCTION_CELLS.has(i%10):
			var thumbnail := AtlasTexture.new()
			thumbnail.atlas = CONSTRUCTION_ART
			thumbnail.region = Rect2(Vector2(CONSTRUCTION_CELLS[i%10])*192,Vector2(192,192))
			thumbnail.filter_clip = true
			picture.texture = thumbnail
		else:
			picture.texture = IconArt.badge(load(REDESIGN_ASSETS+"icons/build.svg"))
		picture.custom_minimum_size = Vector2(76,82)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(picture)
		var v = VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(v)
		var building_title = display_label(BUILDING_TYPES[i%10],18,GOLD)
		building_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(building_title)
		var details = label("%.0f%%  ·  Ур. %d / 10  ·  +%d/с" % [building_completion(key),lv,Economy.stepped_reward(lv, 5)],14,Color("#bfc1cc"))
		details.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(details)
		var p = ProgressBar.new()
		p.max_value = 100
		p.value = building_completion(key)
		p.show_percentage = false
		p.custom_minimum_size.y = 8
		p.add_theme_stylebox_override("fill",style(Color("#9b69eb"),5,0))
		p.add_theme_stylebox_override("background",style(Color("#39404d"),5,0))
		v.add_child(p)
		var btn = game_button("В ТАПАЛКУ" if key == selected_building else "ВЫБРАТЬ","city",select_building.bind(key),38,14,key == selected_building)
		btn.name = "SelectBuilding"+key
		var btn_style := upgrade_gold_button() if key == selected_building else NavigationArt.panel(true)
		for state in ["normal","hover","pressed"]:
			btn.add_theme_stylebox_override(state,btn_style)
		btn.add_theme_color_override("font_color",Color("#251a05") if key == selected_building else Color("#d7d4df"))
		v.add_child(btn)

func development_upgrade_cards():
	var names := ["Строительная база", "Восстановление мечети", "Инфраструктура", "Благоустройство"]
	var details := ["Ускоряет восстановление городских объектов", "Главный символ города", "Дороги, связь и благоустройство", "Парки, освещение и зоны отдыха"]
	var atlas_cells := [0, 5, 4, 2]
	for index in range(names.size()):
		var level := development_levels[index]
		var panel := PanelContainer.new()
		panel.custom_minimum_size.y = 178
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", NavigationArt.panel(true))
		body.add_child(panel)
		var content := VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 5)
		panel.add_child(content)
		var main_row := HBoxContainer.new()
		main_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		main_row.add_theme_constant_override("separation", 9)
		content.add_child(main_row)
		var image := TextureRect.new()
		var thumbnail := AtlasTexture.new()
		thumbnail.atlas = CONSTRUCTION_ART
		thumbnail.region = Rect2(Vector2(CONSTRUCTION_CELLS[atlas_cells[index]]) * 192, Vector2(192, 192))
		thumbnail.filter_clip = true
		image.texture = thumbnail
		image.custom_minimum_size = Vector2(76, 76)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		main_row.add_child(image)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		main_row.add_child(info)
		info.add_child(upgrade_heading(names[index], 27))
		var detail := label(details[index], 20, Color("#dbe3eb"))
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(detail)
		var income_row := HBoxContainer.new()
		income_row.add_theme_constant_override("separation", 5)
		info.add_child(income_row)
		var income_icon := texture_view(REDESIGN_ASSETS + "icons/income.svg", Vector2(24, 24))
		income_icon.modulate = Color("#42ec69")
		income_row.add_child(income_icon)
		var income_preview := value_preview(Economy.development_rate(index, level), Economy.development_rate(index, mini(10, level + 1)), "монет/ч")
		var income_text := label(income_preview, 21, Color("#82f493"))
		income_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		income_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		income_text.autowrap_mode = TextServer.AUTOWRAP_OFF
		income_text.clip_text = true
		income_row.add_child(income_text)
		var progress_row := HBoxContainer.new()
		progress_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		progress_row.add_theme_constant_override("separation", 7)
		content.add_child(progress_row)
		var level_label := label("Ур. %d" % level, 18, Color.WHITE)
		level_label.custom_minimum_size.x = 62
		progress_row.add_child(level_label)
		var progress := ProgressBar.new()
		progress.max_value = 10
		progress.value = level
		progress.show_percentage = false
		progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		progress.custom_minimum_size.y = 13
		progress.add_theme_stylebox_override("fill", style(Color("#36e75c"), 6, 0))
		progress.add_theme_stylebox_override("background", style(Color("#39404d"), 6, 0))
		progress_row.add_child(progress)
		var action_row := HBoxContainer.new()
		action_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_row.add_theme_constant_override("separation", 8)
		content.add_child(action_row)
		var next_cost := development_cost(index)
		var price := HBoxContainer.new()
		price.alignment = BoxContainer.ALIGNMENT_BEGIN
		price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_row.add_child(price)
		if level < 10:
			price.add_child(texture_view(REDESIGN_ASSETS + "icons/coin.svg", Vector2(24, 24)))
		var amount := upgrade_heading("Максимум" if level >= 10 else format_number(next_cost), 23)
		amount.autowrap_mode = TextServer.AUTOWRAP_OFF
		price.add_child(amount)
		var purchase := button("Улучшить", purchase_development.bind(index), 48, 21)
		purchase.name = "DevelopmentPurchase%d" % index
		development_purchase_buttons[index] = purchase
		purchase.size_flags_horizontal = Control.SIZE_SHRINK_END
		purchase.custom_minimum_size.x = 150
		var green := StyleBoxFlat.new()
		green.bg_color = Color("#39e75b")
		green.border_color = Color("#8aff93")
		green.set_border_width_all(1)
		green.set_corner_radius_all(20)
		green.content_margin_left = 7
		green.content_margin_right = 7
		for state in ["normal", "hover", "pressed"]:
			purchase.add_theme_stylebox_override(state, green)
		purchase.add_theme_color_override("font_color", Color("#09230e"))
		purchase.disabled = level >= 10 or coins < next_cost
		action_row.add_child(purchase)

func development_cost(index: int) -> int:
	return Economy.price(Economy.DEVELOPMENT_COSTS[index], development_levels[index])

func purchase_development(index: int):
	if index < 0 or index >= development_levels.size() or development_levels[index] >= 10:
		return
	if reject_local_personal_transaction("Локальное улучшение дохода"):
		return
	var cost := development_cost(index)
	if coins < cost:
		notify("Недостаточно монет")
		return
	check_day()
	coins -= cost
	daily_spent += cost
	total_spent += cost
	development_levels[index] += 1
	save_game()
	building_page()
	refresh()


func change_group(direction: int):
	building_group = clampi(building_group+direction,0,9)
	building_page()

func show_building_picker():
	show_screen(1)
	building_page()

func valid_building(key: String) -> bool:
	return key.is_valid_int() and str(int(key)) == key and int(key) >= 0 and int(key) < 100

func building_name(key: String) -> String:
	return "%s • район %d" % [BUILDING_TYPES[int(key)%10],1+floori(float(int(key))/10)]

func building_level(key: String) -> int:
	return clampi(int(buildings.get(key,0)),0,10)

func building_stage_cost(key: String) -> int:
	return Economy.price(250, building_level(key))

func funded_building(key: String) -> int:
	return clampi(int(building_funds.get(key,0)),0,building_stage_cost(key)-1)

func building_completion(key: String) -> float:
	var level = building_level(key)
	if level >= 10:
		return 100
	return 10.0*(level+float(funded_building(key))/building_stage_cost(key))

func next_building_payment(key: String) -> int:
	if not valid_building(key) or building_level(key) >= 10:
		return 0
	return mini(mini(super_coins,BUILDING_PAYMENT),building_stage_cost(key)-funded_building(key))

func select_building(key: String):
	if not valid_building(key):
		return
	selected_building = key
	save_game()
	show_screen(3)

func fund_selected_building():
	var key = selected_building
	var amount = next_building_payment(key)
	if amount <= 0 or transfer_busy or not game_unlocked:
		return
	check_day()
	super_coins -= amount
	contribution += amount
	daily_contributions += 1
	var funded = funded_building(key)+amount
	if funded >= building_stage_cost(key):
		var old_level := building_level(key)
		buildings[key] = old_level + 1
		building_funds.erase(key)
		building_income += Economy.stepped_reward(old_level + 1, 5) - Economy.stepped_reward(old_level, 5)
		daily_builds += 1
	else:
		building_funds[key] = funded
	advance()
	save_game()
	refresh()

var map_city_rows: Dictionary = {}
var map_request_serial: int = 0

func map_city_level(city_name: String, row: Dictionary = {}) -> int:
	var record: Dictionary = row if not row.is_empty() else map_city_rows.get(city_name,{})
	var level = clampi(int(record.get("city_level",1)),1,20)
	# Show local stage progress immediately for the player's city.
	if city_name == city:
		level = maxi(level,stage)
	return clampi(level,1,20)

func map_page():
	var city_links := HBoxContainer.new()
	body.add_child(city_links)
	var my_city := game_button("Мой город","city",show_screen.bind(1),56,20)
	my_city.name = "MyCityShortcut"
	city_links.add_child(my_city)
	city_links.add_child(game_button("Рейтинг","trophy",show_screen.bind(4),56,20))
	selected_map_city = ""
	var map_path = "res://ui/region_map.webp" if ResourceLoader.exists("res://ui/region_map.webp") else "res://ui/region_scheme.svg"
	var terrain = texture_view(map_path,Vector2.ZERO)
	var viewport = ScrollContainer.new()
	viewport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	viewport.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	viewport.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(viewport)
	var map_area = Control.new()
	var ratio = 1.0
	if terrain.texture != null:
		ratio = float(terrain.texture.get_height()) / maxf(1.0,float(terrain.texture.get_width()))
	var base_width = maxf(320.0,get_viewport_rect().size.x - 48.0)
	map_area.custom_minimum_size = Vector2(base_width,base_width * ratio)
	map_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewport.custom_minimum_size.y = map_area.custom_minimum_size.y
	viewport.add_child(map_area)
	terrain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	terrain.stretch_mode = TextureRect.STRETCH_SCALE
	terrain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_area.add_child(terrain)
	terrain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Approximate west/east and north/south ordering, not a survey map.
	var coords = {"Грозный":Vector2(0.48,0.39),"Урус-Мартан":Vector2(0.38,0.65),"Аргун":Vector2(0.61,0.48),"Гудермес":Vector2(0.70,0.24),"Шали":Vector2(0.64,0.73),"Ачхой-Мартан":Vector2(0.23,0.56),"Курчалой":Vector2(0.81,0.59),"Серноводское":Vector2(0.18,0.33),"Шатой":Vector2(0.45,0.83),"Ойсхара":Vector2(0.83,0.40)}
	var markers: Dictionary = {}
	for i in range(CITIES.size()):
		var n: String = CITIES[i]
		var point: Vector2 = coords.get(n,Vector2(0.5,0.5))
		var marker = Control.new()
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map_area.add_child(marker)
		var place = func():
			var w = map_area.size.x
			marker.size = Vector2(w * 0.19,w * 0.155)
			marker.position = map_area.size * point - marker.size * Vector2(0.5,0.85)
		map_area.resized.connect(place)
		place.call()
		var art = TextureRect.new()
		art.name = "MapCityArt_"+city_server_id(n)
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.anchor_bottom = 0.68
		var cached: Dictionary = map_city_rows.get(n,{})
		var city_level = map_city_level(n,cached)
		art.texture = map_city_texture(n,city_level)
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture = trim_map_texture(art.texture)
		var plaque = Button.new()
		plaque.name = "MapCityButton%d" % i
		plaque.text = n+" · Ур. "+str(city_level)
		plaque.add_theme_font_override("font",shop_font(true))
		plaque.add_theme_font_size_override("font_size",12)
		plaque.add_theme_color_override("font_color",Color("#f5ead0"))
		plaque.add_theme_constant_override("outline_size",2)
		plaque.add_theme_color_override("font_outline_color",Color("#071b15"))
		for state in ["normal","hover","pressed","disabled","focus"]:
			plaque.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		plaque.clip_text = true
		wire_button_feedback(plaque)
		plaque.pressed.connect(map_detail.bind(n),CONNECT_DEFERRED)
		marker.add_child(plaque)
		plaque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		plaque.anchor_top = 0.68
		plaque.z_index = 2
		var hit = Button.new()
		hit.flat = true
		wire_button_feedback(hit)
		hit.pressed.connect(map_detail.bind(n),CONNECT_DEFERRED)
		marker.add_child(hit)
		hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hit.anchor_bottom = 0.68
		markers[n] = {"art":art,"plaque":plaque}
	var status_panel = PanelContainer.new()
	status_panel.name = "MapProgressPlaque"
	status_panel.theme = preload("res://ui/visual_refresh/theme.tres")
	status_panel.add_theme_stylebox_override("panel",profile_card_style())
	body.add_child(status_panel)
	var status = label("ПРЕДПРОСМОТР • ТЕСТОВЫЕ УРОВНИ" if VisualPreview.active() else "ЗАГРУЗКА ОБЩЕГО ПРОГРЕССА…",15,GOLD)
	status.name = "MapProgressStatus"
	status_panel.add_child(status)
	if VisualPreview.active():
		status.text = "ПРЕДПРОСМОТР • УРОВЕНЬ %d / 20" % map_city_level(city)
		return
	map_request_serial += 1
	var serial = map_request_serial
	while is_instance_valid(map_area) and map_area.is_inside_tree() and serial == map_request_serial:
		var result = await online_client.call_rpc("city_leaderboard",{},false)
		if not is_instance_valid(map_area) or not map_area.is_inside_tree() or serial != map_request_serial:
			return
		if result.ok and result.data is Array:
			map_city_rows.clear()
			var rank = 0
			for row in result.data:
				rank += 1
				var entry: Dictionary = row.duplicate()
				entry["rank"] = rank
				map_city_rows[str(row.city_name)] = entry
				if str(row.city_name) == city:
					server_city_level = clampi(int(entry.get("city_level",1)),1,20)
					server_city_points = int(entry.get("total_contribution",0))
			for n in markers:
				var entry: Dictionary = map_city_rows.get(n,{})
				var level = map_city_level(n,entry)
				markers[n]["plaque"].text = n+" · Ур. "+(str(level) if not entry.is_empty() else "—")
				markers[n]["art"].texture = trim_map_texture(map_city_texture(n,level))
			status.text = "Общий прогресс • обновляется автоматически"
		else:
			status.text = "Нет связи с сервером • повторяем проверку"
		await get_tree().create_timer(15.0).timeout

func trim_map_texture(texture: Texture2D) -> Texture2D:
	if texture == null:
		return texture
	var im = texture.get_image()
	if im == null or im.is_empty():
		return texture
	var bounds = im.get_used_rect()
	if bounds.size.x <= 0 or bounds.size.y <= 0:
		return texture
	var cropped = AtlasTexture.new()
	cropped.atlas = texture
	cropped.region = Rect2(bounds)
	return cropped

func map_city_texture(_city_name: String, level: int) -> Texture2D:
	return load(REDESIGN_ASSETS+"map_markers/stage_%02d.webp" % clampi(level,1,20))

func map_detail_texture(n: String, level: int) -> Texture2D:
	return stage_texture(level,n)

func map_detail(n: String):
	map_request_serial += 1
	var serial = map_request_serial
	selected_map_city = n
	clear()
	var entry: Dictionary = map_city_rows.get(n,{})
	var level = map_city_level(n,entry)
	var title_panel = PanelContainer.new()
	title_panel.name = "CityDetailPlaque"
	title_panel.add_theme_stylebox_override("panel",reference_frame("header_frame") if theme_index == 0 else ornate_style())
	body.add_child(title_panel)
	title_panel.add_child(display_label(n.to_upper(),26,GOLD))
	var hero = PanelContainer.new()
	hero.name = "CityDetailLandscapeFrame"
	hero.add_theme_stylebox_override("panel",ChatArt.surface("frame") if theme_index == 0 else ornate_style())
	body.add_child(hero)
	var art = TextureRect.new()
	art.name = "CityDetailLandscape"
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size.y = clampf(size.y * 0.29,220.0,360.0)
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.add_child(art)
	art.texture = map_detail_texture(n,level)
	var stage_plaque = PanelContainer.new()
	stage_plaque.add_theme_stylebox_override("panel",ChatArt.surface("dark") if theme_index == 0 else style(Color("#071b18"),15,1))
	body.add_child(stage_plaque)
	var title_text = "ЗАГРУЗКА ЭТАПА…" if entry.is_empty() else ("ЭТАП %d / 20  •  %s" % [level,STAGES[level-1]]).to_upper()
	var title = display_label(title_text,19,GOLD)
	title.name = "CityDetailStage"
	stage_plaque.add_child(title)
	var stats_grid = GridContainer.new()
	stats_grid.name = "CityDetailStats"
	stats_grid.columns = 2
	stats_grid.add_theme_constant_override("h_separation",8)
	stats_grid.add_theme_constant_override("v_separation",6)
	body.add_child(stats_grid)
	var stat_values: Array[Label] = []
	var initial_values = ["—", "—", "—", "…"] if entry.is_empty() else [str(entry.get("rank","—")),str(entry.get("member_count","—")),format_number(int(entry.get("total_contribution",0))),str(entry.get("online_count","—"))]
	for stat_index in range(4):
		var card = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel",ChatArt.surface("bubble") if theme_index == 0 else style(Color("#0b2923"),13,1))
		stats_grid.add_child(card)
		var column = VBoxContainer.new()
		column.add_theme_constant_override("separation",1)
		card.add_child(column)
		column.add_child(label(["МЕСТО", "ЖИТЕЛИ", "БАЛЛЫ", "ОНЛАЙН"][stat_index],12,GOLD))
		var value_label = display_label(initial_values[stat_index],18,Color.WHITE)
		column.add_child(value_label)
		stat_values.append(value_label)
	var stats_status = label("Проверяем данные города…" if entry.is_empty() else "Данные рейтинга",14,Color("#b5c7b9"))
	stats_status.name = "CityDetailConnectionStatus"
	body.add_child(stats_status)
	if n == city:
		body.add_child(game_button("ОТКРЫТЬ СТРОИТЕЛЬСТВО","city",show_screen.bind(1),60,19,true))
	else:
		body.add_child(game_button("ВЫБРАТЬ ЭТОТ ГОРОД","pin",transfer_page.bind(n),60,19,true))
	if VisualPreview.active():
		title.text = "ПРЕДПРОСМОТР ЭТАПА %d / 20" % level
		stats_status.text = "ТЕСТОВЫЙ ЭКРАН  •  ДАННЫЕ СЕРВЕРА ОТКЛЮЧЕНЫ"
		return
	var result = await online_client.call_rpc("city_leaderboard",{},false)
	if not is_instance_valid(art) or not art.is_inside_tree() or serial != map_request_serial:
		return
	if result.ok and result.data is Array:
		entry = {}
		var rank = 0
		for row in result.data:
			rank += 1
			var cached_row: Dictionary = row.duplicate()
			cached_row["rank"] = rank
			map_city_rows[str(row.city_name)] = cached_row
			if str(row.city_name) == city:
				server_city_level = clampi(int(cached_row.get("city_level",1)),1,20)
				server_city_points = int(cached_row.get("total_contribution",0))
			if str(row.city_name) == n:
				entry = cached_row
		if not entry.is_empty():
			level = map_city_level(n,entry)
			map_city_rows[n] = entry
			art.texture = map_detail_texture(n,level)
			title.text = "ЭТАП %d / 20  •  %s" % [level,STAGES[level-1].to_upper()]
			stat_values[0].text = str(entry.get("rank","—"))
			stat_values[1].text = str(entry.get("member_count","нет данных"))
			stat_values[2].text = format_number(int(entry.get("total_contribution",0)))
			stat_values[3].text = str(entry.get("online_count","нет данных"))
			stats_status.text = "ГОРОД В СЕТИ  •  ОБНОВЛЕНИЕ РЕЙТИНГА"
		else:
			title.text = "Нет подтверждённых данных города"
			stats_status.text = "Статистика появится после регистрации жителей"
	else:
		stats_status.text = "НЕТ СВЯЗИ  •  ПОВТОРНАЯ ПРОВЕРКА" if entry.is_empty() else "ПОСЛЕДНИЕ СОХРАНЁННЫЕ ДАННЫЕ"

func server_tap_achievements_page() -> void:
	body.add_theme_constant_override("separation",9)
	body.add_child(label("Задачи",30,GOLD))
	body.add_child(game_button("Открыть сундук", "gift", open_chest_page, 64, 19, true))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation",7)
	body.add_child(tabs)
	for i in range(3):
		var tab := upgrade_section_button(["Ежедневные","Еженедельные","Особые"][i],open_quests.bind(i),i == 2)
		add_reward_dot(tab,task_category_has_reward(i),12.0,6.0,4.0)
		tabs.add_child(tab)
	body.add_child(label("Пороговые достижения",27,GOLD))
	body.add_child(label("Прогресс считается по подтверждённым сервером тапам. Ниже показана выплачиваемая личная награда.",16,Color("#cbd2dc")))
	if not personal_server_tap_achievements_fresh or personal_wallet_status != "server":
		body.add_child(label("Нет свежих данных сервера. Награды временно недоступны.",17,Color("#e8c86c")))
		return
	body.add_child(label("Городской жетонный бонус этим действием не меняется.",15,Color("#aebdcb")))
	body.add_child(label("Множитель премий: ×%d · %s · высшее звание подтверждено сервером." % [personal_server_reward_multiplier,PlayerRanks.NAMES[personal_server_reward_rank_index]],15,Color("#aebdcb")))
	for goal in [100,1000,10000,50000,100000]:
		task_card("Всего тапов: %s" % format_number(goal),personal_server_confirmed_taps,goal,goal*2,goal in personal_server_tap_achievements_claimed,claim_achievement.bind(goal),0)

func add_server_task_navigation() -> void:
	body.add_theme_constant_override("separation",9)
	body.add_child(label("Задачи",30,GOLD))
	body.add_child(game_button("Открыть сундук", "gift", open_chest_page, 64, 19, true))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation",7)
	body.add_child(tabs)
	for i in range(3):
		var tab := upgrade_section_button(["Ежедневные","Еженедельные","Особые"][i],open_quests.bind(i),i == quest_filter)
		add_reward_dot(tab,task_category_has_reward(i),12.0,6.0,4.0)
		tabs.add_child(tab)

func server_daily_tasks_page() -> void:
	add_server_task_navigation()
	body.add_child(label("Ежедневные задания",25,GOLD))
	body.add_child(label("Серверный день UTC. Учитываются только подтверждённые серверные события.",15,Color("#aebdcb")))
	coin_hunter_daily_task_card()
	tower_guard_daily_task_card()
	if not personal_server_daily_task_fresh or personal_wallet_status != "server":
		body.add_child(label("Состояние сервера загружается; награды пока недоступны.",16,Color("#e8c86c")))
		return
	task_card("Ежедневный вход · %s UTC" % personal_server_daily_period,1,1,500,personal_server_daily_login_claimed,claim_personal_daily_login,0)
	if not personal_server_periodic_tasks_fresh:
		body.add_child(label("Прогресс тапов и ускорений ожидает ответа сервера.",16,Color("#e8c86c")))
		return
	task_card("1 000 подтверждённых тапов · %s UTC" % personal_server_daily_period,personal_server_daily_confirmed_taps,1000,3000,personal_server_daily_taps_claimed,claim_personal_periodic_tap_task.bind("daily_confirmed_taps_1000"),0)
	task_card("Активировать ускорение · %s UTC" % personal_server_daily_period,mini(personal_server_daily_boost_count,1),1,750,personal_server_daily_boost_claimed,claim_personal_periodic_tap_task.bind("daily_boost"),0)
	task_unavailable_card("Вклад в город и строительство", "Требует отдельного серверного события вклада. Локальный счётчик онлайн-награду не открывает.")
	task_unavailable_card("Приглашение друга", "Требует подтверждённого серверного события приглашения.")
	body.add_child(label("Награды заданий увеличиваются по наивысшему серверному званию. Городские жетоны и локальная сила не используются.",15,Color("#aebdcb")))

func coin_hunter_daily_task_card() -> void:
	if personal_wallet_status != "server":
		return
	if personal_server_coin_hunter_status_fresh and personal_server_coin_hunter_enabled:
		body.add_child(label("Catch one server-verified coin to unlock this reward.",13,Color("#aebdcb")))
		task_card("Охотник за монетами: завершить 1 серверный забег",personal_server_coin_hunter_runs_today,1,personal_server_coin_hunter_reward,personal_server_coin_hunter_claimed,claim_personal_coin_hunter_task,0)
	else:
		task_unavailable_card("Охотник за монетами: завершить 1 серверный забег", "Зачёт ждёт включённой версии правил и актуального ответа сервера; локальный рекорд не учитывается.")

func tower_guard_daily_task_card() -> void:
	if personal_wallet_status != "server":
		return
	var title := "Tower Guard: пройди серверную волну"
	if not personal_server_tower_guard_status_fresh:
		task_unavailable_card(title,"Не удалось обновить серверный статус. Награда не начисляется локально.")
		return
	if not personal_server_tower_guard_enabled:
		task_unavailable_card(title,"Серверный запуск и выплата выключены. Случайная офлайн-игра работает отдельно.")
		return
	var shell := PanelContainer.new()
	shell.custom_minimum_size.y = 106
	shell.add_theme_stylebox_override("panel",task_panel_style(not personal_server_tower_guard_claimed,personal_server_tower_guard_claimed))
	body.add_child(shell)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",11)
	shell.add_child(row)
	var icon_tile := PanelContainer.new()
	icon_tile.custom_minimum_size = Vector2(58,58)
	icon_tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_tile.add_theme_stylebox_override("panel",task_icon_style())
	row.add_child(icon_tile)
	var icon_center := CenterContainer.new()
	icon_tile.add_child(icon_center)
	var task_icon := resource_icon(REDESIGN_ASSETS+"icons/tasks.svg",Vector2(34,34))
	task_icon.modulate = Color("#e9c66c")
	icon_center.add_child(task_icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation",5)
	row.add_child(info)
	var caption := upgrade_heading(title,17)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(caption)
	info.add_child(label("+%s монет · звание ×%d" % [format_number(personal_server_tower_guard_reward),personal_server_reward_multiplier],15,Color("#f0c66d")))
	var status := VBoxContainer.new()
	status.custom_minimum_size.x = 148
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(status)
	if personal_server_tower_guard_claimed:
		status.add_child(label("Выполнено сегодня",14,Color("#64d9c4")))
	else:
		var start_button := button("Начать волну",Callable(self,"start_personal_tower_guard_task"),44,15)
		start_button.add_theme_font_override("font",get_profile_bold_font())
		start_button.add_theme_stylebox_override("normal",task_claim_style())
		start_button.add_theme_stylebox_override("hover",task_claim_style(true))
		start_button.add_theme_stylebox_override("pressed",task_claim_style(true))
		start_button.add_theme_stylebox_override("focus",task_claim_style(true))
		start_button.add_theme_color_override("font_color",Color("#102033"))
		status.add_child(start_button)
	return
	task_unavailable_card("Tower Guard: доказать победу в волне", "Серверный валидатор детерминированной волны не подключён к игровой сцене. Онлайн-награда и её переключатель выключены.")

func server_weekly_tasks_page() -> void:
	add_server_task_navigation()
	body.add_child(label("Еженедельные задания",25,GOLD))
	if not personal_server_periodic_tasks_fresh or personal_wallet_status != "server":
		task_unavailable_card("15 000 подтверждённых тапов", "Прогресс появится после ответа сервера. Клиентский недельный счётчик награду не открывает.")
		return
	task_card("15 000 подтверждённых тапов · неделя с %s UTC" % personal_server_week_start,personal_server_weekly_confirmed_taps,15000,12000,personal_server_weekly_taps_claimed,claim_personal_periodic_tap_task.bind("weekly_confirmed_taps_15000"),0)
	body.add_child(label("Считаются уникальные принятые сервером нажатия с начала недели UTC. 12 000 — базовая личная награда звания «Новичок»; множитель ранга ещё не подключён. Локальная сила и жетоны не учитываются.",15,Color("#aebdcb")))

func task_unavailable_card(title: String, detail: String) -> void:
	var shell := PanelContainer.new()
	shell.custom_minimum_size.y = 92
	shell.theme = preload("res://ui/visual_refresh/theme.tres")
	shell.add_theme_stylebox_override("panel",task_panel_style(false,false))
	body.add_child(shell)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation",4)
	shell.add_child(info)
	info.add_child(upgrade_heading(title,18))
	var description := label(detail,14,Color("#cbd2dc"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(description)
	var unavailable := label("Пока недоступно для серверного баланса",14,Color("#e8c86c"))
	info.add_child(unavailable)

func open_quests(filter: int):
	quest_filter = filter
	show_screen(2)

func task_card(title: String, value: int, goal: int, reward: int, done: bool, action: Callable, super_reward: int = 0):
	if server_manager_income_active and personal_wallet_status == "server" and personal_server_reward_rank_index >= 0:
		match action.get_method():
			"claim_personal_daily_login":
				reward = int(personal_server_reward_amounts.get("daily_login",reward*personal_server_reward_multiplier))
			"claim_personal_periodic_tap_task":
				var bound := action.get_bound_arguments()
				if not bound.is_empty():
					reward = int(personal_server_reward_amounts.get(str(bound[0]),reward*personal_server_reward_multiplier))
			"claim_personal_coin_hunter_task":
				reward = personal_server_coin_hunter_reward
			"claim_achievement":
				reward *= personal_server_reward_multiplier
	var shell := PanelContainer.new()
	var claimable := not done and value >= goal
	shell.custom_minimum_size.y = 106
	shell.theme = preload("res://ui/visual_refresh/theme.tres")
	shell.add_theme_stylebox_override("panel",task_panel_style(claimable,done))
	body.add_child(shell)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",11)
	shell.add_child(row)
	var icon_name := "calendar" if title == "Зайди в игру" else ("build" if title.begins_with("Строитель") or title.begins_with("Внеси вклад") else ("coin" if title.begins_with("Потратить") else ("tap" if title.contains("нажат") or title.begins_with("Мастер") else "tasks")))
	if title.begins_with("Пригласи") or title.begins_with("Поделись"):
		icon_name = "friends"
	elif title.begins_with("Используй буст"):
		icon_name = "energy"
	var icon_tile := PanelContainer.new()
	icon_tile.custom_minimum_size = Vector2(58,58)
	icon_tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_tile.add_theme_stylebox_override("panel",task_icon_style())
	row.add_child(icon_tile)
	var icon_center := CenterContainer.new()
	icon_tile.add_child(icon_center)
	var task_icon := resource_icon(REDESIGN_ASSETS+"icons/%s.svg" % icon_name,Vector2(34,34))
	task_icon.modulate = Color("#e9c66c")
	icon_center.add_child(task_icon)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation",4)
	row.add_child(info)
	var caption := upgrade_heading(title,19)
	caption.add_theme_font_override("font",shop_font(true))
	caption.custom_minimum_size.y = 27
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.add_child(caption)
	var reward_row := HBoxContainer.new()
	reward_row.custom_minimum_size.y = 22
	reward_row.add_theme_constant_override("separation",3)
	info.add_child(reward_row)
	var reward_coin := resource_icon(REDESIGN_ASSETS+"icons/coin.svg",Vector2(21,21))
	reward_row.add_child(reward_coin)
	var reward_amount := label("+"+format_number(reward),17,Color("#f0c66d"))
	reward_amount.autowrap_mode = TextServer.AUTOWRAP_OFF
	reward_row.add_child(reward_amount)
	if super_reward > 0:
		var super_icon := resource_icon(REDESIGN_ASSETS+"icons/shop/gem.svg",Vector2(18,18))
		reward_row.add_child(super_icon)
		var super_amount := label("+"+format_number(super_reward),16,Color("#dbc98f"))
		super_amount.autowrap_mode = TextServer.AUTOWRAP_OFF
		reward_row.add_child(super_amount)

	var status := VBoxContainer.new()
	status.custom_minimum_size.x = 148
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.add_theme_constant_override("separation",5)
	row.add_child(status)
	if done:
		var done_label := label("✓ Получено",16,Color("#64d9c4"))
		done_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status.add_child(done_label)
	elif claimable:
		var claim_button := button("Забрать",action,44,17)
		claim_button.add_theme_font_override("font",get_profile_bold_font())
		claim_button.add_theme_stylebox_override("normal",task_claim_style())
		claim_button.add_theme_stylebox_override("hover",task_claim_style(true))
		claim_button.add_theme_stylebox_override("pressed",task_claim_style(true))
		claim_button.add_theme_stylebox_override("focus",task_claim_style(true))
		claim_button.add_theme_color_override("font_color",Color("#102033"))
		claim_button.add_theme_color_override("font_hover_color",Color("#102033"))
		claim_button.add_theme_color_override("font_pressed_color",Color("#102033"))
		add_reward_dot(claim_button,true,12.0,7.0,5.0)
		status.add_child(claim_button)
	else:
		var progress_label := label("%s / %s" % [format_number(value),format_number(goal)],15,Color("#d5e3ef"))
		progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		progress_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		status.add_child(progress_label)
		var progress := ProgressBar.new()
		progress.max_value = goal
		progress.value = value
		progress.show_percentage = false
		progress.custom_minimum_size.y = 10
		progress.add_theme_stylebox_override("background",profile_progress_style(Color("#363636"),6))
		progress.add_theme_stylebox_override("fill",profile_progress_style(Color("#d5aa47"),6))
		status.add_child(progress)

func task_panel_style(claimable: bool, done: bool) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#29362cf5") if claimable else Color("#202a25f4")
	panel.border_color = Color("#a99a73") if claimable else (Color("#729985") if done else Color("#48584f"))
	panel.set_border_width_all(2 if claimable else 1)
	panel.set_corner_radius_all(12)
	panel.set_content_margin(SIDE_LEFT,12.0)
	panel.set_content_margin(SIDE_RIGHT,12.0)
	panel.set_content_margin(SIDE_TOP,10.0)
	panel.set_content_margin(SIDE_BOTTOM,10.0)
	if claimable:
		panel.shadow_color = Color("#090f0d66")
		panel.shadow_size = 4
	return panel

func task_icon_style() -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#303e35")
	panel.border_color = Color("#55665a")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(10)
	panel.set_content_margin_all(4.0)
	return panel

func task_claim_style(highlighted: bool = false) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#d9c9a7") if not highlighted else Color("#eee0bf")
	panel.border_color = Color("#eee0bf")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(10)
	panel.set_content_margin_all(6.0)
	return panel

func quests_page():
	check_day()
	if server_manager_income_active and quest_filter == 0:
		server_daily_tasks_page()
		return
	if server_manager_income_active and quest_filter == 1:
		server_weekly_tasks_page()
		return
	if server_manager_income_active and quest_filter == 2:
		server_tap_achievements_page()
		return
	body.add_theme_constant_override("separation",9)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation",9)
	title_row.custom_minimum_size.y = 44
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var title_icon := resource_icon(REDESIGN_ASSETS+"icons/tasks.svg",Vector2(32,32))
	title_icon.modulate = Color("#e9c66c")
	title_row.add_child(title_icon)
	var title_text := upgrade_heading("Задания",34)
	title_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_row.add_child(title_text)
	body.add_child(title_row)
	var subtitle := label("Выполняйте задания и получайте награды",19,Color("#d4e4ee"))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(subtitle)
	body.add_child(game_button("Сундук наград", "gift", open_chest_page, 64, 19, true))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation",7)
	body.add_child(tabs)
	for i in range(3):
		var tab_caption: String = ["Ежедневные","Еженедельные","Особые"][i]
		var tab := upgrade_section_button(tab_caption,open_quests.bind(i),i == quest_filter)
		add_reward_dot(tab,task_category_has_reward(i),12.0,6.0,4.0)
		tabs.add_child(tab)
	if quest_filter == 0:
		task_card("Зайди в игру",1,1,500,daily_reward_day == day,claim_daily,1)
		var tap_bonus := tap_task_reward(FEATURED_TASK_REWARD)
		task_card("Сделай 1 000 нажатий",daily_taps,FEATURED_TASK_GOAL,tap_bonus,FEATURED_TASK_ID in claimed,claim.bind(FEATURED_TASK_ID,tap_bonus,2,10),10)
		task_card("Внеси вклад в строительство",daily_contributions,1,2000,9 in claimed,claim.bind(9,2000,2,5),5)
		task_card("Поделись ссылкой",daily_invites,1,1000,10 in claimed,claim.bind(10,1000,2,2),2)
		task_card("Используй буст",daily_boosts,1,750,11 in claimed,claim.bind(11,750,2,3),3)
	elif quest_filter == 1:
		task_card("15 000 нажатий за неделю",weekly_taps,15000,tap_task_reward(WEEKLY_TAP_REWARD),weekly_claimed,claim_weekly,50)
	else:
		for goal in [100,1000,10000,50000,100000]:
			task_card("Мастер нажатий • %s" % format_number(goal),taps,goal,goal*2,goal in achievements,claim_achievement.bind(goal),achievement_super_reward(goal))


func claim_achievement(goal: int):
	if server_manager_income_active:
		await claim_personal_server_tap_achievement(goal)
		return
	if reject_local_personal_transaction("Achievement coin reward"):
		return
	if goal in achievements or taps < goal:
		return
	achievements.append(goal)
	credit_coins(goal*2)
	super_coins += achievement_super_reward(goal)
	save_game()
	show_screen(2)

func claim_personal_server_tap_achievement(goal: int) -> void:
	var account_id := str(online_client.user_id)
	if personal_server_tap_achievement_busy or not personal_server_tap_achievements_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		return
	if goal not in [100, 1000, 10000, 50000, 100000] or goal in personal_server_tap_achievements_claimed or personal_server_confirmed_taps < goal:
		return
	personal_server_tap_achievement_busy = true
	var response: Dictionary = await online_client.call_rpc("game_personal_tap_achievement_claim_v1", {"p_goal":goal})
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		personal_server_tap_achievement_busy = false
		return
	personal_server_tap_achievement_busy = false
	personal_wallet_request_generation += 1
	personal_wallet_status_busy = false
	if not response.get("ok", false) or not response.get("data") is Dictionary:
		personal_server_tap_achievements_fresh = false
		notify("Сервер не подтвердил достижение; повторите проверку позже")
		await refresh_personal_tap_achievements_status(account_id)
		refresh()
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled", false)) or not bool(data.get("claimed", false)) or not data.has("balance") or not data.has("confirmed_taps") or not data.get("claimed_goals") is Array:
		personal_server_tap_achievements_fresh = false
		refresh()
		return
	personal_wallet_balance = int(data.balance)
	personal_wallet_balance_fresh = true
	personal_server_confirmed_taps = maxi(0, int(data.confirmed_taps))
	personal_server_tap_achievements_claimed.clear()
	for goal_value in data.claimed_goals:
		var claimed_goal := int(goal_value)
		if claimed_goal in [100, 1000, 10000, 50000, 100000] and claimed_goal not in personal_server_tap_achievements_claimed:
			personal_server_tap_achievements_claimed.append(claimed_goal)
	personal_server_tap_achievements_fresh = true
	update_personal_wallet_hud()
	if bool(data.get("replayed", false)):
		notify("Достижение уже подтверждено сервером")
	else:
		notify("Начислено достижение: +%s монет" % format_number(int(data.get("reward_coins",0))))
	show_screen(2)

func claim_personal_daily_login() -> void:
	var account_id := str(online_client.user_id)
	if personal_server_daily_claim_busy or not personal_server_daily_task_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		return
	if personal_server_daily_login_claimed or personal_server_daily_period.is_empty():
		return
	personal_server_daily_claim_busy = true
	var response: Dictionary = await online_client.call_rpc("game_personal_claim_daily_login_v1")
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		personal_server_daily_claim_busy = false
		return
	personal_server_daily_claim_busy = false
	personal_wallet_request_generation += 1
	personal_wallet_status_busy = false
	if not response.get("ok", false) or not response.get("data") is Dictionary:
		personal_server_daily_task_fresh = false
		notify("Ежедневная награда не подтверждена. Проверяю серверный статус; локального начисления не будет.")
		await refresh_personal_daily_tasks_status(account_id)
		refresh()
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled", false)) or not bool(data.get("claimed", false)) or not data.has("balance") or not data.has("period_start") or not data.has("period_ends_at"):
		personal_server_daily_task_fresh = false
		refresh()
		return
	personal_wallet_balance = int(data.balance)
	personal_wallet_balance_fresh = true
	personal_server_daily_period = str(data.period_start)
	personal_server_daily_period_ends_at = str(data.period_ends_at)
	personal_server_daily_login_claimed = true
	personal_server_daily_task_fresh = true
	update_personal_wallet_hud()
	if bool(data.get("replayed", false)):
		notify("Ежедневная награда уже получена за этот UTC-день")
	else:
		notify("Начислено +%s личных монет" % format_number(int(data.get("reward_coins",0))))
	show_screen(2)

func claim_personal_periodic_tap_task(task_id: String) -> void:
	var account_id := str(online_client.user_id)
	if personal_server_periodic_task_claim_busy or not personal_server_periodic_tasks_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		return
	if task_id not in ["daily_confirmed_taps_1000","daily_boost","weekly_confirmed_taps_15000"]:
		return
	personal_server_periodic_task_claim_busy = true
	var response: Dictionary = await online_client.call_rpc("game_personal_claim_periodic_tap_task_v1", {"p_task_id":task_id})
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		personal_server_periodic_task_claim_busy = false
		return
	personal_server_periodic_task_claim_busy = false
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		personal_server_periodic_tasks_fresh = false
		notify("Задание не подтверждено сервером. Локальной выплаты нет; обновляю статус.")
		await refresh_personal_daily_tasks_status(account_id)
		show_screen(2)
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled",false)) or not bool(data.get("claimed",false)) or str(data.get("task_id","")) != task_id or not data.has("balance"):
		personal_server_periodic_tasks_fresh = false
		show_screen(2)
		return
	personal_wallet_balance = int(data.balance)
	personal_wallet_balance_fresh = true
	personal_wallet_request_generation += 1
	personal_wallet_status_busy = false
	if bool(data.get("replayed",false)):
		notify("Задание за этот серверный период уже было оплачено.")
	else:
		notify("Серверная награда: +%s личных монет." % format_number(int(data.get("reward_coins",0))))
	await refresh_personal_daily_tasks_status(account_id)
	show_screen(2)

func claim_personal_coin_hunter_task() -> void:
	var account_id := str(online_client.user_id)
	if personal_server_coin_hunter_claim_busy or not personal_server_coin_hunter_status_fresh or not personal_server_coin_hunter_enabled or personal_server_coin_hunter_claimed or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		return
	if personal_server_coin_hunter_runs_today < 1:
		return
	personal_server_coin_hunter_claim_busy = true
	var response: Dictionary = await online_client.call_rpc("game_personal_claim_coin_hunter_task_v1")
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		personal_server_coin_hunter_claim_busy = false
		return
	personal_server_coin_hunter_claim_busy = false
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		personal_server_coin_hunter_status_fresh = false
		await refresh_personal_coin_hunter_task_status(account_id)
		refresh()
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled",false)) or not bool(data.get("claimed",false)) or str(data.get("task_id","")) != "coin_hunter_daily_run" or not data.has("balance") or not data.has("reward_coins"):
		personal_server_coin_hunter_status_fresh = false
		await refresh_personal_coin_hunter_task_status(account_id)
		refresh()
		return
	personal_wallet_balance = int(data.balance)
	personal_wallet_balance_fresh = true
	personal_server_coin_hunter_claimed = true
	personal_server_coin_hunter_status_fresh = true
	if data.has("reward_rank_index"):
		personal_server_reward_rank_index = clampi(int(data.reward_rank_index),0,10)
		personal_server_reward_multiplier = clampi(int(data.get("reward_multiplier",personal_server_reward_rank_index+1)),1,11)
	personal_wallet_request_generation += 1
	personal_wallet_status_busy = false
	update_personal_wallet_hud()
	if bool(data.get("replayed",false)):
		notify("Награда за забег уже была зачислена сервером.")
	else:
		notify("Награда за забег: +%s личных монет." % format_number(int(data.reward_coins)))
	await refresh_personal_coin_hunter_task_status(account_id)
	show_screen(2)

func change_rank_filter(index: int):
	rank_filter = index
	show_screen(4)

func online_page(mode: String):
	if mode in ["chat","chat_rooms"] and not text_chat_enabled:
		notify("Текстовый чат выключен в настройках")
		return
	clear()
	var is_chat = mode in ["chat","chat_rooms"]
	dedicated_chat_page = mode == "chat"
	if is_chat:
		set_header_visible(false)
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		header_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		shade_layer.color.a = 0.94
	else:
		body.add_child(label("Онлайн",30,GOLD))
	var p = OnlinePanel.new()
	if is_chat:
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(p)
	p.configure(online_client,self,mode)
	if is_chat:
		show_overlay_close_button(show_screen.bind(current))
	refresh()

func ranking_page():
	var tabs = HBoxContainer.new()
	body.add_child(tabs)
	for i in range(2):
		var b = game_button(["Города","Игроки"][i],["city","trophy"][i],change_rank_filter.bind(i),76,20,i == rank_filter)
		tabs.add_child(b)
	var p = OnlinePanel.new()
	p.theme = preload("res://ui/visual_refresh/theme.tres")
	body.add_child(p)
	p.configure(online_client,self,"cities" if rank_filter == 0 else "players")
	body.add_child(label("Рейтинг показывает серверные результаты. Локальный прогресс пока не включён.",17,Color("#c1cdbf")))


func refresh_settings():
	if is_instance_valid(settings_overlay):
		settings_overlay.refresh_values()
		return
	settings_page()

func change_effects_volume(value: float, title: Label):
	effects_volume = clampi(int(value),0,100)
	update_effects_volume()
	save_audio_settings()
	if is_instance_valid(title):
		title.text = "Звуки  %d%%" % effects_volume

func toggle_daily_notifications():
	daily_notifications_enabled = not daily_notifications_enabled
	save_gameplay_settings()
	refresh_settings()

func toggle_city_notifications():
	city_notifications_enabled = not city_notifications_enabled
	save_gameplay_settings()
	refresh_settings()

func toggle_text_chat():
	text_chat_enabled = not text_chat_enabled
	save_gameplay_settings()
	refresh_settings()

func settings_page():
	if is_instance_valid(settings_overlay):
		return
	settings_overlay = preload("res://ui/settings_overlay.gd").new()
	add_child(settings_overlay)
	settings_overlay.setup(self)

func close_settings():
	if is_instance_valid(settings_overlay):
		settings_overlay.queue_free()
	settings_overlay = null

func about_page():
	clear()
	card("Возрождение ЧР","Развивай свой город вместе с жителями")
	card("Ранняя версия","Локальный прогресс и онлайн-рейтинг пока не синхронизированы.")
	body.add_child(button("Политика конфиденциальности",open_privacy,60,20))


func toggle_effects():
	effects_enabled = not effects_enabled
	save_game()
	refresh_settings()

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
	var chat_entry = game_button("Чат города","chat",online_page.bind("chat"),126,22)
	chat_entry.disabled = not text_chat_enabled
	grid.add_child(chat_entry)
	grid.add_child(game_button("Мэр города","crown",online_page.bind("mayor"),126,22))
	add_verified_admin_entry(grid)
	grid.add_child(game_button("Магазин оформления","gift",open_shop_from_more,126,22))

func add_verified_admin_entry(grid: GridContainer) -> void:
	var account := str(online_client.user_id)
	if VisualPreview.active() or account.is_empty():
		return
	var result: Dictionary = await online_client.call_rpc("game_is_owner")
	if not is_instance_valid(grid) or not grid.is_inside_tree() or grid.is_queued_for_deletion() or account != str(online_client.user_id):
		return
	if result.get("ok",false) and result.get("data",false) == true:
		grid.add_child(game_button("Управление игрой","shield",online_page.bind("admin"),126,22))

func open_bottom_shop():
	shop_return_screen = 3
	shop_screen_open = true
	current = 8
	rank_page_open = false
	if is_instance_valid(scroll_view):
		scroll_view.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	header_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	apply_shop_game_backdrop()
	update_shared_hud_bounds()
	set_header_visible(true)
	update_shared_hud_values()
	update_navigation_bounds()
	cosmetics_page()

func open_shop_from_more():
	shop_return_screen = 6
	shop_screen_open = true
	apply_shop_game_backdrop()
	update_shared_hud_bounds()
	set_header_visible(true)
	update_shared_hud_values()
	update_navigation_bounds()
	cosmetics_page()

func close_cosmetics_shop():
	remove_shop_backdrop_blur()
	if shop_return_screen == 8:
		profile_page()
	else:
		show_screen(shop_return_screen)

func apply_shop_game_backdrop():
	if is_instance_valid(city_art):
		var world_id: String = cosmetic_equipped_id("world")
		city_art.texture = Cosmetics.background_texture(world_id)
		city_art.visible = true
		city_art.self_modulate = Cosmetics.ITEMS.get(world_id,{}).get("tint",Color.WHITE)
	if is_instance_valid(shade_layer):
		shade_layer.color = Color("#07112075")
	remove_shop_backdrop_blur()
	shop_backdrop_blur = ColorRect.new()
	shop_backdrop_blur.name = "ShopBackdropBlur"
	shop_backdrop_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_backdrop_blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blur_material := ShaderMaterial.new()
	blur_material.shader = load("res://ui/shop_backdrop_blur.gdshader")
	blur_material.set_shader_parameter("blur_lod",2.2)
	shop_backdrop_blur.material = blur_material
	add_child(shop_backdrop_blur)
	move_child(shop_backdrop_blur,root.get_index())

func remove_shop_backdrop_blur():
	if is_instance_valid(shop_backdrop_blur):
		shop_backdrop_blur.queue_free()
	shop_backdrop_blur = null

func open_profile(return_tab: int):
	remove_shop_backdrop_blur()
	profile_return_tab = return_tab
	shop_screen_open = false
	current = 8
	rank_page_open = false
	if is_instance_valid(shade_layer):
		shade_layer.color = Color("#071120a8")
	update_shared_hud_bounds()
	update_shared_hud_values()
	update_navigation_bounds()
	profile_page()

func profile_page():
	set_header_visible(true)
	clear()
	body.add_theme_constant_override("separation",7)
	var title := upgrade_heading("Профиль",34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation",19)
	hero_row.custom_minimum_size.y = 146
	hero_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hero_spacing := MarginContainer.new()
	hero_spacing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_spacing.add_theme_constant_override("margin_top",-18)
	hero_spacing.add_theme_constant_override("margin_bottom",10)
	body.add_child(hero_spacing)
	hero_spacing.add_child(hero_row)
	var portrait_slot := MarginContainer.new()
	portrait_slot.custom_minimum_size.x = 150
	portrait_slot.add_theme_constant_override("margin_left",14)
	hero_row.add_child(portrait_slot)
	var portrait := profile_avatar_portrait(136)
	portrait.custom_minimum_size = Vector2(136,136)
	portrait_slot.add_child(portrait)
	var edit_avatar := button("",avatar_page,40,22)
	edit_avatar.custom_minimum_size = Vector2(42,42)
	edit_avatar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	edit_avatar.offset_left = -44
	edit_avatar.offset_top = -44
	edit_avatar.offset_right = -2
	edit_avatar.offset_bottom = -2
	var edit_style := StyleBoxFlat.new()
	edit_style.bg_color = Color("#101c2a")
	edit_style.border_color = Color("#32d9f3")
	edit_style.set_border_width_all(2)
	edit_style.set_corner_radius_all(22)
	portrait.add_child(edit_avatar)
	var avatar_edit_icon := resource_icon(REDESIGN_ASSETS+"icons/profile/pencil.svg",Vector2(21,21))
	avatar_edit_icon.modulate = Color("#35d9f4")
	edit_avatar.add_child(avatar_edit_icon)
	avatar_edit_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	avatar_edit_icon.offset_left = 10
	avatar_edit_icon.offset_top = 10
	avatar_edit_icon.offset_right = -10
	avatar_edit_icon.offset_bottom = -10
	for state in ["normal","hover","pressed","focus"]:
		edit_avatar.add_theme_stylebox_override(state,edit_style)
	edit_avatar.add_theme_color_override("font_color",Color("#35d9f4"))
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation",4)
	hero_row.add_child(details)
	var name_row := HBoxContainer.new()
	name_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_theme_constant_override("separation",5)
	details.add_child(name_row)
	var name_label = upgrade_heading(nickname if nickname != "" else "Игрок",32)
	name_label.name = "ProfileNickname"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.custom_minimum_size.x = 0
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	name_label.clip_text = true
	if equipped_cosmetics.name != Cosmetics.DEFAULTS.name:
		Cosmetics.style_name(name_label,equipped_cosmetics.name)
	name_row.add_child(name_label)
	var edit_name := button("",rename_page,40,20)
	edit_name.custom_minimum_size.x = 34
	edit_name.size_flags_horizontal = Control.SIZE_SHRINK_END
	var name_edit_icon := resource_icon(REDESIGN_ASSETS+"icons/profile/pencil.svg",Vector2(22,22))
	name_edit_icon.modulate = Color("#dce8f4")
	edit_name.add_child(name_edit_icon)
	name_edit_icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	name_edit_icon.position = Vector2(-11,-11)
	name_row.add_child(edit_name)
	name_label.resized.connect(fit_profile_nickname.bind(name_label))
	call_deferred("fit_profile_nickname", name_label)
	var location_row := HBoxContainer.new()
	location_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	location_row.add_theme_constant_override("separation",5)
	details.add_child(location_row)
	var location_icon := Control.new()
	location_icon.custom_minimum_size = Vector2(20,24)
	location_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pin_tail := Polygon2D.new()
	pin_tail.polygon = PackedVector2Array([Vector2(10,24),Vector2(2,10),Vector2(18,10)])
	pin_tail.color = Color("#66b8ff")
	location_icon.add_child(pin_tail)
	var pin_head := Panel.new()
	var pin_head_style := StyleBoxFlat.new()
	pin_head_style.bg_color = Color("#66b8ff")
	pin_head_style.set_corner_radius_all(10)
	pin_head.add_theme_stylebox_override("panel",pin_head_style)
	pin_head.position = Vector2(1,0)
	pin_head.size = Vector2(18,18)
	location_icon.add_child(pin_head)
	var pin_hole := Panel.new()
	var pin_hole_style := StyleBoxFlat.new()
	pin_hole_style.bg_color = Color("#101c2a")
	pin_hole_style.set_corner_radius_all(5)
	pin_hole.add_theme_stylebox_override("panel",pin_hole_style)
	pin_hole.position = Vector2(7,6)
	pin_hole.size = Vector2(6,6)
	pin_head.add_child(pin_hole)
	location_row.add_child(location_icon)
	var location := label(city,21,Color("#dbe7f3"))
	location.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	location.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	location.autowrap_mode = TextServer.AUTOWRAP_OFF
	location.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	location_row.add_child(location)
	var level_badge := PanelContainer.new()
	level_badge.custom_minimum_size.y = 30
	level_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var level_badge_style := StyleBoxFlat.new()
	level_badge_style.bg_color = Color("#10283a")
	level_badge_style.border_color = Color("#236378")
	level_badge_style.set_border_width_all(1)
	level_badge_style.set_corner_radius_all(15)
	level_badge_style.set_content_margin(SIDE_LEFT,9.0)
	level_badge_style.set_content_margin(SIDE_RIGHT,11.0)
	level_badge_style.set_content_margin(SIDE_TOP,3.0)
	level_badge_style.set_content_margin(SIDE_BOTTOM,3.0)
	level_badge.add_theme_stylebox_override("panel",level_badge_style)
	var level_badge_row := HBoxContainer.new()
	level_badge_row.add_theme_constant_override("separation",6)
	level_badge.add_child(level_badge_row)
	var level_icon := resource_icon(REDESIGN_ASSETS+"icons/profile/income-bars.svg",Vector2(16,16))
	level_icon.modulate = Color("#35d9f4")
	level_badge_row.add_child(level_icon)
	profile_player_level_label = upgrade_heading("Уровень %d" % player_level(),16)
	profile_player_level_label.add_theme_color_override("font_color",Color("#bdeefa"))
	profile_player_level_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	level_badge_row.add_child(profile_player_level_label)
	details.add_child(level_badge)
	var settings_button := icon_button("","gear",show_screen.bind(5),76,24)
	settings_button.custom_minimum_size = Vector2(76,76)
	settings_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	settings_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settings_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	settings_button.add_theme_stylebox_override("normal",profile_card_style())
	settings_button.add_theme_stylebox_override("hover",profile_card_style(true))
	hero_row.add_child(settings_button)
	add_profile_rank()
	body.add_child(profile_link_row("Подарить монеты", "profile/coins", open_personal_gift_page))
	var summary := GridContainer.new()
	summary.columns = 2
	summary.add_theme_constant_override("h_separation",14)
	summary.add_theme_constant_override("v_separation",8)
	body.add_child(summary)
	profile_balance_value = profile_wallet_card(summary,"Баланс монет",personal_wallet_display_text(),"profile/coins",Color.WHITE)
	profile_earned_value = profile_wallet_card(summary,"Заработано за всё время",format_number(earned_coins),"profile/income-bars",Color("#35d9f4"))
	body.add_child(upgrade_heading("Статистика",25))
	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel",profile_card_style())
	body.add_child(stats_panel)
	var stats_rows := VBoxContainer.new()
	stats_rows.add_theme_constant_override("separation",0)
	stats_panel.add_child(stats_rows)
	var stat_values := [
		["Всего нажатий",format_number(taps),"profile/taps",Color("#24d9f2")],
		["Доход в час",display_hourly_income(),"profile/income-bars",Color("#24d9f2")],
		["Вклад в город",format_number(contribution),"profile/city",Color("#24d9f2")],
		["Приглашения сегодня",format_number(daily_invites),"profile/group",Color("#edf3fc")],
		["Выполнено заданий",format_number(completed_tasks_total),"profile/trophy",Color("#edf3fc")],
		["Достижений получено","%d / 5" % achievements.size(),"profile/medal",Color("#edf3fc")]
	]
	for index in range(stat_values.size()):
		profile_stat_row(stats_rows,stat_values[index][0],stat_values[index][1],stat_values[index][2],stat_values[index][3])
		if index < stat_values.size()-1:
			var divider := ColorRect.new()
			divider.color = Color("#71839a")
			divider.custom_minimum_size = Vector2(1,2)
			divider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stats_rows.add_child(divider)
	body.add_child(profile_link_row("Достижения","profile/medal",open_quests.bind(2)))
	body.add_child(profile_link_row("Реферальная программа","profile/group",copy_game_invite))
	apply_profile_font_tree(body)
	apply_profile_font_tree(nav_shell)

func open_personal_gift_page() -> void:
	set_header_visible(true)
	clear()
	body.add_theme_constant_override("separation",12)
	body.add_child(button("Personal materials market",open_personal_material_market_page,54,18))
	var title := upgrade_heading("Подарить монеты",30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	var note := label("Перевод доступен только с серверного личного баланса. Введите UUID аккаунта получателя. Комиссию рассчитает сервер. Дневные лимиты: 2 000 отправлено и 3 000 получено (до комиссии).",16,Color("#a9bdcc"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)
	var balance_line := label("Серверный баланс: %s" % personal_wallet_display_text(),19,Color("#e4f7ff"))
	body.add_child(balance_line)
	var recipient_edit := LineEdit.new()
	recipient_edit.name = "PersonalGiftRecipient"
	recipient_edit.placeholder_text = "UUID аккаунта получателя"
	recipient_edit.custom_minimum_size.y = 54
	recipient_edit.add_theme_stylebox_override("normal",profile_card_style())
	recipient_edit.add_theme_color_override("font_color",Color("#f1f7fc"))
	recipient_edit.add_theme_color_override("font_placeholder_color",Color("#8da2b4"))
	body.add_child(recipient_edit)
	var amount_edit := LineEdit.new()
	amount_edit.name = "PersonalGiftAmount"
	amount_edit.placeholder_text = "Сумма: от 20 до 500"
	amount_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	amount_edit.custom_minimum_size.y = 54
	amount_edit.add_theme_stylebox_override("normal",profile_card_style())
	amount_edit.add_theme_color_override("font_color",Color("#f1f7fc"))
	amount_edit.add_theme_color_override("font_placeholder_color",Color("#8da2b4"))
	body.add_child(amount_edit)
	var status := label("",16,Color("#a9bdcc"))
	status.name = "PersonalGiftStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(status)
	var submit := button("Отправить подарок",Callable(self,"submit_personal_gift").bind(recipient_edit,amount_edit,status),52,20)
	submit.custom_minimum_size.y = 56
	submit.add_theme_stylebox_override("normal",upgrade_cyan_button())
	submit.add_theme_color_override("font_color",Color("#071622"))
	body.add_child(submit)
	var back := button("Назад в профиль",profile_page,48,18)
	back.custom_minimum_size.y = 50
	body.add_child(back)
	if personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		status.text = "Серверный кошелёк недоступен. Войдите в активированный аккаунт и обновите баланс. Локальные монеты не используются."
		submit.disabled = true
	apply_profile_font_tree(body)

func submit_personal_gift(recipient_edit: LineEdit, amount_edit: LineEdit, status: Label) -> void:
	var account_id := str(online_client.user_id)
	var recipient := recipient_edit.text.strip_edges().to_lower()
	var amount := int(amount_edit.text) if amount_edit.text.is_valid_int() else 0
	if personal_gift_busy:
		return
	if personal_wallet_status != "server" or not personal_wallet_balance_fresh or account_id.is_empty() or account_id != personal_wallet_account_id:
		status.text = "Серверный кошелёк недоступен. Обновите баланс активированного аккаунта."
		return
	if not OnlineClient.valid_account_id(recipient) or amount < 20 or amount > 500:
		status.text = "Введите корректный UUID и сумму от 20 до 500."
		return
	if recipient == account_id:
		status.text = "Нельзя отправить подарок самому себе."
		return
	var gift_key := "%s:%d" % [recipient,amount]
	var gift_config := ConfigFile.new()
	gift_config.load("user://personal_gift_pending.ini")
	var pending_value: Variant = gift_config.get_value(account_id,"requests",{})
	var pending: Dictionary = pending_value if pending_value is Dictionary else {}
	var nonce := str(pending.get(gift_key,""))
	if nonce.is_empty() or not OnlineClient.valid_account_id(nonce):
		nonce = new_personal_request_uuid()
		pending[gift_key] = nonce
		gift_config.set_value(account_id,"requests",pending)
		if gift_config.save("user://personal_gift_pending.ini") != OK:
			status.text = "Не удалось сохранить ключ повтора. Подарок не отправлен."
			return
	personal_gift_pending_account = account_id
	personal_gift_pending_recipient = recipient
	personal_gift_pending_amount = amount
	personal_gift_pending_nonce = nonce
	var request_generation := personal_wallet_request_generation
	personal_gift_busy = true
	status.text = "Отправка на сервер… Если связь прервётся, повторите с теми же получателем и суммой."
	var response: Dictionary = await online_client.call_rpc("game_personal_wallet_gift_v1", {
		"p_recipient":recipient,"p_amount":amount,"p_request":nonce
	})
	personal_gift_busy = false
	if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	if not response.get("ok",false):
		status.text = "Подарок не подтверждён. Проверьте связь и повторите запрос с теми же данными — повтор безопасен."
		return
	var result: Variant = response.get("data",{})
	if not result is Dictionary or not result.get("enabled",false):
		status.text = "Серверные подарки не включены для этого аккаунта. Локальный перевод не выполнялся."
		return
	if str(result.get("recipient","")) != recipient or int(result.get("gross_amount",-1)) != amount or not result.has("balance"):
		status.text = "Ответ сервера не совпал с запросом. Баланс не изменён."
		return
	personal_wallet_balance = int(result.get("balance",personal_wallet_balance))
	personal_wallet_balance_fresh = true
	update_personal_wallet_hud()
	status.text = "Подтверждено сервером: отправлено %s, комиссия %s, получателю начислено %s. Баланс: %s%s" % [
		format_number(int(result.get("gross_amount",amount))),format_number(int(result.get("fee_amount",0))),
		format_number(int(result.get("net_amount",0))),format_number(personal_wallet_balance),
		" (повтор подтверждён)" if result.get("replayed",false) else ""]
	personal_gift_pending_nonce = ""
	pending.erase(gift_key)
	if pending.is_empty():
		gift_config.erase_section(account_id)
	else:
		gift_config.set_value(account_id,"requests",pending)
	if gift_config.save("user://personal_gift_pending.ini") != OK:
		status.text += " Ключ повтора будет удалён позже."

func open_personal_material_market_page() -> void:
	set_header_visible(true)
	clear()
	body.add_theme_constant_override("separation",12)
	var title := upgrade_heading("Personal materials & offers",30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	body.add_child(label("Server-owned personal inventory and offers. City materials, local saves and city points are separate. A trade offer does not reserve coins; the buyer's balance and both daily limits are checked again at acceptance.",15,Color("#a9bdcc")))
	var balance := label("Confirmed server balance: %s" % personal_wallet_display_text(),18,Color("#e4f7ff"))
	balance.name = "PersonalMaterialBalance"
	body.add_child(balance)
	var inventory := label("Server materials: %d" % personal_material_quantity,18,Color("#65ded1"))
	inventory.name = "PersonalMaterialInventory"
	body.add_child(inventory)
	var status := label("Loading server market…",15,Color("#e7bd78"))
	status.name = "PersonalMaterialStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(status)
	body.add_child(button("Refresh server market",Callable(self,"refresh_personal_market_from_ui").bind(status),42,16))
	var purchase_quantity := LineEdit.new()
	purchase_quantity.name = "PersonalMaterialPurchaseQuantity"
	purchase_quantity.placeholder_text = "Buy 1–20 materials at 12 coins each"
	purchase_quantity.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	purchase_quantity.custom_minimum_size.y = 50
	body.add_child(purchase_quantity)
	body.add_child(button("Buy materials",Callable(self,"submit_personal_material_purchase").bind(purchase_quantity,status),52,18))
	var seller_edit := LineEdit.new()
	seller_edit.name = "PersonalMaterialSeller"
	seller_edit.placeholder_text = "Seller account UUID"
	seller_edit.custom_minimum_size.y = 50
	body.add_child(seller_edit)
	var offer_quantity := LineEdit.new()
	offer_quantity.name = "PersonalMaterialOfferQuantity"
	offer_quantity.placeholder_text = "Materials wanted: 1–20"
	offer_quantity.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	offer_quantity.custom_minimum_size.y = 50
	body.add_child(offer_quantity)
	var offer_gross := LineEdit.new()
	offer_gross.name = "PersonalMaterialOfferGross"
	offer_gross.placeholder_text = "Gross offer: 20–500 coins"
	offer_gross.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	offer_gross.custom_minimum_size.y = 50
	body.add_child(offer_gross)
	body.add_child(button("Create 24-hour offer",Callable(self,"submit_personal_material_offer").bind(seller_edit,offer_quantity,offer_gross,status),52,18))
	var offers := VBoxContainer.new()
	offers.name = "PersonalMaterialOffers"
	offers.add_theme_constant_override("separation",8)
	body.add_child(offers)
	apply_profile_font_tree(body)
	if not server_manager_income_active or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		status.text = "Server wallet is unavailable. This market never uses saved local coins or city materials."
		return
	await refresh_personal_material_market_status()
	if is_instance_valid(status) and not personal_material_market_fresh:
		status.text = "Connection lost while loading. No local inventory or balance was used. Reopen to retry."

func refresh_personal_material_market_status() -> void:
	var account_id := str(online_client.user_id)
	if not server_manager_income_active or personal_wallet_status != "server" or not personal_wallet_balance_fresh or account_id.is_empty() or account_id != personal_wallet_account_id:
		personal_material_market_fresh = false
		return
	var generation := personal_material_market_generation
	var response: Dictionary = await online_client.call_rpc("game_personal_material_market_status_v1",{})
	if generation != personal_material_market_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		personal_material_market_fresh = false
		return
	var data: Dictionary = response.data
	if not data.get("enabled",false) or str(data.get("source","")) != "server_personal_material_market_v1" or not data.has("balance") or not data.has("materials") or not data.get("offers",[]) is Array:
		personal_material_market_fresh = false
		return
	personal_wallet_balance = int(data.balance)
	personal_wallet_balance_fresh = true
	personal_material_quantity = int(data.materials)
	personal_material_offers.clear()
	for offer in data.offers:
		if offer is Dictionary and (str(offer.get("buyer","")) == account_id or str(offer.get("seller","")) == account_id):
			personal_material_offers.append(offer)
	personal_material_market_state = data.duplicate(true)
	personal_material_market_fresh = true
	update_personal_wallet_hud()
	if body.get_node_or_null("PersonalMaterialBalance") is Label:
		(body.get_node("PersonalMaterialBalance") as Label).text = "Confirmed server balance: %s" % personal_wallet_display_text()
	if body.get_node_or_null("PersonalMaterialInventory") is Label:
		(body.get_node("PersonalMaterialInventory") as Label).text = "Server materials: %d" % personal_material_quantity
	var offers_node := body.get_node_or_null("PersonalMaterialOffers") as VBoxContainer
	if is_instance_valid(offers_node):
		render_personal_material_offers(offers_node)
	var status := body.get_node_or_null("PersonalMaterialStatus") as Label
	if is_instance_valid(status):
		status.text = "Server market is current. Purchases use 12 coins per material. Offers expire after 24 hours; accepting rechecks balance, stock, commission and shared UTC limits."

func refresh_personal_market_from_ui(status: Label) -> void:
	var account_id := str(online_client.user_id)
	if not server_manager_income_active or account_id.is_empty() or account_id != personal_wallet_account_id:
		if is_instance_valid(status):
			status.text = "Sign in to an activated server-wallet account to load personal materials."
		return
	if is_instance_valid(status):
		status.text = "Refreshing wallet and market from the server…"
	await refresh_personal_wallet_status(account_id)
	if personal_wallet_status == "server" and personal_wallet_balance_fresh:
		await refresh_personal_material_market_status()
	if is_instance_valid(status) and not personal_material_market_fresh:
		status.text = "Could not load current server state. No local balance or inventory was substituted."

func render_personal_material_offers(container: VBoxContainer) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
	container.add_child(label("Your offers",20,Color("#e4f7ff")))
	if personal_material_offers.is_empty():
		container.add_child(label("No current offers involving this account.",15,Color("#a9bdcc")))
		return
	var account_id := str(online_client.user_id)
	for offer in personal_material_offers:
		var offer_id := str(offer.get("id",""))
		var buyer := str(offer.get("buyer",""))
		var seller := str(offer.get("seller",""))
		var state := str(offer.get("state",""))
		var summary := label("%s materials • %s gross coins • %s • buyer %s • seller %s" % [str(offer.get("materials",0)),str(offer.get("gross",0)),state,buyer,seller],14,Color("#bfc1cc"))
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		container.add_child(summary)
		if state in ["open","expired"]:
			if state == "open" and seller == account_id:
				container.add_child(button("Accept offer",Callable(self,"submit_personal_material_offer_action").bind("accept",offer_id),44,16))
			if buyer == account_id or seller == account_id:
				container.add_child(button("Cancel offer",Callable(self,"submit_personal_material_offer_action").bind("cancel",offer_id),44,16))

func submit_personal_material_purchase(quantity_edit: LineEdit, status: Label) -> void:
	var quantity := int(quantity_edit.text) if quantity_edit.text.is_valid_int() else 0
	if quantity < 1 or quantity > 20:
		status.text = "Choose between 1 and 20 materials."
		return
	await submit_personal_material_action("purchase","",quantity,-1,status)

func submit_personal_material_offer(seller_edit: LineEdit, quantity_edit: LineEdit, gross_edit: LineEdit, status: Label) -> void:
	var seller := seller_edit.text.strip_edges().to_lower()
	var quantity := int(quantity_edit.text) if quantity_edit.text.is_valid_int() else 0
	var gross := int(gross_edit.text) if gross_edit.text.is_valid_int() else 0
	if not OnlineClient.valid_account_id(seller) or seller == str(online_client.user_id) or quantity < 1 or quantity > 20 or gross < 20 or gross > 500:
		status.text = "Enter another account UUID, 1–20 materials, and 20–500 gross coins."
		return
	await submit_personal_material_action("offer",seller,quantity,gross,status)

func submit_personal_material_offer_action(action: String, offer_id: String) -> void:
	var status := body.get_node_or_null("PersonalMaterialStatus") as Label
	if is_instance_valid(status):
		await submit_personal_material_action(action,offer_id,-1,-1,status)

func submit_personal_material_action(action: String, subject: String, quantity: int, gross: int, status: Label) -> void:
	var account_id := str(online_client.user_id)
	if personal_material_market_busy:
		return
	if not personal_material_market_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh or account_id.is_empty() or account_id != personal_wallet_account_id:
		status.text = "Server market is unavailable. No local balance or inventory will be used."
		return
	var key := "%s|%s|%d|%d" % [action,subject,quantity,gross]
	var config := ConfigFile.new()
	config.load("user://personal_material_requests.ini")
	var stored: Variant = config.get_value(account_id,"requests",{})
	var pending: Dictionary = stored if stored is Dictionary else {}
	var nonce := str(pending.get(key,""))
	if nonce.is_empty() or not OnlineClient.valid_account_id(nonce):
		nonce = new_personal_request_uuid()
		pending[key] = nonce
		config.set_value(account_id,"requests",pending)
		if config.save("user://personal_material_requests.ini") != OK:
			status.text = "Could not persist the request id. Nothing was sent."
			return
	var generation := personal_material_market_generation
	personal_material_market_busy = true
	status.text = "Sending to server. If the connection drops, retry the same action and terms."
	var response: Dictionary = await online_client.call_rpc("game_personal_material_market_action_v1",{
		"p_action":action,"p_request":nonce,"p_subject":subject if not subject.is_empty() else null,
		"p_materials":quantity if quantity >= 0 else null,"p_gross":gross if gross >= 0 else null
	})
	if generation != personal_material_market_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	personal_material_market_busy = false
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		personal_material_market_fresh = false
		personal_wallet_balance_fresh = false
		update_personal_wallet_hud()
		status.text = "Server response unavailable or rejected. No local fallback was used; retry the same action and terms to reconcile."
		return
	var result: Dictionary = response.data
	if not result.get("enabled",false) or str(result.get("source","")) != "server_personal_material_market_v1" or str(result.get("action","")) != action or not result.has("balance") or not result.has("materials"):
		personal_material_market_fresh = false
		personal_wallet_balance_fresh = false
		update_personal_wallet_hud()
		status.text = "Server result could not be verified. Local coins and materials were not changed."
		return
	personal_wallet_balance = int(result.balance)
	personal_wallet_balance_fresh = true
	personal_material_quantity = int(result.materials)
	var latest: Variant = config.get_value(account_id,"requests",{})
	var latest_pending: Dictionary = latest if latest is Dictionary else {}
	latest_pending.erase(key)
	if latest_pending.is_empty():
		config.erase_section(account_id)
	else:
		config.set_value(account_id,"requests",latest_pending)
	config.save("user://personal_material_requests.ini")
	update_personal_wallet_hud()
	await refresh_personal_material_market_status()
	if not is_instance_valid(status):
		return
	if not personal_material_market_fresh:
		status.text = "Action confirmed; refresh the server market to load the latest offers."
	elif action == "purchase":
		status.text = "Purchased %d materials for %s personal coins." % [int(result.get("quantity",0)),format_number(int(result.get("gross",0)))]
	elif action == "offer":
		status.text = "Offer created without reserving coins. It expires in 24 hours."
	elif action == "accept":
		status.text = "Trade confirmed: %s gross, %s fee, %s net personal coins." % [format_number(int(result.get("gross",0))),format_number(int(result.get("fee",0))),format_number(int(result.get("net",0)))]
	else:
		status.text = "Offer cancelled. No wallet or inventory movement occurred."

func credit_coins(amount: int, update_player_level: bool = true):
	if personal_wallet_blocks_local_economy():
		return
	if amount <= 0:
		return
	coins += amount
	earned_coins += amount
	var reached_rank := PlayerRanks.index_for(coins)
	if reached_rank > earned_rank:
		earned_rank = reached_rank
		save_game.call_deferred()
		if rank_page_open:
			call_deferred("ranks_page")
	if update_player_level:
		award_level_rewards()

func show_rank_promotion():
	if personal_wallet_blocks_local_economy():
		return
	if is_instance_valid(settings_overlay):
		return
	if is_instance_valid(rank_dialog):
		return
	var index := earned_rank
	if index <= announced_rank:
		return
	rank_dialog = preload("res://ui/rank_reward.gd").new()
	add_child(rank_dialog)
	rank_dialog.setup(index,format_number(rank_reward_amount(index)),effects_enabled)
	rank_dialog.continued.connect(acknowledge_rank.bind(index))
	if sound_on and effects_volume > 0:
		rank_dialog.play_sound(effects_volume)

func rank_reward_amount(index: int) -> int:
	var amount := 0
	for reached in range(announced_rank + 1,index + 1):
		amount += roundi(PlayerRanks.THRESHOLDS[reached] * 0.05)
	return amount

func acknowledge_rank(index: int):
	if reject_local_personal_transaction("Rank coin reward"):
		return
	if index <= announced_rank:
		return
	var reward := rank_reward_amount(index)
	announced_rank = maxi(announced_rank,index)
	credit_coins(reward,false)
	rank_dialog.queue_free()
	rank_dialog = null
	save_game()
	notify("Получено за звание «%s»: +%s монет" % [PlayerRanks.NAMES[index],format_number(reward)])
	refresh()
	if current == 8 and body.get_child_count() > 0 and body.get_child(0) is Label:
		if body.get_child(0).text == "Звания":
			ranks_page()
		elif body.get_child(0).text == "Профиль":
			profile_page()

func add_profile_rank():
	var index := personal_wallet_current_rank()
	var shell := PanelContainer.new()
	shell.custom_minimum_size.y = 118
	shell.add_theme_stylebox_override("panel",profile_rank_style())
	body.add_child(shell)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	shell.add_child(row)
	row.add_child(PlayerRanks.badge(index,106))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",6)
	row.add_child(info)
	var title_columns := HBoxContainer.new()
	title_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_columns.add_theme_constant_override("separation",12)
	info.add_child(title_columns)
	var rank_column := VBoxContainer.new()
	rank_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rank_column.size_flags_stretch_ratio = 1.0
	rank_column.add_theme_constant_override("separation",0)
	title_columns.add_child(rank_column)
	var rank_title := upgrade_heading(PlayerRanks.NAMES[index],25)
	rank_title.name = "ProfileRankTitle"
	rank_title.add_theme_font_override("font",get_profile_bold_font())
	rank_title.add_theme_color_override("font_color",PlayerRanks.COLORS[index])
	rank_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rank_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rank_column.add_child(rank_title)
	var player_level_text := label("Уровень %d из %d" % [player_level(),MAX_PLAYER_LEVEL],18,Color("#dce8f4"))
	player_level_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rank_column.add_child(player_level_text)
	var next_column := VBoxContainer.new()
	next_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_column.size_flags_stretch_ratio = 1.0
	next_column.add_theme_constant_override("separation",0)
	title_columns.add_child(next_column)
	if index + 1 < PlayerRanks.THRESHOLDS.size():
		var next_title := label("До звания «%s»" % PlayerRanks.NAMES[index+1],16,Color("#c6d0dc"))
		next_title.size_flags_horizontal = Control.SIZE_FILL
		next_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		next_title.autowrap_mode = TextServer.AUTOWRAP_OFF
		next_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		next_column.add_child(next_title)
		var amount_row := HBoxContainer.new()
		amount_row.add_theme_constant_override("separation",8)
		next_column.add_child(amount_row)
		amount_row.add_child(resource_icon(REDESIGN_ASSETS+"icons/coin.svg",Vector2(28,28)))
		var remaining_coins := label("",22,Color("#f4bd45"))
		remaining_coins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		remaining_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		remaining_coins.autowrap_mode = TextServer.AUTOWRAP_OFF
		remaining_coins.add_theme_font_override("font",get_profile_bold_font())
		amount_row.add_child(remaining_coins)
		rank_remaining_coins = remaining_coins
		var meter_row := HBoxContainer.new()
		meter_row.add_theme_constant_override("separation",5)
		info.add_child(meter_row)
		var progress := ProgressBar.new()
		progress.show_percentage = false
		progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		progress.custom_minimum_size.y = 18
		progress.add_theme_stylebox_override("fill",profile_progress_style(Color("#25cbea"),7))
		progress.add_theme_stylebox_override("background",profile_progress_style(Color("#39404d"),7))
		meter_row.add_child(progress)
		var percent := label("",18,Color.WHITE)
		percent.custom_minimum_size.x = 48
		percent.size_flags_horizontal = Control.SIZE_SHRINK_END
		percent.autowrap_mode = TextServer.AUTOWRAP_OFF
		percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		percent.add_theme_font_override("font",get_profile_bold_font())
		meter_row.add_child(percent)
		rank_detail_progress = progress
		rank_detail_percent = percent
		update_rank_detail_progress()
	else:
		next_column.add_child(label("Высшее звание",18,Color("#c6d0dc")))
	var ranks_button := button("›",ranks_page,50,32)
	ranks_button.custom_minimum_size.x = 34
	ranks_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	ranks_button.add_theme_color_override("font_color",Color("#f2f5fb"))
	row.add_child(ranks_button)

func ranks_page():
	clear()
	rank_page_open = true
	var active := personal_wallet_current_rank()
	var title := upgrade_heading("Звания",36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	body.add_child(label("Копите монеты на балансе. Полученные звания сохраняются после трат.",18,Color("#bfc1cc")))
	for index in range(PlayerRanks.NAMES.size()):
		var shell := PanelContainer.new()
		shell.add_theme_stylebox_override("panel",NavigationArt.selection() if index == active else NavigationArt.panel())
		body.add_child(shell)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		shell.add_child(row)
		row.add_child(PlayerRanks.badge(index,68))
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var rank_title := label(PlayerRanks.NAMES[index],24,PlayerRanks.COLORS[index])
		rank_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(rank_title)
		var description := "%s монет на балансе" % format_number(PlayerRanks.THRESHOLDS[index])
		if index == active:
			description += " · Текущее звание"
		elif index > active:
			description += " · Закрыто"
		var subtitle := label(description,18,Color("#b7cde4"))
		subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(subtitle)
		if index == active and index+1 < PlayerRanks.THRESHOLDS.size():
			var rank_progress := ProgressBar.new()
			rank_progress.show_percentage = false
			rank_progress.custom_minimum_size.y = 13
			rank_progress.add_theme_stylebox_override("fill",profile_progress_style(Color("#9b69eb"),7))
			rank_progress.add_theme_stylebox_override("background",profile_progress_style(Color("#39404d"),7))
			rank_detail_progress = rank_progress
			var progress_row := HBoxContainer.new()
			progress_row.add_theme_constant_override("separation",8)
			info.add_child(progress_row)
			progress_row.add_child(rank_progress)
			rank_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var percent := label("",17,Color.WHITE)
			percent.custom_minimum_size.x = 48
			percent.size_flags_horizontal = Control.SIZE_SHRINK_END
			percent.autowrap_mode = TextServer.AUTOWRAP_OFF
			percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			percent.add_theme_font_override("font",get_profile_bold_font())
			progress_row.add_child(percent)
			rank_detail_percent = percent
	update_shared_hud_values()
	update_rank_detail_progress()
	update_upgrade_rank_progress()

func update_rank_detail_progress():
	if not is_instance_valid(rank_detail_progress) or not is_instance_valid(rank_detail_percent):
		return
	var values := rank_progress_values(personal_wallet_current_rank())
	rank_detail_progress.max_value = values[1]
	rank_detail_progress.value = values[0]
	rank_detail_percent.text = "%d%%" % int(floor(float(values[0]) / float(values[1]) * 100.0))
	if is_instance_valid(rank_remaining_coins):
		rank_remaining_coins.text = format_number(values[1]-values[0])

func close_ranks_page():
	rank_page_open = false
	if current == 3:
		show_screen(3)
	else:
		profile_page()

func cosmetic_portrait(diameter: int, frame_id: String = "") -> Control:
	var selected = equipped_cosmetics.frame if frame_id.is_empty() else frame_id
	return Cosmetics.portrait(Characters.view(avatar_id,str(online_client.user_id),0),diameter,selected,effects_enabled)

func profile_avatar_portrait(diameter: int) -> Control:
	return cosmetic_portrait(diameter)

func cosmetics_page(group: String = "frame"):
	cosmetics_current_group = group
	clear()
	if shop_screen_open:
		set_header_visible(false)
		root.offset_top = 8
	body.add_theme_constant_override("separation",10)
	var brand_row := Control.new()
	brand_row.name = "ShopBrand"
	brand_row.custom_minimum_size.y = 48
	body.add_child(brand_row)
	var brand_ornament := TextureRect.new()
	brand_ornament.texture = load(REDESIGN_ASSETS+"icons/shop/brand_laurel.svg")
	brand_ornament.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brand_ornament.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brand_ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_row.add_child(brand_ornament)
	brand_ornament.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	brand_ornament.offset_left = -192
	brand_ornament.offset_right = 192
	brand_ornament.offset_top = -27
	brand_ornament.offset_bottom = 27
	var brand := shop_label("Возрождение ЧР",30,Color("#fff0ab"),true)
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	brand.autowrap_mode = TextServer.AUTOWRAP_OFF
	brand_row.add_child(brand)
	brand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	brand.z_index = 1
	var title_row := Control.new()
	title_row.name = "ShopTitleRow"
	title_row.custom_minimum_size.y = 66
	body.add_child(title_row)
	var title_panel := PanelContainer.new()
	title_panel.name = "ShopTitle"
	title_panel.add_theme_stylebox_override("panel",shop_title_style())
	title_row.add_child(title_panel)
	title_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_panel.anchor_left = 0.25
	title_panel.anchor_right = 0.74
	var title_overlay := Control.new()
	title_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_panel.add_child(title_overlay)
	title_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title_ornament := TextureRect.new()
	title_ornament.texture = load(REDESIGN_ASSETS+"ui/shop_plaque.svg")
	title_ornament.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_ornament.stretch_mode = TextureRect.STRETCH_SCALE
	title_ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_overlay.add_child(title_ornament)
	title_ornament.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title_text := VBoxContainer.new()
	title_text.alignment = BoxContainer.ALIGNMENT_CENTER
	title_text.add_theme_constant_override("separation",0)
	title_overlay.add_child(title_text)
	title_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title_line := HBoxContainer.new()
	title_line.alignment = BoxContainer.ALIGNMENT_CENTER
	title_line.add_theme_constant_override("separation",8)
	title_text.add_child(title_line)
	var cart_icon := resource_icon(REDESIGN_ASSETS+"icons/shop/cart.svg",Vector2(40,40))
	title_line.add_child(cart_icon)
	var title := shop_label("Магазин",42,Color("#ffe58f"),true)
	title.name = "ShopTitleText"
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_line.add_child(title)
	var wallet := PanelContainer.new()
	wallet.name = "ShopPersonalBalance"
	wallet.add_theme_stylebox_override("panel",shop_wallet_style())
	title_row.add_child(wallet)
	wallet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wallet.anchor_left = 0.77
	var wallet_rows := VBoxContainer.new()
	wallet_rows.add_theme_constant_override("separation",6)
	wallet_rows.alignment = BoxContainer.ALIGNMENT_CENTER
	wallet.add_child(wallet_rows)
	wallet_rows.add_child(shop_balance_row(coins,false))
	wallet_rows.add_child(shop_balance_row(super_coins,true))
	var tabs := HBoxContainer.new()
	tabs.name = "ShopCategories"
	tabs.add_theme_constant_override("separation",4)
	body.add_child(tabs)
	for key in Cosmetics.GROUPS:
		var primary_selected: bool = key == group
		var tab := shop_category_button(Cosmetics.GROUPS[key],cosmetics_page.bind(key),primary_selected,18)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.name = "CosmeticGroup_"+key
		tabs.add_child(tab)
	body.add_child(shop_section_heading(group))
	show_overlay_close_button(close_cosmetics_shop)
	if group in ["frame","tap"]:
		shop_tile_grid(group)
	elif group == "world":
		shop_background_grid()
	elif group in ["chat","chat_bg","name"]:
		shop_compact_grid(group)
	refresh_shop_values()
	call_deferred("update_shop_layout")

func shop_font(bold: bool = false) -> Font:
	return preload("res://ui/visual_refresh/fonts/Nunito_700Bold.ttf") if bold else preload("res://ui/visual_refresh/fonts/Nunito_400Regular.ttf")

func shop_label(text: String, font_size: int, color: Color, bold: bool = false) -> Label:
	var caption := label(text,font_size,color)
	caption.add_theme_font_override("font",shop_font(bold))
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.add_theme_color_override("font_outline_color",Color("#00140c"))
	caption.add_theme_constant_override("outline_size",1)
	caption.add_theme_color_override("font_shadow_color",Color("#000d07"))
	caption.add_theme_constant_override("shadow_offset_y",1)
	return caption

func style_shop_amount(caption: Label):
	if shop_currency_font == null:
		shop_currency_font = FontVariation.new()
		shop_currency_font.base_font = shop_font(true)
		shop_currency_font.opentype_features = {"lnum":1,"tnum":1}
	caption.add_theme_font_override("font",shop_currency_font)
	caption.add_theme_color_override("font_outline_color",Color("#00100a"))
	caption.add_theme_constant_override("outline_size",2)
	caption.add_theme_color_override("font_shadow_color",Color("#000704cc"))
	caption.add_theme_constant_override("shadow_offset_x",0)
	caption.add_theme_constant_override("shadow_offset_y",2)

func shop_balance_row(amount: int, crystals: bool) -> Control:
	var pill := PanelContainer.new()
	pill.name = "ShopCrystalBalance" if crystals else "ShopCoinBalance"
	pill.add_theme_stylebox_override("panel",shop_balance_style())
	var row := HBoxContainer.new()
	row.tooltip_text = "Супермонеты" if crystals else "Монеты"
	row.add_theme_constant_override("separation",4)
	pill.add_child(row)
	row.add_child(resource_icon(REDESIGN_ASSETS+"icons/shop/"+("gem.svg" if crystals else "coin.svg"),Vector2(30,30)))
	var value := shop_label(format_number(amount) if crystals else personal_wallet_display_text(),22,Color("#fff7e2"))
	style_shop_amount(value)
	value.name = "ShopBalanceValue"
	shop_currency_labels["crystals" if crystals else "coins"] = value
	value.clip_text = true
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(value)
	var action := button("",func(): notify("Пополнение супермонет появится позже" if crystals else "Пополнение монет появится позже"),30,1)
	action.custom_minimum_size = Vector2(30,30)
	action.tooltip_text = "Пополнить супермонеты" if crystals else "Пополнить монеты"
	action.size_flags_horizontal = Control.SIZE_SHRINK_END
	for state in ["normal","hover","pressed","focus"]:
		action.add_theme_stylebox_override(state,shop_plus_style())
	row.add_child(action)
	return pill

func refresh_shop_values():
	if not shop_screen_open:
		return
	var display_wallet := personal_wallet_display_text()
	var coins_changed: bool = shop_last_coins != personal_wallet_current_balance() or shop_last_wallet_display != display_wallet
	var crystals_changed: bool = shop_last_super_coins != super_coins
	if not coins_changed and not crystals_changed:
		return
	shop_last_coins = personal_wallet_current_balance()
	shop_last_wallet_display = display_wallet
	shop_last_super_coins = super_coins
	for key in shop_currency_labels:
		var caption: Label = shop_currency_labels[key]
		if is_instance_valid(caption):
			caption.text = format_number(super_coins) if key == "crystals" else display_wallet
	if coins_changed or crystals_changed:
		for price in shop_price_buttons:
			if is_instance_valid(price) and not price.is_queued_for_deletion():
				update_shop_price_state(price)
		update_shop_preview_status()
	call_deferred("update_shop_layout")

func update_shop_layout():
	if not shop_screen_open or not is_instance_valid(body):
		return
	var grid := body.get_node_or_null("ShopTileGrid_frame") as GridContainer
	if grid == null:
		grid = body.get_node_or_null("ShopTileGrid_tap") as GridContainer
	if grid != null:
		var cell_width := maxf(120.0,(body.size.x-30.0)/4.0)
		for card in grid.get_children():
			card.custom_minimum_size.y = roundf(cell_width*(0.98 if grid.name == "ShopTileGrid_tap" else 1.19))
	var background_grid := body.get_node_or_null("ShopBackgroundGrid") as GridContainer
	if background_grid != null:
		background_grid.columns = 2 if body.size.x < 580 else (5 if body.size.x >= 1000 else 3)
		var card_width := (body.size.x-12.0*(background_grid.columns-1))/background_grid.columns
		for card in background_grid.get_children():
			card.custom_minimum_size.y = roundf((card_width-8.0)*16.0/9.0+8.0)
	for compact in body.find_children("ShopCompactGrid_*","GridContainer",false,false):
		compact.columns = 1 if compact.name == "ShopCompactGrid_chat" or body.size.x < 620 else 2
	var title := body.find_child("ShopTitleText",true,false) as Label
	if title != null:
		title.add_theme_font_size_override("font_size",clampi(roundi(body.size.x*0.062),30,48))
		var title_plate := body.find_child("ShopTitle",true,false) as Control
		title_plate.anchor_left = 0.11 if body.size.x < 600 else 0.25
		title_plate.anchor_right = 0.67 if body.size.x < 600 else 0.74
		var wallet := body.find_child("ShopPersonalBalance",true,false) as Control
		wallet.anchor_left = 0.69 if body.size.x < 600 else 0.77
	var section_plate := body.find_child("ShopSectionPlaque",true,false) as Control
	if section_plate != null:
		section_plate.custom_minimum_size.x = minf(360.0,body.size.x*0.53)
		if body.get_node_or_null("ShopCompactGrid_chat") != null:
			section_plate.custom_minimum_size.x = minf(480.0,body.size.x-180.0)
	var section_title := body.find_child("ShopSectionTitle",true,false) as Label
	if section_title != null:
		fit_shop_label(section_title,27,18)
	for balance in body.find_children("ShopBalanceValue","Label",true,false):
		fit_shop_label(balance,22,12)
	var categories := body.get_node_or_null("ShopCategories")
	if categories != null:
		for caption in categories.find_children("Caption","Label",true,false):
			fit_shop_label(caption,18 if caption.text.length() <= 12 else 16,12,(body.size.x-16.0)/5.0-4.0)
	for sample in body.find_children("ShopSample","Label",true,false):
		fit_shop_label(sample,int(sample.get_meta("preferred_shop_size",21)),14)
	for line in body.find_children("PriceLine","HBoxContainer",true,false):
		var caption := line.get_node("PriceCaption") as Label
		var caption_size := 22
		var icon := line.get_node_or_null("PriceIcon") as Control
		var icon_width: float = icon.custom_minimum_size.x+line.get_theme_constant("separation") if is_instance_valid(icon) and icon.visible else 0.0
		var room: float = line.get_parent().size.x-icon_width-4.0
		while caption_size > 14 and caption.get_theme_font("font").get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption_size).x > room:
			caption_size -= 1
		caption.add_theme_font_size_override("font_size",caption_size)
	if is_instance_valid(shop_preview_layer):
		var panel := shop_preview_layer.find_child("ShopPreviewPanel",true,false) as Control
		panel.custom_minimum_size.x = minf(460.0,get_viewport_rect().size.x-40.0)
		var artwork := panel.find_child("ShopPreviewArtwork",true,false) as Control
		var is_background: bool = Cosmetics.ITEMS.get(shop_preview_item_id,{}).get("group","") == "world"
		artwork.custom_minimum_size.y = clampf(get_viewport_rect().size.y*(0.43 if is_background else 0.25),140.0,500.0 if is_background else 240.0)
		var preview_title := panel.find_child("ShopPreviewTitle",true,false) as Label
		fit_shop_label(preview_title,25,18)

func fit_shop_label(caption: Label, desired_size: int, minimum_size: int, available_width: float = -1):
	var point_size := desired_size
	var font: Font = caption.get_theme_font("font")
	var room := (caption.size.x if available_width < 0 else available_width)-caption.get_theme_constant("outline_size")*2.0
	while point_size > minimum_size and font.get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x > room:
		point_size -= 1
	caption.add_theme_font_size_override("font_size",point_size)

func shop_frame_preview(size: int, id: String) -> Control:
	var frame := TextureRect.new()
	var item: Dictionary = Cosmetics.ITEMS.get(id,{})
	frame.texture = load(str(item.get("texture", "res://assets/ui/avatar_frame.webp")))
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.custom_minimum_size = Vector2(size,size)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return frame

func add_shop_preview_hit_area(parent: Control, id: String):
	var hit := button("",open_shop_item_preview.bind(id),1,1)
	hit.name = "ShopInspect_"+id
	hit.tooltip_text = str(Cosmetics.ITEMS[id].title)+" · Подробнее"
	for state in ["normal","hover","pressed","disabled","focus"]:
		hit.add_theme_stylebox_override(state,shop_action_style(false))
	parent.add_child(hit)
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func open_shop_item_preview(id: String):
	if not shop_screen_open or not Cosmetics.ITEMS.has(id):
		return
	close_shop_item_preview()
	scroll_touch_active = false
	scroll_touch_dragging = false
	scroll_mouse_active = false
	scroll_mouse_dragging = false
	shop_preview_item_id = id
	var item: Dictionary = Cosmetics.ITEMS[id]
	shop_preview_layer = Control.new()
	shop_preview_layer.name = "ShopItemPreview"
	shop_preview_layer.z_index = 100
	add_child(shop_preview_layer)
	shop_preview_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blur := ColorRect.new()
	blur.name = "ShopBackdropBlur"
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blur_material := ShaderMaterial.new()
	blur_material.shader = load("res://ui/shop_backdrop_blur.gdshader")
	blur.material = blur_material
	shop_preview_layer.add_child(blur)
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := button("",close_shop_item_preview,1,1)
	var dim := StyleBoxFlat.new()
	dim.bg_color = Color("#000b0880")
	for state in ["normal","hover","pressed","focus"]:
		backdrop.add_theme_stylebox_override(state,dim)
	shop_preview_layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_preview_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.name = "ShopPreviewPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.custom_minimum_size.x = minf(460.0,get_viewport_rect().size.x-40.0)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#04281c")
	surface.border_color = Color("#779d82")
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(20)
	surface.set_content_margin_all(18.0)
	panel.add_theme_stylebox_override("panel",surface)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	panel.add_child(column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",8)
	column.add_child(heading)
	var title := shop_label(str(item.title),25,Color("#ffe7a0"),true)
	title.name = "ShopPreviewTitle"
	title.clip_text = true
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_child(title)
	var close := button("×",close_shop_item_preview,38,30)
	close.custom_minimum_size.x = 38
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.tooltip_text = "Закрыть просмотр"
	for state in ["normal","hover","pressed","focus"]:
		close.add_theme_stylebox_override(state,shop_action_style(false))
	heading.add_child(close)
	var artwork := Control.new()
	artwork.name = "ShopPreviewArtwork"
	artwork.custom_minimum_size.y = clampf(get_viewport_rect().size.y*0.25,140.0,240.0)
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(artwork)
	if item.group == "frame":
		var frame := shop_frame_preview(0,id)
		artwork.add_child(frame)
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif item.group == "tap":
		var medallion := shop_medallion_preview(0,id)
		artwork.add_child(medallion)
		medallion.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif item.group == "chat":
		var decoration := ChatTextDecoration.new()
		decoration.configure(id,effects_enabled)
		artwork.add_child(decoration)
		decoration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		decoration.anchor_top = 0.30
		decoration.anchor_bottom = 0.70
		var sample := shop_label("Возрождение ЧР",28,item.get("ink",Color.WHITE))
		sample.name = "ShopSample"
		sample.set_meta("preferred_shop_size",28)
		sample.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		artwork.add_child(sample)
		sample.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		if item.group == "world" or item.has("texture"):
			var image := TextureRect.new()
			image.texture = Cosmetics.background_texture(id) if item.group == "world" else load(str(item.texture))
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			image.mouse_filter = Control.MOUSE_FILTER_IGNORE
			artwork.add_child(image)
			image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			if item.group == "chat":
				image.anchor_top = 0.3
				image.anchor_bottom = 0.7
				image.stretch_mode = TextureRect.STRETCH_SCALE
		if item.group not in ["world","chat_bg"]:
			var sample := shop_label("Возрождение ЧР",28,item.get("ink",item.get("color",Color("#fff3d4"))))
			sample.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			artwork.add_child(sample)
			sample.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var description := shop_label(str(item.detail),17,Color("#d0e3d5"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(description)
	shop_preview_status = shop_label("",16,Color("#b9efc2"))
	shop_preview_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(shop_preview_status)
	var action := shop_price_button(id)
	action.set_meta("preview_action",true)
	update_shop_price_state(action)
	action.get_node("PriceLine/PriceCaption").add_theme_font_size_override("font_size",24)
	action.custom_minimum_size.y = 48
	column.add_child(action)
	update_shop_preview_status()
	if is_instance_valid(overlay_close_button):
		overlay_close_button.hide()
	call_deferred("update_shop_layout")

func update_shop_preview_status():
	if not is_instance_valid(shop_preview_status) or not Cosmetics.ITEMS.has(shop_preview_item_id):
		return
	var item: Dictionary = Cosmetics.ITEMS[shop_preview_item_id]
	var owned: bool = item.price == 0 or cosmetic_is_owned(shop_preview_item_id)
	var uses_coins: bool = item.get("currency", "super_coins") == "coins"
	var missing: int = maxi(0,item.price-(personal_wallet_current_balance() if uses_coins else super_coins))
	var server_purchase_blocked := uses_coins and personal_wallet_blocks_local_economy() and (not personal_coin_cosmetics_ready() or not personal_coin_cosmetic_catalog_matches(shop_preview_item_id))
	if cosmetic_is_equipped(shop_preview_item_id):
		shop_preview_status.text = "Сейчас используется"
	elif server_purchase_blocked:
		shop_preview_status.text = 'Connect to load server ownership; local purchase is disabled.'
	elif owned:
		shop_preview_status.text = "Бесплатный предмет" if item.price == 0 else "Уже куплено · повторное надевание бесплатно"
	elif missing > 0:
		shop_preview_status.text = "Не хватает %s %s" % [format_number(missing),"монет" if uses_coins else "супермонет"]
	else:
		shop_preview_status.text = "Покупка за монеты" if uses_coins else "Покупка за супермонеты"
	shop_preview_status.add_theme_color_override("font_color",Color("#e8b3a5") if server_purchase_blocked or (not owned and missing > 0) else Color("#b9efc2"))

func close_shop_item_preview():
	if is_instance_valid(shop_preview_layer):
		shop_preview_layer.hide()
		for i in range(shop_price_buttons.size()-1,-1,-1):
			var price := shop_price_buttons[i]
			if not is_instance_valid(price) or shop_preview_layer.is_ancestor_of(price):
				shop_price_buttons.remove_at(i)
		shop_preview_layer.queue_free()
	shop_preview_layer = null
	shop_preview_status = null
	shop_preview_item_id = ""
	if is_instance_valid(overlay_close_button):
		overlay_close_button.show()

func shop_section_heading(group: String) -> Control:
	var names := {
		"frame":"Рамки для аватара",
		"tap":"Медальоны тапалки",
		"chat":"Эффекты текста в чате",
		"world":"Фоны",
		"chat_bg":"Фоны чата",
		"name":"Цвет текста в чате"
	}
	var heading := HBoxContainer.new()
	heading.name = "ShopSectionHeading"
	heading.custom_minimum_size.y = 60
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.alignment = BoxContainer.ALIGNMENT_CENTER
	heading.add_theme_constant_override("separation",7)
	var line_left := ColorRect.new()
	line_left.color = Color("#d8b64e")
	line_left.custom_minimum_size = Vector2(8,1)
	line_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(line_left)
	var leaf_left := resource_icon(REDESIGN_ASSETS+"icons/shop/section_leaf.svg",Vector2(60,32))
	leaf_left.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	heading.add_child(leaf_left)
	var plaque := PanelContainer.new()
	plaque.name = "ShopSectionPlaque"
	plaque.custom_minimum_size = Vector2(260,48)
	plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := StyleBoxTexture.new()
	box.texture = load(REDESIGN_ASSETS+"ui/shop_plaque.svg")
	box.set_content_margin_all(9.0)
	box.set_content_margin(SIDE_LEFT,22.0)
	box.set_content_margin(SIDE_RIGHT,22.0)
	plaque.add_theme_stylebox_override("panel",box)
	heading.add_child(plaque)
	var title := shop_label(str(names.get(group,"Оформление")),27,Color("#ffe7a0"),true)
	title.name = "ShopSectionTitle"
	title.clip_text = true
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	plaque.add_child(title)
	var leaf_right := resource_icon(REDESIGN_ASSETS+"icons/shop/section_leaf.svg",Vector2(60,32))
	leaf_right.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	leaf_right.scale = Vector2(-1,1)
	heading.add_child(leaf_right)
	var line_right := ColorRect.new()
	line_right.color = Color("#d8b64e")
	line_right.custom_minimum_size = Vector2(8,1)
	line_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(line_right)
	return heading

func shop_background_grid():
	var grid := GridContainer.new()
	grid.name = "ShopBackgroundGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	for id in shop_item_ids("world"):
		var item: Dictionary = Cosmetics.ITEMS[id]
		var card := PanelContainer.new()
		card.name = "ShopBackground_"+id
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var surface := StyleBoxFlat.new()
		surface.bg_color = Color("#00190f")
		surface.border_color = Color("#e9d17a") if cosmetic_is_equipped(id) else Color("#8d8a4c")
		surface.set_border_width_all(2)
		surface.set_corner_radius_all(17)
		surface.set_content_margin_all(4)
		card.add_theme_stylebox_override("panel",surface)
		grid.add_child(card)
		var preview := Control.new()
		preview.custom_minimum_size.y = 120
		card.add_child(preview)
		var image := TextureRect.new()
		image.name = "BackgroundThumbnail"
		image.texture = Cosmetics.background_texture(id,true)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mask := ShaderMaterial.new()
		mask.shader = load("res://ui/shop_background_card.gdshader")
		image.material = mask
		preview.add_child(image)
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_shop_preview_hit_area(preview,id)
		var price := shop_price_button(id)
		preview.add_child(price)
		price.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		price.offset_left = 4
		price.offset_right = -4
		price.offset_top = -40
		price.offset_bottom = -4
		var price_surface := StyleBoxFlat.new()
		price_surface.bg_color = Color("#00170ee8")
		price_surface.border_color = Color("#b8c273")
		price_surface.set_border_width_all(1)
		price_surface.set_corner_radius_all(15)
		for state in ["normal","hover","pressed","disabled","focus"]:
			price.add_theme_stylebox_override(state,price_surface)

func shop_compact_grid(group: String):
	if group == "chat":
		shop_chat_effect_grid()
		return
	if group == "name":
		shop_name_color_grid()
		return
	var grid := GridContainer.new()
	grid.name = "ShopCompactGrid_" + group
	grid.columns = 1 if group == "chat" else 2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	for id in Cosmetics.ITEMS:
		var item: Dictionary = Cosmetics.ITEMS[id]
		if item.group != group:
			continue
		var equipped: bool = equipped_cosmetics.get(group, "") == id
		var card := PanelContainer.new()
		card.name = "ShopCompact_" + id
		card.custom_minimum_size.y = 60
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel",shop_item_style(equipped))
		grid.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",8)
		card.add_child(row)
		if group == "chat_bg":
			var thumbnail := PanelContainer.new()
			thumbnail.custom_minimum_size = Vector2(58,38)
			thumbnail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			thumbnail.add_theme_stylebox_override("panel",shop_preview_style())
			row.add_child(thumbnail)
			var thumb_center := CenterContainer.new()
			thumbnail.add_child(thumb_center)
			var thumb := TextureRect.new()
			thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			thumb.custom_minimum_size = Vector2(50,32)
			thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			thumb.texture = load(str(item.get("texture", "res://assets/redesign/ui/tapper-background.webp")))
			thumb_center.add_child(thumb)
			add_shop_preview_hit_area(thumbnail,id)
		var sample := shop_label("Возрождение ЧР",21,item.get("color",Color("#f4f0dc")))
		sample.name = "ShopSample"
		sample.clip_text = true
		sample.autowrap_mode = TextServer.AUTOWRAP_OFF
		sample.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if group == "name":
			Cosmetics.style_name(sample,id)
			var name_icon := resource_icon(REDESIGN_ASSETS+"icons/shop/chat.svg",Vector2(28,28))
			row.add_child(name_icon)
			sample.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			sample.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sample.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sample)
		add_shop_preview_hit_area(sample,id)
		var price := shop_price_button(id)
		price.custom_minimum_size = Vector2(106,30)
		price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(price)

func shop_name_color_grid():
	var grid := GridContainer.new()
	grid.name = "ShopCompactGrid_name"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",16)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	for id in shop_item_ids("name"):
		var item: Dictionary = Cosmetics.ITEMS[id]
		var card := PanelContainer.new()
		card.name = "ShopCompact_"+id
		card.custom_minimum_size.y = 66
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel",shop_text_effect_style(equipped_cosmetics.name == id))
		grid.add_child(card)
		var content := Control.new()
		card.add_child(content)
		var icon := resource_icon(REDESIGN_ASSETS+"icons/shop/effect_chat.svg",Vector2(28,28))
		icon.modulate = item.color
		content.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		icon.offset_left = 7
		icon.offset_right = 35
		icon.offset_top = -14
		icon.offset_bottom = 14
		var sample := shop_label("Возрождение ЧР",23,item.color)
		sample.name = "ShopSample"
		sample.set_meta("preferred_shop_size",23)
		sample.clip_text = true
		sample.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		Cosmetics.style_name(sample,id)
		content.add_child(sample)
		sample.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sample.offset_left = 42
		sample.offset_right = -118
		sample.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sample.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_shop_preview_hit_area(sample,id)
		var price := shop_price_button(id)
		content.add_child(price)
		price.custom_minimum_size = Vector2(108,32)
		price.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		price.offset_left = -112
		price.offset_right = -2
		price.offset_top = -16
		price.offset_bottom = 16
		var surface := StyleBoxTexture.new()
		surface.texture = load(REDESIGN_ASSETS+"ui/text_effect_price.svg")
		surface.set_texture_margin(SIDE_LEFT,16.0)
		surface.set_texture_margin(SIDE_RIGHT,16.0)
		surface.set_texture_margin(SIDE_TOP,12.0)
		surface.set_texture_margin(SIDE_BOTTOM,12.0)
		surface.set_content_margin_all(0.0)
		for state in ["normal","hover","pressed","disabled","focus"]:
			price.add_theme_stylebox_override(state,surface)

func shop_text_effect_style(selected: bool) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(REDESIGN_ASSETS+"ui/text_effect_row.svg")
	box.set_texture_margin(SIDE_LEFT,22.0)
	box.set_texture_margin(SIDE_RIGHT,22.0)
	box.set_texture_margin(SIDE_TOP,20.0)
	box.set_texture_margin(SIDE_BOTTOM,20.0)
	box.modulate_color = Color("#fff7d5") if selected else Color.WHITE
	box.set_content_margin(SIDE_LEFT,12.0)
	box.set_content_margin(SIDE_RIGHT,12.0)
	box.set_content_margin(SIDE_TOP,3.0)
	box.set_content_margin(SIDE_BOTTOM,3.0)
	return box

func shop_chat_effect_grid():
	var grid := GridContainer.new()
	grid.name = "ShopCompactGrid_chat"
	grid.columns = 1
	grid.add_theme_constant_override("v_separation",12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Times New Roman","Noto Serif","Liberation Serif"])
	face.font_italic = true
	face.font_weight = 400
	for id in shop_item_ids("chat"):
		var item: Dictionary = Cosmetics.ITEMS[id]
		var card := PanelContainer.new()
		card.name = "ShopCompact_"+id
		card.custom_minimum_size.y = 52
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel",shop_text_effect_style(equipped_cosmetics.chat == id))
		grid.add_child(card)
		var content := Control.new()
		card.add_child(content)
		var icon := resource_icon(REDESIGN_ASSETS+"icons/shop/effect_chat.svg",Vector2(32,32))
		icon.modulate = item.color
		content.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		icon.offset_left = 10
		icon.offset_right = 40
		icon.offset_top = -15
		icon.offset_bottom = 15
		var preview := Control.new()
		content.add_child(preview)
		preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		preview.offset_left = 82
		preview.offset_right = -164
		preview.offset_top = -3
		preview.offset_bottom = 3
		var decoration := ChatTextDecoration.new()
		decoration.configure(id,effects_enabled)
		preview.add_child(decoration)
		decoration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var sample := shop_label("Возрождение ЧР",28,item.ink)
		sample.name = "ShopSample"
		sample.set_meta("preferred_shop_size",28)
		sample.add_theme_font_override("font",face)
		if id in ["chat_wings","chat_crown"]:
			sample.set_meta("crown_clearance",true)
		sample.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.add_child(sample)
		sample.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if sample.has_meta("crown_clearance"):
			sample.offset_top = 8
		add_shop_preview_hit_area(preview,id)
		var price := shop_price_button(id)
		content.add_child(price)
		price.custom_minimum_size = Vector2(132,34)
		price.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		price.offset_left = -136
		price.offset_right = -4
		price.offset_top = -17
		price.offset_bottom = 17
		var surface := StyleBoxTexture.new()
		surface.texture = load(REDESIGN_ASSETS+"ui/text_effect_price.svg")
		surface.set_texture_margin(SIDE_LEFT,16.0)
		surface.set_texture_margin(SIDE_RIGHT,16.0)
		surface.set_texture_margin(SIDE_TOP,12.0)
		surface.set_texture_margin(SIDE_BOTTOM,12.0)
		surface.set_content_margin_all(0.0)
		for state in ["normal","hover","pressed","disabled","focus"]:
			price.add_theme_stylebox_override(state,surface)
	var reset := button("Без эффекта ✓" if equipped_cosmetics.chat == "chat_plain" else "Без эффекта",equip_cosmetic.bind("chat_plain"),30,16)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reset.disabled = equipped_cosmetics.chat == "chat_plain"
	for state in ["normal","hover","pressed","disabled","focus"]:
		reset.add_theme_stylebox_override(state,shop_action_style(false))
	body.add_child(reset)

func shop_price_button(id: String) -> Button:
	var price := button("",equip_cosmetic.bind(id),34,20)
	price.name = "ShopPrice_"+id
	price.set_meta("cosmetic_id",id)
	for state in ["normal","hover","pressed","disabled","focus"]:
		price.add_theme_stylebox_override(state,shop_action_style(not price.disabled))
	var line := HBoxContainer.new()
	line.name = "PriceLine"
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation",8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var uses_coins: bool = Cosmetics.ITEMS[id].get("currency", "super_coins") == "coins"
	var currency_icon := resource_icon(REDESIGN_ASSETS+"icons/shop/"+("coin.svg" if uses_coins else "gem.svg"),Vector2(26,26))
	currency_icon.name = "PriceIcon"
	line.add_child(currency_icon)
	var value := shop_label("",22,Color("#fff3d4"))
	style_shop_amount(value)
	value.name = "PriceCaption"
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(value)
	shop_price_buttons.append(price)
	update_shop_price_state(price)
	return price

func update_shop_price_state(price: Button):
	var id: String = price.get_meta("cosmetic_id","")
	if not Cosmetics.ITEMS.has(id):
		return
	var item: Dictionary = Cosmetics.ITEMS[id]
	var owned: bool = item.price == 0 or cosmetic_is_owned(id)
	var equipped: bool = cosmetic_is_equipped(id)
	var uses_coins: bool = item.get("currency", "super_coins") == "coins"
	var balance: int = personal_wallet_current_balance() if uses_coins else super_coins
	var server_purchase_blocked := uses_coins and personal_wallet_blocks_local_economy() and (not personal_coin_cosmetics_ready() or not personal_coin_cosmetic_catalog_matches(id))
	price.disabled = equipped or server_purchase_blocked or (not owned and balance < item.price)
	price.tooltip_text = str(item.title)+(" · Надето" if equipped else (" · Надеть" if owned else " · "+format_number(item.price)+(" монет" if uses_coins else " супермонет")))
	if server_purchase_blocked:
		price.tooltip_text = 'Connect to load server ownership; local purchase is disabled.'
	if price.disabled and not equipped and not server_purchase_blocked:
		price.tooltip_text += " · Не хватает "+format_number(item.price-balance)
	var caption := price.get_node("PriceLine/PriceCaption") as Label
	caption.text = "Надето ✓" if equipped else ("Бесплатно" if item.price == 0 else ("Надеть" if owned else format_number(item.price)))
	if bool(price.get_meta("preview_action",false)) and not equipped:
		caption.text = ("Надеть бесплатно" if item.price == 0 else "Надеть") if owned else "Купить  "+format_number(item.price)
	caption.add_theme_color_override("font_color",Color("#b9efc2") if equipped else (Color("#d2c8b2") if price.disabled else Color("#fff3d4")))
	price.get_node("PriceLine/PriceIcon").visible = not owned and item.price > 0

func shop_tile_grid(group: String):
	var grid := GridContainer.new()
	grid.name = "ShopTileGrid_" + group
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	for id in shop_item_ids(group):
		var item: Dictionary = Cosmetics.ITEMS[id]
		if item.group != group:
			continue
		var equipped: bool = equipped_cosmetics.get(group, "") == id
		var card := PanelContainer.new()
		card.name = "ShopTile_" + id
		card.custom_minimum_size = Vector2(0, 192)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_style := shop_medallion_card_style(equipped) if group == "tap" else shop_frame_card_style(equipped)
		card.add_theme_stylebox_override("panel",card_style)
		grid.add_child(card)
		if group == "tap":
			var content := Control.new()
			card.add_child(content)
			var medallion := shop_medallion_preview(0,id,true)
			content.add_child(medallion)
			medallion.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			medallion.offset_bottom = -22
			add_shop_preview_hit_area(medallion,id)
			var price := shop_price_button(id)
			content.add_child(price)
			price.custom_minimum_size.y = 30
			price.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			price.offset_top = -30
			price.offset_bottom = 0
			var price_surface := StyleBoxFlat.new()
			price_surface.bg_color = Color("#00180ef2")
			price_surface.border_color = Color("#b9cb70")
			price_surface.set_border_width_all(1)
			price_surface.set_corner_radius_all(13)
			for state in ["normal","hover","pressed","disabled","focus"]:
				price.add_theme_stylebox_override(state,price_surface)
			continue
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation",5)
		column.alignment = BoxContainer.ALIGNMENT_END
		card.add_child(column)
		var preview := PanelContainer.new()
		preview.custom_minimum_size = Vector2(0,120)
		preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
		preview.add_theme_stylebox_override("panel",shop_preview_style())
		column.add_child(preview)
		if group == "frame":
			preview.add_child(shop_frame_preview(0,id))
		else:
			var effect := TapSparks.new()
			effect.variant = id
			effect.preview_mode = true
			effect.custom_minimum_size = Vector2(110,110)
			preview.add_child(effect)
			if effects_enabled:
				effect.burst(false)
		add_shop_preview_hit_area(preview,id)
		var action := shop_price_button(id)
		action.custom_minimum_size.y = 34
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.autowrap_mode = TextServer.AUTOWRAP_OFF
		column.add_child(action)

func shop_item_ids(group: String) -> Array:
	if group == "chat":
		return ["chat_gold","chat_tower","chat_ice","chat_leaves","chat_fire","chat_stars","chat_equalizer","chat_hearts","chat_wings","chat_crown","chat_water","chat_rose"]
	if group == "name":
		return ["plain","gold_name","crimson_name","amber_name","coral_name","mint_name","emerald_name","teal_name","cyan_name","sky_name","blue_name","violet_name","magenta_name","pink_name","pearl_name","platinum_name"]
	if group == "frame":
		return ["silver_crystal","tower_keeper","lunar_crescent","ruby","emerald","amethyst","flame","lightning","iron_chain","star_laurel","blossom","aurora","thorn","dragon_crystal","fire_vortex","royal_jewel"]
	if group == "world":
		return ["world_night_mosque","dawn_argun","night_grozny","world_alpine_valley","world_waterfall","daylight"]
	if group == "tap":
		return ["classic","mountain_peak","tower_emerald","wolf_emerald","city_awakening","restoration_fireworks","eagle_guardian","golden_crescent","phoenix_gold","sunburst","lightning_crystal","comet","frost_star","laurel_wreath","eternal_flame","amethyst_cluster","chechen_flag","moon_mountain","sakura_branch","golden_compass"]
	return Cosmetics.ITEMS.keys().filter(func(id): return Cosmetics.ITEMS[id].group == group)

func shop_medallion_preview(size: int, id: String, thumbnail: bool = false) -> Control:
	var medallion := TextureRect.new()
	medallion.name = "MedallionArtwork"
	medallion.texture = Cosmetics.medallion_texture(id,thumbnail)
	medallion.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	medallion.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	medallion.custom_minimum_size = Vector2(size,size)
	medallion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return medallion

func shop_medallion_card_style(selected: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#00150de8")
	box.border_color = Color("#fff0ad") if selected else Color("#d8c46c")
	box.set_border_width_all(2)
	box.set_corner_radius_all(16)
	box.set_content_margin_all(4.0)
	box.shadow_color = Color("#e9b33a40") if selected else Color("#00090080")
	box.shadow_size = 4
	return box

func shop_title_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0,0,0,0)
	box.border_color = Color(0,0,0,0)
	box.set_border_width_all(0)
	box.set_corner_radius_all(0)
	box.shadow_color = Color(0,0,0,0)
	box.shadow_size = 0
	return box

func shop_wallet_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0,0,0,0)
	box.border_color = Color(0,0,0,0)
	box.set_border_width_all(0)
	box.set_corner_radius_all(0)
	return box

func shop_balance_style() -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(REDESIGN_ASSETS+"ui/shop_balance_pill.svg")
	box.set_texture_margin(SIDE_LEFT,28.0)
	box.set_texture_margin(SIDE_RIGHT,30.0)
	box.set_texture_margin(SIDE_TOP,12.0)
	box.set_texture_margin(SIDE_BOTTOM,12.0)
	box.set_content_margin_all(0.0)
	return box

func shop_plus_style() -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(REDESIGN_ASSETS+"ui/shop_balance_plus.svg")
	box.set_content_margin_all(0.0)
	return box

func shop_tile_style(selected: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0,0,0,0)
	box.border_color = Color(0,0,0,0)
	box.set_border_width_all(0)
	box.set_corner_radius_all(0)
	box.set_content_margin_all(4.0)
	box.shadow_color = Color(0,0,0,0)
	box.shadow_size = 0
	return box

func shop_frame_card_style(selected: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#00160d66")
	box.border_color = Color("#ffe18a") if selected else Color("#bb963d")
	box.set_border_width_all(2 if selected else 1)
	box.set_corner_radius_all(17)
	box.set_content_margin_all(7.0)
	box.shadow_color = Color("#d7a94055") if selected else Color("#a87a2633")
	box.shadow_size = 5 if selected else 3
	box.shadow_offset = Vector2.ZERO
	return box

func shop_category_button(caption: String, action: Callable, selected: bool, font_size: int) -> Button:
	var tab := Button.new()
	tab.text = ""
	tab.tooltip_text = caption
	tab.set_meta("caption",caption)
	tab.custom_minimum_size.y = 66
	tab.autowrap_mode = TextServer.AUTOWRAP_OFF
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var category_icon := shop_category_icon(caption)
	var tab_content := VBoxContainer.new()
	tab_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_content.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_content.add_theme_constant_override("separation",2)
	tab.add_child(tab_content)
	tab_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if category_icon != null:
		var tab_icon := TextureRect.new()
		tab_icon.texture = category_icon
		tab_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tab_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tab_icon.custom_minimum_size = Vector2(32,32)
		tab_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tab_content.add_child(tab_icon)
	var tab_caption := shop_label(caption,font_size if caption.length() <= 12 else font_size-2,Color("#fff3cd"))
	tab_caption.name = "Caption"
	tab_caption.clip_text = true
	tab_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tab_caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	tab_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_caption.add_theme_color_override("font_outline_color",Color("#071a10"))
	tab_caption.add_theme_constant_override("outline_size",1)
	tab_content.add_child(tab_caption)
	tab.pressed.connect(action,CONNECT_DEFERRED)
	for state in ["normal","hover","pressed","focus"]:
		tab.add_theme_stylebox_override(state,shop_button_style(selected or state != "normal"))
	return tab

func shop_category_icon(caption: String) -> Texture2D:
	var index: int = ["Рамки","Фоны","Медальоны","Эффекты текста","Цвет текста"].find(caption)
	if index < 0:
		return null
	var icon := AtlasTexture.new()
	icon.atlas = load(REDESIGN_ASSETS+"icons/shop/category_icons.svg")
	icon.region = Rect2(index*64,0,64,64)
	return icon

func shop_button_style(highlighted: bool) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(REDESIGN_ASSETS+"ui/shop_tab_selected.svg" if highlighted else REDESIGN_ASSETS+"ui/shop_tab.svg")
	for side in [SIDE_LEFT,SIDE_RIGHT]:
		box.set_texture_margin(side,18)
	for side in [SIDE_TOP,SIDE_BOTTOM]:
		box.set_texture_margin(side,16)
	box.set_content_margin_all(4.0)
	return box

func shop_item_style(selected: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0,0,0,0)
	box.border_color = Color(0,0,0,0)
	box.set_border_width_all(0)
	box.set_corner_radius_all(0)
	box.set_content_margin_all(12.0)
	box.shadow_color = Color(0,0,0,0)
	box.shadow_size = 0
	return box

func shop_preview_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0,0,0,0)
	box.border_color = Color(0,0,0,0)
	box.set_border_width_all(0)
	box.set_corner_radius_all(0)
	box.set_content_margin_all(0.0)
	return box

func shop_action_style(primary: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0,0,0,0)
	box.border_color = Color(0,0,0,0)
	box.set_border_width_all(0)
	box.set_corner_radius_all(0)
	box.shadow_color = Color(0,0,0,0)
	box.shadow_size = 0
	box.set_content_margin(SIDE_LEFT,2.0)
	box.set_content_margin(SIDE_RIGHT,2.0)
	box.set_content_margin(SIDE_TOP,2.0)
	box.set_content_margin(SIDE_BOTTOM,2.0)
	return box

func equip_cosmetic(id: String):
	if not game_unlocked or transfer_busy or not Cosmetics.ITEMS.has(id):
		return
	check_day()
	var item: Dictionary = Cosmetics.ITEMS[id]
	var uses_coins: bool = item.get("currency", "super_coins") == "coins"
	if personal_wallet_blocks_local_economy() and uses_coins:
		if not personal_coin_cosmetics_ready() or not personal_coin_cosmetic_catalog_matches(id):
			notify("Server cosmetic status is unavailable; no local purchase was made.")
			return
		var action := "equip" if personal_coin_cosmetics_owned.has(id) else "purchase"
		var result: Dictionary = await perform_personal_coin_cosmetic_action(action,id)
		if not result.get("ok",false):
			return
		if id == "daylight":
			equipped_cosmetics[item.group] = id
		if item.group == "world" and shop_screen_open:
			apply_shop_game_backdrop()
		var server_scroll := scroll_view.scroll_vertical if is_instance_valid(scroll_view) else 0
		cosmetics_page(item.group)
		if is_instance_valid(scroll_view):
			scroll_view.set_deferred("scroll_vertical",server_scroll)
		refresh()
		return
	if item.group == "world" and personal_wallet_blocks_local_economy() and personal_coin_cosmetics_ready() \
		and cosmetic_uses_personal_coins(str(personal_coin_cosmetics_equipped.get("world","daylight"))):
		var clear_result: Dictionary = await perform_personal_coin_cosmetic_action("equip","daylight")
		if not clear_result.get("ok",false):
			return
	var previous: String = equipped_cosmetics[item.group]
	if previous == id:
		return
	var price: int = 0 if owned_cosmetics.has(id) else item.price
	if uses_coins and price > 0 and reject_local_personal_transaction("Покупка предмета за локальные монеты"):
		return
	if (coins if uses_coins else super_coins) < price:
		notify("Недостаточно монет" if uses_coins else "Недостаточно супермонет")
		return
	if uses_coins:
		coins -= price
		daily_spent += price
		total_spent += price
	else:
		super_coins -= price
	if price > 0:
		owned_cosmetics[id] = true
	equipped_cosmetics[item.group] = id
	if not save_game() and (not VisualPreview.active() or not SAVE_FILE.is_empty()):
		if uses_coins:
			coins += price
			daily_spent -= price
			total_spent -= price
		else:
			super_coins += price
		if price > 0:
			owned_cosmetics.erase(id)
		equipped_cosmetics[item.group] = previous
		notify("Не удалось сохранить покупку")
		return
	if price > 0:
		notify("Покупка сохранена")
	if item.group == "world" and shop_screen_open:
		apply_shop_game_backdrop()
	var previous_scroll := scroll_view.scroll_vertical if is_instance_valid(scroll_view) else 0
	cosmetics_page(item.group)
	if is_instance_valid(scroll_view):
		scroll_view.set_deferred("scroll_vertical",previous_scroll)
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
			if id is String and Cosmetics.ITEMS.has(id) and Cosmetics.ITEMS[id].group == group and (Cosmetics.ITEMS[id].price == 0 or owned_cosmetics.has(id)):
				equipped_cosmetics[group] = id

func fit_profile_nickname(caption: Label):
	if not is_instance_valid(caption) or caption.size.x <= 1:
		return
	var font := caption.get_theme_font("font")
	if font == null:
		return
	var available := maxf(1.0, caption.size.x - 8.0)
	var chosen := 32
	while chosen > 18 and font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, chosen).x > available:
		chosen -= 1
	caption.add_theme_font_size_override("font_size", chosen)
	caption.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY if font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, chosen).x > available else TextServer.AUTOWRAP_OFF

func profile_wallet_card(parent: Control, title: String, value: String, icon_name: String, accent: Color) -> Label:
	var shell := PanelContainer.new()
	shell.custom_minimum_size.y = 105
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.add_theme_stylebox_override("panel",profile_wallet_style())
	parent.add_child(shell)
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",14)
	shell.add_child(row)
	var icon_path := REDESIGN_ASSETS+"icons/%s.svg" % icon_name
	if icon_name.begins_with("profile/"):
		icon_path = REDESIGN_ASSETS+"icons/%s.svg" % icon_name
	var icon := resource_icon(icon_path,Vector2(72,72))
	icon.modulate = accent
	row.add_child(icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation",2)
	row.add_child(info)
	var caption_size := 16 if title == "Заработано за всё время" else 18
	var caption := label(title,caption_size,Color("#dce8f4"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(caption)
	var amount := upgrade_heading(value,32)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	amount.autowrap_mode = TextServer.AUTOWRAP_OFF
	amount.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amount.clip_text = true
	info.add_child(amount)
	return amount

func profile_stat_row(parent: Control, title: String, value: String, icon_name: String, accent: Color):
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 42
	row.add_theme_constant_override("separation",8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(row)
	var icon_cell := CenterContainer.new()
	icon_cell.custom_minimum_size.x = 94
	icon_cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	icon_cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon_cell)
	var icon := resource_icon(REDESIGN_ASSETS+"icons/%s.svg" % icon_name,Vector2(32,32))
	icon.modulate = accent
	icon_cell.add_child(icon)
	var caption := label(title,20,Color("#edf3fc"))
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(caption)
	var amount := upgrade_heading(value,19)
	amount.size_flags_horizontal = Control.SIZE_SHRINK_END
	amount.autowrap_mode = TextServer.AUTOWRAP_OFF
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(amount)

func profile_link_row(title: String, icon_name: String, action: Callable) -> Button:
	var entry := Button.new()
	entry.custom_minimum_size.y = 66
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.add_theme_stylebox_override("normal",profile_card_style())
	entry.add_theme_stylebox_override("hover",profile_card_style(true))
	entry.add_theme_stylebox_override("pressed",profile_card_style(true))
	entry.add_theme_stylebox_override("focus",profile_card_style(true))
	entry.pressed.connect(action,CONNECT_DEFERRED)
	var icon := resource_icon(REDESIGN_ASSETS+"icons/%s.svg" % icon_name,Vector2(36,36))
	icon.modulate = Color("#edf3fc")
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.anchor_left = 0.0
	icon.anchor_right = 0.0
	icon.anchor_top = 0.5
	icon.anchor_bottom = 0.5
	icon.offset_left = 18
	icon.offset_right = 54
	icon.offset_top = -18
	icon.offset_bottom = 18
	entry.add_child(icon)
	var caption := upgrade_heading(title,22)
	caption.add_theme_color_override("font_color",Color("#edf3fc"))
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.anchor_left = 0.0
	caption.anchor_right = 1.0
	caption.anchor_top = 0.0
	caption.anchor_bottom = 1.0
	caption.offset_left = 70
	caption.offset_right = -48
	caption.offset_top = 0
	caption.offset_bottom = 0
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.clip_text = true
	entry.add_child(caption)
	var arrow := label("›",36,Color("#edf3fc"))
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.anchor_left = 1.0
	arrow.anchor_right = 1.0
	arrow.anchor_top = 0.5
	arrow.anchor_bottom = 0.5
	arrow.offset_left = -44
	arrow.offset_right = -8
	arrow.offset_top = -20
	arrow.offset_bottom = 20
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	entry.add_child(arrow)
	return entry

func profile_card_style(selected: bool = false) -> StyleBoxFlat:
	var card := StyleBoxFlat.new()
	card.bg_color = Color("#303e35") if selected else Color("#24312b")
	card.border_color = Color("#ab9c75") if selected else Color("#516459")
	card.set_border_width_all(1)
	card.set_corner_radius_all(14)
	card.set_content_margin_all(12.0)
	return card

func profile_wallet_style() -> StyleBoxFlat:
	var card := profile_card_style()
	card.set_content_margin(SIDE_LEFT,22.0)
	card.set_content_margin(SIDE_RIGHT,18.0)
	card.set_content_margin(SIDE_TOP,14.0)
	card.set_content_margin(SIDE_BOTTOM,14.0)
	return card

func profile_rank_style() -> StyleBoxFlat:
	var card := profile_card_style()
	card.set_content_margin(SIDE_TOP,6.0)
	card.set_content_margin(SIDE_BOTTOM,6.0)
	return card

func apply_profile_font_tree(node: Node):
	var control := node as Control
	if control != null and (control is Label or control is Button) and not control.has_theme_font_override("font"):
		control.add_theme_font_override("font",shop_font())
	for child in node.get_children():
		apply_profile_font_tree(child)

func profile_display_font(target: Control):
	target.add_theme_font_override("font",shop_font())

func get_profile_bold_font() -> Font:
	return shop_font(true)

func profile_progress_style(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_border_width_all(0)
	box.set_corner_radius_all(radius)
	box.shadow_color = Color(0,0,0,0)
	box.shadow_size = 0
	box.set_content_margin_all(0.0)
	return box

func statistics_page(from_tap: bool = false):
	clear()
	card("Личные монеты",personal_wallet_display_text())
	card("Всего нажатий",format_number(taps))
	card("Всего потрачено",str(total_spent))
	card("Критические удары",str(critical_hits))
	card("Доход в час",display_hourly_income())

func rename_page():
	if name_change_busy or is_instance_valid(rename_overlay):
		return
	rename_overlay = Control.new()
	rename_overlay.name = "RenameNicknameDialog"
	rename_overlay.z_index = 120
	rename_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rename_overlay)
	var blur := ColorRect.new()
	blur.name = "RenameBackdropBlur"
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blur_material := ShaderMaterial.new()
	blur_material.shader = load("res://ui/shop_backdrop_blur.gdshader")
	blur_material.set_shader_parameter("blur_lod",2.0)
	blur.material = blur_material
	rename_overlay.add_child(blur)
	var dim := ColorRect.new()
	dim.color = Color("#07111dd9")
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	rename_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.name = "RenameDialogCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_left = 18
	center.offset_right = -18
	center.offset_top = 18
	center.offset_bottom = -18
	rename_overlay.add_child(center)
	var viewport_size := get_viewport_rect().size
	var panel_width := minf(480.0,maxf(280.0,viewport_size.x-72.0))
	var panel_height := minf(780.0,maxf(560.0,viewport_size.y-200.0))
	var shell := Control.new()
	shell.name = "RenameDialogShell"
	shell.custom_minimum_size = Vector2(panel_width+36.0,panel_height+36.0)
	shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(shell)
	var panel := PanelContainer.new()
	panel.name = "RenameDialogPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 18
	panel.offset_top = 18
	panel.offset_right = -18
	panel.offset_bottom = -18
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style := profile_card_style(true)
	panel_style.bg_color = Color("#101c2bee")
	panel_style.border_color = Color("#263b51")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(24)
	panel_style.set_content_margin_all(0)
	panel.add_theme_stylebox_override("panel",panel_style)
	shell.add_child(panel)
	var ornament := TextureRect.new()
	ornament.name = "RenameDialogOrnament"
	ornament.texture = load("res://assets/ui/rename_nickname_ornament_v3.webp") as Texture2D
	ornament.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ornament.stretch_mode = TextureRect.STRETCH_SCALE
	ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ornament.modulate = Color(0.88,1.0,0.76,0.9)
	ornament.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.add_child(ornament)
	var content := VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation",13)
	var content_padding := MarginContainer.new()
	content_padding.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content_padding.offset_left = 38
	content_padding.offset_top = 38
	content_padding.offset_right = -38
	content_padding.offset_bottom = -38
	shell.add_child(content_padding)
	content_padding.add_child(content)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",10)
	content.add_child(header)
	var emblem := PanelContainer.new()
	emblem.custom_minimum_size = Vector2(70,70)
	var emblem_style := StyleBoxFlat.new()
	emblem_style.bg_color = Color("#10342f")
	emblem_style.border_color = Color("#d9b957")
	emblem_style.set_border_width_all(2)
	emblem_style.set_corner_radius_all(18)
	emblem.add_theme_stylebox_override("panel",emblem_style)
	header.add_child(emblem)
	var monogram := Control.new()
	monogram.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	monogram.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.add_child(monogram)
	var monogram_text := Label.new()
	monogram_text.text = "Aa"
	monogram_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	monogram_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	monogram_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	monogram_text.add_theme_font_override("font",shop_font(true))
	monogram_text.add_theme_font_size_override("font_size",34)
	monogram_text.add_theme_color_override("font_color",Color("#ffe18a"))
	monogram_text.add_theme_color_override("font_outline_color",Color("#4a3212"))
	monogram_text.add_theme_constant_override("outline_size",1)
	monogram_text.add_theme_color_override("font_shadow_color",Color("#00000099"))
	monogram_text.add_theme_constant_override("shadow_offset_x",1)
	monogram_text.add_theme_constant_override("shadow_offset_y",2)
	monogram.add_child(monogram_text)
	var monogram_rule := ColorRect.new()
	monogram_rule.position = Vector2(15,58)
	monogram_rule.size = Vector2(40,2)
	monogram_rule.color = Color("#d9b957")
	monogram_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	monogram.add_child(monogram_rule)
	var heading_column := VBoxContainer.new()
	heading_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_column.alignment = BoxContainer.ALIGNMENT_CENTER
	heading_column.add_child(upgrade_heading("Смена ника",30))
	var subtitle := label("Настройки имени игрока",17,Color("#c3d2e0"))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading_column.add_child(subtitle)
	header.add_child(heading_column)
	var close := button("",close_rename_dialog,46,26)
	close.custom_minimum_size = Vector2(46,46)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.tooltip_text = "Закрыть окно"
	var close_style := StyleBoxFlat.new()
	close_style.bg_color = Color("#15352f")
	close_style.border_color = Color("#caa84e")
	close_style.set_border_width_all(1)
	close_style.set_corner_radius_all(9)
	close_style.shadow_color = Color("#ddb64b55")
	close_style.shadow_size = 3
	var close_hover_style := close_style.duplicate() as StyleBoxFlat
	close_hover_style.bg_color = Color("#24533a")
	close_hover_style.border_color = Color("#ffe18a")
	close_hover_style.shadow_size = 6
	var close_pressed_style := close_style.duplicate() as StyleBoxFlat
	close_pressed_style.bg_color = Color("#102720")
	close.add_theme_stylebox_override("normal",close_style)
	close.add_theme_stylebox_override("focus",close_style)
	close.add_theme_stylebox_override("hover",close_hover_style)
	close.add_theme_stylebox_override("pressed",close_pressed_style)
	var close_mark := Control.new()
	close_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close_mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	close.add_child(close_mark)
	for points in [PackedVector2Array([Vector2(16,16),Vector2(30,30)]),PackedVector2Array([Vector2(30,16),Vector2(16,30)])]:
		var x_shadow := Line2D.new()
		x_shadow.points = points
		x_shadow.width = 4.5
		x_shadow.default_color = Color("#26301d")
		x_shadow.begin_cap_mode = Line2D.LINE_CAP_ROUND
		x_shadow.end_cap_mode = Line2D.LINE_CAP_ROUND
		close_mark.add_child(x_shadow)
		var x_stroke := Line2D.new()
		x_stroke.points = points
		x_stroke.width = 2.2
		x_stroke.default_color = Color("#ffe18a")
		x_stroke.begin_cap_mode = Line2D.LINE_CAP_ROUND
		x_stroke.end_cap_mode = Line2D.LINE_CAP_ROUND
		close_mark.add_child(x_stroke)
	header.add_child(close)
	var current_name := PanelContainer.new()
	current_name.add_theme_stylebox_override("panel",profile_card_style())
	content.add_child(current_name)
	var current_row := HBoxContainer.new()
	current_row.add_theme_constant_override("separation",8)
	current_name.add_child(current_row)
	var current_caption := label("Сейчас",18,Color("#c3d2e0"))
	current_caption.custom_minimum_size.x = 58
	current_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	current_caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	current_row.add_child(current_caption)
	var current_value := label(nickname if not nickname.is_empty() else "Игрок",20,Color("#f4f7fb"))
	current_value.name = "RenameCurrentNickname"
	current_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	current_value.autowrap_mode = TextServer.AUTOWRAP_OFF
	current_value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	current_row.add_child(current_value)
	var current_value_spacer := Control.new()
	current_value_spacer.custom_minimum_size.x = 58
	current_value_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	current_row.add_child(current_value_spacer)
	var rules := PanelContainer.new()
	rules.add_theme_stylebox_override("panel",profile_card_style())
	content.add_child(rules)
	var rule_list := VBoxContainer.new()
	rule_list.add_theme_constant_override("separation",5)
	rules.add_child(rule_list)
	var rules_title := upgrade_heading("Перед сохранением",19)
	rules_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rule_list.add_child(rules_title)
	for rule in [
		"Ник виден игрокам в игре и городских чатах.",
		"От 2 до 30 символов; имя должно быть свободно.",
		"Без символов < > и служебных знаков.",
		"Смена бесплатная, повторная — раз в 7 дней.",
		"Предыдущий ник виден ещё 3 дня.",
	]:
		var rule_label := label("•  "+rule,17,Color("#e1ebf5"))
		rule_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		rule_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rule_list.add_child(rule_label)
	var field_caption := label("Новый ник",18,Color("#c3d2e0"))
	field_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	content.add_child(field_caption)
	rename_name_field = LineEdit.new()
	rename_name_field.name = "RenameNicknameInput"
	rename_name_field.text = ""
	rename_name_field.placeholder_text = "Введите новый ник"
	rename_name_field.max_length = 30
	rename_name_field.custom_minimum_size.y = 62
	rename_name_field.add_theme_font_size_override("font_size",22)
	rename_name_field.add_theme_color_override("font_color",Color("#f4f7fb"))
	rename_name_field.add_theme_color_override("font_placeholder_color",Color("#8392a5"))
	var input_style := StyleBoxFlat.new()
	input_style.bg_color = Color("#0b1524")
	input_style.border_color = Color("#40536b")
	input_style.set_border_width_all(1)
	input_style.set_corner_radius_all(14)
	input_style.set_content_margin(SIDE_LEFT,14)
	input_style.set_content_margin(SIDE_RIGHT,14)
	for state in ["normal","focus"]:
		rename_name_field.add_theme_stylebox_override(state,input_style)
	content.add_child(rename_name_field)
	rename_status_label = label("Проверяем срок смены имени…",17,Color("#ffda72"))
	rename_status_label.name = "RenameAvailabilityStatus"
	rename_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rename_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(rename_status_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",10)
	content.add_child(actions)
	var cancel := button("Отмена",close_rename_dialog,54,18)
	var cancel_style := StyleBoxFlat.new()
	cancel_style.bg_color = Color("#17263b")
	cancel_style.border_color = Color("#43546b")
	cancel_style.set_border_width_all(1)
	cancel_style.set_corner_radius_all(15)
	for state in ["normal","hover","pressed","focus"]:
		cancel.add_theme_stylebox_override(state,cancel_style)
	cancel.add_theme_color_override("font_color",Color("#dce8f4"))
	actions.add_child(cancel)
	rename_save_button = button("Сохранить ник",func(): rename_player(rename_name_field.text,rename_name_field),54,18)
	rename_save_button.name = "RenameSaveButton"
	var save_style := StyleBoxFlat.new()
	save_style.bg_color = Color("#e9b943")
	save_style.border_color = Color("#ffe18a")
	save_style.set_border_width_all(1)
	save_style.set_corner_radius_all(15)
	for state in ["normal","hover","pressed","focus"]:
		rename_save_button.add_theme_stylebox_override(state,save_style)
	rename_save_button.add_theme_color_override("font_color",Color("#17202b"))
	rename_save_button.add_theme_color_override("font_disabled_color",Color("#6f7882"))
	actions.add_child(rename_save_button)
	call_deferred("refresh_rename_dialog_rules")

func close_rename_dialog():
	if is_instance_valid(rename_overlay):
		rename_overlay.queue_free()
	rename_overlay = null
	rename_name_field = null
	rename_status_label = null
	rename_save_button = null

func refresh_rename_dialog_rules():
	if not is_instance_valid(rename_overlay) or online_client == null:
		return
	var result: Dictionary = await online_client.call_rpc("game_my_nickname")
	if not is_instance_valid(rename_overlay):
		return
	var entry: Dictionary = {}
	if result.ok and result.get("data") is Array and not result.data.is_empty():
		entry = result.data[0]
	elif result.ok and result.get("data") is Dictionary:
		entry = result.data
	if not entry.is_empty():
		nickname = str(entry.get("nickname",nickname))
		old_nickname = str(entry.get("old_nickname","")) if entry.get("old_nickname") != null else ""
		if entry.has("can_change"):
			nickname_change_allowed = bool(entry.can_change)
		if entry.get("next_change_at") != null:
			nickname_next_change_epoch = server_timestamp_epoch(entry.next_change_at)
		var current_value := rename_overlay.find_child("RenameCurrentNickname",true,false) as Label
		if is_instance_valid(current_value):
			current_value.text = nickname
		update_rename_dialog_status()
	elif is_instance_valid(rename_status_label):
		if not nickname_change_allowed and nickname_next_change_epoch > int(Time.get_unix_time_from_system()):
			update_rename_dialog_status()
		else:
			rename_status_label.text = "Подключение для проверки недоступно. Сервер проверит смену при сохранении."
			rename_save_button.disabled = false

func server_timestamp_epoch(value: Variant) -> int:
	if value == null:
		return 0
	var normalized := str(value).replace("T"," ").left(19)
	return int(Time.get_unix_time_from_datetime_string(normalized))

func update_rename_dialog_status():
	if not is_instance_valid(rename_status_label) or not is_instance_valid(rename_save_button):
		return
	if nickname_change_allowed or nickname_next_change_epoch <= int(Time.get_unix_time_from_system()):
		rename_status_label.text = "Имя можно изменить сейчас."
		rename_status_label.add_theme_color_override("font_color",Color("#85e8aa"))
		rename_save_button.disabled = false
		return
	var remaining := nickname_next_change_epoch-int(Time.get_unix_time_from_system())
	var days := floori(float(remaining)/86400.0)
	var hours := floori(float(remaining%86400)/3600.0)
	rename_status_label.text = "Повторная смена доступна через %d д. %d ч." % [days,hours]
	rename_status_label.add_theme_color_override("font_color",Color("#ffda72"))
	rename_save_button.disabled = true

func rename_player(value: String, origin: LineEdit):
	if name_change_busy:
		return
	var now = int(Time.get_unix_time_from_system())
	value = value.strip_edges()
	if value.length() < 2 or value.length() > 30:
		if is_instance_valid(rename_status_label):
			rename_status_label.text = "Введите ник длиной от 2 до 30 символов."
		return
	if value == nickname:
		if is_instance_valid(rename_status_label):
			rename_status_label.text = "Это уже ваш текущий ник."
		return
	if not nickname_change_allowed and nickname_next_change_epoch > now:
		update_rename_dialog_status()
		return
	name_change_busy = true
	origin.editable = false
	if is_instance_valid(rename_status_label):
		rename_status_label.text = "Сохраняем новый ник…"
	if is_instance_valid(rename_save_button):
		rename_save_button.disabled = true
	var result = await online_client.call_rpc("game_set_nickname",{"p_nickname":value})
	name_change_busy = false
	if not result.ok:
		if is_instance_valid(origin):
			origin.editable = true
		var error_text := str(result.get("error","Не удалось изменить имя"))
		if is_instance_valid(rename_status_label):
			rename_status_label.text = error_text
			rename_status_label.add_theme_color_override("font_color",Color("#ffb79e"))
		if is_instance_valid(rename_save_button):
			rename_save_button.disabled = not nickname_change_allowed and nickname_next_change_epoch > int(Time.get_unix_time_from_system())
		return
	old_nickname = nickname
	nickname = value
	renamed_at = now
	nickname_change_allowed = false
	nickname_next_change_epoch = now+7*24*60*60
	save_game()
	if is_instance_valid(rename_overlay):
		close_rename_dialog()
	if current == 8:
		profile_page()
	refresh()

func manager_page():
	set_header_visible(true)
	clear()
	body.add_child(button("Профильные менеджеры",open_construction_page.bind("specialists"),56,19))
	body.add_theme_constant_override("separation",13)
	upgrade_bold.font_names = PackedStringArray(["Segoe UI","Roboto","Noto Sans","DejaVu Sans"])
	upgrade_bold.font_weight = 700
	var title := upgrade_heading("Улучшения",40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	body.add_child(label("Нанимайте менеджеров и увеличивайте пассивный доход",21,Color("#bfc1cc")))
	add_upgrade_tabs("Менеджеры")
	if personal_wallet_blocks_local_economy():
		manager_hire_button = null
		manager_training_button = null
		var account_id := str(online_client.user_id)
		for action in ["hire","claim"]:
			if not personal_ordinary_manager_saved_nonce(account_id,action).is_empty():
				personal_ordinary_manager_pending_action = action
				break
		personal_ordinary_managers_panel()
		if server_manager_income_active and not personal_ordinary_manager_fresh:
			refresh_personal_ordinary_manager_status.call_deferred(account_id)
		return
	if player_level() < 10:
		var locked := PanelContainer.new()
		locked.custom_minimum_size.y = 208
		locked.add_theme_stylebox_override("panel",NavigationArt.panel(true))
		body.add_child(locked)
		var lock_content := VBoxContainer.new()
		lock_content.alignment = BoxContainer.ALIGNMENT_CENTER
		lock_content.add_theme_constant_override("separation",9)
		locked.add_child(lock_content)
		var emblem := icon_view(REDESIGN_ASSETS+"icons/build.svg",Vector2(92,78))
		emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lock_content.add_child(emblem)
		var locked_title := upgrade_heading("Команда откроется на 10 уровне",23)
		locked_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_content.add_child(locked_title)
		var progress := ProgressBar.new()
		progress.max_value = 10
		progress.value = player_level()
		progress.show_percentage = false
		progress.custom_minimum_size = Vector2(260,13)
		progress.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		progress.add_theme_stylebox_override("fill",style(Color("#e0b448"),7,0))
		progress.add_theme_stylebox_override("background",style(Color("#39404d"),7,0))
		lock_content.add_child(progress)
		var level_caption := label("Уровень %d / 10" % player_level(),18,Color("#f1cb75"))
		level_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_content.add_child(level_caption)
		return
	var team := PanelContainer.new()
	team.custom_minimum_size.y = 112
	team.add_theme_stylebox_override("panel",NavigationArt.panel(true))
	body.add_child(team)
	var team_row := HBoxContainer.new()
	team_row.add_theme_constant_override("separation",12)
	team.add_child(team_row)
	var team_emblem := texture_view(REDESIGN_ASSETS+"icons/build.svg",Vector2(88,78))
	team_emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	team_row.add_child(team_emblem)
	var team_info := VBoxContainer.new()
	team_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	team_row.add_child(team_info)
	team_info.add_child(upgrade_heading("Команда города",23))
	var team_caption := label("%s · уровень команды %d" % [manager_count_text(managers),manager_level],17,Color("#bfc1cc"))
	team_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if server_manager_income_active:
		team_caption.text = "Saved local count: %s, training %d. Not imported into the server team." % [manager_count_text(managers),manager_level]
	team_caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	team_info.add_child(team_caption)
	var total_income := upgrade_heading("+%s монет/с" % format_number(manager_income_per_second()),18)
	total_income.add_theme_color_override("font_color",Color("#f4bd45"))
	if server_manager_income_active:
		total_income.text = "Saved local income estimate: %s/s (not credited)" % format_number(manager_income_per_second(managers,manager_level))
	total_income.custom_minimum_size.x = 166
	total_income.size_flags_horizontal = Control.SIZE_SHRINK_END
	total_income.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	total_income.autowrap_mode = TextServer.AUTOWRAP_OFF
	total_income.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	team_row.add_child(total_income)

	var hire_cost := manager_hire_cost()
	manager_hire_button = add_economy_action_card(
		"Нанять менеджера",
		"profile",
		"Доход команды вырастет на %s монет/с" % format_number(manager_income_per_second(managers+1)-manager_income_per_second()),
		"Бесплатно · первый" if managers == 0 else format_number(hire_cost),
		"Нанять",
		buy.bind("manager"),
		coins < hire_cost
	)
	manager_hire_button.name = "ManagerHireButton"
	manager_hire_button.disabled = manager_hire_button.disabled or server_manager_income_active
	var training_cost := manager_training_cost()
	manager_training_button = add_economy_action_card(
		"Обучить команду",
		"coin-growth",
		"Доход команды: %s → %s монет/с" % [format_number(manager_income_per_second()),format_number(manager_income_per_second(managers,manager_level+1))],
		format_number(training_cost),
		"Обучить",
		train_manager,
		managers == 0 or coins < training_cost
	)
	manager_training_button.name = "ManagerTrainingButton"
	manager_training_button.disabled = manager_training_button.disabled or server_manager_income_active

func personal_ordinary_managers_panel() -> void:
	var panel := PanelContainer.new()
	panel.name = "PersonalOrdinaryManagersPanel"
	panel.add_theme_stylebox_override("panel",NavigationArt.panel(true))
	body.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",10)
	panel.add_child(content)
	var heading := upgrade_heading("Менеджеры тапалки",24)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(heading)
	var stats := label("",18,Color("#65ded1"))
	stats.name = "OrdinaryManagerStats"
	content.add_child(stats)
	var note := label("",17,Color("#e7bd78"))
	note.name = "OrdinaryManagerNote"
	content.add_child(note)
	var hire := button("Нанять менеджера",perform_personal_ordinary_manager_action.bind("hire"),58,17)
	hire.name = "OrdinaryManagerHireButton"
	hire.clip_text = true
	content.add_child(hire)
	var claim := button("Забрать доход",perform_personal_ordinary_manager_action.bind("claim"),58,17)
	claim.name = "OrdinaryManagerClaimButton"
	claim.clip_text = true
	content.add_child(claim)
	var refresh_button := button("Проверить сервер",func(): refresh_personal_ordinary_manager_status(str(online_client.user_id)),50,17)
	refresh_button.clip_text = true
	content.add_child(refresh_button)
	content.add_child(label("Один менеджер даёт 120 монет в час. Доход копится до 24 часов и выдаётся кнопкой «Забрать доход». Строительная бригада работает отдельно.",16,Color("#bfc1cc")))
	if managers > 0:
		content.add_child(label("В старом сохранении: %s. Они не входят в серверную команду и не начисляют серверный доход." % manager_count_text(managers),15,Color("#bfc1cc")))
	update_personal_ordinary_manager_panel()

func update_personal_ordinary_manager_panel() -> void:
	var panel := body.find_child("PersonalOrdinaryManagersPanel",true,false)
	if not is_instance_valid(panel) or not panel.is_inside_tree() or panel.is_queued_for_deletion():
		return
	var stats := panel.find_child("OrdinaryManagerStats",true,false) as Label
	var note := panel.find_child("OrdinaryManagerNote",true,false) as Label
	var hire := panel.find_child("OrdinaryManagerHireButton",true,false) as Button
	var claim := panel.find_child("OrdinaryManagerClaimButton",true,false) as Button
	var ready := personal_ordinary_manager_ready()
	var pending := personal_ordinary_manager_pending_action
	var count := personal_ordinary_manager_count
	var remaining_taps := maxi(0,1000-personal_ordinary_manager_confirmed_taps)
	var shortage := maxi(0,personal_ordinary_manager_next_price-personal_wallet_balance)
	stats.text = "Команда: %d / 10\nТапы: %s / 1 000\nДоход команды: %s монет в час" % [
		count,format_number(personal_ordinary_manager_confirmed_taps),format_number(personal_ordinary_manager_hourly_rate)] if ready else "Серверная команда · данные не подтверждены"
	var reasons: Array[String] = []
	if personal_ordinary_manager_busy:
		reasons.append("Ждём ответ сервера.")
	elif not pending.is_empty():
		reasons.append("Последний запрос ещё не подтверждён. Повтори его: нового списания не будет.")
	elif not ready:
		reasons.append("Подключись к серверу и проверь доступность.")
	elif count >= 10:
		reasons.append("Команда укомплектована.")
	else:
		if remaining_taps > 0:
			reasons.append("До найма: ещё %s подтверждённых тапов." % format_number(remaining_taps))
		if shortage > 0:
			reasons.append("Не хватает %s личных монет." % format_number(shortage))
	note.text = "\n".join(reasons)
	note.visible = not reasons.is_empty()
	hire.text = "Проверить прошлый найм" if pending == "hire" else ("Нанять · %s монет" % format_number(personal_ordinary_manager_next_price) if ready and count < 10 else "Нанять менеджера")
	claim.text = "Проверить прошлую выплату" if pending == "claim" else ("Забрать · %s монет" % format_number(personal_ordinary_manager_claimable) if ready and personal_ordinary_manager_claimable > 0 else "Забрать доход")
	var can_reconcile := server_manager_income_active and str(online_client.user_id) == personal_wallet_account_id
	hire.disabled = personal_ordinary_manager_busy or (not can_reconcile if pending == "hire" else (not pending.is_empty() or not ready or count >= 10 or remaining_taps > 0 or shortage > 0))
	claim.disabled = personal_ordinary_manager_busy or (not can_reconcile if pending == "claim" else (not pending.is_empty() or not ready or personal_ordinary_manager_claimable <= 0))


func manager_count_text(count: int) -> String:
	var last_two := count % 100
	var last_digit := count % 10
	var noun := "менеджеров"
	if last_digit == 1 and last_two != 11:
		noun = "менеджер"
	elif last_digit >= 2 and last_digit <= 4 and not (last_two >= 12 and last_two <= 14):
		noun = "менеджера"
	return "%d %s" % [count,noun]

func add_economy_action_card(title: String, icon_name: String, detail: String, price_text: String, action_text: String, callback: Callable, disabled: bool, level: int = -1, level_limit: int = 0, price_above_button: bool = false) -> Button:
	var shell := PanelContainer.new()
	shell.custom_minimum_size.y = 142
	shell.add_theme_stylebox_override("panel",NavigationArt.panel(true))
	body.add_child(shell)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",11)
	shell.add_child(row)
	var icon := texture_view(REDESIGN_ASSETS+"icons/%s.svg" % icon_name,Vector2(84,82))
	icon.modulate = Color("#f1cb75")
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var divider := ColorRect.new()
	divider.color = Color("#655a77")
	divider.custom_minimum_size = Vector2(1,92)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(divider)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(info)
	info.add_child(upgrade_heading(title,24))
	var description := label(detail,18,Color("#dbe7f3"))
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(description)
	if level >= 0:
		var level_caption := label("Ур. %d / %d" % [level,level_limit],18,Color("#edf7ff"))
		level_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(level_caption)
		var progress := ProgressBar.new()
		progress.max_value = level_limit
		progress.value = level
		progress.custom_minimum_size.y = 12
		progress.show_percentage = false
		progress.add_theme_stylebox_override("fill",style(Color("#9b69eb"),7,0))
		progress.add_theme_stylebox_override("background",style(Color("#39404d"),7,0))
		info.add_child(progress)
	var action := VBoxContainer.new()
	if price_above_button:
		action.custom_minimum_size.x = 166
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(action)
		var price_row := HBoxContainer.new()
		price_row.alignment = BoxContainer.ALIGNMENT_CENTER
		action.add_child(price_row)
		if price_text not in ["Бесплатно","Максимум"]:
			price_row.add_child(texture_view(REDESIGN_ASSETS+"icons/coin.svg",Vector2(29,29)))
		var price := upgrade_heading(price_text,23)
		if callback == Callable(self, "refill_energy"):
			refill_price_label = price
		price.autowrap_mode = TextServer.AUTOWRAP_OFF
		price.add_theme_color_override("font_color",Color("#f4bd45"))
		price_row.add_child(price)
	var action_button := button(action_text,callback,50,21)
	if not price_above_button:
		action_button.custom_minimum_size.x = 142
		action_button.size_flags_horizontal = Control.SIZE_SHRINK_END
		action_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action_button.disabled = disabled
	action_button.add_theme_font_override("font",upgrade_bold)
	action_button.add_theme_stylebox_override("normal",upgrade_gold_button())
	action_button.add_theme_color_override("font_color",Color("#251a05"))
	if price_above_button:
		action.add_child(action_button)
	else:
		var price_chip := PanelContainer.new()
		price_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var chip_style := StyleBoxFlat.new()
		chip_style.bg_color = Color("#101a2b")
		chip_style.border_color = Color("#8b7442")
		chip_style.set_border_width_all(1)
		chip_style.set_corner_radius_all(12)
		chip_style.content_margin_left = 9
		chip_style.content_margin_right = 9
		chip_style.content_margin_top = 2
		chip_style.content_margin_bottom = 2
		price_chip.add_theme_stylebox_override("panel",chip_style)
		info.add_child(price_chip)
		var price_row := HBoxContainer.new()
		price_row.add_theme_constant_override("separation",6)
		price_chip.add_child(price_row)
		if price_text != "Бесплатно · первый":
			price_row.add_child(texture_view(REDESIGN_ASSETS+"icons/coin.svg",Vector2(24,24)))
		var price := upgrade_heading("%s монет" % price_text if price_text != "Бесплатно · первый" else price_text,19)
		price.add_theme_color_override("font_color",Color("#f4bd45"))
		price.autowrap_mode = TextServer.AUTOWRAP_OFF
		price_row.add_child(price)
		row.add_child(action_button)
	return action_button

func train_manager():
	if reject_local_personal_transaction("Локальная прокачка менеджера"):
		notify("Manager income is server-managed for this account.")
		return
	var cost := manager_training_cost()
	if player_level() < 10 or managers == 0 or coins < cost:
		notify("Нужен менеджер и %d монет" % cost)
		return
	check_day()
	coins -= cost
	daily_spent += cost
	total_spent += cost
	manager_level += 1
	save_game()
	manager_page()

func tap(viewport_position: Vector2 = Vector2.INF):
	if is_instance_valid(settings_overlay):
		return
	if is_instance_valid(rank_dialog):
		return
	if transfer_busy or not game_unlocked or paused_at > 0 or not is_instance_valid(tap_btn) or not tap_btn.is_inside_tree() or tap_btn.is_queued_for_deletion():
		return
	if personal_wallet_blocks_local_economy():
		if server_manager_income_active and personal_wallet_status == "server" and personal_wallet_balance_fresh:
			await queue_confirmed_tap(viewport_position)
		else:
			notify("Сначала восстановите связь с серверным кошельком; старые локальные монеты не используются.")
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
	combo = mini(50,combo+1) if now_ms-last_tap_ms < 700 else 1
	last_tap_ms = now_ms
	var earned = tap_reward()
	var critical = false
	if randf() < critical_level*0.02:
		earned *= 2
		critical_hits += 1
		critical = true
	credit_coins(earned)
	super_coins += 1
	taps += 1
	daily_taps += 1
	weekly_taps += 1
	if effects_enabled:
		if viewport_position == Vector2.INF:
			viewport_position = get_viewport().get_mouse_position()
			var hit_transform := tap_btn.get_global_transform_with_canvas()
			if not Rect2(Vector2.ZERO,tap_btn.size).has_point(hit_transform.affine_inverse()*viewport_position):
				viewport_position = hit_transform*(tap_btn.size*0.5)
		tap_reference.show_tap_feedback(viewport_position,earned,critical)
		if is_instance_valid(tap_sparks):
			tap_sparks.burst(critical)

	refresh()

func tap_reward() -> int:
	var base := Economy.tap_value(power)
	var amount := base + floori(base * combo / 100.0)
	return amount*2 if int(Time.get_unix_time_from_system()) < boost_until else amount

func stage_progress() -> float:
	var floor_goal = (stage-1)*(stage-1)*2500
	return 100.0 if stage == 20 else clampf(100.0*(contribution-floor_goal)/float(stage_goal()-floor_goal),0,100)

func advance():
	while stage < 20 and contribution >= stage_goal():
		stage += 1
		notify("Новый этап города: "+STAGES[stage-1])
		celebrate_city_progress()

func celebrate_city_progress():
	if equipped_cosmetics.tap == "restoration_fireworks" and is_instance_valid(tap_sparks) and tap_sparks.is_inside_tree():
		tap_sparks.burst(true)

func upgrade_cost(kind: String) -> int:
	if kind == "manager":
		return manager_hire_cost()
	if not Economy.BASE_PRICES.has(kind):
		return -1
	var starting_level := 0 if kind in ["income","critical"] else 1
	return Economy.price(Economy.BASE_PRICES[kind], upgrade_level(kind) - starting_level)

func upgrade_available(kind: String) -> bool:
	if not UPGRADE_LIMITS.has(kind) or upgrade_level(kind) >= UPGRADE_LIMITS[kind] or upgrade_cost(kind) < 0:
		return false
	if server_manager_income_active and kind == "income":
		return personal_wallet_status == "server" and personal_wallet_balance_fresh and personal_income_upgrade_fresh and not personal_income_upgrade_busy and personal_upgrade_account_current() and personal_wallet_balance >= upgrade_cost(kind)
	if server_manager_income_active and kind in ["energy", "regen"]:
		return personal_wallet_status == "server" and personal_wallet_balance_fresh and personal_upgrade_levels_fresh and not personal_upgrade_busy and personal_upgrade_account_current() and personal_wallet_balance >= upgrade_cost(kind)
	return not personal_wallet_blocks_local_economy() and coins >= upgrade_cost(kind)

func personal_upgrade_account_current() -> bool:
	return OnlineClient.valid_account_id(str(online_client.user_id)) and str(online_client.user_id) == personal_wallet_account_id

func new_personal_upgrade_nonce() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 15) | 64
	bytes[8] = (bytes[8] & 63) | 128
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0,8),hex.substr(8,4),hex.substr(12,4),hex.substr(16,4),hex.substr(20)]

func ensure_personal_upgrade_nonce(account_id: String, kind: String) -> String:
	var key := account_id + ":" + kind
	if personal_upgrade_nonces.has(key):
		return str(personal_upgrade_nonces[key])
	var nonce := ""
	var config := ConfigFile.new()
	if not VisualPreview.active() and config.load("user://personal_upgrade_requests.cfg") == OK:
		nonce = str(config.get_value("requests", key, ""))
	if nonce.is_empty():
		nonce = new_personal_upgrade_nonce()
	personal_upgrade_nonces[key] = nonce
	if not VisualPreview.active():
		config.set_value("requests", key, nonce)
		config.save("user://personal_upgrade_requests.cfg")
	return nonce

func clear_personal_upgrade_nonce(account_id: String, kind: String, nonce: String) -> void:
	var key := account_id + ":" + kind
	if str(personal_upgrade_nonces.get(key, "")) != nonce:
		return
	personal_upgrade_nonces.erase(key)
	if not VisualPreview.active():
		var config := ConfigFile.new()
		if config.load("user://personal_upgrade_requests.cfg") == OK:
			config.erase_section_key("requests", key)
			config.save("user://personal_upgrade_requests.cfg")

func purchase_personal_energy_upgrade(kind: String, from_upgrades: bool = false) -> void:
	var account_id := str(online_client.user_id)
	if kind not in ["energy", "regen"] or not server_manager_income_active:
		return
	if not personal_upgrade_account_current() or personal_wallet_status != "server" or not personal_wallet_balance_fresh or not personal_upgrade_levels_fresh:
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
		update_personal_wallet_hud()
		notify("Серверные данные не подтверждены; покупка отключена. Локальные монеты не списывались.")
		return
	if personal_upgrade_busy or upgrade_level(kind) >= UPGRADE_LIMITS[kind]:
		return
	if personal_wallet_balance < upgrade_cost(kind):
		notify("На серверном балансе недостаточно монет")
		return
	personal_upgrade_busy = true
	refresh()
	var nonce := ensure_personal_upgrade_nonce(account_id, kind)
	var response: Dictionary = await online_client.call_rpc("game_purchase_personal_energy_upgrade_v1", {"p_request": nonce, "p_upgrade": kind})
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	personal_upgrade_busy = false
	if not response.get("ok", false) or not response.get("data") is Dictionary:
		personal_wallet_balance_fresh = false
		personal_upgrade_levels_fresh = false
		personal_wallet_status = "offline_active"
		update_personal_wallet_hud()
		refresh()
		notify("Покупка не подтверждена. Серверный баланс скрыт; повтор использует тот же запрос.")
		await refresh_personal_wallet_status(account_id)
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled", false)):
		personal_wallet_balance_fresh = false
		personal_upgrade_levels_fresh = false
		personal_wallet_status = "offline_active"
		update_personal_wallet_hud()
		refresh()
		notify("Серверный кошелёк недоступен для покупки; локальная оплата отключена.")
		return
	if str(data.get("upgrade", "")) != kind or not data.has("balance") or not data.get("levels") is Dictionary:
		personal_wallet_balance_fresh = false
		personal_upgrade_levels_fresh = false
		personal_wallet_status = "offline_active"
		update_personal_wallet_hud()
		refresh()
		notify("Ответ покупки неполный; локальные данные не применяются.")
		return
	if not apply_personal_energy_upgrade_levels(data.levels) or int(data.levels.get(kind, 0)) != int(data.get("level", -1)):
		personal_wallet_balance_fresh = false
		personal_upgrade_levels_fresh = false
		personal_wallet_status = "offline_active"
		update_personal_wallet_hud()
		refresh()
		return
	personal_wallet_balance = int(data.balance)
	personal_wallet_balance_fresh = true
	personal_wallet_status = "server"
	personal_energy_fresh = false
	var energy_response: Dictionary = await online_client.call_rpc("game_personal_energy_status_v1")
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	if not energy_response.get("ok", false) or not energy_response.get("data") is Dictionary or not bool(energy_response.data.get("enabled", false)) or not apply_personal_energy_state(energy_response.data):
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
		personal_energy_fresh = false
		clear_personal_upgrade_nonce(account_id, kind, nonce)
		update_personal_wallet_hud()
		refresh()
		return
	personal_wallet_balance = int(energy_response.data.balance)
	clear_personal_upgrade_nonce(account_id, kind, nonce)
	update_personal_wallet_hud()
	if is_instance_valid(personal_upgrade_status_label):
		personal_upgrade_status_label.text = "Уровень и списание подтверждены сервером"
	if from_upgrades:
		show_screen(7)
	else:
		energy_page()
	refresh()

func buy(kind: String, from_upgrades: bool = false):
	if server_manager_income_active and kind == "income":
		await perform_personal_income_upgrade_action("purchase")
		return
	if server_manager_income_active and kind in ["energy", "regen"]:
		await purchase_personal_energy_upgrade(kind, from_upgrades)
		return
	if reject_local_personal_transaction("Покупка за локальные монеты"):
		notify("Manager income is server-managed for this account.")
		return
	check_day()
	var cost := upgrade_cost(kind)
	if cost < 0 or (UPGRADE_LIMITS.has(kind) and upgrade_level(kind) >= UPGRADE_LIMITS[kind]):
		return
	if kind == "manager" and player_level() < 10:
		notify("Менеджеры открываются на 10 уровне")
		return
	if coins < cost:
		notify("Нужно %d монет" % cost)
		return
	coins -= cost
	daily_spent += cost
	total_spent += cost
	match kind:
		"income": passive_upgrade_level += 1
		"power": power += 1
		"energy": reserve_level += 1
		"regen": regen += 1
		"critical": critical_level += 1
		"manager": managers += 1
	save_game()
	if from_upgrades or (kind == "power" and current == 7):
		show_screen(7)
	elif kind == "manager":
		manager_page()
	elif kind == "energy" or kind == "regen":
		energy_page()
	elif kind == "critical":
		notify("Шанс критического удара увеличен до %d%%" % (critical_level*2))
		boost_page()
	else:
		show_screen(3)
	refresh()

func tap_task_reward(base: int) -> int:
	var paid_levels := clampi(power - 1, 0, UPGRADE_LIMITS.power - 1)
	return roundi(base * (1.0 + 0.02 * paid_levels))

func claim_weekly():
	if reject_local_personal_transaction("Weekly coin reward"):
		return
	check_day()
	if weekly_claimed or weekly_taps < 15000:
		return
	weekly_claimed = true
	completed_tasks_total += 1
	credit_coins(tap_task_reward(WEEKLY_TAP_REWARD))
	super_coins += 50
	save_game()
	show_screen(2)

func claim_daily():
	if reject_local_personal_transaction("Daily coin reward"):
		return
	check_day()
	if daily_reward_day == day:
		return
	daily_reward_day = day
	completed_tasks_total += 1
	credit_coins(500)
	super_coins += 1
	save_game()
	notify("Ежедневная награда: +500 монет и +1 супермонета")
	show_screen(2)

func open_featured_task():
	if personal_wallet_blocks_local_economy():
		open_quests(0)
		return
	check_day()
	if daily_taps >= FEATURED_TASK_GOAL and FEATURED_TASK_ID not in claimed:
		claim(FEATURED_TASK_ID,tap_task_reward(FEATURED_TASK_REWARD),3,10)
	else:
		open_quests(0)

func claim(id: int, reward: int, return_screen: int = 2, super_reward: int = 0):
	if reward > 0 and reject_local_personal_transaction("Task coin reward"):
		return
	check_day()
	var goal := 0
	var value := 0
	match id:
		0:
			goal = 100
			value = daily_taps
		1:
			goal = FEATURED_TASK_GOAL
			value = daily_taps
		2:
			goal = 2000
			value = daily_taps
		3:
			goal = 1000
			value = daily_spent
		4:
			goal = 10000
			value = daily_spent
		5:
			goal = 1
			value = daily_contributions
		6:
			goal = 1
			value = daily_invites
		7:
			goal = 1
			value = daily_boosts
		8:
			goal = FEATURED_TASK_GOAL
			value = daily_taps
		9:
			goal = 1
			value = daily_contributions
		10:
			goal = 1
			value = daily_invites
		11:
			goal = 1
			value = daily_boosts
		_:
			return
	if value < goal:
		notify("Задание ещё не выполнено")
		show_screen(2)
		return
	if id in claimed:
		return
	claimed.append(id)
	completed_tasks_total += 1
	credit_coins(reward)
	super_coins += maxi(0,super_reward)
	save_game()
	if return_screen == 3:
		var reward_text := "Награда получена: +%s монет" % format_number(reward)
		if super_reward > 0:
			reward_text += " и +%s супермонет" % format_number(super_reward)
		notify(reward_text)
		refresh()
	else:
		show_screen(return_screen)

func check_day():
	var week = int(floor((Time.get_unix_time_from_system()+259200.0)/604800.0))
	if week > week_key:
		week_key = week
		weekly_taps = 0
		weekly_claimed = false
	var today = Time.get_date_string_from_system()
	if today > day:
		day = today
		daily_taps = 0
		daily_spent = 0
		daily_builds = 0
		daily_contributions = 0
		daily_invites = 0
		daily_boosts = 0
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
		update_effects_volume()
		return
	var f = FileAccess.open(AUDIO_SETTINGS,FileAccess.READ)
	if f == null:
		update_effects_volume()
		return
	var settings = JSON.parse_string(f.get_as_text())
	f.close()
	if settings is Dictionary:
		music_on = bool(settings.get("music",music_on))
		volume = saved_int(settings.get("volume"),volume,0,100)
		effects_volume = saved_int(settings.get("effects_volume"),effects_volume,0,100)
	update_effects_volume()

func load_gameplay_settings():
	if not FileAccess.file_exists(GAMEPLAY_SETTINGS):
		return
	var f = FileAccess.open(GAMEPLAY_SETTINGS,FileAccess.READ)
	if f == null:
		return
	var settings = JSON.parse_string(f.get_as_text())
	f.close()
	if settings is Dictionary:
		daily_notifications_enabled = bool(settings.get("daily_notifications",daily_notifications_enabled))
		city_notifications_enabled = bool(settings.get("city_notifications",city_notifications_enabled))
		text_chat_enabled = bool(settings.get("text_chat",text_chat_enabled))

func save_gameplay_settings():
	if VisualPreview.web():
		return
	var f = FileAccess.open(GAMEPLAY_SETTINGS,FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"daily_notifications":daily_notifications_enabled,"city_notifications":city_notifications_enabled,"text_chat":text_chat_enabled}))
		f.close()

func save_audio_settings():
	if VisualPreview.web():
		return
	var f = FileAccess.open(AUDIO_SETTINGS,FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"music":music_on,"volume":volume,"effects_volume":effects_volume}))
		f.close()

func update_music_volume():
	if is_instance_valid(audio):
		audio.volume_db = -80.0 if volume == 0 else linear_to_db(volume/100.0)-12.0

func sync_music():
	if not is_instance_valid(audio) or audio.stream == null:
		return
	if not music_on:
		audio.stop()
		audio.stream_paused = false
		return
	if not music_foreground:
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
	save_game()

func update_effects_volume():
	if is_instance_valid(click_audio):
		click_audio.volume_db = -80.0 if effects_volume == 0 else linear_to_db(effects_volume/100.0)-15.0

func toggle_vibration():
	vibration = not vibration
	save_game()
	refresh_settings()

func toggle_music():
	music_on = not music_on
	save_audio_settings()
	sync_music()
	save_game()
	refresh_settings()

func toggle_sound():
	sound_on = not sound_on
	save_game()
	refresh_settings()

func notify(t: String):
	if t.begins_with("Ежедневная награда") and not daily_notifications_enabled:
		return
	if t.begins_with("Новый этап города") and not city_notifications_enabled:
		return
	notice_text = t
	notice_until = Time.get_ticks_msec()+3000

func current_notice() -> String:
	return notice_text if Time.get_ticks_msec() < notice_until else ""

func refresh():
	check_day()
	refresh_shop_values()
	update_reward_indicators()
	refresh_development_purchase_buttons()
	for kind in ["energy", "regen"]:
		if upgrade_buttons.has(kind) and is_instance_valid(upgrade_buttons[kind]):
			upgrade_buttons[kind].disabled = not upgrade_available(kind)
	if is_instance_valid(profile_balance_value):
		profile_balance_value.text = personal_wallet_display_text()
	if is_instance_valid(profile_earned_value):
		profile_earned_value.text = format_number(earned_coins)
	if upgrade_stats.size() == 3:
		upgrade_stats[0].text = "%s / %s" % [format_number(int(energy)),format_number(capacity)]
		upgrade_stats[1].text = personal_wallet_display_text()
		upgrade_stats[2].text = display_hourly_income()
	if not is_instance_valid(hud):
		return
	if is_instance_valid(chat_shortcut):
		chat_shortcut.visible = text_chat_enabled
	update_shared_hud_values()
	update_rank_detail_progress()
	if is_instance_valid(super_hud):
		super_hud.text = display_super_balance()
	if is_instance_valid(income_hud):
		income_hud.text = display_hourly_income() + " / ч"
	hud.text = personal_wallet_display_text()
	update_personal_wallet_hud()
	if is_instance_valid(profile_hud):
		profile_hud.text = nickname if nickname != "" else "Игрок"

	if is_instance_valid(profile_detail_hud):
		profile_detail_hud.text = "%s • Ур. %d" % [city if city != "" else "Выбор города",player_level()]
	if is_instance_valid(profile_player_level_label):
		profile_player_level_label.text = "Уровень %d" % player_level()
	if is_instance_valid(stage_label):
		stage_label.text = "Личный этап %d / 20 • %s" % [stage,STAGES[stage-1]]
	if is_instance_valid(stage_meter):
		stage_meter.value = stage_progress()
	if Time.get_ticks_msec()-last_tap_ms >= 700:
		combo = 0
	if is_instance_valid(tap_reference):
		tap_reference.update_values()
	if is_instance_valid(boost_label):
		var remaining := maxi(0,boost_until-int(Time.get_unix_time_from_system()))
		boost_label.text = "Действует ещё %d сек" % remaining if remaining > 0 else "Готов к активации"
	if is_instance_valid(boost_timer_progress):
		var remaining := maxi(0,boost_until-int(Time.get_unix_time_from_system()))
		boost_timer_progress.value = remaining
		boost_timer_progress.visible = remaining > 0
	if is_instance_valid(critical_level_progress):
		critical_level_progress.value = critical_level
	if is_instance_valid(critical_price_caption):
		critical_price_caption.text = "МАКСИМУМ" if critical_level >= 15 else format_number(upgrade_cost("critical"))+" монет"
	if is_instance_valid(critical_buy_button):
		critical_buy_button.disabled = personal_wallet_blocks_local_economy() or critical_level >= 15 or coins < upgrade_cost("critical")
		critical_buy_button.text = "Максимум" if critical_level >= 15 else "Улучшить"
	if is_instance_valid(meter):
		meter.value = energy
	if is_instance_valid(energy_label):
		energy_label.text = "Энергия  %d / %d" % [int(energy),capacity]
	if is_instance_valid(energy_refill_button):
		var refill_price := energy_refill_cost()
		if server_manager_income_active:
			energy_refill_button.disabled = personal_wallet_status != "server" or not personal_wallet_balance_fresh or not personal_energy_fresh or energy >= capacity or personal_wallet_balance < refill_price
		else:
			energy_refill_button.disabled = personal_wallet_blocks_local_economy() or energy >= capacity or coins < refill_price
		refill_price_label.text = "—" if refill_price < 0 else format_number(refill_price)
	for kind in upgrade_buttons:
		upgrade_buttons[kind].disabled = not upgrade_available(kind)
	if is_instance_valid(boost_buy_button):
		var remaining := maxi(0,boost_until-int(Time.get_unix_time_from_system()))
		if server_manager_income_active:
			boost_buy_button.disabled = personal_wallet_status != "server" or not personal_wallet_balance_fresh or not personal_server_boost_fresh or personal_wallet_balance < boost_cost() or remaining > 0
		else:
			boost_buy_button.disabled = personal_wallet_blocks_local_economy() or coins < boost_cost() or remaining > 0
		boost_buy_button.text = "Активен" if remaining > 0 else "Активировать"
	if is_instance_valid(manager_hire_button):
		manager_hire_button.disabled = personal_wallet_blocks_local_economy() or player_level() < 10 or coins < manager_hire_cost()
	if is_instance_valid(manager_training_button):
		manager_training_button.disabled = personal_wallet_blocks_local_economy() or managers == 0 or coins < manager_training_cost()

func refresh_development_purchase_buttons():
	for index in development_purchase_buttons:
		development_purchase_buttons[index].disabled = personal_wallet_blocks_local_economy() or development_levels[index] >= 10 or coins < development_cost(index)

func _process(delta):
	cloud_sync_clock += delta
	if cloud_sync_clock >= 10.0:
		cloud_sync_clock = 0.0
		if game_unlocked and not wizard_active and not transfer_busy and not cloud_conflict_deferred:
			call_deferred("sync_cloud_save")
	music_check_clock += delta
	if music_check_clock >= 0.3:
		music_check_clock = 0.0
		sync_music()
	if game_unlocked and not str(online_client.user_id).is_empty():
		personal_wallet_status_clock += delta
		if personal_wallet_status_clock >= 30.0 and not personal_wallet_status_busy:
			personal_wallet_status_clock = 0.0
			call_deferred("refresh_personal_wallet_status", str(online_client.user_id))
	if not game_unlocked or paused_at > 0 or wizard_active or transfer_busy or city.is_empty():
		return
	update_personal_income_upgrade_tick(delta)
	server_progress_clock += delta
	if server_progress_clock >= 15.0:
		server_progress_clock = 0.0
		refresh_server_city()
	if not server_manager_income_active:
		energy = minf(capacity,energy+delta*energy_regen_per_second())
	var legacy_income := not personal_wallet_blocks_local_economy()
	passive += delta
	if passive >= 1:
		var seconds = int(passive)
		passive -= seconds
		if legacy_income:
			credit_coins(passive_income()*seconds)
		if ConstructionRules.advance_owned(construction_state, int(Time.get_unix_time_from_system())):
			save_game()
	if legacy_income:
		development_income_fraction += delta * float(development_income_per_hour()) / 3600.0
		if development_income_fraction >= 1.0:
			var development_reward := floori(development_income_fraction)
			development_income_fraction -= development_reward
			credit_coins(development_reward)

	show_rank_promotion()
	elapsed += delta
	if elapsed >= 10:
		elapsed = 0
		save_game()
	refresh_clock += delta
	if refresh_clock >= 0.1 and is_instance_valid(hud):
		refresh_clock = 0.0
		refresh()

func handle_tap_screen_touch(event: InputEventScreenTouch) -> bool:
	if not game_unlocked or paused_at > 0 or transfer_busy or not is_instance_valid(tap_btn) or not tap_btn.is_inside_tree() or tap_btn.is_queued_for_deletion():
		return false
	var touch_id = event.index
	if not event.pressed:
		if not active_tap_touches.has(touch_id):
			return false
		active_tap_touches.erase(touch_id)
		if active_tap_touches.is_empty():
			button_release_feedback(tap_btn)
		get_viewport().set_input_as_handled()
		return true
	var local_position = tap_btn.get_global_transform_with_canvas().affine_inverse() * event.position
	if not Rect2(Vector2.ZERO,tap_btn.size).has_point(local_position):
		return false
	# Consume all contacts that start on the tapper so the Button cannot count
	# a sixth finger after the five-touch gameplay limit has been reached.
	if not active_tap_touches.has(touch_id) and active_tap_touches.size() < MAX_SIMULTANEOUS_TAP_TOUCHES:
		active_tap_touches[touch_id] = true
		if active_tap_touches.size() == 1:
			button_press_feedback(tap_btn)
		tap(event.position)
	get_viewport().set_input_as_handled()
	return true

func scroll_point_is_inside(point: Vector2) -> bool:
	if is_instance_valid(shop_preview_layer):
		return false
	if not is_instance_valid(scroll_view) or not scroll_view.is_visible_in_tree():
		return false
	return scroll_view.get_global_rect().has_point(point)

func scroll_has_overflow() -> bool:
	if is_instance_valid(shop_preview_layer):
		return false
	if not is_instance_valid(scroll_view):
		return false
	var scrollbar := scroll_view.get_v_scroll_bar()
	return is_instance_valid(scrollbar) and scrollbar.max_value - scrollbar.page > 1.0

func scroll_max_position() -> int:
	if not is_instance_valid(scroll_view):
		return 0
	var scrollbar := scroll_view.get_v_scroll_bar()
	return maxi(0, roundi(scrollbar.max_value - scrollbar.page)) if is_instance_valid(scrollbar) else 0

func block_scroll_start_buttons(point: Vector2) -> void:
	scroll_drag_blocked_buttons.clear()
	var pending: Array[Node] = [get_tree().root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is BaseButton and node.is_visible_in_tree() and not node.disabled and node.get_global_rect().has_point(point):
			node.disabled = true
			scroll_drag_blocked_buttons.append(node)
		for child in node.get_children():
			pending.append(child)

func restore_scroll_start_buttons() -> void:
	for control in scroll_drag_blocked_buttons:
		if is_instance_valid(control) and control.is_inside_tree():
			control.disabled = false
	scroll_drag_blocked_buttons.clear()

func handle_scroll_touch(event: InputEventScreenTouch) -> bool:
	if event.pressed:
		if scroll_touch_active or not scroll_point_is_inside(event.position):
			return false
		scroll_touch_active = true
		scroll_touch_dragging = false
		scroll_touch_start = event.position
		return false
	if not scroll_touch_active:
		return false
	var was_dragging := scroll_touch_dragging
	scroll_touch_active = false
	scroll_touch_dragging = false
	if was_dragging:
		get_viewport().set_input_as_handled()
		call_deferred("restore_scroll_start_buttons")
	return was_dragging

func handle_scroll_touch_drag(event: InputEventScreenDrag) -> bool:
	if not scroll_touch_active or not scroll_has_overflow():
		return false
	if not scroll_touch_dragging:
		var total: Vector2 = event.position - scroll_touch_start
		if absf(total.y) < 14.0 or absf(total.y) < absf(total.x) * 0.8:
			return false
		scroll_touch_dragging = true
		block_scroll_start_buttons(scroll_touch_start)
	get_viewport().set_input_as_handled()
	scroll_view.scroll_vertical = clampi(scroll_view.scroll_vertical - roundi(event.relative.y), 0, scroll_max_position())
	return true

func handle_scroll_mouse(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return false
		if event.pressed:
			if scroll_mouse_active or not scroll_point_is_inside(event.position):
				return false
			scroll_mouse_active = true
			scroll_mouse_dragging = false
			scroll_mouse_start = event.position
			return false
		if not scroll_mouse_active:
			return false
		var was_dragging := scroll_mouse_dragging
		scroll_mouse_active = false
		scroll_mouse_dragging = false
		if was_dragging:
			get_viewport().set_input_as_handled()
			call_deferred("restore_scroll_start_buttons")
		return was_dragging
	if event is InputEventMouseMotion and scroll_mouse_active and scroll_has_overflow():
		if not scroll_mouse_dragging:
			var total: Vector2 = event.position - scroll_mouse_start
			if absf(total.y) < 14.0 or absf(total.y) < absf(total.x) * 0.8:
				return false
			scroll_mouse_dragging = true
			block_scroll_start_buttons(scroll_mouse_start)
		get_viewport().set_input_as_handled()
		scroll_view.scroll_vertical = clampi(scroll_view.scroll_vertical - roundi(event.relative.y), 0, scroll_max_position())
		return true
	return false

func _input(event):
	# The save picker owns all touches until its choice is resolved.
	if is_instance_valid(cloud_conflict_dialog):
		return
	# The modal chat shade must receive every touch itself; otherwise the
	# gameplay-level tap handler can reward touches that land under the chat.
	if is_instance_valid(home_chat_overlay):
		if event is InputEventScreenTouch and not event.pressed and active_tap_touches.has(event.index):
			active_tap_touches.erase(event.index)
			if active_tap_touches.is_empty():
				button_release_feedback(tap_btn)
		return
	if is_instance_valid(settings_overlay):
		return
	if is_instance_valid(rank_dialog):
		return
	# Touch rewards are handled per finger. Ignore the synthetic mouse click on the same medallion.
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION and is_instance_valid(tap_btn):
		var local_point = tap_btn.get_global_transform_with_canvas().affine_inverse() * event.position
		if Rect2(Vector2.ZERO, tap_btn.size).has_point(local_point):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventScreenTouch:
		handle_scroll_touch(event)
		if handle_tap_screen_touch(event):
			return
		if OS.has_feature("android"):
			# Android's system back gesture is delivered as NOTIFICATION_WM_GO_BACK_REQUEST.
			return
		if event.pressed:
			if back_swipe_index != -1:
				return
			var edge := get_viewport_rect().size.x
			if event.position.x <= 42 or event.position.x >= edge - 42:
				back_swipe_index = event.index
				back_swipe_start = event.position
				back_swipe_direction = 1.0 if event.position.x <= 42 else -1.0
		elif event.index == back_swipe_index:
			back_swipe_index = -1
			var delta: Vector2 = event.position - back_swipe_start
			var inward := delta.x * back_swipe_direction
			if not event.canceled and inward >= 96 and absf(delta.y) <= maxf(76.0, inward * 0.42):
				if handle_back_action():
					get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		handle_scroll_touch_drag(event)
	else:
		handle_scroll_mouse(event)

func _unhandled_key_input(event):
	if event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_BACKSPACE]:
		if handle_back_action():
			get_viewport().set_input_as_handled()

func handle_back_action() -> bool:
	if is_instance_valid(cloud_conflict_dialog):
		cloud_conflict_dialog.call("choose","later")
		return true
	if is_instance_valid(home_chat_overlay):
		var expanded_chat := home_chat_overlay.get_node_or_null("ExpandedHomeChat")
		if is_instance_valid(expanded_chat):
			if bool(expanded_chat.call("handle_back_action")):
				return true
			expanded_chat.call("close_expanded")
		else:
			home_chat_overlay.queue_free()
			home_chat_overlay = null
		return true
	if is_instance_valid(rename_overlay):
		close_rename_dialog()
		return true
	if is_instance_valid(settings_overlay):
		close_settings()
		return true
	if is_instance_valid(shop_preview_layer):
		close_shop_item_preview()
		return true
	if is_instance_valid(coin_hunter_overlay):
		close_native_coin_hunter()
		return true
	if is_instance_valid(tower_guard_overlay):
		close_tower_guard()
		return true

	if wizard_active:
		if wizard_step > 0:
			wizard_jump(wizard_step - 1)
			return true
		return false
	if shop_screen_open:
		close_cosmetics_shop()
		return true

	if game_unlocked:
		if is_instance_valid(rank_dialog):
			return true
		if page_back_action == close_ranks_page:
			close_ranks_page()
			return true
		if current != 3 or not is_instance_valid(tap_reference):
			show_screen(3)
		else:
			var focused := get_viewport().gui_get_focus_owner()
			if focused is LineEdit:
				focused.release_focus()
				return true
			exit_game()
		return true

	if page_back_action.is_valid():
		page_back_action.call_deferred()
		return true
	return false

func _notification(what):
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back_action()
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		music_foreground = false
		sync_music()
		save_audio_settings()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		music_foreground = true
		sync_music()
		cloud_conflict_deferred = false
		call_deferred("sync_cloud_save")
	if not game_unlocked:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(hud):
		paused_at = Time.get_ticks_msec()
		save_game()
		call_deferred("sync_cloud_save")
	elif what == NOTIFICATION_APPLICATION_RESUMED and paused_at > 0 and is_instance_valid(hud):
		var elapsed_seconds = maxi(0, int((Time.get_ticks_msec()-paused_at)/1000.0))
		var seconds = mini(elapsed_seconds, OFFLINE_CAP_SECONDS)
		paused_at = 0
		var reward = construction_offline_income(seconds) + offline_development_reward(seconds)
		if personal_wallet_status == "local":
			credit_coins(reward)
		elif personal_wallet_status == "offline_unknown":
			pending_local_offline_reward = reward

		if personal_wallet_status != "server":
			energy = minf(capacity,energy+mini(elapsed_seconds,OFFLINE_ENERGY_CAP_SECONDS)*energy_regen_per_second())
		check_day()
		if personal_wallet_status != "offline_unknown":
			save_game()
		call_deferred("sync_cloud_save")
		if reward > 0 and personal_wallet_status == "local":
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
	var saved_record = city_archive.get(target,{})
	var record: Dictionary = saved_record if saved_record is Dictionary else {}
	city = target
	contribution = saved_int(record.get("contribution"),0,0)
	stage = saved_int(record.get("stage"),1,1,20)
	buildings = read_buildings(record.get("buildings"))
	load_building_selection(record)
	milestones = read_saved_ids(record.get("milestones"))
	building_income = 0
	for value in buildings.values():
		building_income += Economy.stepped_reward(clampi(int(value),0,10), 5)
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

func initialize_cloud_save(local_exists: bool) -> bool:
	var result: bool = await sync_cloud_save(true,local_exists)
	if game_unlocked:
		show_screen(current)
	return result

func persist_cloud_revision(revision: int) -> bool:
	if CLOUD_SYNC_FILE.is_empty():
		return false
	var temp_path: String = CLOUD_SYNC_FILE + ".tmp"
	var file := FileAccess.open(temp_path,FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"revision":revision}))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or DirAccess.rename_absolute(ProjectSettings.globalize_path(temp_path),ProjectSettings.globalize_path(CLOUD_SYNC_FILE)) != OK:
		return false
	cloud_revision = revision
	return true

func save_cloud_conflict_copy(payload: Dictionary) -> String:
	var conflict_path: String = SAVE_FILE + ".conflict-" + str(int(Time.get_unix_time_from_system())) + "-" + str(Time.get_ticks_msec()) + ".json"
	var file := FileAccess.open(conflict_path,FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify(payload))
	file.flush()
	var error := file.get_error()
	file.close()
	return conflict_path if error == OK else ""

func cloud_sync_failed():
	if game_unlocked and not cloud_sync_warning_shown:
		cloud_sync_warning_shown = true
		notify("Не удалось синхронизировать прогресс. Он пока сохранён на этом устройстве.")

func write_cloud_save(payload: Dictionary) -> bool:
	if payload.is_empty() or str(payload.get("city","")) not in CITIES:
		return false
	var file := FileAccess.open(SAVE_TEMP,FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return false
	if FileAccess.file_exists(SAVE_FILE) and not read_save(SAVE_FILE).is_empty():
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_FILE),ProjectSettings.globalize_path(SAVE_BACKUP)) != OK:
			return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE_TEMP),ProjectSettings.globalize_path(SAVE_FILE)) == OK

func push_cloud_save(payload: Dictionary, expected_revision: int) -> Dictionary:
	var result: Dictionary = await online_client.call_rpc("game_save_sync",{"p_save":payload,"p_revision":expected_revision})
	if not result.ok or not result.data is Dictionary:
		cloud_sync_failed()
		return result
	var response: Dictionary = result.data
	if bool(response.get("conflict",false)):
		return {"ok":false,"conflict":true,"revision":saved_int(response.get("revision"),0,0),"save":response.get("save",{})}
	if not bool(response.get("ok",false)):
		return {"ok":false,"error":"Сервер не подтвердил сохранение"}
	var next_revision := saved_int(response.get("revision"),-1,1)
	if next_revision < 1 or not persist_cloud_revision(next_revision):
		cloud_sync_failed()
		return {"ok":false,"error":"Не удалось записать номер облачной версии"}
	# Preserve changes made while the network request was in flight.
	cloud_dirty = read_save(SAVE_FILE) != payload
	cloud_sync_warning_shown = false
	return {"ok":true,"revision":next_revision}

func ask_cloud_conflict(local_save: Dictionary, remote_save: Dictionary, remote_revision: int) -> String:
	if save_cloud_conflict_copy(local_save).is_empty():
		notify("Не удалось создать резервную копию сохранения на этом устройстве")
		return "later"
	var dialog := preload("res://ui/cloud_conflict_dialog.gd").new()
	cloud_conflict_dialog = dialog
	if not active_tap_touches.is_empty():
		active_tap_touches.clear()
		if is_instance_valid(tap_btn):
			button_release_feedback(tap_btn)
	add_child(dialog)
	var choice := {"value":""}
	dialog.selected.connect(func(value: String): choice.value = value)
	dialog.setup(local_save, remote_save)
	while choice.value == "":
		await get_tree().process_frame
	cloud_conflict_dialog = null
	dialog.queue_free()
	if choice.value == "cloud":
		if not write_cloud_save(remote_save):
			notify("Не удалось загрузить сохранение из облака")
			return "later"
		if not persist_cloud_revision(remote_revision):
			notify("Прогресс загружен, но не удалось записать номер версии")
			return "later"
		cloud_dirty = false
		cloud_conflict_deferred = false
		load_game()
		return "cloud"
	if choice.value == "local":
		cloud_conflict_deferred = false
		cloud_revision = remote_revision
		var uploaded := await push_cloud_save(local_save,remote_revision)
		if uploaded.ok:
			return "local"
		notify("Облако изменилось снова. Резервная копия сохранена; повторите синхронизацию позже.")
	return "later"

func cloud_progress_matches(local_save: Dictionary, remote_save: Dictionary) -> bool:
	if local_save.is_empty() or remote_save.is_empty():
		return false
	var local_progress := local_save.duplicate(true)
	var remote_progress := remote_save.duplicate(true)
	local_progress.erase("last_saved")
	remote_progress.erase("last_saved")
	if legacy_super_retired:
		local_progress.erase("super_coins")
		remote_progress.erase("super_coins")
	return local_progress == remote_progress

func sync_cloud_save(force: bool = false, local_exists_hint: bool = false) -> bool:
	if cloud_sync_busy or cloud_conflict_deferred or CLOUD_SYNC_FILE.is_empty() or str(online_client.user_id).is_empty():
		return false
	if not force and (not game_unlocked or wizard_active or transfer_busy):
		return false
	cloud_sync_busy = true
	if game_unlocked:
		save_game()
	var local_save: Dictionary = read_save(SAVE_FILE)
	if local_save.is_empty() and local_exists_hint:
		local_save = read_save(SAVE_BACKUP)
	var pull: Dictionary = await online_client.call_rpc("game_save_sync",{"p_save":null,"p_revision":cloud_revision})
	if not pull.ok or not pull.data is Dictionary:
		cloud_sync_failed()
		cloud_sync_busy = false
		return false
	var remote: Dictionary = pull.data
	var remote_revision := saved_int(remote.get("revision"),0,0)
	var remote_data: Variant = remote.get("save")
	var remote_save: Dictionary = remote_data if remote_data is Dictionary else {}
	if remote_revision == 0 or remote_save.is_empty():
		if local_save.is_empty():
			cloud_sync_warning_shown = false
			cloud_sync_busy = false
			return true
		var seeded := await push_cloud_save(local_save,0)
		if seeded.ok:
			cloud_sync_warning_shown = false
			cloud_sync_busy = false
			return true
		if seeded.get("conflict",false) and seeded.get("save",{}) is Dictionary:
			remote_revision = int(seeded.revision)
			remote_save = seeded.save
		else:
			cloud_sync_busy = false
			return false
	if local_save.is_empty():
		if write_cloud_save(remote_save):
			if not persist_cloud_revision(remote_revision):
				cloud_sync_failed()
				cloud_sync_busy = false
				return false
			cloud_dirty = false
			cloud_sync_warning_shown = false
			load_game()
			cloud_sync_busy = false
			return true
		cloud_sync_busy = false
		return false
	if remote_revision != cloud_revision and cloud_progress_matches(local_save, remote_save):
		# Only the save timestamp differs; keep the local copy and advance the
		# known revision before uploading it. No progress is selected or discarded.
		if not persist_cloud_revision(remote_revision):
			cloud_sync_failed()
			cloud_sync_busy = false
			return false
		var synced := await push_cloud_save(local_save, remote_revision)
		cloud_sync_busy = false
		return synced.ok
	if remote_revision == cloud_revision:
		if not cloud_dirty:
			cloud_sync_warning_shown = false
			cloud_sync_busy = false
			return true
		var pushed := await push_cloud_save(local_save,cloud_revision)
		cloud_sync_busy = false
		return pushed.ok
	if not cloud_dirty and cloud_revision > 0 and remote_revision > cloud_revision:
		if write_cloud_save(remote_save) and persist_cloud_revision(remote_revision):
			cloud_dirty = false
			cloud_sync_warning_shown = false
			load_game()
			cloud_sync_busy = false
			return true
	var choice := await ask_cloud_conflict(local_save,remote_save,remote_revision)
	if choice == "later":
		cloud_conflict_deferred = true
	if choice == "cloud" and game_unlocked:
		show_screen(current)
	cloud_sync_busy = false
	return choice == "cloud" or choice == "local"

func save_game() -> bool:
	if not game_unlocked or wizard_active or SAVE_FILE == "" or city == "":
		return false
	var f = FileAccess.open(SAVE_TEMP,FileAccess.WRITE)
	if f == null:
		return false
	var saved_at := maxi(last_saved,int(Time.get_unix_time_from_system()))
	f.store_string(JSON.stringify({"city":city,"city_archive":city_archive,"private_construction":ConstructionRules.pack(construction_state),"coins":coins,"super_coins":0 if legacy_super_retired else super_coins,"taps":taps,"earned_coins":earned_coins,"completed_tasks_total":completed_tasks_total,"player_level_rewarded":level_rewarded,"level_progress_start":level_progress_start,"contribution":contribution,"power":power,"capacity":capacity,"reserve_level":reserve_level,"energy":energy,"energy_refills":energy_refills,"restoration_stage":restoration_stage,"restoration_work":restoration_work,"regen":regen,"managers":managers,"stage":stage,"day":day,"daily_taps":daily_taps,"daily_spent":daily_spent,"daily_contributions":daily_contributions,"daily_invites":daily_invites,"daily_boosts":daily_boosts,"claimed":claimed,"music":music_on,"sound":sound_on,"buildings":buildings,"development_levels":development_levels,"building_funds":building_funds,"selected_building":selected_building,"achievements":achievements,"boost_until":boost_until,"nickname":nickname,"avatar_id":avatar_id,"manager_level":manager_level,"passive_upgrade_level":passive_upgrade_level,"milestones":milestones,"volume":volume,"earned_rank":earned_rank,"announced_rank":announced_rank,"total_spent":total_spent,"critical_level":critical_level,"critical_hits":critical_hits,"old_nickname":old_nickname,"renamed_at":renamed_at,"nickname_next_change_epoch":nickname_next_change_epoch,"weekly_taps":weekly_taps,"week_key":week_key,"weekly_claimed":weekly_claimed,"vibration":vibration,"daily_builds":daily_builds,"daily_reward_day":daily_reward_day,"last_saved":saved_at,"effects_enabled":effects_enabled,"owned_cosmetics":owned_cosmetics.keys(),"equipped_cosmetics":equipped_cosmetics}))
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
	last_saved = saved_at
	cloud_dirty = true
	return true

func saved_int(value: Variant, fallback: int, minimum: int, maximum: int = 9007199254740991) -> int:
	if value is int:
		return clampi(value,minimum,maximum)
	if value is float and is_finite(value):
		return int(clampf(value,float(minimum),float(maximum)))
	return fallback

func read_saved_ids(value: Variant) -> Array:
	var ids: Array = []
	if value is Array:
		for entry in value:
			var id := saved_int(entry,-1,0)
			if id >= 0:
				ids.append(id)
	return ids

func read_buildings(value: Variant) -> Dictionary:
	var levels := {}
	if value is Dictionary:
		for key in value:
			if valid_building(str(key)):
				levels[str(key)] = saved_int(value[key],0,0,10)
	return levels

func load_building_selection(data: Dictionary):
	var saved_funds = data.get("building_funds",{})
	building_funds = {}
	if not saved_funds is Dictionary:
		saved_funds = {}
	# Carry already paid contributions through any stages made cheaper by the rebalance.
	for key in saved_funds:
		if not valid_building(str(key)):
			continue
		var paid := saved_int(saved_funds[key],0,0)
		while building_level(key) < 10 and paid >= building_stage_cost(key):
			paid -= building_stage_cost(key)
			buildings[key] = building_level(key) + 1
		if building_level(key) >= 10:
			super_coins += paid
		else:
			building_funds[key] = paid
	var saved_key = str(data.get("selected_building",""))
	selected_building = saved_key if valid_building(saved_key) else ""

func read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f = FileAccess.open(path,FileAccess.READ)
	if f == null:
		return {}
	if f.get_length() > 1024 * 1024:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary and str(parsed.get("city","")) in CITIES:
		return parsed
	return {}

func load_game():
	construction_state = ConstructionRules.empty_state()
	var d = read_save(SAVE_FILE)
	if d.is_empty():
		d = read_save(SAVE_TEMP)
	if d.is_empty():
		d = read_save(SAVE_BACKUP)
	if d.is_empty():
		return
	var saved_player_level := saved_int(d.get("player_level_rewarded",d.get("balance_level_rewarded",d.get("level_rewarded"))),1,1,MAX_PLAYER_LEVEL)
	city = str(d.get("city",""))
	var archive = d.get("city_archive",{})
	city_archive = archive if archive is Dictionary else {}
	construction_state = ConstructionRules.unpack(d.get("private_construction"))
	load_cosmetics(d)
	coins = saved_int(d.get("coins"),0,0)
	super_coins = 0 if legacy_super_retired else saved_int(d.get("super_coins"),0,0)
	taps = saved_int(d.get("taps"),0,0)
	contribution = saved_int(d.get("contribution"),0,0)
	power = saved_int(d.get("power"),1,1,UPGRADE_LIMITS.power)
	var legacy_level := clampi(1 + floori((saved_int(d.get("capacity"),400,400) - 400) / 50.0),1,UPGRADE_LIMITS.energy)
	reserve_level = saved_int(d.get("reserve_level"),legacy_level,1,UPGRADE_LIMITS.energy)
	var saved_energy = d.get("energy")
	energy = clampf(float(saved_energy),0,capacity) if (saved_energy is int or saved_energy is float) and is_finite(float(saved_energy)) else capacity
	energy_refills = saved_int(d.get("energy_refills"),0,0)
	restoration_stage = saved_int(d.get("restoration_stage"),0,0,RESTORATION_GOALS.size())
	restoration_work = saved_int(d.get("restoration_work"),0,0,RESTORATION_GOALS[restoration_stage] - 1) if restoration_stage < RESTORATION_GOALS.size() else 0
	regen = saved_int(d.get("regen"),3,3,UPGRADE_LIMITS.regen+2)
	managers = saved_int(d.get("managers"),0,0,1000000)
	stage = saved_int(d.get("stage"),1,1,20)
	day = str(d.get("day",""))
	daily_taps = saved_int(d.get("daily_taps"),0,0)
	daily_spent = saved_int(d.get("daily_spent"),0,0)
	daily_contributions = saved_int(d.get("daily_contributions"),0,0)
	daily_invites = saved_int(d.get("daily_invites"),0,0)
	daily_boosts = saved_int(d.get("daily_boosts"),0,0)
	claimed = read_saved_ids(d.get("claimed"))
	music_on = bool(d.get("music",true))
	sound_on = bool(d.get("sound",true))
	buildings = read_buildings(d.get("buildings"))
	development_levels = [0,0,0,0]
	var saved_development_levels = d.get("development_levels")
	if saved_development_levels is Array:
		for i in range(mini(4,saved_development_levels.size())):
			development_levels[i] = saved_int(saved_development_levels[i],0,0,10)
	load_building_selection(d)
	building_income = 0
	for value in buildings.values():
		building_income += Economy.stepped_reward(clampi(int(value),0,10), 5)
	milestones = read_saved_ids(d.get("milestones"))
	volume = saved_int(d.get("volume"),50,0,100)
	earned_rank = saved_int(d.get("earned_rank"),0,0,PlayerRanks.NAMES.size()-1)
	if not d.has("earned_rank"):
		# Older saves represented already visible ranks through total_earned.
		earned_rank = PlayerRanks.index_for(saved_int(d.get("total_earned"),0,0))

	announced_rank = saved_int(d.get("announced_rank"),earned_rank,0,earned_rank)
	if is_instance_valid(rank_dialog):
		rank_dialog.queue_free()
	total_spent = saved_int(d.get("total_spent"),0,0)
	var saved_earned_coins := saved_int(d.get("earned_coins"),coins+total_spent,0)
	earned_coins = saved_earned_coins
	level_rewarded = clampi(saved_player_level,1,MAX_PLAYER_LEVEL)
	level_progress_start = saved_int(d.get("level_progress_start"),earned_coins,0,earned_coins)
	earned_rank = maxi(earned_rank,PlayerRanks.index_for(coins))
	critical_level = saved_int(d.get("critical_level"),0,0,UPGRADE_LIMITS.critical)
	critical_hits = saved_int(d.get("critical_hits"),0,0)
	achievements = read_saved_ids(d.get("achievements"))
	boost_until = saved_int(d.get("boost_until"),0,0)
	last_saved = saved_int(d.get("last_saved"),0,0)
	nickname = str(d.get("nickname","Игрок"))
	var saved_avatar = str(d.get("avatar_id",""))
	avatar_id = saved_avatar if Characters.valid(saved_avatar) else ""
	manager_level = saved_int(d.get("manager_level"),1,1,1000000)
	passive_upgrade_level = saved_int(d.get("passive_upgrade_level"),0,0,UPGRADE_LIMITS.income)
	old_nickname = str(d.get("old_nickname",""))
	renamed_at = saved_int(d.get("renamed_at"),0,0)
	nickname_next_change_epoch = saved_int(d.get("nickname_next_change_epoch"),renamed_at+7*24*60*60 if renamed_at > 0 else 0,0)
	nickname_change_allowed = nickname_next_change_epoch <= int(Time.get_unix_time_from_system())
	weekly_taps = saved_int(d.get("weekly_taps"),0,0)
	week_key = saved_int(d.get("week_key"),0,0)
	weekly_claimed = bool(d.get("weekly_claimed",false))
	vibration = bool(d.get("vibration",true))
	effects_enabled = bool(d.get("effects_enabled",true))
	daily_builds = saved_int(d.get("daily_builds"),0,0)
	daily_reward_day = str(d.get("daily_reward_day",""))
	completed_tasks_total = saved_int(d.get("completed_tasks_total"),claimed.size()+int(weekly_claimed)+int(not daily_reward_day.is_empty()),0)
	check_day()
