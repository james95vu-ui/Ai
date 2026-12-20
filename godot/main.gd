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
const GameAppearance = preload("res://ui/game_appearance.gd")
var appearance_mode := GameAppearance.GRAPHITE
var appearance := GameAppearance.new()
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
const BOOST_SUPER_COST := 100
const LEVEL_COIN_REWARD = 100
const MAX_PLAYER_LEVEL = 20
const MAX_NICKNAME_LENGTH := 8
var tap_reference: Control
var tap_chest_data: Dictionary = {}
var tap_chest_account := ""
var tap_chest_busy := false
var coin_hunter_overlay: Control
var tower_guard_overlay: Control
var selected_building = ""
var building_funds: Dictionary = {}
var active_tap_touches: Dictionary = {}
var chat_shortcut: Button
var dedicated_chat_page = false
var text_chat_enabled = true
var home_chat_collapsed := false
var home_chat_general := false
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
const TABS = ["Карта","Город","Задания","Тапалка","Рейтинг","Настройки","","Улучшения","Профиль"]
const NAV_TABS = [1, 7, 3, 2, 8]
const NAV_LABELS = ["Города", "Улучшения", "Тапалка", "Задания", "Магазин"]
const NAV_ICONS = ["cities", "upgrades", "tap", "tasks", "gift"]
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
var gift_notifications_enabled := true
var effects_volume = 50
var current = 3
var root: VBoxContainer
var body: VBoxContainer
var upgrade_fixed_header: VBoxContainer
var upgrade_scroll_content: Control
var upgrade_tab_index := -1
var upgrade_tab_leaving := false
var upgrade_swipe_header: Control
var hud: Label
var super_hud: Label
var income_hud: Label
var settings_overlay: Control
var tap_chest_window: Control
var meter: ProgressBar
var energy_label: Label
var nav: HBoxContainer
var tap_btn: Button
var tap_mouse_press_position := Vector2.INF
var elapsed = 0.0
var passive = 0.0
var notice_text := ""
var audio: AudioStreamPlayer
const AUDIO_SETTINGS = "user://audio_settings.json"
const GAMEPLAY_SETTINGS = "user://gameplay_settings.json"
var music_foreground = true
var music_check_clock = 0.0
var click_audio: AudioStreamPlayer
var page_flip_audio: AudioStreamPlayer
var reward_audio: AudioStreamPlayer
var last_reward_sound_ms := -1000
var tap_audio: AudioStreamPlayer
var page_flip_stream: AudioStreamWAV
var window_open_stream: AudioStreamWAV
var window_close_stream: AudioStreamWAV
var locked_button_stream: AudioStreamWAV
var last_tap_sound_ms := -1000
var stage_meter: ProgressBar
var stage_label: Label
var boost_until = 0
var achievements: Array = []
var buildings: Dictionary = {}
var last_saved = 0
const theme_index = 0
var building_group = 0
var upgrade_buttons: Dictionary[String, Button] = {}
var upgrade_card_values: Dictionary = {}
var development_purchase_buttons: Dictionary[int, Button] = {}
var development_rows := {}
var server_development := {}
var development_pending := {}
var refill_price_label: Label
var boost_label: Label
var boost_timer_progress: ProgressBar
var critical_level_progress: ProgressBar
var critical_buy_button: Button
var critical_price_caption: Label
var critical_price_icon: TextureRect
var critical_status_caption: Label
var critical_quote_account := ""
var critical_busy_account := ""
var critical_server_level := 0
var critical_server_price := 0
var manager_hire_button: Button
var manager_training_button: Button
var scroll_view: ScrollContainer
var workshop_cached_account := ""
var workshop_inflight: Dictionary = {}
var workshop_cached_status: Dictionary = {}
var workshop_cached_at := 0
var workshop_cache_written_at := -1
var workshop_slide_frame: Control
var workshop_slide_tracking: Control
var workshop_slide_origin := Vector2.ZERO
var workshop_slide_pointer := -2
var workshop_slide_horizontal := false
var scroll_touch_active := false
var scroll_touch_dragging := false
var scroll_touch_start := Vector2.ZERO
var scroll_mouse_active := false
var scroll_mouse_dragging := false
var scroll_mouse_start := Vector2.ZERO
var scroll_drag_blocked_buttons: Array[BaseButton] = []
var shade_layer: ColorRect
var city_art: TextureRect
var login_backdrop: Control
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
var rank_page_index := -2
var rank_path_card: Control
var rank_detail_progress: ProgressBar
var rank_detail_percent: Label
var rank_remaining_coins: Label
var profile_rank_card: Button
var profile_rank_card_index := -1
var upgrade_stats: Array[Label] = []
const UI_FONT: Font = preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")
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
var announced_rank := 0
var rank_dialog: Control
var server_celebration_rank := 0
var server_celebration_goal := 0
var server_celebration_kind := ""
var rank_prize_status: Dictionary = {}
var rank_prize_serial := 0
var rank_prize_reading := false
var rank_prize_retry_at := 0
var total_spent = 0
var quest_filter = 0
const MINIGAMES_QUEST_TAB := 3
const QUEST_TAB_NAMES := ["Ежедневные","Еженедельные","Особые","Мини-игры"]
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
var shop_last_super_display := ""
var shop_last_wallet_display := ""
var shop_preview_layer: Control
var shop_preview_status: Label
var shop_preview_item_id := ""
var profile_avatar: TextureRect
var tap_sparks: Control
var profile_detail_hud: Label
var profile_player_level_label: Label
var profile_rank_level_label: Label
var personal_server_player_level := 0
var profile_balance_value: Label
var profile_super_value: Label
var rank_filter = 0
var nav_shell: Panel
var nav_space: Control
var overlay_close_button: Button
var nav_layout_scale := 1.0
var nav_selection: Panel
var nav_selection_index := -1
var nav_selection_target := Rect2()
var nav_selection_motion: Tween
var screen_fade: Tween
var last_click_sound = -1000
var interface_transition_serial := 0
var map_marker_layer: Control
var effects_count = 0
var paused_at = 0
var effects_enabled = true
var snow_enabled := true
var header_panel: PanelContainer
var shared_hud: Control
var panel_snow: Node2D
var hud_loading_spinner: Control
var hud_loading_hold: Timer
var hud_loading_active := 0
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
var chat_rules_layer: CanvasLayer
var home_chat_overlay: CanvasLayer
var game_unlocked = false
var server_manager_income_active := false
var personal_wallet_status := "local"
var verified_wallet_display_balance := -1
var verified_wallet_display_income := -1
var personal_wallet_balance: int = 0
var personal_attained_rank_index := -1
var personal_wallet_balance_fresh := false
var personal_wallet_account_id := ""
var personal_wallet_request_generation := 0
var personal_wallet_status_clock := 0.0
var personal_wallet_status_busy := false
var personal_wallet_status_label: Label
var personal_coin_cosmetics_fresh := false
var personal_coin_cosmetics_account_id := ""
var personal_coin_cosmetics_catalog: Dictionary = {}
var personal_coin_cosmetics_owned: Dictionary = {}
var personal_coin_cosmetics_equipped: Dictionary = {"world":"daylight"}
var personal_coin_cosmetic_busy := false
var personal_coin_cosmetic_loading := false
var personal_coin_cosmetic_revision := 0
var supercoin_shop_owned: Array = []
var supercoin_shop_account := ""
var pending_shop_equipment: Dictionary = {}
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
var personal_server_boost_busy := false
var boost_preview_super_balance := -1
var personal_server_tap_achievements_fresh := false
var personal_server_confirmed_taps := 0
var personal_server_tap_achievements_claimed: Array[int] = []
var personal_server_tap_achievement_busy := false
var personal_server_daily_task_fresh := false
var personal_server_daily_login_claimed := false
var personal_server_daily_period := ""
var personal_daily_rollover_busy := false
var personal_server_daily_period_ends_at := ""
var personal_server_daily_claim_busy := false
var personal_server_periodic_tasks_fresh := false
var personal_server_daily_confirmed_taps := 0
var personal_server_weekly_confirmed_taps := 0
var personal_server_daily_boost_count := 0
var personal_server_daily_taps_claimed := false
var personal_super_gift_task: Dictionary = {}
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
var pending_upgrade_kind := ""
var task_reload_busy := false
var task_read_serial := 0
var task_read_versions: Dictionary = {}

class TaskBoardMiniReads:
	signal done
	var pending := 2

	func finish() -> void:
		pending -= 1
		if pending == 0:
			done.emit()
var personal_upgrade_nonces: Dictionary = {}
var personal_upgrade_status_label: Label
var personal_income_upgrade_level := 0
var personal_income_upgrade_rate := 0
var personal_income_upgrade_claimable := 0
var personal_income_upgrade_price := 3600
var personal_income_upgrade_fresh := false
var personal_income_upgrade_busy := false
var personal_income_purchase_pending := false
var personal_income_upgrade_status_busy := false
var personal_income_upgrade_clock := 0.0
const INCOME_SETTLEMENT_INTERVAL := 1.0
var personal_income_upgrade_generation := 0
var pending_local_offline_reward := 0
var confirmed_tap_nonce := ""
var confirmed_tap_nonce_account := ""
var confirmed_tap_busy := false
var login_busy = false
var city_choice_busy = false
const ONBOARDING_CITY_CHOICE = preload("res://ui/onboarding_city_choice.gd")
const FAST_START_PATH := "res://ui/fast_start/fast_start.gd"
var fast_start: Control
var wizard_city_page: Control
var city_name_input: LineEdit
var server_city_name = ""
var server_city_level = 0
var server_city_points = 0
var server_progress_ok = false
var server_progress_busy = false
var server_progress_clock = 0.0
var transfer_notice_unread := false
var owner_bulletins: Array = []
var owner_bulletin_unread := false
var owner_bulletin_busy := ""
var owner_bulletin_claim := 0
var transfer_notice_busy_account := ""
var transfer_notice_entries: Array = []
var transfer_notice_rows: VBoxContainer
var transfer_notice_clear_button: Button
var server_progress_label: Label
var city_archive: Dictionary = {}
var transfer_busy = false
var wizard_step = 0
var wizard_name = ""
var wizard_city = ""
var wizard_avatar = ""
var wizard_choices: Array = []
var wizard_status: Label
var wizard_next: Button
var wizard_previous: Button
var wizard_loading = false
var wizard_card: VBoxContainer
var wizard_active = false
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
var tapper_owner_account := ""
var tapper_owner_allowed := false
var energy_refill_button: Button
var boost_buy_button: Button
var login_status: Label
var login_spinner: Control
var login_retry: Button
var login_feedback: PanelContainer
var login_button: Button
var login_timer: Timer
var page_back_action = Callable()
var back_swipe_start := Vector2.ZERO
var back_swipe_index := -1
var back_swipe_direction := 0.0
const PALETTES = [Color("#123e31"),Color("#243e63"),Color("#53302e")]
const ACCENTS = [Color("#eac477"),Color("#a8d7ff"),Color("#f4bd9b")]

func make_online_client() -> Node:
	return OnlineClient.new()

const DESKTOP_WINDOW_LAYOUT := "user://desktop_window.cfg"
var remember_desktop_window := false
var saved_desktop_rect := Rect2i()

func _ready():
	if OS.get_name() == "Windows":
		for argument in OS.get_cmdline_user_args():
			if argument.begins_with("--desktop-checkpoint="):
				get_window().title = "%s | %s" % [ProjectSettings.get_setting("application/config/name"),argument.get_slice("=",1)]
				if DisplayServer.get_name() != "headless" and not VisualPreview.active():
					setup_desktop_window_layout()
				break
	get_tree().set_quit_on_go_back(false)
	get_tree().node_added.connect(wire_global_interface_audio)
	get_tree().node_added.connect(queue_appearance_node)
	if ResourceLoader.exists("res://ui/fonts/vozrozhdenie_display.ttf"):
		display_font = load("res://ui/fonts/vozrozhdenie_display.ttf") as Font
	online_client = make_online_client()
	if online_client.has_signal("request_activity_changed"):
		online_client.connect("request_activity_changed",set_hud_request_activity)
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
	shade.set_meta("appearance_scene_shade",true)
	shade.color = Color(PALETTES[theme_index].r*0.25,PALETTES[theme_index].g*0.25,PALETTES[theme_index].b*0.25,0.65)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameAppearance.backdrop(self)
	root = VBoxContainer.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 20
	root.offset_right = -20
	set_page_top_margin(30.0)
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
	profile_hit.accessibility_name = "Профиль"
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
	chat_shortcut.accessibility_name = "Чат города"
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
	body.minimum_size_changed.connect(sync_upgrade_scroll_extent)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",8)
	scroll.add_child(body)
	nav = HBoxContainer.new()
	nav.add_theme_constant_override("separation", 0)
	nav_space = Control.new()
	nav_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(nav_space)
	nav_shell = Panel.new()
	var nav_style := NavigationArt.bottom_bar()
	nav_shell.add_theme_stylebox_override("panel",nav_style)
	nav_shell.z_index = 50
	add_child(nav_shell)
	TapReference.add_live_reflection(nav_shell,nav_style.corner_radius_top_left)
	nav_shell.add_child(nav)
	nav.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		nav.set_offset(side,nav_style.get_margin(side)*(1 if side < SIDE_RIGHT else -1))
	for index in range(NAV_TABS.size()):
		nav.add_child(make_navigation_button(index))
	nav_selection = Panel.new()
	nav_selection.name = "NavSelection"
	nav_selection.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav_selection.add_theme_stylebox_override("panel",NavigationArt.selection(true))
	nav_selection.hide()
	nav.get_child(0).add_child(nav_selection)
	nav.sort_children.connect(place_navigation_lens.bind(false),CONNECT_DEFERRED)
	update_navigation_bounds()
	resized.connect(update_navigation_bounds)
	resized.connect(update_shop_layout)
	click_audio = AudioStreamPlayer.new()
	add_child(click_audio)
	page_flip_audio = AudioStreamPlayer.new()
	page_flip_audio.name = "PageFlipAudio"
	add_child(page_flip_audio)
	page_flip_stream = make_interface_sound("slide")
	window_open_stream = make_interface_sound("open")
	window_close_stream = make_interface_sound("close")
	locked_button_stream = make_interface_sound("locked")
	page_flip_audio.stream = page_flip_stream
	reward_audio = AudioStreamPlayer.new()
	reward_audio.name = "RewardAudio"
	reward_audio.stream = make_interface_sound("reward")
	add_child(reward_audio)
	tap_audio = AudioStreamPlayer.new()
	tap_audio.name = "MedallionTapAudio"
	add_child(tap_audio)
	tap_audio.stream = make_interface_sound("tap")
	click_audio.stream = tap_audio.stream
	click_audio.volume_db = -15
	update_effects_volume()
	audio = AudioStreamPlayer.new()
	add_child(audio)
	load_audio_settings()
	setup_music()
	sync_music()
	load_gameplay_settings()
	sync_gift_mute()
	appearance.apply_tree(self)
	panel_snow = preload("res://ui/tap_snow.gd").new()
	panel_snow.name = "PanelSnow"
	panel_snow.z_index = 4
	add_child(panel_snow)
	panel_snow.configure(self)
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
		return
	# A local profile is not proof of an active Google session.
	login_screen()
	login_timer = Timer.new()
	login_timer.wait_time = 1.0
	login_timer.timeout.connect(check_login_callback)
	add_child(login_timer)
	login_timer.start()
	if not online_client.refresh_token.is_empty() or online_client.has_google_callback():
		await restore_login()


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

func ensure_server_wallet(account_id: String, background: bool = false) -> bool:
	if not OnlineClient.valid_account_id(account_id) or account_id != str(online_client.user_id):
		return false
	var result := await OnlineClient.request_rpc(online_client,"game_bootstrap_clean_owner_wallet_v1",{},true,background)
	return result.get("ok",false) and result.get("data") is Dictionary and result.data.get("enabled") == true

func start_background():
	get_node("GameAppearanceVeil").hide()
	city_art.remove_meta("game_panorama")
	shade_layer.self_modulate = Color.WHITE
	city_art.material = null
	shade_layer.material = null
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

func login_screen():
	game_unlocked = false
	clear()
	set_header_visible(false)
	set_navigation_visible(false)
	start_background()
	login_backdrop = preload("res://ui/login_slideshow.gd").new()
	login_backdrop.setup(effects_enabled and snow_enabled)
	city_art.add_child(login_backdrop)
	login_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade_layer.color = Color("#07142625")
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	start_spacer(62)
	var logo := texture_view(REDESIGN_ASSETS + "icons/city-silhouette.svg", Vector2(0, 94))
	logo.modulate = Color("#ffe4ac")
	body.add_child(logo)
	var title := display_label("Возрождение ЧР", 54, Color("#fff0d6"))
	title.name = "LoginTitle"
	title.add_theme_constant_override("outline_size", 4)
	body.add_child(title)
	var caption := label("Восстановим города вместе!", 24, Color("#fff0d6"))
	caption.name = "LoginSlogan"
	caption.add_theme_constant_override("outline_size", 4)
	caption.add_theme_color_override("font_outline_color", Color("#081421"))
	body.add_child(caption)
	start_spacer(90, true)
	var footer_inset := MarginContainer.new()
	footer_inset.add_theme_constant_override("margin_left", 18)
	footer_inset.add_theme_constant_override("margin_right", 18)
	body.add_child(footer_inset)
	var footer := VBoxContainer.new()
	footer.add_theme_constant_override("separation", 18)
	footer_inset.add_child(footer)
	login_feedback = PanelContainer.new()
	var feedback_style := StyleBoxFlat.new()
	feedback_style.bg_color = Color("#071421db")
	feedback_style.set_content_margin_all(10)
	feedback_style.set_corner_radius_all(16)
	login_feedback.add_theme_stylebox_override("panel", feedback_style)
	footer.add_child(login_feedback)
	var feedback_rows := VBoxContainer.new()
	login_feedback.add_child(feedback_rows)
	login_feedback.hide()
	login_status = label("", 20, Color("#fff0d5"))
	login_status.name = "LoginStatus"
	login_status.add_theme_constant_override("outline_size", 4)
	login_status.add_theme_color_override("font_outline_color", Color("#081421"))
	var status_row := HBoxContainer.new()
	status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	status_row.add_theme_constant_override("separation",10)
	feedback_rows.add_child(status_row)
	login_spinner = preload("res://ui/login_spinner.gd").new()
	login_spinner.name = "LoginSpinner"
	status_row.add_child(login_spinner)
	status_row.add_child(login_status)
	login_status.hide()
	login_retry = button("Повторить подключение", restore_login, 48, 18)
	login_retry.name = "LoginRetry"
	ChatArt.decorate(login_retry, "dark")
	feedback_rows.add_child(login_retry)
	login_retry.hide()
	login_button = button("Войти через Google", launch_google, 86, 31)
	login_button.name = "LoginGoogle"
	style_google_entry(login_button)
	login_button.icon = preload("res://ui/icons/google_signin.svg")
	login_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	login_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	login_button.expand_icon = true
	login_button.add_theme_constant_override("icon_max_width", 38)
	footer.add_child(login_button)
	var privacy := LinkButton.new()
	privacy.name = "LoginPrivacy"
	privacy.text = "Политика конфиденциальности"
	privacy.underline = LinkButton.UNDERLINE_MODE_ALWAYS
	privacy.custom_minimum_size.y = 56
	privacy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	privacy.add_theme_font_size_override("font_size", 20)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		privacy.add_theme_color_override(state, Color("#e1e9f4"))
	privacy.pressed.connect(open_privacy, CONNECT_DEFERRED)
	footer.add_child(privacy)
	start_spacer(50)

func style_google_entry(action: Button) -> void:
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#f8faff")
	surface.set_corner_radius_all(20)
	surface.set_content_margin(SIDE_LEFT, 38)
	surface.set_content_margin(SIDE_RIGHT, 32)
	surface.set_content_margin(SIDE_TOP, 10)
	surface.set_content_margin(SIDE_BOTTOM, 10)
	action.add_theme_stylebox_override("normal", surface)
	var hover := surface.duplicate() as StyleBoxFlat
	hover.bg_color = Color.WHITE
	action.add_theme_stylebox_override("hover", hover)
	var pressed := surface.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#e0e7f2")
	action.add_theme_stylebox_override("pressed", pressed)
	var disabled := surface.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("#b8c2d0")
	action.add_theme_stylebox_override("disabled", disabled)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("#dcb15e")
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(20)
	action.add_theme_stylebox_override("focus", focus)
	action.add_theme_constant_override("outline_size", 0)
	for state in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		action.add_theme_color_override(state, Color("#152235"))

func open_online_google_login() -> void:
	if VisualPreview.active() or login_busy:
		notify("Дождитесь проверки подключения.")
		return
	if is_instance_valid(cloud_conflict_dialog):
		return
	if game_unlocked and personal_wallet_status != "offline_unknown" and SAVE_FILE != "" and city != "":
		if not save_game():
			notify("Не удалось сохранить игру. Повторите попытку.")
			return
	login_screen()
	if is_instance_valid(login_timer):
		login_timer.start()

func open_privacy():
	OS.shell_open("https://james95vu-ui.github.io/Ai/#privacy")

func launch_google():
	if game_unlocked or login_busy:
		return
	var result = online_client.begin_google()
	if result.ok:
		set_login_ui(false, "Заверши вход в браузере.")
	else:
		set_login_ui(false, str(result.get("error", "Не удалось открыть вход через Google.")), true)


func check_login_callback():
	if not game_unlocked and not login_busy and online_client.has_google_callback():
		await restore_login()

func set_login_ui(busy: bool, message: String, can_retry := false, show_spinner := true):
	if is_instance_valid(login_button):
		login_button.disabled = busy
	if is_instance_valid(login_status):
		login_status.text = message
		login_status.visible = not message.is_empty()
		var connecting := busy and show_spinner and not message.is_empty()
		login_status.autowrap_mode = TextServer.AUTOWRAP_OFF if connecting else TextServer.AUTOWRAP_WORD_SMART
		login_status.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if connecting else Control.SIZE_EXPAND_FILL
	if is_instance_valid(login_spinner):
		login_spinner.set_running(busy and show_spinner and not message.is_empty())
	if is_instance_valid(login_retry):
		login_retry.visible = can_retry and not busy
	if is_instance_valid(login_feedback):
		login_feedback.visible = not message.is_empty() or (can_retry and not busy)

func restore_login():
	if game_unlocked or login_busy:
		return
	login_busy = true
	set_login_ui(true,"Подключаем аккаунт…")
	var result = await online_client.ensure_session(true)
	if not result.ok:
		login_busy = false
		set_login_ui(false,str(result.get("error","Не удалось войти")), true)
		return
	var account_id = str(online_client.user_id)
	if not set_account_save_paths(account_id):
		login_busy = false
		set_login_ui(false,"Не удалось определить аккаунт", true)
		return
	load_server_manager_income_activation(account_id)
	await ensure_server_wallet(account_id)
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
		set_login_ui(false,"Не удалось проверить город. Повторите подключение.", true)
		return
	if not membership_result.data.is_empty():
		var saved_city = str(membership_result.data[0].get("city_name",""))
		if saved_city not in CITIES:
			login_busy = false
			set_login_ui(false,"Неизвестный город аккаунта", true)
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
	if city.is_empty():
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
	hud_loading_spinner = preload("res://ui/login_spinner.gd").new()
	hud_loading_spinner.name = "HudLoadingSpinner"
	hud_loading_spinner.size = Vector2(34,34)
	shared_hud.add_child(hud_loading_spinner)
	hud_loading_hold = Timer.new()
	hud_loading_hold.one_shot = true
	hud_loading_hold.wait_time = 0.18
	add_child(hud_loading_hold)
	hud_loading_hold.timeout.connect(func():
		if hud_loading_active == 0:
			hud_loading_spinner.set_running(false))
	set_hud_request_activity(hud_loading_active)
	if header_panel.get_child_count() > 0:
		header_panel.get_child(0).hide()
	header_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	resized.connect(update_shared_hud_bounds)
	update_shared_hud_bounds()
	update_shared_hud_values()

func set_hud_request_activity(active: int) -> void:
	hud_loading_active = active
	sync_camera_island_activity()
	if not is_instance_valid(hud_loading_spinner):
		return
	if active > 0:
		if not hud_loading_spinner.visible:
			hud_loading_spinner.set_running(true)
			hud_loading_hold.start()
	elif hud_loading_hold.is_stopped():
		hud_loading_spinner.set_running(false)

var page_top_margin := 30.0
var camera_islands: Array[Panel] = []

static func android_top_cutout_in_view(window: Rect2i, view_size: Vector2, cutouts: Array, safe_area: Rect2i) -> float:
	if not window.has_area() or view_size.y <= 0.0:
		return 0.0
	var occupied := 0.0
	for cutout: Rect2 in cutouts:
		if cutout.position.y > maxf(float(safe_area.position.y),float(window.position.y)):
			continue
		var overlapping := cutout.intersection(Rect2(window))
		if overlapping.has_area():
			occupied = maxf(occupied,maxf(overlapping.end.y,float(safe_area.position.y))-float(window.position.y))
	return ceilf(occupied * view_size.y / float(window.size.y))

func mobile_cutout_top() -> float:
	if not OS.has_feature("android"):
		return 0.0
	var bounds := Rect2i(DisplayServer.window_get_position(),DisplayServer.window_get_size())
	return android_top_cutout_in_view(bounds,get_viewport_rect().size,DisplayServer.get_display_cutouts(),DisplayServer.get_display_safe_area())

func mobile_cutout_boxes() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if not OS.has_feature("android"):
		return result
	var window := Rect2(DisplayServer.window_get_position(),DisplayServer.window_get_size())
	if not window.has_area():
		return result
	var safe := DisplayServer.get_display_safe_area()
	var scale := get_viewport_rect().size / window.size
	for cutout: Rect2 in DisplayServer.get_display_cutouts():
		if cutout.position.y > maxf(float(safe.position.y),window.position.y):
			continue
		var clipped := cutout.intersection(window)
		if clipped.has_area():
			result.append(Rect2((clipped.position-window.position)*scale,clipped.size*scale))
	return result

func sync_camera_island_activity() -> void:
	for capsule in camera_islands:
		capsule.sync_pulse(hud_loading_active > 0,effects_enabled)

func layout_camera_islands() -> float:
	var viewport := get_viewport_rect()
	var used := 0
	var bottom := 0.0
	for cutout in mobile_cutout_boxes():
		# A near-full-width notch already has a natural frame; avoid a fake bar.
		if cutout.size.x > viewport.size.x * 0.72:
			continue
		var bounds := cutout.grow_individual(13.0,4.0,13.0,4.0).intersection(viewport)
		if not bounds.has_area():
			continue
		if used == camera_islands.size():
			var capsule := preload("res://ui/camera_island.gd").new()
			capsule.name = "CameraIsland"
			add_child(capsule,true)
			camera_islands.append(capsule)
		camera_islands[used].place_capsule(bounds)
		bottom = maxf(bottom,bounds.end.y)
		used += 1
	for index in range(used,camera_islands.size()):
		camera_islands[index].hide()
	sync_camera_island_activity()
	return bottom

func set_page_top_margin(baseline: float) -> void:
	page_top_margin = baseline
	var cutout := maxf(mobile_cutout_top(),layout_camera_islands())
	root.offset_top = maxf(baseline,cutout + 8.0) if cutout > 0.0 else baseline

func update_shared_hud_bounds():
	var ranking := get_node_or_null("PlayerCityRanking")
	if is_instance_valid(ranking) and not ranking.is_queued_for_deletion():
		ranking.sync_safe_area()
	if is_instance_valid(root):
		set_page_top_margin(page_top_margin)
	if is_instance_valid(tap_reference):
		tap_reference.resize_scene()
	if not is_instance_valid(shared_hud):
		return
	var layer: Control = shared_hud.get("header_layer")
	if not is_instance_valid(layer):
		return
	var viewport_size := shared_hud.size
	var content_scale := minf(viewport_size.x / 853.0, viewport_size.y / 1672.0)
	var header_height := 0.0 if shop_screen_open else (83.0 if current == 8 else 343.0)
	header_panel.custom_minimum_size.y = ceilf(header_height * content_scale)
	layer.scale = Vector2.ONE * content_scale
	var top_edge := root.offset_top
	layer.position = Vector2((viewport_size.x - 853.0 * content_scale) * 0.5, top_edge - 20.0 * content_scale)
	if is_instance_valid(hud_loading_spinner):
		hud_loading_spinner.scale = Vector2.ONE * content_scale
		hud_loading_spinner.position = layer.position + Vector2(108,43)*content_scale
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
	shared_hud.call("fitted_field", "rank", PlayerRanks.NAMES[rank])
	shared_hud.call("fitted_field", "notice", current_notice())
	var rank_icon: TextureRect = shared_hud.get("rank_icon")
	if is_instance_valid(rank_icon):
		rank_icon.texture = shared_hud.call("compact_rank_texture",rank)
	var rank_meter: ProgressBar = shared_hud.get("rank_meter")
	if is_instance_valid(rank_meter):
		var progress := rank_progress_values(rank)
		rank_meter.max_value = progress[1]
		rank_meter.value = progress[0]
	shared_hud.call("update_compact_balance")
	shared_hud.call("update_supercoin_card")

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
	if path.begins_with(REDESIGN_ASSETS+"icons/profile/") and not path.ends_with("/coins.svg") or path.ends_with("/shop/cart.svg"):
		image.set_meta("theme_ink",true)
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
	b.set_meta("theme_ink",true)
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
	var ranking := get_node_or_null("PlayerCityRanking")
	if is_instance_valid(ranking):
		ranking.hide()
		ranking.queue_free()
	if is_instance_valid(fast_start):
		fast_start.hide()
		fast_start.queue_free()
	fast_start = null
	if is_instance_valid(tap_chest_window):
		tap_chest_window.queue_free()
		tap_chest_window = null
	if is_instance_valid(login_backdrop):
		city_art.remove_child(login_backdrop)
		login_backdrop.queue_free()
		login_backdrop = null
	if is_instance_valid(wizard_city_page):
		shade_layer.material = null
	close_settings()
	close_rename_dialog()
	close_shop_item_preview()
	shop_currency_labels.clear()
	shop_price_buttons.clear()
	transfer_notice_rows = null
	transfer_notice_clear_button = null
	shop_last_coins = -1
	shop_last_super_display = ""
	energy_page_active = false
	set_page_top_margin(30.0)
	upgrade_stats.clear()
	rank_page_open = false
	rank_detail_progress = null
	rank_detail_percent = null
	rank_remaining_coins = null
	profile_rank_card = null
	profile_rank_card_index = -1
	rank_path_card = null
	page_back_action = Callable()
	active_tap_touches.clear()
	clear_overlay_close_button()
	if is_instance_valid(shade_layer) and energy_backdrop_active:
		shade_layer.material = null
		shade_layer.color = energy_backdrop_previous_color
		energy_backdrop_active = false
	root.show()
	city_art.show()
	shade_layer.show()
	set_header_visible(true)
	if is_instance_valid(tap_reference):
		remove_child(tap_reference)
		tap_reference.queue_free()
		tap_reference = null
	server_progress_label = null
	dedicated_chat_page = false
	tap_sparks = null
	profile_balance_value = null
	profile_super_value = null
	body.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if is_instance_valid(upgrade_fixed_header):
		root.remove_child(upgrade_fixed_header)
		upgrade_fixed_header.queue_free()
		upgrade_fixed_header = null
	if is_instance_valid(task_fixed_header):
		root.remove_child(task_fixed_header)
		task_fixed_header.queue_free()
		task_fixed_header = null
	upgrade_tab_index = -1
	upgrade_tab_leaving = false
	if body.has_meta("slide_tween"):
		var tween: Tween = body.get_meta("slide_tween")
		tween.kill()
		body.remove_meta("slide_tween")
	if is_instance_valid(upgrade_scroll_content):
		body.reparent(scroll_view,false)
		scroll_view.remove_child(upgrade_scroll_content)
		upgrade_scroll_content.queue_free()
		upgrade_scroll_content = null
		body.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	body.position.x = 0.0
	body.modulate.a = 1.0
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	meter = null
	stage_meter = null
	stage_label = null
	upgrade_buttons.clear()
	upgrade_card_values.clear()
	development_purchase_buttons.clear()
	development_rows.clear()
	refill_price_label = null
	boost_label = null
	boost_timer_progress = null
	critical_level_progress = null
	critical_buy_button = null
	critical_price_caption = null
	critical_price_icon = null
	critical_status_caption = null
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

func show_overlay_close_button(action: Callable, surface_color: Color = Color("#123a25e8")):
	clear_overlay_close_button()
	overlay_close_button = button("×",action,58,32)
	overlay_close_button.custom_minimum_size = Vector2(58,58)
	overlay_close_button.size = Vector2(58,58)
	overlay_close_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	overlay_close_button.position = Vector2(16,16)
	overlay_close_button.z_index = 80
	overlay_close_button.add_theme_color_override("font_color",Color("#f6fbff"))
	var close_style := StyleBoxFlat.new()
	close_style.bg_color = surface_color
	close_style.border_color = Color("#e9c85d")
	close_style.set_border_width_all(2)
	close_style.set_corner_radius_all(16)
	close_style.shadow_color = Color("#e8ae3d88")
	close_style.shadow_size = 5
	for state in ["normal","hover","pressed","focus"]:
		overlay_close_button.add_theme_stylebox_override(state,close_style)
	add_child(overlay_close_button)

func onboard():
	if not ResourceLoader.exists("res://ui/fast_start/fast_start.webp") or not ResourceLoader.exists("res://ui/fast_start/fast_confirm.webp"):
		wizard_active = true
		wizard_step = 0
		wizard_name = nickname if nickname != "Предпросмотр" else ""
		wizard_avatar = avatar_id if Characters.valid(avatar_id) else ""
		wizard_city = ""
		wizard_choices = []
		render_wizard()
		return
	var screen := load(FAST_START_PATH) as GDScript
	if not is_instance_valid(screen) or not screen.can_instantiate():
		return
	clear()
	wizard_active = true
	wizard_step = 0
	set_header_visible(false)
	set_navigation_visible(false)
	root.hide()
	start_background()
	var page: Control = screen.new()
	page.name = "FastStart"
	page.configure(CITIES if city.is_empty() else [city],city,nickname if nickname != "Предпросмотр" else "")
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fast_start = page
	page.window_created.connect(register_window_sound)
	page.submitted.connect(finish_fast_start.bind(page))
	fetch_fast_start_statistics(page,str(online_client.user_id))

func fetch_fast_start_statistics(page: Control, account: String) -> void:
	var result: Dictionary = await online_client.call_rpc("city_leaderboard",{},false)
	if is_instance_valid(page) and page == fast_start and account == str(online_client.user_id) and result.get("ok",false) and result.get("data") is Array:
		page.set_statistics(result.data)

func finish_fast_start(player_name: String, chosen_city: String, page: Control) -> void:
	if not wizard_active or page != fast_start or chosen_city not in CITIES or player_name.length() < 2 or player_name.length() > 8:
		return
	var account := str(online_client.user_id)
	if account.is_empty():
		page.fail("Войди через Google, чтобы начать игру.")
		return
	var portrait: String = avatar_id if Characters.valid(avatar_id) else ""
	var result: Dictionary = await online_client.call_rpc("game_finish_registration",{
		"p_nickname":player_name,"p_avatar_id":portrait if not portrait.is_empty() else null,"p_city_id":city_server_id(chosen_city)})
	if not is_instance_valid(page) or page != fast_start or account != str(online_client.user_id):
		return
	if not result.get("ok",false):
		page.fail(str(result.get("error","Не удалось сохранить профиль. Попробуй ещё раз.")))
		return
	var joined_city := str(result.get("data",""))
	if joined_city != chosen_city:
		page.fail("Сервер не подтвердил выбранный город. Попробуй войти снова.")
		return
	nickname = player_name
	avatar_id = portrait
	archive_and_switch_city(joined_city)
	server_city_name = city
	profile_avatar.texture = null
	wizard_active = false
	save_game()
	set_header_visible(true)
	set_navigation_visible(true)
	show_screen(3)
	refresh_server_city()

func render_wizard():
	clear()
	wizard_city_page = null
	start_background()
	city_art.material = null
	city_art.texture = redesigned_background(wizard_city if not wizard_city.is_empty() else city)
	shade_layer.color = Color(0.01,0.07,0.05,0.78)
	set_header_visible(false)
	set_navigation_visible(false)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if wizard_step == 2:
		open_wizard_city_pages()
		return
	body.add_theme_constant_override("separation",12)
	var logo_path = "res://ui/launcher_winter.png" if ResourceLoader.exists("res://ui/launcher_winter.png") else REDESIGN_ASSETS+"icons/city-silhouette.svg"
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
			wizard_card.add_child(label("Это имя увидят другие игроки. От 2 до 8 символов.",19))
			var field = LineEdit.new()
			city_name_input = field
			field.placeholder_text = "Имя игрока"
			field.text = wizard_name
			field.max_length = MAX_NICKNAME_LENGTH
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

func open_wizard_city_pages() -> void:
	wizard_next = null
	wizard_previous = null
	set_page_top_margin(22.0)
	city_art.texture = null
	shade_layer.color = Color.WHITE
	var city_surface := ShaderMaterial.new()
	city_surface.shader = preload("res://ui/onboarding_city_icons/city-gradient.gdshader")
	shade_layer.material = city_surface
	var page := ONBOARDING_CITY_CHOICE.new()
	wizard_city_page = page
	body.add_child(page)
	page.selected.connect(func(value: String): wizard_city = value)
	page.confirmed.connect(wizard_continue)
	page.back_requested.connect(wizard_jump.bind(1))
	page.retry_requested.connect(load_wizard_cities)
	page.show_comparison()
	if wizard_choices.is_empty():
		load_wizard_cities()
	else:
		page.set_cities(wizard_choices, wizard_city)
	load_wizard_city_statistics(page)

func load_wizard_city_statistics(page: Control) -> void:
	var result: Dictionary = await online_client.call_rpc("city_leaderboard",{},false)
	if is_instance_valid(page) and page.is_inside_tree() and page == wizard_city_page:
		page.set_statistics(result.get("data"), result.get("ok",false))

func load_wizard_cities():
	if wizard_loading or wizard_step != 2 or not is_instance_valid(wizard_city_page):
		return
	var page := wizard_city_page
	wizard_lock(true)
	var result: Dictionary = await online_client.call_rpc("city_my_progress")
	wizard_lock(false)
	if not is_instance_valid(page) or not page.is_inside_tree() or page != wizard_city_page:
		return
	if not result.get("ok", false) or not result.get("data") is Array:
		page.show_membership_error("Не удалось проверить доступные города.")
		return
	var membership: Array = result.data
	server_city_name = "" if membership.is_empty() else str(membership[0].get("city_name",""))
	if not server_city_name.is_empty() and server_city_name not in CITIES:
		page.show_membership_error("Сервер вернул неизвестный город.")
		return
	wizard_choices = CITIES.duplicate() if server_city_name.is_empty() else [server_city_name]
	if not server_city_name.is_empty():
		wizard_city = server_city_name
	elif wizard_city not in wizard_choices:
		wizard_city = ""
	page.set_cities(wizard_choices,wizard_city)
	page.show_membership_ready()

func city_emblem(n: String, diameter: int) -> TextureRect:
	# Original game emblems, not official municipal coats of arms.
	return Emblems.view(city_server_id(n),diameter,maxi(0,CITIES.find(n)))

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
	if not value:
		place_navigation_lens(false)
	if is_instance_valid(nav_space):
		nav_space.visible = value

func city_server_id(n: String) -> String:
	return str(CITY_IDS.get(n,""))

func show_screen(i: int):
	if wizard_active or transfer_busy or not game_unlocked or city.is_empty() or i < 0 or i >= TABS.size() or TABS[i].is_empty():
		return
	if i == 5:
		settings_page()
		return
	if i == 3 and i == current and is_instance_valid(tap_reference) and is_instance_valid(tap_btn) and tap_btn.is_inside_tree():
		return
	body.add_theme_constant_override("separation",5 if i == 5 else 8)
	if is_instance_valid(scroll_view):
		scroll_view.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	header_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var changed: bool = i != current or shop_screen_open
	shop_screen_open = false
	current = i
	clear()
	if changed:
		play_page_flip()
	update_shared_hud_bounds()
	set_header_visible(true)
	update_navigation_bounds()
	if i == 1:
		preview_stage = stage
	apply_game_backdrop()
	set_navigation_visible(true)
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
		7: upgrades_page()
		8: open_profile(3)
	refresh()

func update_navigation_bounds():
	var viewport_size := get_viewport_rect().size
	if is_instance_valid(upgrade_fixed_header):
		upgrade_fixed_header.custom_minimum_size.x = maxf(0.0,size.x-40.0)
	if is_instance_valid(task_fixed_header):
		task_fixed_header.custom_minimum_size.x = maxf(0.0,size.x-40.0)
	nav_layout_scale = viewport_size.x / 853.0
	var bar_size := Vector2(841.0,120.0) * nav_layout_scale
	var bar_top := viewport_size.y - 18.0 - bar_size.y
	nav_shell.position = Vector2((viewport_size.x - bar_size.x) * 0.5, bar_top)
	nav_shell.size = bar_size
	# Reserve only the navigation bar's actual height; the previous extra inset
	# left an invisible dead strip that clipped shop cards above the bar.
	nav_space.custom_minimum_size.y = bar_size.y
	nav_selection_index = -1
	for index in range(nav.get_child_count()):
		var selected: bool = (NAV_TABS[index] == current and (index != NAV_TABS.size()-1 or shop_screen_open)) or (NAV_TABS[index] == 1 and current in [0,4]) or (index == NAV_TABS.size()-1 and current == 5)
		set_navigation_selected(nav.get_child(index) as Button, selected)
		if selected:
			nav_selection_index = index
	place_navigation_lens(true)

func place_navigation_lens(animate: bool) -> void:
	if not is_instance_valid(nav_selection):
		return
	if nav_selection_index < 0:
		if is_instance_valid(nav_selection_motion):
			nav_selection_motion.kill()
		nav_selection.hide()
		return
	var tab := nav.get_child(nav_selection_index) as Control
	var first := nav.get_child(0) as Control
	if tab.size.x <= 1.0 or tab.size.y <= 1.0:
		return
	var width_height := Vector2(158.0,116.0)*nav_layout_scale
	var target := Rect2(tab.position-first.position+(tab.size-width_height)*0.5,width_height)
	var moving := is_instance_valid(nav_selection_motion) and nav_selection_motion.is_running()
	if nav_selection.visible and target.is_equal_approx(nav_selection_target):
		if not moving or (effects_enabled and nav_shell.visible):
			return
	if is_instance_valid(nav_selection_motion):
		nav_selection_motion.kill()
	var can_roll := animate and effects_enabled and nav_shell.is_visible_in_tree() and nav_selection.visible and nav_selection.size.is_equal_approx(target.size)
	nav_selection_target = target
	nav_selection.size = target.size
	nav_selection.pivot_offset = target.size*0.5
	nav_selection.show()
	if not can_roll:
		nav_selection.position = target.position
		nav_selection.scale = Vector2.ONE
		return
	var start := nav_selection.position
	var start_scale := nav_selection.scale
	var duration := lerpf(0.20,0.31,clampf(absf(target.position.x-start.x)/(3.0*target.size.x),0.0,1.0))
	nav_selection_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	nav_selection_motion.tween_method(func(weight: float):
		nav_selection.position = start.lerp(target.position,weight)
		var stretch := sin(PI*weight)*0.075
		nav_selection.scale = start_scale.lerp(Vector2.ONE,weight)+Vector2(stretch,-stretch*0.3)
	,0.0,1.0,duration)

func make_navigation_button(index: int) -> Button:
	var navigation_action: Callable = open_bottom_shop if index == NAV_TABS.size() - 1 else show_screen.bind(NAV_TABS[index])
	if NAV_TABS[index] == 2:
		navigation_action = func() -> void: open_quests(quest_filter)
	var tab := button("", navigation_action, 0, 9)
	tab.pressed.connect(play_tap_haptic)
	tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.accessibility_name = NAV_LABELS[index]
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("#ffe4a0b0")
	focus.set_border_width_all(1)
	focus.set_corner_radius_all(24)
	tab.add_theme_stylebox_override("focus",focus)
	var visual := Control.new()
	visual.name = "NavVisual"
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.add_child(visual)
	visual.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	visual.z_index = 1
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
	dot.set_meta("keep_original_appearance",true)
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
				or (daily_boosts >= 1 and 11 not in claimed)
		1:
			if server_manager_income_active:
				return personal_server_periodic_tasks_fresh and personal_server_weekly_confirmed_taps >= 15000 and not personal_server_weekly_taps_claimed
			return weekly_taps >= 15000 and not weekly_claimed
		2:
			if server_manager_income_active:
				if personal_server_periodic_tasks_fresh and int(personal_super_gift_task.get("progress",0)) >= 1000 and not personal_super_gift_task.get("claimed",false):
					return true
				if not personal_server_tap_achievements_fresh:
					return false
				for goal in [100,1000,10000,50000,100000]:
					if personal_server_confirmed_taps >= goal and goal not in personal_server_tap_achievements_claimed:
						return true
				return false
			for goal in [100,1000,10000,50000,100000]:
				if taps >= goal and goal not in achievements:
					return true
		MINIGAMES_QUEST_TAB:
			return personal_wallet_status == "server" and ((personal_server_coin_hunter_status_fresh and personal_server_coin_hunter_enabled and personal_server_coin_hunter_runs_today >= 1 and not personal_server_coin_hunter_claimed) or (personal_server_tower_guard_status_fresh and personal_server_tower_guard_enabled and personal_server_tower_guard_qualified_today >= 1 and not personal_server_tower_guard_claimed))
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
			dot.visible = task_category_has_reward(0) or task_category_has_reward(1) or task_category_has_reward(2) or task_category_has_reward(MINIGAMES_QUEST_TAB)
		else:
			dot.visible = false

func set_navigation_selected(tab: Button, selected: bool):
	var visual := tab.get_node("NavVisual") as Control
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
	icon.modulate = Color.WHITE if selected else Color(1,1,1,0.84)
	var caption := visual.get_node("Caption") as Label
	caption.offset_bottom = -25.0 * nav_layout_scale
	caption.add_theme_font_size_override("font_size", roundi(25.0 * nav_layout_scale))
	caption.add_theme_color_override("font_color",appearance.text_color(tint))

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
	# The tap HUD already draws the same panorama; avoid a second full-screen blur.
	city_art.hide()
	shade_layer.hide()
	tap_reference = TapReference.new()
	add_child(tap_reference)
	tap_reference.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap_reference.configure(self)
	set_header_visible(false)
	update_tapper_admin_entry(tap_reference)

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

func open_native_coin_hunter(from_task: bool = false):
	if is_instance_valid(coin_hunter_overlay):
		return
	var game := CoinHunterGame.new() as Control
	coin_hunter_overlay = game
	game.call("configure",self)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.z_index = 100
	game.connect("close_requested",close_native_coin_hunter.bind(from_task))
	get_tree().root.add_child(game)
	register_window_sound(game)
	root.hide()
	set_navigation_visible(false)

func close_native_coin_hunter(from_task: bool = false):
	if is_instance_valid(coin_hunter_overlay):
		coin_hunter_overlay.queue_free()
	coin_hunter_overlay = null
	root.show()
	set_navigation_visible(true)
	if from_task:
		var account_id := str(online_client.user_id)
		open_quests(MINIGAMES_QUEST_TAB)
		await refresh_personal_coin_hunter_task_status(account_id,true)
		if current == 2 and quest_filter == MINIGAMES_QUEST_TAB:
			redraw_task_board()
	else:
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
	game.connect("close_requested",close_tower_guard.bind(true))
	get_tree().root.add_child(game)
	register_window_sound(game)
	root.hide()
	set_navigation_visible(false)

func complete_personal_tower_guard_task(data: Dictionary, account_id: String) -> void:
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	if not bool(data.get("enabled",false)) or not bool(data.get("finished",false)):
		personal_server_tower_guard_status_fresh = false
		return
	if data.has("balance"):
		set_verified_personal_balance(int(data.balance))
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
			play_reward_sound(int(data.get("reward_coins",0)))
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
	register_window_sound(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.hide()
	set_navigation_visible(false)

func close_tower_guard(_from_task: bool = false):
	if is_instance_valid(tower_guard_overlay):
		tower_guard_overlay.queue_free()
	tower_guard_overlay = null
	root.show()
	set_navigation_visible(true)
	open_mini_games_page()

func open_mini_games_page():
	open_quests(MINIGAMES_QUEST_TAB)

func mini_games_page():
	set_header_visible(true)
	add_server_task_navigation(true)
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
	var title := upgrade_heading("ИСПЫТАНИЯ",32)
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
	mini_game_daily_queue()
	var classics := upgrade_heading("Классические мини-игры",24)
	classics.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(classics)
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

	var classic_arcade := preload("res://ui/arcade_hub.gd").new()
	body.add_child(classic_arcade)
	classic_arcade.setup(self)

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
	TapReference.add_live_reflection(card,20,0.60)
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
	play.add_theme_font_override("font",UI_FONT)
	content.add_child(play)

func open_player_city_ranking() -> void:
	if not game_unlocked or city.is_empty():
		return
	clear()
	set_header_visible(false)
	set_navigation_visible(false)
	set_page_top_margin(18.0)
	play_window_sound(true)
	var page := preload("res://ui/player_city_ranking.gd").new()
	add_child(page)
	page.setup(self)

func open_tapper_ranks():
	profile_return_tab = current if current in NAV_TABS else 3
	ranks_page()

func income_page():
	clear()
	if server_manager_income_active:
		if personal_income_upgrade_fresh:
			card("Автоматический доход", "%s монет в час · уровень %d/20" % [format_number(personal_income_upgrade_rate),personal_income_upgrade_level])
			if development_ready():
				card("Строительство", "%s монет в час" % format_number(server_development_rate()))
			if personal_income_upgrade_level == 0:
				var prefix := "Доход ещё не куплен. " if server_development_rate() == 0 else ""
				body.add_child(label(prefix + "Первый уровень автоматического дохода за %s монет даёт 3 600 монет в час." % format_number(upgrade_cost("income")),17,Color("#f0bd72")))
				if personal_wallet_balance_fresh and personal_wallet_balance < upgrade_cost("income"):
					body.add_child(label("Для покупки не хватает %s личных монет." % format_number(upgrade_cost("income")-personal_wallet_balance),17,Color("#f0bd72")))
			if personal_income_upgrade_level > 0 or server_development_rate() > 0:
				body.add_child(label("Пока игра открыта, доход поступает в личный кошелёк каждую секунду. Вне игры копится до двух часов.",17,Color("#bfc1cc")))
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
	body.add_child(game_button("Мастерские","person",manager_page,82,21))

func boost_page():
	set_header_visible(true)
	clear()
	body.add_theme_constant_override("separation",13)
	var title := upgrade_heading("Улучшения",40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	body.add_child(label("Усиливайте нажатия и повышайте шанс критического удара",19,Color("#bfc1cc")))
	add_upgrade_tabs("Бусты")
	var remaining := maxi(0,boost_until-int(Time.get_unix_time_from_system()))
	var boost_disabled := not can_buy_supercoin_boost()
	var boost_card := add_boost_card(
		"Двойная награда","coin-growth","Удваивает награду за нажатие на 60 секунд",
		boost_status_text(remaining),
		format_number(BOOST_SUPER_COST),"Активен" if remaining > 0 else "Активировать",
		activate_boost,boost_disabled,remaining,BOOST_DURATION_SECONDS,true
	)
	boost_label = boost_card["status"]
	boost_buy_button = boost_card["button"]
	boost_timer_progress = boost_card["progress"]
	var critical_card := add_boost_card(
		"Критический удар","tap","При срабатывании нажатие приносит двойную награду",
		"","—","Улучшить",buy.bind("critical"),false,0,15
	)
	critical_level_progress = critical_card["progress"]
	critical_buy_button = critical_card["button"]
	critical_price_caption = critical_card["price"]
	critical_price_icon = critical_card["coin"]
	critical_status_caption = critical_card["status"]
	critical_status_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	refresh()
	if personal_wallet_blocks_local_economy():
		sync_critical_upgrade.call_deferred()

func add_boost_card(title: String, icon_name: String, detail: String, status_text: String, price_text: String, action_text: String, callback: Callable, disabled: bool, progress_value: float = -1.0, progress_max: float = 0.0, supercoin := false) -> Dictionary:
	var icon := texture_view(REDESIGN_ASSETS+"icons/%s.svg" % icon_name,Vector2(100,91))
	icon.name = "BoostArt_"+icon_name
	if icon_name != "coin-growth":
		icon.set_meta("theme_ink",true)
	var columns := upgrade_card_columns(icon)
	var info: VBoxContainer = columns.info
	info.add_child(upgrade_heading(title,24))
	var description := label(detail,18,Color("#dbe7f3"))
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(description)
	var status := label(status_text,16,Color("#fff0b5"))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(status)
	var progress := upgrade_card_meter(progress_value,progress_max)
	progress.visible = progress_max > 0 and (progress_value > 0 or progress_max == 15)
	info.add_child(progress)
	var action: VBoxContainer = columns.action
	var cost := upgrade_card_price(action,price_text,supercoin,20,supercoin)
	var price: Label = cost.price
	price.name = "BoostPrice"
	price.accessibility_name = ("%s супермонет" % price_text) if supercoin else ""
	var action_button := workshop_style_button(action_text,callback,"upgrade",18)
	action_button.disabled = disabled
	action.add_child(action_button)
	return {"status":status,"button":action_button,"progress":progress,"price":price,"coin":cost.coin}

func notifications_page():
	if city.is_empty():
		return
	check_day()
	clear()
	var title_row := Control.new()
	title_row.custom_minimum_size.y = 54
	body.add_child(title_row)
	var heading := upgrade_heading("Уведомления",27)
	heading.name = "NotificationsTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(heading)
	heading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	heading.offset_left = 132
	heading.offset_right = -132
	transfer_notice_clear_button = workshop_style_button("Очистить\nуведомления",refresh_transfer_notices.bind(true),"bronze",14)
	transfer_notice_clear_button.name = "ClearNotifications"
	transfer_notice_clear_button.custom_minimum_size.x = 124
	title_row.add_child(transfer_notice_clear_button)
	transfer_notice_clear_button.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	transfer_notice_clear_button.offset_left = -124
	transfer_notice_rows = VBoxContainer.new()
	transfer_notice_rows.name = "TransferNotices"
	transfer_notice_rows.add_theme_constant_override("separation",7)
	body.add_child(transfer_notice_rows)
	var bridge := gift_notification_bridge()
	if is_instance_valid(bridge) and bridge.has_method("giftPushConfigured") and bridge.giftPushConfigured():
		var enabled := not str(bridge.giftPushBinding(str(online_client.user_id))).is_empty()
		transfer_push_toggle = workshop_style_button("Отключить пуш о переводах" if enabled else "Включить пуш о переводах",toggle_transfer_push,"bronze",17)
		body.add_child(transfer_push_toggle)
		transfer_push_toggle.visible = gift_notifications_enabled
		if bridge.has_method("releasePushEnabled") and bridge.has_method("setReleasePushEnabled") and bridge.has_method("syncReleasePush"):
			release_push_toggle = workshop_style_button("Отключить пуш об обновлениях" if bridge.releasePushEnabled() else "Включить пуш об обновлениях",toggle_release_push,"bronze",17)
			release_push_toggle.name = "ReleasePushToggle"
			body.add_child(release_push_toggle)
			bridge.syncReleasePush()
		sync_transfer_push.call_deferred()
	if is_instance_valid(bridge) and not bridge.giftNotificationsEnabled():
		body.add_child(workshop_style_button("Разрешить уведомления Android",request_gift_notification_permission,"bronze",17))
	draw_transfer_notices()
	refresh_transfer_notices()
	refresh_owner_bulletins()

func gift_notification_bridge() -> Object:
	if OS.get_name() == "Android" and Engine.has_singleton("CityVoice"):
		var bridge := Engine.get_singleton("CityVoice")
		if bridge.has_method("postGiftNotification") and bridge.has_method("giftNotificationsEnabled") and bridge.has_method("requestGiftNotificationPermission"):
			return bridge
	return null

var transfer_push_busy := false
var transfer_push_next_ms := 0
var transfer_push_renew_ms := 0
var transfer_push_synced := ""
var transfer_push_toggle: Button
var release_push_toggle: Button

func toggle_release_push() -> void:
	var bridge := gift_notification_bridge()
	if not is_instance_valid(bridge) or not bridge.has_method("releasePushEnabled") or not bridge.has_method("setReleasePushEnabled"):
		return
	var enabled := not bool(bridge.releasePushEnabled())
	if not bridge.setReleasePushEnabled(enabled):
		notify("Не удалось изменить настройку уведомлений.")
		return
	if is_instance_valid(release_push_toggle):
		release_push_toggle.text = "Отключить пуш об обновлениях" if enabled else "Включить пуш об обновлениях"
	if enabled:
		request_gift_notification_permission()

func toggle_transfer_push() -> void:
	var bridge := gift_notification_bridge()
	var actor := str(online_client.user_id)
	if not game_unlocked or not is_instance_valid(bridge) or not bridge.has_method("giftPushConfigured") or not bridge.giftPushConfigured():
		return
	if not OnlineClient.valid_account_id(actor) or transfer_push_busy:
		return
	var binding := str(bridge.giftPushBinding(actor))
	if not binding.is_empty():
		if not bridge.clearGiftPushBinding():
			notify("Не удалось выключить пуш-уведомления.")
			return
		transfer_push_synced = ""
		transfer_push_busy = true
		await OnlineClient.request_rpc(online_client,"game_transfer_push_bind_v1",{"p_binding":binding},true,true)
		transfer_push_busy = false
	else:
		if not bridge.enableGiftPush(actor):
			notify("Не удалось включить пуш-уведомления.")
			return
		if not bridge.giftNotificationsEnabled():
			bridge.requestGiftNotificationPermission()
		transfer_push_next_ms = 0
		sync_transfer_push.call_deferred()
	if is_instance_valid(transfer_push_toggle):
		transfer_push_toggle.text = "Отключить пуш о переводах" if not str(bridge.giftPushBinding(actor)).is_empty() else "Включить пуш о переводах"

func sync_transfer_push() -> void:
	if not gift_notifications_enabled or not game_unlocked or VisualPreview.active() or transfer_push_busy or Time.get_ticks_msec() < transfer_push_next_ms:
		return
	var bridge := gift_notification_bridge()
	if not is_instance_valid(bridge) or not bridge.has_method("giftPushConfigured") or not bridge.giftPushConfigured() or not bridge.giftNotificationsEnabled():
		return
	var actor := str(online_client.user_id)
	if not OnlineClient.valid_account_id(actor):
		return
	var binding := str(bridge.giftPushBinding(actor))
	if not OnlineClient.valid_account_id(binding):
		return
	var token := str(bridge.giftPushToken(binding))
	if token.is_empty():
		return
	var key := binding + ":" + token
	if transfer_push_synced == key and Time.get_ticks_msec() < transfer_push_renew_ms:
		return
	transfer_push_busy = true
	transfer_push_next_ms = Time.get_ticks_msec() + 15000
	var result := await OnlineClient.request_rpc(online_client,"game_transfer_push_bind_v1",{"p_binding":binding,"p_token":token},true,true)
	transfer_push_busy = false
	if actor == str(online_client.user_id) and str(bridge.giftPushBinding(actor)) == binding and result.get("ok",false) and result.get("data") == true:
		transfer_push_synced = key
		transfer_push_renew_ms = Time.get_ticks_msec() + 43200000

func request_gift_notification_permission() -> void:
	var bridge := gift_notification_bridge()
	if is_instance_valid(bridge):
		bridge.requestGiftNotificationPermission()

func update_transfer_notice_dot() -> void:
	for header in [tap_reference,shared_hud]:
		if is_instance_valid(header):
			header.set_transfer_notice_dot((gift_notifications_enabled and transfer_notice_unread) or owner_bulletin_unread)

func draw_transfer_notices() -> void:
	if not is_instance_valid(transfer_notice_rows) or not transfer_notice_rows.is_inside_tree():
		return
	update_clear_notification_button()
	for entry in transfer_notice_rows.get_children():
		transfer_notice_rows.remove_child(entry)
		entry.queue_free()
	for bulletin in owner_bulletins:
		if bulletin is Dictionary:
			_draw_owner_bulletin(bulletin)
	if transfer_notice_entries.is_empty() and owner_bulletins.is_empty():
		transfer_notice_rows.add_child(label("Нет новых уведомлений",16,Color("#bfcee0")))
		return
	for entry in transfer_notice_entries:
		if not entry is Dictionary:
			continue
		var shell := PanelContainer.new()
		shell.add_theme_stylebox_override("panel",task_panel_style(false,false))
		transfer_notice_rows.add_child(shell)
		TapReference.add_live_reflection(shell,26,0.62)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",9)
		shell.add_child(row)
		row.add_child(price_currency_icon(true,28))
		var sender := str(entry.get("sender_nickname","Игрок"))
		var message := label("%s перевёл: +%s супермонет" % [sender,format_number(int(entry.get("amount",0)))],17)
		message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		message.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(message)

func update_clear_notification_button() -> void:
	if is_instance_valid(transfer_notice_clear_button):
		transfer_notice_clear_button.disabled = (transfer_notice_entries.is_empty() and not _has_owner_notices()) or not transfer_notice_busy_account.is_empty() or not owner_bulletin_busy.is_empty()

func _has_owner_notices() -> bool:
	for item in owner_bulletins:
		if item is Dictionary and item.get("kind") == "notice":
			return true
	return false

func _draw_owner_bulletin(item: Dictionary) -> void:
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel",task_panel_style(false,false))
	transfer_notice_rows.add_child(shell)
	TapReference.add_live_reflection(shell,26,0.62)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",7)
	shell.add_child(column)
	column.add_child(label(str(item.get("title","Объявление")).left(120),24))
	var message := label(str(item.get("body","")).left(2000),19)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(message)
	var reward := int(item.get("reward_coins",0))
	if item.get("kind") == "event" and reward>0:
		if item.get("claimed",false):
			column.add_child(label("Награда получена",17))
		else:
			var id := int(item.get("id",0))
			var claim := workshop_style_button("Получить · "+format_number(reward)+" монет × звание",_claim_owner_event.bind(id),"bronze",18)
			claim.disabled = owner_bulletin_claim != 0
			column.add_child(claim)

func _update_owner_bulletin_badge() -> void:
	owner_bulletin_unread = false
	for item in owner_bulletins:
		if item is Dictionary and not item.get("read",false):
			owner_bulletin_unread = true
			break
	update_transfer_notice_dot()

func refresh_owner_bulletins(dismiss: bool = false) -> void:
	var actor := str(online_client.user_id)
	if not game_unlocked or VisualPreview.active() or not OnlineClient.valid_account_id(actor) or owner_bulletin_busy == actor:
		return
	owner_bulletin_busy = actor
	var shown := is_instance_valid(transfer_notice_rows) and transfer_notice_rows.is_inside_tree()
	var ids: Array[int] = []
	if shown or dismiss:
		for item in owner_bulletins:
			if item is Dictionary and int(item.get("id",0))>0 and (not item.get("read",false) or (dismiss and item.get("kind")=="notice")):
				ids.append(int(item["id"]))
	var payload := {"p_read_ids":ids,"p_dismiss":dismiss} if not ids.is_empty() else {}
	var result := await OnlineClient.request_rpc(online_client,"game_player_bulletins_v1",payload,true,true)
	if str(online_client.user_id)!=actor or owner_bulletin_busy!=actor or not game_unlocked:
		return
	owner_bulletin_busy = ""
	var changed := false
	if result.get("ok",false) and result.get("data") is Dictionary and result.data.get("rows") is Array:
		changed = owner_bulletins != result.data.rows
		owner_bulletins = result.data.rows
		_update_owner_bulletin_badge()
	if changed:
		draw_transfer_notices()
	update_clear_notification_button()

func _claim_owner_event(id: int) -> void:
	var actor := str(online_client.user_id)
	if not game_unlocked or owner_bulletin_claim!=0 or id<=0 or not OnlineClient.valid_account_id(actor):
		return
	owner_bulletin_claim=id
	draw_transfer_notices()
	var result := await OnlineClient.request_rpc(online_client,"game_player_owner_event_claim_v1",{"p_event":id})
	if actor!=str(online_client.user_id) or not game_unlocked or owner_bulletin_claim!=id:
		return
	owner_bulletin_claim=0
	if not result.get("ok",false) or not result.get("data") is Dictionary or not result.data.get("ok",false):
		notify("Награда не подтверждена сервером.")
		draw_transfer_notices()
		return
	if result.data.has("balance"):
		set_verified_personal_balance(str(result.data["balance"]).to_int())
	for item in owner_bulletins:
		if item is Dictionary and int(item.get("id",0))==id:
			item["claimed"]=true
			item["read"]=true
	_update_owner_bulletin_badge()
	play_reward_sound(int(result.data.get("amount",0)),bool(result.data.get("replayed",false)))
	notify("Награда события получена")
	refresh()
	draw_transfer_notices()
	refresh_owner_bulletins()

func refresh_transfer_notices(clear_inbox: bool = false) -> void:
	if clear_inbox:
		refresh_owner_bulletins(true)
	var actor := str(online_client.user_id)
	if not game_unlocked or VisualPreview.active() or not OnlineClient.valid_account_id(actor) or transfer_notice_busy_account == actor:
		return
	transfer_notice_busy_account = actor
	update_clear_notification_button()
	var method := "game_super_gift_inbox_clear_v1" if clear_inbox else "game_super_gift_inbox_v1"
	var result := await OnlineClient.request_rpc(online_client,method,{},true,true)
	if actor != str(online_client.user_id) or not game_unlocked or transfer_notice_busy_account != actor:
		return
	if not result.get("ok",false) or not result.get("data") is Dictionary or not result.data.get("entries") is Array:
		transfer_notice_busy_account = ""
		if clear_inbox and is_instance_valid(transfer_notice_rows):
			draw_transfer_notices()
			transfer_notice_rows.add_child(label("Не удалось очистить уведомления. Попробуй ещё раз.",15,Color("#e8c86c")))
		update_clear_notification_button()
		return
	transfer_notice_entries = result.data.entries
	transfer_notice_unread = bool(result.data.get("has_unread",false))
	update_transfer_notice_dot()
	var bridge := gift_notification_bridge()
	var read_ids: Array[int] = []
	for entry in transfer_notice_entries:
		if not entry is Dictionary or not entry.get("unread",false):
			continue
		var id := str(entry.get("id","")).to_int()
		if id <= 0:
			continue
		read_ids.append(id)
		if gift_notifications_enabled and is_instance_valid(bridge):
			bridge.postGiftNotification(str(id),int(entry.get("amount",0)))
	if is_instance_valid(transfer_notice_rows) and transfer_notice_rows.is_inside_tree():
		draw_transfer_notices()
		if not read_ids.is_empty():
			var ack := await OnlineClient.request_rpc(online_client,"game_super_gift_inbox_v1",{"p_read_ids":read_ids},true,true)
			if actor != str(online_client.user_id) or transfer_notice_busy_account != actor:
				return
			if ack.get("ok",false) and ack.get("data") is Dictionary:
				transfer_notice_unread = bool(ack.data.get("has_unread",true))
				update_transfer_notice_dot()
	transfer_notice_busy_account = ""
	update_clear_notification_button()


func energy_regen_per_second() -> float:
	return Economy.regeneration(upgrade_level("regen"))

func energy_rate_text(rate: float) -> String:
	return ("%.2f" % rate).rstrip("0").rstrip(".").replace(".",",")

func energy_page():
	set_header_visible(true)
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
	set_verified_personal_balance(int(data.balance))
	personal_wallet_balance_fresh = true
	personal_wallet_status = "server"
	clear_personal_upgrade_nonce(account_id, "energy_refill", nonce)
	update_personal_wallet_hud()
	refresh()

func upgrades_page():
	set_header_visible(true)
	body.add_theme_constant_override("separation",13)
	var title := upgrade_heading("Улучшения",40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	body.add_child(label("Прокачивайте параметры и увеличивайте доход",21,Color("#bfc1cc")))
	add_upgrade_tabs("Основные")
	add_upgrade_card("Доход в час","coin-growth",upgrade_preview("income"),"income")
	add_upgrade_card("Монеты за нажатие","tap",upgrade_preview("power"),"power")
	add_upgrade_card("Максимум энергии","energy",upgrade_preview("energy"),"energy")
	add_upgrade_card("Скорость восстановления","boost",upgrade_preview("regen"),"regen")

var task_fixed_header: VBoxContainer
var upgrade_reference_surfaces: Dictionary = {}

const UPGRADE_TAB_NAMES := ["Основные","Строительство","Мастерские","Бусты"]
var upgrade_art_light: ShaderMaterial
const WORKSHOP_CYCLE_ACTIVE_FILL := Color("#20cbb9")
const WORKSHOP_CYCLE_ACTIVE_BORDER := Color("#80ebdd")

func open_upgrade_tab(index: int) -> void:
	if index < 0 or index >= UPGRADE_TAB_NAMES.size() or index == upgrade_tab_index or upgrade_tab_leaving:
		return
	var direction := 1 if index > upgrade_tab_index else -1
	var header := upgrade_fixed_header
	if not is_instance_valid(header):
		return
	if body.has_meta("slide_tween"):
		var previous: Tween = body.get_meta("slide_tween")
		previous.kill()
	upgrade_tab_leaving = true
	play_page_flip()
	var distance := minf(scroll_view.size.x*0.68,360.0)
	var end_x := -direction*maxf(distance,absf(body.position.x))
	var tween := body.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	body.set_meta("slide_tween",tween)
	tween.tween_property(body,"position:x",end_x,0.12)
	tween.parallel().tween_property(body,"modulate:a",0.30,0.12)
	tween.tween_callback(finish_upgrade_tab_leave.bind(header,index,direction))

func finish_upgrade_tab_leave(header: Control, index: int, direction: int) -> void:
	if not is_instance_valid(header) or header != upgrade_fixed_header:
		return
	body.remove_meta("slide_tween")
	upgrade_tab_leaving = false
	match index:
		0: show_screen(7)
		1: development_building_page()
		2: manager_page()
		3: boost_page()
	if is_instance_valid(upgrade_fixed_header) and upgrade_tab_index == index:
		if is_instance_valid(screen_fade):
			screen_fade.kill()
		body.modulate.a = 1.0
		slide_upgrade_content.call_deferred(upgrade_fixed_header,direction)

func slide_upgrade_content(header: Control, direction: int) -> void:
	if not is_instance_valid(header) or (header != upgrade_fixed_header and header != task_fixed_header):
		return
	body.modulate.a = 1.0
	if not effects_enabled:
		body.position.x = 0.0
		return
	var short_slide := header == task_fixed_header or upgrade_tab_index == 3
	var fraction := 0.19 if short_slide else 0.46
	body.position.x = direction*minf(scroll_view.size.x*fraction,260.0)
	if not short_slide:
		body.modulate.a = 0.55
	var tween := body.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	body.set_meta("slide_tween",tween)
	tween.tween_property(body,"position:x",0.0,0.22)
	if not short_slide:
		tween.parallel().tween_property(body,"modulate:a",1.0,0.22)

func install_section_scroll_wrapper(node_name: String) -> void:
	upgrade_scroll_content = Control.new()
	upgrade_scroll_content.name = node_name
	upgrade_scroll_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upgrade_scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_view.add_child(upgrade_scroll_content)
	body.reparent(upgrade_scroll_content,false)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sync_upgrade_scroll_extent()

func sync_upgrade_scroll_extent() -> void:
	if is_instance_valid(upgrade_scroll_content):
		upgrade_scroll_content.custom_minimum_size = body.get_combined_minimum_size()

const FIXED_SECTION_TITLE_HEIGHT := 105.0
const FIXED_SECTION_TAB_HEIGHT := 56.0

func fixed_section_titles(parent: VBoxContainer, title_name: String) -> VBoxContainer:
	var title_region := PanelContainer.new()
	title_region.name = title_name
	title_region.custom_minimum_size.y = FIXED_SECTION_TITLE_HEIGHT
	title_region.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	parent.add_child(title_region)
	var titles := VBoxContainer.new()
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation",5)
	title_region.add_child(titles)
	return titles

func prepare_fixed_section_label(heading: Label) -> void:
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func add_upgrade_tabs(selected: String):
	upgrade_tab_index = UPGRADE_TAB_NAMES.find(selected)
	# Move only the static page heading and its navigation out of the scroll area.
	upgrade_fixed_header = VBoxContainer.new()
	upgrade_fixed_header.name = "UpgradeFixedHeader"
	upgrade_fixed_header.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	upgrade_fixed_header.custom_minimum_size.x = maxf(0.0,size.x-40.0)
	upgrade_fixed_header.add_theme_constant_override("separation",8)
	root.add_child(upgrade_fixed_header)
	root.move_child(upgrade_fixed_header,scroll_view.get_index())
	var titles := fixed_section_titles(upgrade_fixed_header,"UpgradeFixedTitle")
	for heading in body.get_children():
		if heading is Label:
			prepare_fixed_section_label(heading)
			heading.reparent(titles,false)
	var sections := HBoxContainer.new()
	sections.name = "UpgradeSectionTabs"
	sections.add_theme_constant_override("separation",4)
	upgrade_fixed_header.add_child(sections)
	# The scrolling container owns its direct child position. Slide the
	# nested body so scroll relayout cannot reset the animated offset.
	install_section_scroll_wrapper("UpgradeScrollContent")
	for index in range(UPGRADE_TAB_NAMES.size()):
		var active := index == upgrade_tab_index
		var tab := workshop_style_button(UPGRADE_TAB_NAMES[index],open_upgrade_tab.bind(index),"amber" if active else "navy",14 if index == 1 else 16)
		tab.set_meta("selected",active)
		tab.size_flags_stretch_ratio = 1.24 if index == 1 else 1.0
		var text_width := UI_FONT.get_string_size(tab.text,HORIZONTAL_ALIGNMENT_LEFT,-1,tab.get_theme_font_size("font_size")).x
		tab.custom_minimum_size = Vector2(ceilf(text_width)+10.0,FIXED_SECTION_TAB_HEIGHT)
		sections.add_child(tab)

func workshop_style_button(caption: String, action: Callable, palette := "bronze", font_size := 18) -> Button:
	var control := button(caption,action,54,font_size)
	apply_upgrade_reference_button(control,palette)
	return control

func apply_upgrade_reference_button(control: Button, palette: String) -> void:
	control.clip_text = true
	control.add_theme_font_override("font",UI_FONT)
	control.add_theme_stylebox_override("normal",upgrade_reference_surface(palette))
	var hover := "upgrade_hover" if palette == "upgrade" else ("bronze" if palette == "navy" else "amber_hover")
	control.add_theme_stylebox_override("hover",upgrade_reference_surface(hover))
	control.add_theme_stylebox_override("pressed",upgrade_reference_surface("upgrade_pressed" if palette == "upgrade" else "pressed"))
	control.add_theme_stylebox_override("disabled",upgrade_reference_surface("disabled"))
	for color_name in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		control.add_theme_color_override(color_name,Color("#fff2db"))
	control.add_theme_color_override("font_disabled_color",Color("#94a6ba"))
	control.add_theme_color_override("font_outline_color",Color("#101722"))
	control.add_theme_constant_override("outline_size",1)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(1)
	focus.border_color = Color("#ffde8a")
	focus.set_corner_radius_all(7)
	control.add_theme_stylebox_override("focus",focus)

func upgrade_reference_surface(palette: String) -> StyleBoxTexture:
	if upgrade_reference_surfaces.has(palette):
		return upgrade_reference_surfaces[palette]
	var colors: Array = {
		"navy":["#395067","#101c30","#22344b","#9a7850","#3b5167"],
		"amber":["#cc8c31","#713e11","#a86620","#ffdc87","#efa746"],
		"amber_hover":["#dd9b3b","#875016","#bb7926","#ffe5a0","#f8b85a"],
		"bronze":["#765d43","#30251f","#58432f","#e1bb79","#99764e"],
		"upgrade":["#e69923","#855014","#ae6512","#ffe59a","#f6b74e"],
		"upgrade_hover":["#ffc253","#a86717","#c77b18","#fff1b7","#ffd271"],
		"upgrade_pressed":["#b87519","#654114","#8b5518","#ffd881","#d89b44"],
		"pressed":["#594531","#251d19","#433327","#d8ab61","#886541"],
		"disabled":["#233245","#142032","#1c293c","#52657c","#394b60"],
		"workshop":["#152333","#0b151f","#152533","#e2b665","#3b4c5c"]
	}[palette]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="60" viewBox="0 0 100 60"><defs><linearGradient id="stone" x2="0%%" y2="100%%"><stop stop-color="%s"/><stop offset=".54" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs><path d="M10 1h80l9 9v40l-9 9H10l-9-9V10Z" fill="url(#stone)" stroke="%s" stroke-width="2"/><path d="M11 5h78l6 6v38l-6 6H11l-6-6V11Z" fill="none" stroke="%s" stroke-width="1"/></svg>' % colors
	var image := Image.new()
	if palette == "workshop":
		svg = svg.replace('fill="url(#stone)"','fill="url(#stone)" fill-opacity=".79"')
	image.load_svg_from_string(svg)
	var surface := StyleBoxTexture.new()
	surface.texture = ImageTexture.create_from_image(image)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		surface.set_texture_margin(side,13)
		surface.set_content_margin(side,5)
	upgrade_reference_surfaces[palette] = surface
	return surface

func upgrade_section_button(caption: String, action: Callable, active: bool, font_size: int = 19) -> Button:
	var tab := button(caption,action,54,font_size)
	tab.clip_text = true
	tab.add_theme_font_override("font",UI_FONT)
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
	var heading := label(text,font_size,Color("#f6fbff"))
	heading.add_theme_font_override("font",UI_FONT)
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
	if server_manager_income_active and kind in ["energy", "regen", "power"]:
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
	if kind == "power" and server_manager_income_active:
		return value_preview(server_power_reward(level),server_power_reward(next),"за нажатие")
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

func upgrade_glass_card_style() -> StyleBoxFlat:
	var glass := NavigationArt.panel(true)
	glass.bg_color = Color("#132337c5")
	glass.border_color = Color("#6a819582")
	glass.set_border_width_all(1)
	glass.set_border_width(SIDE_TOP,2)
	return glass

func upgrade_card_columns(art: TextureRect, face: StyleBox = null) -> Dictionary:
	var shell := PanelContainer.new()
	shell.name = "UpgradeCard"
	shell.custom_minimum_size.y = 140
	shell.add_theme_stylebox_override("panel",upgrade_glass_card_style() if face == null else face)
	body.add_child(shell)
	TapReference.add_live_reflection(shell,26,0.66)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	shell.add_child(row)
	if not is_instance_valid(upgrade_art_light):
		var shader := Shader.new()
		shader.code = "shader_type canvas_item; void fragment() { COLOR.rgb = min(pow(COLOR.rgb, vec3(0.74)) * 1.10, vec3(1.0)); }"
		upgrade_art_light = ShaderMaterial.new()
		upgrade_art_light.shader = shader
	art.material = upgrade_art_light
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(art)
	var divider := ColorRect.new()
	divider.color = Color("#d0aa61")
	divider.custom_minimum_size = Vector2(1,92)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(divider)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(info)
	var action := VBoxContainer.new()
	action.name = "UpgradeCardActions"
	action.custom_minimum_size.x = 166
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(action)
	return {"info":info,"action":action,"card":shell}

func upgrade_card_meter(current_value: float, maximum: float) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.max_value = maxf(1.0,maximum)
	meter.value = maxf(0.0,current_value)
	meter.custom_minimum_size.y = 14
	meter.show_percentage = false
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meter.add_theme_stylebox_override("fill",workshop_cycle_surface(true))
	meter.add_theme_stylebox_override("background",workshop_cycle_surface(false))
	return meter

func price_currency_icon(supercoin: bool, icon_size: int) -> TextureRect:
	var coin := resource_icon(REDESIGN_ASSETS+"icons/coin.svg",Vector2(icon_size,icon_size))
	coin.name = "PriceCoin"
	if supercoin:
		var atlas := AtlasTexture.new()
		atlas.atlas = preload("res://assets/ui/compact_hud/resources.svg")
		atlas.region = Rect2(82,81,51,54)
		coin.texture = atlas
	return coin

func upgrade_card_price(action: Container, amount: String, show_coin: bool, font_size := 21, supercoin := false) -> Dictionary:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",4)
	row.custom_minimum_size.y = 25
	action.add_child(row)
	var coin := price_currency_icon(supercoin,22)
	coin.visible = show_coin
	row.add_child(coin)
	var price := upgrade_heading(amount,font_size)
	price.autowrap_mode = TextServer.AUTOWRAP_OFF
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price.add_theme_color_override("font_color",Color("#fff0b5"))
	row.add_child(price)
	return {"price":price,"coin":coin}

func add_upgrade_card(title: String, icon_name: String, detail: String, kind: String):
	var icon := texture_view(REDESIGN_ASSETS+"icons/%s.svg" % icon_name,Vector2(100,91))
	icon.name = "UpgradeArt_"+kind
	if icon_name != "coin-growth":
		icon.set_meta("theme_ink",true)
	var columns := upgrade_card_columns(icon)
	var info: VBoxContainer = columns.info
	info.add_child(upgrade_heading(title,24))
	var description := label(detail,18,Color("#dbe7f3"))
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(description)
	var level := upgrade_level(kind)
	var limit: int = UPGRADE_LIMITS[kind]
	var level_caption := label("Ур. %d / %d" % [level,limit],18,Color("#edf7ff"))
	level_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(level_caption)
	var progress := upgrade_card_meter(level,limit)
	info.add_child(progress)
	var action: VBoxContainer = columns.action
	var maxed := level >= limit
	var price := upgrade_card_price(action,"Максимум" if maxed else format_number(upgrade_cost(kind)),not maxed)
	var purchase := workshop_style_button("Улучшить",buy.bind(kind,true),"upgrade")
	purchase.name = "Upgrade_"+kind
	purchase.disabled = not upgrade_available(kind)
	upgrade_buttons[kind] = purchase
	upgrade_card_values[kind] = {"description":description,"level":level_caption,"bar":progress,"price":price.price,"coin":price.coin}
	action.add_child(purchase)

func upgrade_back():
	show_screen(7 if current == 7 else 3)

func player_level() -> int:
	return clampi(maxi(level_rewarded,earned_level()),1,MAX_PLAYER_LEVEL)

func profile_level_text(show_max := false) -> String:
	var level := personal_server_player_level if personal_wallet_status == "server" else player_level()
	if level == 0:
		return "Уровень —"
	return "Уровень %d из %d" % [level,MAX_PLAYER_LEVEL] if show_max else "Уровень %d" % level

func update_profile_level_labels() -> void:
	if is_instance_valid(profile_player_level_label):
		profile_player_level_label.text = profile_level_text()
	if is_instance_valid(profile_rank_level_label):
		profile_rank_level_label.text = profile_level_text(true)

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
		play_reward_sound(normal_reward)
		level_progress_start = earned_coins
		notify("Новый уровень %d! +%s монет и +%s супермонет" % [reached_level,format_number(normal_reward),format_number(premium_reward)])
		celebrate_city_progress()
	awarding_level_rewards = false
	if level_rewarded < earned_level():
		award_level_rewards()

func make_interface_sound(kind: String) -> AudioStreamWAV:
	const RATE := 24000
	var duration := 0.075 if kind == "tap" else (0.16 if kind == "slide" else 0.19)
	if kind == "reward":
		duration = 0.53
	var samples := roundi(RATE*duration)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	var data := PackedByteArray()
	data.resize(2*samples)
	var random := RandomNumberGenerator.new()
	random.seed = 2309
	var phase := 0.0
	const COIN_NOTES := [783.99,1046.50,1318.51]
	for i in range(samples):
		var progress := float(i)/float(samples-1)
		var seconds := float(i)/RATE
		var grain := random.randf_range(-1.0,1.0)
		var sample := 0.0
		match kind:
			"tap":
				phase += TAU*lerpf(420.0,205.0,smoothstep(0.0,0.42,progress))/RATE
				var attack := smoothstep(0.0,0.045,progress)*pow(1.0-progress,3.8)
				sample = (sin(phase)*0.74 + sin(phase*2.7)*0.18 + grain*0.08)*attack
			"slide":
				phase += TAU*lerpf(280.0,570.0,progress)/RATE
				var wave := pow(sin(PI*progress),2.2)
				sample = sin(phase+0.14*sin(phase*2.0))*wave*0.52
			"reward":
				for n in range(COIN_NOTES.size()):
					var age := seconds - n*0.078
					if age >= 0.0:
						var ring: float = TAU*COIN_NOTES[n]*age
						var envelope := smoothstep(0.0,0.0025,age)*exp(-age*12.0)
						sample += envelope*(sin(ring)*0.56 + sin(ring*2.013)*0.23 + sin(ring*3.956)*0.12*exp(-age*17.0))
			"locked":
				var next_knock := maxf(0.0, seconds-0.058)
				var first := smoothstep(0.0,0.003,seconds)*exp(-seconds*57.0)*(sin(TAU*462.0*seconds)*0.84 + sin(TAU*910.0*seconds)*0.16)
				var second := smoothstep(0.0,0.003,next_knock)*exp(-next_knock*57.0)*(sin(TAU*341.0*next_knock)*0.84 + sin(TAU*750.0*next_knock)*0.16)
				sample = first + second*0.87
			"open":
				phase += TAU*lerpf(330.0,500.0,smoothstep(0.0,0.56,progress))/RATE
				var lift := smoothstep(0.0,0.11,progress)*pow(1.0-progress,2.1)
				sample = (sin(phase)*0.64+sin(phase*2.0)*0.10)*lift
			_:
				phase += TAU*lerpf(360.0,170.0,smoothstep(0.0,0.64,progress))/RATE
				var fall := smoothstep(0.0,0.08,progress)*pow(1.0-progress,2.8)
				sample = (sin(phase)*0.62+sin(phase*2.0)*0.08)*fall
		data.encode_s16(i*2,roundi(sample*(1.0-smoothstep(0.91,1.0,progress))*9800.0))
	stream.data = data
	return stream

func wire_global_interface_audio(node: Node) -> void:
	if not (node is BaseButton or node is Window) or not is_ancestor_of(node) or node.has_meta("global_interface_audio"):
		return
	node.set_meta("global_interface_audio",true)
	if node is BaseButton:
		var item := node as BaseButton
		item.pressed.connect(play_button_sound.bind(item))
	else:
		var popup := node as Window
		popup.visibility_changed.connect(func(): play_window_sound(popup.visible))

func play_button_sound(item: BaseButton) -> void:
	if item == tap_btn or item.disabled or not sound_on or effects_volume <= 0 or not is_instance_valid(click_audio):
		return
	if item.get_meta("locked_ui_sound",false):
		play_interface_sound(locked_button_stream)
		return
	if item.has_node("NavVisual") or (is_instance_valid(upgrade_fixed_header) and upgrade_fixed_header.is_ancestor_of(item)) or (is_instance_valid(task_fixed_header) and task_fixed_header.is_ancestor_of(item)):
		return
	# Deferred screen actions get first choice of sound for this press.
	var before := interface_transition_serial
	await get_tree().process_frame
	if before != interface_transition_serial or not sound_on or effects_volume <= 0:
		return
	var now := Time.get_ticks_msec()
	if now-last_click_sound >= 55:
		last_click_sound = now
		click_audio.play()

func play_tap_haptic() -> void:
	var now := Time.get_ticks_msec()
	if not vibration or now - last_haptic_ms < 85:
		return
	last_haptic_ms = now
	vibrate_tap_device()

func vibrate_tap_device() -> void:
	if OS.get_name() == "Android":
		Input.vibrate_handheld(10,0.22)

func play_tap_sound() -> void:
	if not sound_on or effects_volume <= 0 or not is_instance_valid(tap_audio):
		return
	var now := Time.get_ticks_msec()
	if now-last_tap_sound_ms < 44:
		return
	last_tap_sound_ms = now
	tap_audio.play()

func play_interface_sound(stream: AudioStreamWAV) -> void:
	if sound_on and effects_volume > 0 and is_instance_valid(page_flip_audio):
		interface_transition_serial += 1
		if is_instance_valid(click_audio):
			click_audio.stop()
		page_flip_audio.stream = stream
		page_flip_audio.volume_db = interface_sound_volume_db()
		page_flip_audio.play()

func interface_sound_volume_db() -> float:
	if effects_volume == 0:
		return -80.0
	return linear_to_db(effects_volume/100.0) - (3.0 if page_flip_audio.stream == locked_button_stream else 16.0)

func play_reward_sound(amount: int = 1, replayed: bool = false) -> void:
	if amount <= 0 or replayed or not sound_on or effects_volume <= 0 or not is_instance_valid(reward_audio):
		return
	var now := Time.get_ticks_msec()
	if now-last_reward_sound_ms < 140:
		return
	last_reward_sound_ms = now
	interface_transition_serial += 1
	if is_instance_valid(click_audio):
		click_audio.stop()
	reward_audio.play()

func play_page_flip() -> void:
	play_interface_sound(page_flip_stream)

func play_window_sound(opening: bool) -> void:
	play_interface_sound(window_open_stream if opening else window_close_stream)

func register_window_sound(window: Node, play_open := true) -> void:
	if not is_instance_valid(window) or window is Window or not window.is_inside_tree() or window.has_meta("window_sound"):
		return
	window.set_meta("window_sound",true)
	window.tree_exiting.connect(func():
		if is_inside_tree() and not is_queued_for_deletion():
			play_window_sound(false),CONNECT_ONE_SHOT)
	if play_open:
		play_window_sound(true)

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
	transfer_notice_busy_account = ""
	transfer_notice_entries.clear()
	transfer_notice_unread = false
	owner_bulletins.clear()
	owner_bulletin_unread = false
	owner_bulletin_busy = ""
	owner_bulletin_claim = 0
	update_transfer_notice_dot()
	server_progress_clock = 15.0
	tapper_owner_account = ""
	tapper_owner_allowed = false
	load_server_celebration_state(account_id)
	task_read_versions.clear()
	task_reload_busy = false
	personal_server_coin_hunter_status_fresh = false
	personal_server_tower_guard_status_fresh = false
	server_super_ready = false
	server_super_balance = 0
	server_super_snapshot_revision += 1
	legacy_super_retired = false
	server_manager_income_active = false
	personal_wallet_account_id = account_id
	clear_personal_coin_cosmetics(account_id)
	clear_personal_ordinary_manager_state(account_id)
	personal_wallet_balance = 0
	verified_wallet_display_balance = -1
	verified_wallet_display_income = -1
	personal_attained_rank_index = -1
	personal_wallet_balance_fresh = false
	personal_energy_fresh = false
	personal_energy_refill_price = -1
	personal_server_boost_fresh = false
	personal_server_boost_busy = false
	boost_preview_super_balance = -1
	personal_server_tap_achievements_fresh = false
	personal_server_confirmed_taps = 0
	personal_server_player_level = 0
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
	personal_super_gift_task.clear()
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
	personal_upgrade_levels = {"energy": 1, "regen": 1, "power": 1}
	personal_upgrade_levels_fresh = false
	personal_upgrade_busy = false
	pending_upgrade_kind = ""
	personal_income_upgrade_level = 0
	personal_income_upgrade_rate = 0
	personal_income_upgrade_claimable = 0
	personal_income_upgrade_price = 3600
	income_price_multiplier = 0
	personal_income_upgrade_fresh = false
	server_development = {}
	development_pending.clear()
	personal_income_upgrade_busy = false
	personal_income_purchase_pending = false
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
	if data.has("boost_seconds_remaining"):
		var boost_seconds := maxi(0, int(data.boost_seconds_remaining))
		personal_server_boost_fresh = int(data.get("boost_super_cost", -1)) == BOOST_SUPER_COST
		boost_until = int(Time.get_unix_time_from_system()) + boost_seconds
		var boost_nonce_key := str(online_client.user_id) + ":tap_boost_super"
		if bool(data.get("boost_active", false)) and personal_upgrade_nonces.has(boost_nonce_key):
			clear_personal_upgrade_nonce(str(online_client.user_id), "tap_boost_super", str(personal_upgrade_nonces[boost_nonce_key]))
	return true

func reject_local_personal_transaction(action: String) -> bool:
	if not personal_wallet_blocks_local_economy():
		return false
	notify(action + " недоступно для серверного кошелька. Старый локальный остаток сохранён отдельно.")
	return true

func personal_wallet_display_text() -> String:
	if personal_wallet_status == "local":
		return format_number(coins)
	if personal_wallet_account_id == str(online_client.user_id):
		if personal_wallet_status == "server" and personal_wallet_balance_fresh:
			return format_number(personal_wallet_balance)
		if verified_wallet_display_balance >= 0:
			return format_number(verified_wallet_display_balance)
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
	return owned_cosmetics.has(id) or (supercoin_shop_account == str(online_client.user_id) and id in supercoin_shop_owned)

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
	personal_coin_cosmetic_revision += 1
	personal_coin_cosmetic_loading = false
	personal_coin_cosmetic_busy = false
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

func refresh_personal_ordinary_manager_status(account_id: String, background: bool = false) -> void:
	if account_id.is_empty() or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id \
		or personal_wallet_status != "server" or not server_manager_income_active:
		return
	var request_generation := personal_wallet_request_generation
	var response: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_ordinary_managers_status_v1",{},true,background)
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
	set_verified_personal_balance(int(balance))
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
	set_verified_personal_balance(int(balance))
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
		play_reward_sound(amount,bool(data.get("replayed",false)))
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
	set_verified_personal_balance(int(balance_value))
	personal_wallet_balance_fresh = true
	personal_coin_cosmetics_fresh = true
	update_personal_wallet_hud()
	refresh()
	return true

func refresh_personal_coin_cosmetics_status(account_id: String, background: bool = false) -> void:
	if personal_coin_cosmetic_loading or personal_coin_cosmetic_busy or account_id.is_empty() or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	personal_coin_cosmetic_loading = true
	var revision := personal_coin_cosmetic_revision
	update_shop_purchase_controls()
	var response: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_coin_cosmetics_status_v1",{},true,background)
	if revision != personal_coin_cosmetic_revision:
		return
	personal_coin_cosmetic_loading = false
	if account_id == str(online_client.user_id) and account_id == personal_wallet_account_id and personal_wallet_status == "server":
		if response.get("ok",false) and response.get("data") is Dictionary:
			apply_personal_coin_cosmetics_data(response.data,account_id)
	update_shop_purchase_controls()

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
	personal_coin_cosmetic_loading = false
	personal_coin_cosmetic_revision += 1
	var revision := personal_coin_cosmetic_revision
	update_shop_purchase_controls()
	var response: Dictionary = await online_client.call_rpc("game_personal_coin_cosmetic_action_v1",{
		"p_action":action,"p_item":id,"p_request":nonce
	})
	if revision != personal_coin_cosmetic_revision:
		return {"ok":false,"error":"account changed"}
	personal_coin_cosmetic_busy = false
	update_shop_purchase_controls()
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return {"ok":false,"error":"account changed"}
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		notify("Сервер не подтвердил действие с оформлением. Проверьте связь и повторите тот же запрос.")
		return {"ok":false,"error":str(response.get("error","server request failed"))}
	var result: Dictionary = response.data
	if str(result.get("action","")) != action or str(result.get("item","")) != id or not result.has("charged") or not apply_personal_coin_cosmetics_data(result,account_id):
		notify("Ответ сервера не совпал с запросом. Данные оформления не обновлены.")
		return {"ok":false,"error":"invalid server cosmetic response"}
	clear_personal_coin_cosmetic_request(account_id,action,id)
	update_shop_purchase_controls()
	return {"ok":true,"data":result}

func server_shop_supercoins() -> bool:
	return personal_wallet_status == "server" or personal_wallet_blocks_local_economy() or server_super_ready or legacy_super_retired

func shop_wallet_amount(uses_coins: bool) -> int:
	if uses_coins:
		return personal_wallet_current_balance()
	if server_shop_supercoins():
		return server_super_balance if server_super_ready else 0
	return super_coins

func update_shop_purchase_controls() -> void:
	for price in shop_price_buttons:
		if is_instance_valid(price) and not price.is_queued_for_deletion():
			update_shop_price_state(price)
	update_shop_preview_status()

func read_supercoin_shop(id: String = "") -> bool:
	var account_id := str(online_client.user_id)
	if personal_wallet_status != "server" or account_id.is_empty() or account_id != personal_wallet_account_id:
		return false
	var revision := server_super_snapshot_revision
	var payload := {} if id.is_empty() else {"p_item":id,"p_shown_price":int(Cosmetics.ITEMS[id].price)}
	var response := await OnlineClient.request_rpc(online_client,"game_supercoin_shop_v1",payload,true,id.is_empty())
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return false
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		if not id.is_empty():
			notify("Покупка не подтверждена. Повтори попытку: повторного списания не будет.")
		return false
	var data: Dictionary = response.data
	if not data.get("owned") is Array:
		if not id.is_empty():
			notify("Сервер покупок пока недоступен.")
		return false
	if not id.is_empty() or supercoin_shop_account != account_id:
		supercoin_shop_account = account_id
		supercoin_shop_owned = data.owned
	else:
		for item in data.owned:
			if item not in supercoin_shop_owned:
				supercoin_shop_owned.append(item)
	if revision == server_super_snapshot_revision:
		read_confirmed_super_balance(data.get("super_balance",""),account_id)
	elif not id.is_empty():
		refresh_server_super_coins(account_id,true)
	restore_verified_shop_equipment()
	update_shop_purchase_controls()
	if id.is_empty():
		return bool(data.get("ok",false))
	if data.get("ok",false) and data.get("item") == id and id in supercoin_shop_owned:
		return true
	match str(data.get("error","")):
		"insufficient_funds": notify("Недостаточно супермонет")
		"price_changed": notify("Цена изменилась. Покупка не списана.")
		_: notify("Предмет пока недоступен.")
	return false

func apply_personal_wallet_status(response: Dictionary, account_id: String, background: bool = false) -> void:
	if account_id.is_empty() or str(online_client.user_id) != account_id or personal_wallet_account_id != account_id:
		return
	var payload: Variant = response.get("data")
	var valid := false
	if response.get("ok",false) and payload is Dictionary and payload.get("enabled") is bool:
		if payload.enabled:
			var balance: Variant = payload.get("balance")
			if balance is int or balance is float:
				valid = is_finite(float(balance)) and balance >= 0 and balance < 9223372036854775808.0 and balance == floor(balance)
			elif balance is String:
				valid = balance.is_valid_int() and balance.to_int() >= 0
		else:
			valid = not server_manager_income_active and verified_wallet_display_balance < 0 \
				and (payload.get("error") == "bigint_wallet_not_migrated" or payload.get("source") == "legacy_save")
	if valid:
		var data: Dictionary = payload
		var enabled: bool = data.enabled
		remember_server_manager_income_activation(enabled)
		personal_wallet_status = "server" if enabled else "local"
		personal_wallet_balance_fresh = enabled and data.has("balance")
		if personal_wallet_balance_fresh:
			set_verified_personal_balance(int(data.balance))
		if enabled:
			pending_local_offline_reward = 0
			if tap_chest_account != account_id or tap_chest_data.is_empty():
				fetch_tap_chest.call_deferred(false,background)
			await refresh_personal_energy_upgrade_status(account_id,background)
			await refresh_server_super_coins(account_id,background)
			await refresh_personal_coin_cosmetics_status(account_id,background)
			if not pending_shop_equipment.is_empty():
				read_supercoin_shop.call_deferred()
			await refresh_personal_ordinary_manager_status(account_id,background)
			await refresh_personal_income_upgrade_status(account_id,background)
			await refresh_personal_tap_achievements_status(account_id,background)
			await refresh_personal_daily_tasks_status(account_id,background)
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
var server_super_snapshot_revision := 0

func display_super_balance() -> String:
	if boost_preview_super_balance >= 0:
		return format_number(boost_preview_super_balance)
	if personal_wallet_status == "server" or server_manager_income_active or server_super_ready or legacy_super_retired:
		return format_number(server_super_balance) if server_super_ready else "—"
	return format_number(super_coins)

func refresh_server_super_coins(account_id: String, background: bool = false) -> void:
	if VisualPreview.active() or not server_manager_income_active or account_id != str(online_client.user_id):
		return
	var revision := server_super_snapshot_revision
	var response: Dictionary = await OnlineClient.request_rpc(online_client,"game_city_super_exchange_status_v1",{},true,background)
	if revision == server_super_snapshot_revision and response.get("ok",false) and response.get("data") is Dictionary:
		apply_server_super_coins(response.data,account_id)

func read_confirmed_super_balance(value: Variant, account_id: String) -> bool:
	if account_id.is_empty() or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return false
	var amount := str(value)
	if not amount.is_valid_int() or amount.to_int() < 0:
		return false
	server_super_balance = amount.to_int()
	server_super_ready = true
	server_super_snapshot_revision += 1
	update_boost_buy_button()
	update_supercoin_displays()
	return true

func update_supercoin_displays() -> void:
	refresh_shop_values()
	set_profile_balance(profile_super_value,display_super_balance())
	if is_instance_valid(tap_reference):
		tap_reference.update_supercoin_card()
	if is_instance_valid(shared_hud):
		shared_hud.call("update_supercoin_card")

func apply_server_super_coins(data: Dictionary, account_id: String) -> void:
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or not data.get("enabled",false):
		return
	if data.has("super_balance"):
		read_confirmed_super_balance(data.super_balance,account_id)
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


func refresh_personal_wallet_status(expected_account: String = "", background: bool = false) -> void:
	var account_id := str(online_client.user_id)
	# Queued refreshes for a previous sign-in must never replace the current wallet state.
	if not expected_account.is_empty() and expected_account != account_id:
		return
	if account_id.is_empty() or not OnlineClient.valid_account_id(account_id):
		personal_wallet_status = "local"
		personal_wallet_account_id = ""
		personal_attained_rank_index = -1
		personal_server_reward_rank_index = -1
		clear_personal_coin_cosmetics("")
		clear_personal_ordinary_manager_state("")
		personal_wallet_balance_fresh = false
		personal_upgrade_levels_fresh = false
		update_personal_wallet_hud()
		return
	if personal_wallet_account_id != account_id:
		verified_wallet_display_balance = -1
		verified_wallet_display_income = -1
		personal_attained_rank_index = -1
		personal_server_reward_rank_index = -1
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
	var response: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_manager_income_status_v1",{},true,background)
	if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id):
		return
	if response.get("ok",false) and response.get("data") is Dictionary and response.data.get("error") == "bigint_wallet_not_migrated" and not server_manager_income_active:
		if await ensure_server_wallet(account_id,background):
			if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id):
				return
			response = await OnlineClient.request_rpc(online_client,"game_personal_manager_income_status_v1",{},true,background)
		if request_generation != personal_wallet_request_generation or account_id != str(online_client.user_id):
			return
	personal_wallet_status_busy = false
	await apply_personal_wallet_status(response, account_id, background)

func next_task_read(kind: String) -> int:
	task_read_serial += 1
	task_read_versions[kind] = task_read_serial
	return task_read_serial

func task_read_is_current(kind: String, request: int, account_id: String) -> bool:
	return task_read_versions.get(kind,0) == request and not account_id.is_empty() and account_id == str(online_client.user_id) and account_id == personal_wallet_account_id and personal_wallet_status == "server"

func redraw_task_board() -> void:
	# A background refresh must not replace the board under a running mini-game.
	if is_instance_valid(coin_hunter_overlay) or is_instance_valid(tower_guard_overlay):
		return
	if current != 2:
		return
	var position := scroll_view.scroll_vertical if is_instance_valid(scroll_view) else 0
	show_screen(2)
	if is_instance_valid(scroll_view):
		scroll_view.set_deferred("scroll_vertical",position)

func task_connection_notice() -> void:
	if task_reload_busy or personal_wallet_status_busy:
		body.add_child(label("Обновляем задания…",16,Color("#cbd2dc")))
		return
	body.add_child(label("Нет ответа сервера. Попробуй ещё раз.",16,Color("#e8c86c")))
	body.add_child(upgrade_section_button("Повторить",reload_task_board,false,17))

func refresh_personal_tap_achievements_status(account_id: String, background: bool = false) -> void:
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	var request := next_task_read("achievements")
	var request_generation := personal_wallet_request_generation
	var response: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_tap_achievements_status_v1",{},true,background)
	if not task_read_is_current("achievements",request,account_id):
		return
	if not response.get("ok", false) or not response.get("data") is Dictionary:
		return
	var data: Dictionary = response.data
	if not bool(data.get("enabled", false)) or not data.has("balance") or not data.has("confirmed_taps") or not data.get("claimed_goals") is Array or not data.has("attained_rank_index") or not data.has("current_rank_index") or not data.has("reward_multiplier"):
		return
	personal_server_reward_rank_index = clampi(int(data.attained_rank_index),0,10)
	remember_verified_personal_rank(personal_server_reward_rank_index)
	personal_server_current_rank_index = clampi(int(data.current_rank_index),0,10)
	personal_server_reward_multiplier = clampi(int(data.reward_multiplier),1,11)
	personal_server_reward_source = str(data.get("reward_source","highest_server_attained_rank"))
	var goals: Array[int] = []
	for goal_value in data.claimed_goals:
		var goal := int(goal_value)
		if goal in [100, 1000, 10000, 50000, 100000] and goal not in goals:
			goals.append(goal)
	if request_generation == personal_wallet_request_generation:
		set_verified_personal_balance(int(data.balance))
		personal_wallet_balance_fresh = true
	personal_server_confirmed_taps = maxi(personal_server_confirmed_taps, int(data.confirmed_taps))
	if data.has("player_level"):
		personal_server_player_level = clampi(int(data.player_level),1,MAX_PLAYER_LEVEL)
		update_profile_level_labels()
	personal_server_tap_achievements_claimed = goals
	personal_server_tap_achievements_fresh = true
	refresh()

func refresh_personal_daily_tasks_status(account_id: String, background: bool = false) -> void:
	await load_daily_task_snapshot(account_id,background)
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	if current == 2 and not task_reload_busy and account_id == str(online_client.user_id) and account_id == personal_wallet_account_id:
		redraw_task_board()

func finish_task_board_mini_read(read: Callable, group: TaskBoardMiniReads) -> void:
	await read.call()
	group.finish()

func load_daily_task_snapshot(account_id: String, background: bool = false) -> void:
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	if not personal_server_daily_period.is_empty() and personal_server_daily_period < Time.get_date_string_from_system(true):
		personal_server_daily_task_fresh = false
		personal_server_periodic_tasks_fresh = false
		personal_server_coin_hunter_status_fresh = false
		personal_server_tower_guard_status_fresh = false
	var request_generation := personal_wallet_request_generation
	var mini := TaskBoardMiniReads.new()
	finish_task_board_mini_read(refresh_personal_coin_hunter_task_status.bind(account_id,request_generation,background),mini)
	finish_task_board_mini_read(refresh_personal_tower_guard_task_status.bind(account_id,request_generation,background),mini)
	await load_periodic_tasks_status(account_id,request_generation,background)
	if mini.pending > 0:
		if current == 2 and quest_filter != 2 and account_id == str(online_client.user_id) and account_id == personal_wallet_account_id and personal_server_periodic_tasks_fresh:
			redraw_task_board()
		await mini.done

func load_periodic_tasks_status(account_id: String, request_generation: int, background: bool = false) -> void:
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	var request := next_task_read("periodic")
	var response: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_periodic_tap_tasks_status_v1",{},true,background)
	if not task_read_is_current("periodic",request,account_id):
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
	remember_verified_personal_rank(personal_server_reward_rank_index)
	personal_server_current_rank_index = clampi(int(data.current_rank_index),0,10)
	personal_server_reward_multiplier = clampi(int(data.reward_multiplier),1,11)
	personal_server_reward_source = str(data.reward_source)
	personal_server_reward_amounts.merge({"daily_login":int(data.daily_login_reward),"daily_confirmed_taps_1000":int(data.daily_taps_reward),"daily_boost":int(data.daily_boost_reward),"weekly_confirmed_taps_15000":int(data.weekly_taps_reward)},true)
	if request_generation == personal_wallet_request_generation:
		set_verified_personal_balance(int(data.balance))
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
	personal_super_gift_task.clear()
	if data.has("gift_supercoins_progress") and data.has("gift_supercoins_claimed") and data.has("gift_supercoins_reward"):
		personal_super_gift_task = {"progress":clampi(int(data.gift_supercoins_progress),0,1000),
			"claimed":bool(data.gift_supercoins_claimed),"reward":int(data.gift_supercoins_reward)}
		personal_server_reward_amounts["gift_supercoins_1000"] = int(data.gift_supercoins_reward)
	personal_server_daily_boost_claimed = bool(data.daily_boost_claimed)
	personal_server_weekly_taps_claimed = bool(data.weekly_taps_claimed)
	personal_server_periodic_tasks_fresh = true
	update_personal_wallet_hud()
	if current == 2 and quest_filter == 2:
		redraw_task_board.call_deferred()

func refresh_personal_tower_guard_task_status(account_id: String, request_generation: int = -1, background: bool = false) -> void:
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	var generation := personal_wallet_request_generation if request_generation < 0 else request_generation
	var request := next_task_read("tower")
	var response: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_tower_guard_task_status_v2",{},true,background)
	if not task_read_is_current("tower",request,account_id):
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
	personal_server_reward_amounts["tower_guard_daily_wave"] = personal_server_tower_guard_reward
	personal_server_tower_guard_status_fresh = true
	if request_generation < 0 and generation == personal_wallet_request_generation:
		personal_server_reward_rank_index = clampi(int(data.attained_rank_index),0,10)
		remember_verified_personal_rank(personal_server_reward_rank_index)
		personal_server_reward_multiplier = clampi(int(data.reward_multiplier),1,11)
		personal_server_reward_source = str(data.get("reward_source","highest_server_attained_rank"))
		set_verified_personal_balance(int(data.balance))
		personal_wallet_balance_fresh = true
		update_personal_wallet_hud()

func refresh_personal_coin_hunter_task_status(account_id: String, request_generation: int = -1, background: bool = false) -> void:
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	var generation := personal_wallet_request_generation if request_generation < 0 else request_generation
	var request := next_task_read("hunter")
	var response: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_coin_hunter_tasks_status_v2",{},true,background)
	if not task_read_is_current("hunter",request,account_id):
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
	personal_server_reward_amounts["coin_hunter_daily_run"] = personal_server_coin_hunter_reward
	personal_server_coin_hunter_status_fresh = true
	if request_generation < 0 and generation == personal_wallet_request_generation:
		if data.has("attained_rank_index"):
			personal_server_reward_rank_index = clampi(int(data.attained_rank_index),0,10)
			remember_verified_personal_rank(personal_server_reward_rank_index)
			personal_server_reward_multiplier = clampi(int(data.get("reward_multiplier",personal_server_reward_rank_index+1)),1,11)
		set_verified_personal_balance(int(data.balance))
		personal_wallet_balance_fresh = true
		update_personal_wallet_hud()

func apply_personal_energy_upgrade_levels(levels: Dictionary) -> bool:
	if not levels.has("energy") or not levels.has("regen"):
		return false
	var energy_level := int(levels.energy)
	var regen_level := int(levels.regen)
	var power_level := int(levels.get("power",1))
	if power_level < 1 or power_level > UPGRADE_LIMITS.power:
		return false
	if energy_level < 1 or energy_level > UPGRADE_LIMITS.energy or regen_level < 1 or regen_level > UPGRADE_LIMITS.regen:
		return false
	personal_upgrade_levels = {"energy": energy_level, "regen": regen_level, "power": power_level}
	personal_upgrade_levels_fresh = true
	# These are a runtime cache of server-owned levels, never an input to purchase authorization.
	reserve_level = energy_level
	regen = regen_level + 2
	energy = minf(energy, capacity)
	return true

var energy_price_multiplier := 0
var income_price_multiplier := 0

func refresh_personal_energy_upgrade_status(account_id: String, background: bool = false) -> void:
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	personal_energy_status_request += 1
	var status_request := personal_energy_status_request
	var snapshot_revision := personal_energy_snapshot_revision
	var response: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_energy_upgrade_status_v1",{},true,background)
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
	energy_price_multiplier = clampi(int(data.get("price_multiplier",0)),0,11)
	if apply_personal_energy_upgrade_levels(data.levels):
		var energy_response: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_energy_status_v1",{},true,background)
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
		set_verified_personal_balance(int(energy_data.balance))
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

func refresh_personal_income_upgrade_status(account_id: String, background: bool = false) -> void:
	if personal_income_upgrade_busy or personal_income_upgrade_status_busy:
		return
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id or personal_wallet_status != "server":
		return
	personal_income_upgrade_status_busy = true
	personal_income_upgrade_generation += 1
	var request_generation := personal_income_upgrade_generation
	var wallet_generation := personal_wallet_request_generation
	var response: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_income_upgrade_status_v1",{},true,background)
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
	income_price_multiplier = clampi(int(data.get("price_multiplier",0)),0,11)
	accept_development_catalog(data,account_id)
	personal_income_upgrade_level = level
	personal_income_upgrade_rate = rate
	personal_income_upgrade_claimable = claimable
	personal_income_upgrade_price = price
	personal_income_upgrade_fresh = true
	if wallet_generation == personal_wallet_request_generation:
		set_verified_personal_balance(balance)
		personal_wallet_balance_fresh = true
	if claimable > 0 and (level > 0 or server_development_rate() > 0):
		personal_income_upgrade_clock = maxf(personal_income_upgrade_clock,INCOME_SETTLEMENT_INTERVAL)
	update_personal_wallet_hud()
	if current == 7 or current == 3:
		refresh()

func perform_personal_income_upgrade_action(action: String, quoted_price: int = 0) -> void:
	var account_id := str(online_client.user_id)
	var is_development := action.begins_with("dev:")
	if (action not in ["purchase","settle"] and not is_development) or not server_manager_income_active:
		return
	if personal_income_upgrade_busy or personal_income_upgrade_status_busy or not personal_income_upgrade_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh or not personal_upgrade_account_current():
		return
	if action == "purchase" and (personal_income_upgrade_level >= UPGRADE_LIMITS.income or personal_wallet_balance < upgrade_cost("income")):
		return
	personal_income_upgrade_busy = true
	personal_income_upgrade_generation += 1
	var request_generation := personal_income_upgrade_generation
	var wallet_generation := personal_wallet_request_generation
	var nonce_kind := "income_upgrade_purchase" if action == "purchase" else "income_upgrade_settle"
	if is_development:
		nonce_kind = action
	var nonce := ensure_personal_upgrade_nonce(account_id,nonce_kind)
	if nonce.is_empty():
		personal_income_upgrade_busy = false
		return
	var rpc := "game_personal_income_upgrade_action_v1"
	var payload := {"p_action":action,"p_request":nonce}
	if income_price_multiplier > 0 and action != "settle":
		rpc = "game_personal_income_upgrade_action_v2"
		payload.p_quoted_price = quoted_price
	var response: Dictionary = await online_client.call_rpc(rpc,payload)
	if request_generation != personal_income_upgrade_generation or account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	personal_income_upgrade_busy = false
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		personal_income_upgrade_fresh = false
		if income_price_multiplier > 0 and action != "settle":
			refresh()
			notify("Покупка не подтверждена. Проверяем актуальную цену.")
			refresh_personal_income_upgrade_status.call_deferred(account_id)
			return
		if action == "purchase":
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
	var wrong_receipt := is_development and (str(data.get("action","")) != action or str(data.get("request","")) != nonce)
	if wrong_receipt or not bool(data.get("enabled",false)) or str(data.get("source","")) != "server_personal_income_upgrade_v1" or level < 0 or level > UPGRADE_LIMITS.income or rate != Economy.stepped_reward(level,5)*3600 or balance < 0 or claimable < 0 or price != expected_price:
		personal_income_upgrade_fresh = false
		if action == "purchase":
			personal_wallet_balance_fresh = false
			personal_wallet_status = "offline_active"
		update_personal_wallet_hud()
		refresh()
		return
	income_price_multiplier = clampi(int(data.get("price_multiplier",0)),0,11)
	accept_development_catalog(data,account_id)
	personal_income_upgrade_level = level
	personal_income_upgrade_rate = rate
	personal_income_upgrade_claimable = claimable
	personal_income_upgrade_price = price
	personal_income_upgrade_fresh = true
	if wallet_generation == personal_wallet_request_generation:
		set_verified_personal_balance(balance)
		personal_wallet_balance_fresh = true
		personal_wallet_status = "server"
		personal_wallet_request_generation += 1
		personal_wallet_status_busy = false
	else:
		call_deferred("refresh_personal_wallet_status",account_id)
	if action == "purchase":
		personal_income_upgrade_clock = 0.0
	clear_personal_upgrade_nonce(account_id,nonce_kind,nonce)
	update_personal_wallet_hud()
	refresh()

func update_personal_income_upgrade_tick(delta: float) -> void:
	if not server_manager_income_active or personal_wallet_status != "server":
		return
	if personal_income_upgrade_fresh and personal_income_upgrade_level <= 0 and server_development_rate() <= 0:
		return
	personal_income_upgrade_clock += delta
	if not development_pending.is_empty() or personal_income_purchase_pending or personal_income_upgrade_busy or personal_income_upgrade_status_busy or personal_income_upgrade_clock < INCOME_SETTLEMENT_INTERVAL:
		return
	personal_income_upgrade_clock = fmod(personal_income_upgrade_clock,INCOME_SETTLEMENT_INTERVAL)
	if personal_income_upgrade_fresh:
		call_deferred("perform_personal_income_upgrade_action","settle")
	else:
		call_deferred("refresh_personal_income_upgrade_status",str(online_client.user_id),true)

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
	confirmed_tap_rate_hold_until_ms = 0
	confirmed_tap_nonce = ""
	confirmed_tap_batch_ids.clear()
	confirmed_tap_batch_city = ""
	if account_id.is_empty() or VisualPreview.active():
		return
	var config := ConfigFile.new()
	if config.load("user://confirmed_tap_nonce.cfg") == OK:
		confirmed_tap_nonce = str(config.get_value("accounts", account_id, ""))
		var pending: Variant = config.get_value("batches",account_id,{})
		if pending is Dictionary and pending.get("ids") is Array and pending.ids.size() <= CONFIRMED_TAP_BATCH_LIMIT:
			confirmed_tap_batch_city = str(pending.get("city",""))
			for id in pending.ids:
				if id is String:
					confirmed_tap_batch_ids.append(id)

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

const CONFIRMED_TAP_BATCH_LIMIT := 50
const CONFIRMED_TAP_QUEUE_LIMIT := 2 * CONFIRMED_TAP_BATCH_LIMIT
var confirmed_tap_batch_available := true
var confirmed_tap_batch_ids: Array[String] = []
var confirmed_tap_batch_city := ""
const CONFIRMED_TAP_MIN_SEND_GAP_MS := 225
const CONFIRMED_TAP_BATCH_SEND_GAP_MS := 105
const TAP_PREVIEW_COINS := 20
var tap_preview_base := 0
var tap_preview_account := ""
var tap_single_preview_pending := false
var confirmed_tap_queue: Array[int] = []
var confirmed_tap_draining := false
var confirmed_tap_next_send_ms := 0
var confirmed_tap_rate_hold_until_ms := 0

func tap_preview_count() -> int:
	if current != 3 or personal_wallet_status != "server" or not personal_wallet_balance_fresh or tap_preview_account != personal_wallet_account_id or tap_preview_account != str(online_client.user_id):
		return 0
	return confirmed_tap_queue.size() + int(tap_single_preview_pending)

func tapper_balance_display_text() -> String:
	var pending_coins := tap_reward() * tap_preview_count()
	if pending_coins <= 0:
		return personal_wallet_display_text()
	return format_number(mini(tap_preview_base, 9223372036854775807 - pending_coins) + pending_coins)

func update_tapper_balance_preview() -> void:
	if current == 3 and is_instance_valid(tap_reference):
		tap_reference.update_balance_values()

func queue_confirmed_tap(viewport_position: Vector2) -> void:
	if not personal_energy_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		notify("Сначала восстановите связь с серверным кошельком.")
		return
	if Time.get_ticks_msec() < confirmed_tap_rate_hold_until_ms:
		return
	if confirmed_tap_queue.size() >= CONFIRMED_TAP_QUEUE_LIMIT:
		if current_notice().is_empty():
			notify("Слишком много нажатий подряд. Попробуй чуть медленнее.")
		return
	if tap_preview_count() == 0:
		tap_preview_account = str(online_client.user_id)
		tap_preview_base = personal_wallet_balance
	var reward: Label
	if is_instance_valid(tap_reference):
		tap_reference.combo_meter.register_press()
		if effects_enabled:
			# Predict the floating number only; the wallet still settles from the server.
			var series: int = tap_reference.combo_meter.series if confirmed_tap_batch_available else 0
			reward = tap_reference.show_tap_feedback(viewport_position, tap_reward(series), false, true)
	if effects_enabled and is_instance_valid(tap_sparks):
		tap_sparks.burst(false)
	confirmed_tap_queue.append(reward.get_instance_id() if is_instance_valid(reward) else 0)
	play_tap_sound()
	play_tap_haptic()
	update_tapper_balance_preview()
	if confirmed_tap_draining:
		return
	confirmed_tap_draining = true
	var account := str(online_client.user_id)
	var city_before: String = city
	while not confirmed_tap_queue.is_empty():
		var delay := confirmed_tap_next_send_ms - Time.get_ticks_msec()
		if delay > 0:
			await get_tree().create_timer(float(delay)/1000.0).timeout
		# Taps made on this tab still count if the player switches tabs.
		if account != str(online_client.user_id) or city != city_before or not game_unlocked or paused_at > 0 or transfer_busy:
			break
		if not personal_energy_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
			break
		if confirmed_tap_batch_available and confirmed_tap_nonce.is_empty():
			confirmed_tap_next_send_ms = Time.get_ticks_msec() + CONFIRMED_TAP_BATCH_SEND_GAP_MS
			var batch_status := await submit_confirmed_tap_batch(account,city_server_id(city_before))
			if batch_status < 0:
				break
			if batch_status > 0:
				continue
		var feedback_id: int = confirmed_tap_queue.pop_front()
		tap_single_preview_pending = true
		confirmed_tap_next_send_ms = Time.get_ticks_msec() + CONFIRMED_TAP_MIN_SEND_GAP_MS
		var accepted := await submit_confirmed_tap()
		tap_single_preview_pending = false
		if account == personal_wallet_account_id:
			tap_preview_base = personal_wallet_balance
		update_tapper_balance_preview()
		settle_tap_preview(feedback_id,accepted)
		# An uncertain response keeps its original nonce; wait for another deliberate tap.
		if not confirmed_tap_nonce.is_empty() or Time.get_ticks_msec() < confirmed_tap_rate_hold_until_ms:
			break
	for feedback_id in confirmed_tap_queue:
		if is_instance_id_valid(feedback_id):
			instance_from_id(feedback_id).queue_free()
	confirmed_tap_queue.clear()
	confirmed_tap_draining = false
	update_tapper_balance_preview()


func save_confirmed_tap_batch() -> bool:
	if VisualPreview.active():
		return true
	var config := ConfigFile.new()
	config.load("user://confirmed_tap_nonce.cfg")
	config.set_value("batches", confirmed_tap_nonce_account, {"city":confirmed_tap_batch_city,"ids":confirmed_tap_batch_ids})
	return config.save("user://confirmed_tap_nonce.cfg") == OK

func settle_tap_preview(feedback_id: int, accepted: bool, confirmed_amount: int = 0, critical := false) -> void:
	var feedback := instance_from_id(feedback_id) as Label if is_instance_id_valid(feedback_id) else null
	if is_instance_valid(feedback):
		if accepted:
			if confirmed_amount > 0:
				feedback.text = "+" + format_number(confirmed_amount)
			if critical:
				feedback.add_theme_font_size_override("font_size",52)
			feedback.self_modulate.a = 1.0
		else:
			feedback.queue_free()

# Result: -1 stops draining safely; 0 falls through to the legacy RPC; 1 handled a batch.
func submit_confirmed_tap_batch(account: String, city_id: String) -> int:
	if not confirmed_tap_batch_ids.is_empty() and confirmed_tap_batch_city != city_id:
		confirmed_tap_batch_ids.clear()
		if not save_confirmed_tap_batch():
			return -1
	var sending_new := confirmed_tap_batch_ids.is_empty()
	var take := mini(CONFIRMED_TAP_BATCH_LIMIT, confirmed_tap_queue.size()) if sending_new else 0
	if sending_new:
		if take == 0:
			return 0
		confirmed_tap_batch_city = city_id
		for i in range(take):
			confirmed_tap_batch_ids.append(new_personal_request_uuid())
		if not save_confirmed_tap_batch():
			confirmed_tap_batch_ids.clear()
			notify("Не удалось сохранить ожидающие тапы. Попробуй ещё раз.")
			return -1
	var sent := confirmed_tap_batch_ids.duplicate()
	var super_revision := server_super_snapshot_revision
	var response: Dictionary = await online_client.call_rpc("city_record_confirmed_taps_v4", {"p_city_id":city_id,"p_requests":sent})
	if account != str(online_client.user_id) or account != personal_wallet_account_id or account != confirmed_tap_nonce_account:
		return -1
	if not response.get("ok",false) and int(response.get("http_status",0)) == 404 and response.get("error_code","") == "PGRST202" and sending_new:
		# This specific error proves PostgREST never ran the RPC. Do not fall back on ambiguous replies.
		confirmed_tap_batch_available = false
		confirmed_tap_batch_ids.clear()
		return 0 if save_confirmed_tap_batch() else -1
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		if int(response.get("http_status",0)) > 0:
			notify("Сервер не подтвердил тапы. Они сохранены для повтора.")
		else:
			notify("Связь прервалась. Тапы сохранены и отправятся, когда связь вернётся.")
		return -1
	var data: Dictionary = response.data
	if not data.get("confirmed") is Array or not data.has_all(["accepted","taps","wallet_path","wallet_balance","energy","capacity","energy_rate","refill_count","refill_price"]) or data.wallet_path != "bigint":
		return -1
	var acknowledged: Array = data.confirmed
	var unique := {}
	for item in acknowledged:
		if not item is String or not sent.has(item) or unique.has(item):
			return -1
		unique[item] = true
	var accepted := int(data.accepted)
	if accepted < 0 or accepted > acknowledged.size():
		return -1
	var reason := str(data.get("reason",""))
	# Commit the new wallet and energy together only after a checked server reply.
	if not apply_personal_energy_state({"energy":data.energy,"capacity":data.capacity,"rate":data.energy_rate,"refill_count":data.refill_count,"refill_price":data.refill_price}):
		return -1
	set_verified_personal_balance(int(data.wallet_balance))
	personal_wallet_balance_fresh = true
	personal_wallet_status = "server"
	personal_wallet_request_generation += 1
	personal_wallet_status_busy = false
	if data.has("super_balance"):
		if super_revision != server_super_snapshot_revision or not read_confirmed_super_balance(data.super_balance,account):
			refresh_server_super_coins.call_deferred(account)
	elif server_super_ready and accepted == acknowledged.size():
		server_super_balance += accepted
		server_super_snapshot_revision += 1
	elif not server_super_ready or acknowledged.size() > accepted:
		refresh_server_super_coins.call_deferred(account)
	check_day()
	taps = maxi(taps,int(data.taps))
	personal_server_confirmed_taps = maxi(personal_server_confirmed_taps,taps)
	personal_ordinary_manager_confirmed_taps = maxi(personal_ordinary_manager_confirmed_taps,taps)
	if not personal_server_tap_achievements_fresh:
		call_deferred("refresh_personal_tap_achievements_status",account)
	daily_taps += accepted
	weekly_taps += accepted
	var critical_ids: Array = data.tap_critical if data.get("tap_critical") is Array else []
	critical_hits += critical_ids.size()
	if accepted > 0:
		combo = mini(50,(combo if Time.get_ticks_msec()-last_tap_ms < 700 else 0) + accepted)
		last_tap_ms = Time.get_ticks_msec()
	var unconfirmed: Array[int] = []
	for index in range(take):
		if confirmed_tap_queue.is_empty():
			break
		var preview: int = confirmed_tap_queue.pop_front()
		if reason == "rate" and not unique.has(sent[index]):
			unconfirmed.append(preview)
		else:
			var rewards: Variant = data.get("tap_rewards")
			var actual := int(rewards.get(sent[index],0)) if rewards is Dictionary else 0
			settle_tap_preview(preview,unique.has(sent[index]),actual,critical_ids.has(sent[index]))
	for index in range(unconfirmed.size()-1,-1,-1):
		confirmed_tap_queue.push_front(unconfirmed[index])
	tap_preview_base = personal_wallet_balance
	update_tapper_balance_preview()
	confirmed_tap_batch_ids.clear()
	if not save_confirmed_tap_batch():
		return -1
	refresh()
	if reason == "energy" or reason == "daily_limit":
		notify("На сервере закончилась энергия." if reason == "energy" else "Достигнут дневной лимит тапов.")
		return -1
	return 1

func is_tap_rate_guard(response: Dictionary) -> bool:
	return not response.get("ok", false) and response.get("error_code", "") == "22023" and response.get("error", "") == "Tap cooldown or daily limit reached"

func submit_confirmed_tap() -> bool:
	if confirmed_tap_busy:
		return false
	var account_id := str(online_client.user_id)
	var city_id := city_server_id(city)
	if not server_manager_income_active or personal_wallet_status != "server" or not personal_wallet_balance_fresh or not personal_energy_fresh:
		notify("Серверный личный кошелёк недоступен. Повторите подключение; локальный баланс не используется.")
		return false
	if city_id.is_empty() or account_id != personal_wallet_account_id:
		notify("Не удалось проверить аккаунт и город для серверного тапа.")
		return false
	confirmed_tap_busy = true
	var nonce := ensure_confirmed_tap_nonce(account_id)
	var payload := {"p_city_id":city_id,"p_request":nonce}
	var response: Dictionary = await online_client.call_rpc("city_record_confirmed_tap_v3", payload)
	if is_tap_rate_guard(response):
		# A definitive rate rejection rolled back the operation. Retry once with the same nonce.
		await get_tree().create_timer(0.25).timeout
		if account_id == str(online_client.user_id) and account_id == personal_wallet_account_id and confirmed_tap_nonce == nonce and city_server_id(city) == city_id and game_unlocked and paused_at <= 0 and not transfer_busy:
			confirmed_tap_next_send_ms = Time.get_ticks_msec() + CONFIRMED_TAP_MIN_SEND_GAP_MS
			response = await online_client.call_rpc("city_record_confirmed_tap_v3", payload)
	confirmed_tap_busy = false
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return false
	if is_tap_rate_guard(response):
		confirmed_tap_nonce = ""
		save_confirmed_tap_nonce("")
		confirmed_tap_rate_hold_until_ms = Time.get_ticks_msec() + 1000
		notify("Сервер ограничил темп или дневной лимит тапов.")
		return false
	if not response.get("ok", false) and response.get("error_code", "") == "23514" and response.get("error", "") == "Insufficient server energy":
		confirmed_tap_nonce = ""
		save_confirmed_tap_nonce("")
		confirmed_tap_rate_hold_until_ms = Time.get_ticks_msec() + 1000
		personal_energy_fresh = false
		await refresh_personal_wallet_status(account_id)
		notify("На сервере не хватило энергии. Запас обновлён." if personal_energy_fresh else "На сервере не хватило энергии. Текущий запас пока не подтверждён.")
		return false
	if not response.get("ok", false) or not response.get("data") is Array or response.data.is_empty() or not response.data[0] is Dictionary:
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
		personal_energy_fresh = false
		await refresh_personal_wallet_status(account_id)
		update_personal_wallet_hud()
		notify("Тап не подтверждён сервером. Повторите: запрос сохранён, старый баланс не показан.")
		return false
	var result: Dictionary = response.data[0]
	if str(result.get("wallet_path", "")) != "bigint" or not result.has("wallet_balance"):
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
		personal_energy_fresh = false
		await refresh_personal_wallet_status(account_id)
		update_personal_wallet_hud()
		notify("Сервер не подтвердил bigint-кошелёк. Личные монеты не начислены локально.")
		return false
	if not result.has("energy") or not result.has("capacity") or not result.has("energy_rate") or not result.has("refill_count") or not result.has("refill_price"):
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
		personal_energy_fresh = false
		update_personal_wallet_hud()
		call_deferred("refresh_personal_wallet_status", account_id)
		return false
	set_verified_personal_balance(int(result.wallet_balance))
	if server_super_ready and not result.get("replayed",false):
		server_super_balance += 1
		server_super_snapshot_revision += 1
	else:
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
		return false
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
	refresh()
	return not bool(result.get("replayed", false))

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
	if personal_wallet_account_id != str(online_client.user_id):
		return "—"
	if personal_wallet_status == "server" and personal_income_upgrade_fresh:
		verified_wallet_display_income = personal_income_upgrade_rate + server_development_rate() + personal_ordinary_manager_hourly_rate
	elif personal_wallet_status == "server" and personal_ordinary_manager_fresh and verified_wallet_display_income < 0:
		verified_wallet_display_income = personal_ordinary_manager_hourly_rate
	return "+"+format_number(verified_wallet_display_income) if verified_wallet_display_income >= 0 else "—"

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

func remember_verified_personal_rank(index: int) -> void:
	if not personal_wallet_account_id.is_empty() and personal_wallet_account_id == str(online_client.user_id):
		personal_attained_rank_index = maxi(personal_attained_rank_index,index)

func set_verified_personal_balance(amount: int) -> void:
	personal_wallet_balance = amount
	if not personal_wallet_account_id.is_empty() and personal_wallet_account_id == str(online_client.user_id):
		verified_wallet_display_balance = amount
	remember_verified_personal_rank(PlayerRanks.index_for(amount))

func personal_wallet_current_rank() -> int:
	var current_rank := PlayerRanks.index_for(personal_wallet_current_balance())
	if personal_wallet_status == "local":
		return maxi(current_rank, earned_rank)
	if not personal_wallet_account_id.is_empty() and personal_wallet_account_id == str(online_client.user_id):
		return maxi(current_rank,personal_attained_rank_index)
	return current_rank

func offline_development_reward(seconds: int) -> int:
	return floori(float(seconds) * float(development_income_per_hour()) / 3600.0)

func stage_goal() -> int:
	return stage*stage*2500

func can_buy_supercoin_boost() -> bool:
	return server_manager_income_active and personal_wallet_status == "server" and personal_wallet_balance_fresh and personal_energy_fresh and personal_server_boost_fresh and not personal_server_boost_busy and server_super_ready and server_super_balance >= BOOST_SUPER_COST and boost_until <= int(Time.get_unix_time_from_system())

func update_critical_upgrade_card() -> void:
	if not is_instance_valid(critical_buy_button):
		return
	var account := str(online_client.user_id)
	var server := personal_wallet_blocks_local_economy()
	var ready := not server or (not account.is_empty() and account == critical_quote_account)
	var busy := not account.is_empty() and account == critical_busy_account
	var level := critical_server_level if server else int(critical_level)
	var price := critical_server_price if server else upgrade_cost("critical")
	var balance: int = personal_wallet_balance if server else coins
	var maxed := ready and level >= 15
	critical_level_progress.value = level if ready else 0
	critical_price_caption.text = "Максимум" if maxed else (format_number(price) if ready and price > 0 else "—")
	critical_price_caption.accessibility_name = "%s монет" % format_number(price) if ready and price > 0 else critical_price_caption.text
	critical_price_icon.visible = ready and not maxed and price > 0
	critical_status_caption.text = ("Ур. %d / 15 · шанс %d%%" % [level,level*2]) if ready else "Серверная цена ещё не получена"
	if ready and not maxed and price > balance:
		critical_status_caption.text += " · не хватает монет"
	critical_buy_button.text = "Подождите…" if busy else ("Максимум" if maxed else ("Улучшить" if ready else "Проверить цену"))
	critical_buy_button.disabled = busy or maxed or (ready and (price <= 0 or price > balance)) or (server and not personal_upgrade_account_current())

func sync_critical_upgrade(purchase := false) -> void:
	var account := str(online_client.user_id)
	if not personal_wallet_blocks_local_economy() or not personal_upgrade_account_current() or critical_busy_account == account:
		return
	var payload := {}
	var nonce := ""
	var key := ""
	if purchase and critical_quote_account == account:
		if critical_server_level >= 15 or critical_server_price <= 0 or critical_server_price > personal_wallet_balance:
			return
		key = "critical:%d:%d" % [critical_server_level,critical_server_price]
		nonce = ensure_personal_upgrade_nonce(account,key)
		payload = {"p_request":nonce,"p_expected_level":critical_server_level,"p_quoted_price":critical_server_price}
	critical_busy_account = account
	update_critical_upgrade_card()
	var generation := personal_wallet_request_generation
	var response: Dictionary = await online_client.call_rpc("game_personal_critical_v1",payload)
	if critical_busy_account == account:
		critical_busy_account = ""
	if account != str(online_client.user_id) or account != personal_wallet_account_id:
		return
	var data: Dictionary = response.get("data") if response.get("data") is Dictionary else {}
	if not response.get("ok",false) or not data.get("enabled",false) or not data.has_all(["level","next_price","balance","purchased"]):
		if not payload.is_empty():
			notify("Покупка не подтверждена. Нажми ещё раз: повтор не спишет монеты дважды.")
		update_critical_upgrade_card()
		return
	var level := int(data.level)
	var price := int(data.next_price)
	if level < 0 or level > 15 or (price <= 0 and level < 15) or int(data.balance) < 0:
		update_critical_upgrade_card()
		return
	critical_quote_account = account
	critical_server_level = level
	critical_server_price = price
	if generation == personal_wallet_request_generation:
		set_verified_personal_balance(int(data.balance))
		personal_wallet_balance_fresh = true
		personal_wallet_status = "server"
		personal_wallet_request_generation += 1
		personal_wallet_status_busy = false
	elif not payload.is_empty():
		refresh_personal_wallet_status.call_deferred(account,true)
	if not payload.is_empty():
		clear_personal_upgrade_nonce(account,key,nonce)
		if data.purchased:
			notify("Шанс критического удара: %d%%" % (level*2))
		elif data.get("error") == "stale_quote":
			notify("Цена обновилась. Проверь её перед покупкой.")
		elif data.get("error") == "insufficient_balance":
			notify("Не хватает обычных монет.")
	refresh()

func boost_status_text(remaining: int) -> String:
	if remaining > 0:
		return "Действует ещё %d сек" % remaining
	if personal_server_boost_busy:
		return "Подтверждаем активацию…"
	if not personal_server_boost_fresh or not personal_energy_fresh or not server_super_ready:
		return "Проверяем доступность"
	if server_super_balance < BOOST_SUPER_COST:
		return "Нужно %d супермонет" % BOOST_SUPER_COST
	return "Готов к активации"

func update_boost_buy_button() -> void:
	if is_instance_valid(boost_buy_button):
		boost_buy_button.disabled = not can_buy_supercoin_boost()
		boost_buy_button.text = "Активно" if boost_until > int(Time.get_unix_time_from_system()) else "Активировать"

func activate_boost() -> void:
	var account_id := str(online_client.user_id)
	if account_id.is_empty() or account_id != personal_wallet_account_id or not can_buy_supercoin_boost():
		return
	var nonce := ensure_personal_upgrade_nonce(account_id, "tap_boost_super")
	if nonce.is_empty():
		return
	personal_server_boost_busy = true
	boost_preview_super_balance = server_super_balance - BOOST_SUPER_COST
	update_supercoin_displays()
	update_boost_buy_button()
	var revision := server_super_snapshot_revision
	var response: Dictionary = await online_client.call_rpc("game_personal_tap_boost_v2", {"p_request":nonce})
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
	personal_server_boost_busy = false
	boost_preview_super_balance = -1
	var data: Dictionary = response.get("data") if response.get("data") is Dictionary else {}
	if not response.get("ok",false) or not bool(data.get("enabled",false)) or not data.has("boost_active") or not apply_personal_energy_state(data):
		notify("Не удалось подтвердить активацию. Попробуйте ещё раз.")
		update_supercoin_displays()
		update_boost_buy_button()
		refresh_server_super_coins.call_deferred(account_id)
		return
	if data.has("super_balance"):
		var overlapping_update := revision != server_super_snapshot_revision
		read_confirmed_super_balance(data.super_balance, account_id)
		if overlapping_update:
			refresh_server_super_coins.call_deferred(account_id)
	else:
		update_supercoin_displays()
	match str(data.get("boost_error","")):
		"insufficient_supercoins":
			notify("Недостаточно супермонет.")
		"already_active":
			notify("Двойная награда уже активна.")
		_:
			clear_personal_upgrade_nonce(account_id, "tap_boost_super", nonce)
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
	if city_coming_soon():
		show_city_coming_soon()
		return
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
	play_reward_sound()
	save_game()
	show_screen(1)

func development_building_page():
	set_header_visible(true)
	clear()
	body.add_theme_constant_override("separation",13)
	var title := upgrade_heading("Строительство",40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	var subtitle := "Доход поступает в личный кошелёк" if server_manager_income_active else "Прокачивайте параметры и увеличивайте доход"
	body.add_child(label(subtitle,21,Color("#bfc1cc")))
	add_upgrade_tabs("Строительство")
	development_upgrade_cards()


var city_snapshots = preload("res://online/read_snapshots.gd").new()

func city_wallet_text(snapshot: Dictionary) -> String:
	if not snapshot.has("city_balance"):
		return "—"
	var whole := format_number(int(snapshot.city_balance))
	var hundredths := clampi(roundi(float(snapshot.get("city_fraction",0))*100.0),0,99)
	return "%s,%02d" % [whole,hundredths] if hundredths > 0 else whole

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


func city_coming_soon() -> bool:
	return OS.has_feature("city_coming_soon")

func show_city_coming_soon() -> void:
	clear()
	set_header_visible(true)
	set_navigation_visible(true)
	page_back_action = show_screen.bind(3)
	var frame := PanelContainer.new()
	frame.name = "CityComingSoon"
	frame.add_theme_stylebox_override("panel",ornate_style())
	frame.custom_minimum_size.y = 255
	body.add_child(frame)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation",13)
	frame.add_child(column)
	var icon := resource_icon(REDESIGN_ASSETS+"icons/cities.svg",Vector2(66,66))
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(icon)
	var title := display_label("Город скоро откроется",30,GOLD)
	title.name = "CityComingSoonTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)
	var details := label("Строительство пока закрыто в этой версии игры.",17)
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(details)
	var back := game_button("На главный экран","tap",show_screen.bind(3),52,18)
	back.name = "CityComingSoonBack"
	column.add_child(back)
	appearance.apply_tree(frame)

func open_construction_page(initial: String = "shift") -> void:
	if city_coming_soon() and initial != "exchange":
		show_city_coming_soon()
		return
	set_header_visible(true)
	clear()
	body.add_theme_constant_override("separation", 10)
	var page := ConstructionPage.new()
	page.game = self
	page.screen = initial
	body.add_child(page)
	if city_coming_soon() and initial == "exchange":
		page.return_to = profile_page
	page_back_action = page.return_to if page.return_to.is_valid() else page.back_to_plan
	page.render()

func tap_chest_progress() -> int:
	if tap_chest_account != str(online_client.user_id) or tap_chest_data.is_empty() or tap_chest_data.get("next_reward") == null:
		return -1
	return clampi(maxi(personal_server_confirmed_taps,int(tap_chest_data.confirmed_taps)) - int(tap_chest_data.used_taps),0,1000)

func pending_tap_chest_nonce(account: String) -> String:
	var key := account + ":tap_chest"
	if personal_upgrade_nonces.has(key):
		return str(personal_upgrade_nonces[key])
	var config := ConfigFile.new()
	if not VisualPreview.active() and config.load("user://personal_upgrade_requests.cfg") == OK:
		return str(config.get_value("requests",key,""))
	return ""

func fetch_tap_chest(claim: bool = false, background: bool = false) -> Dictionary:
	if online_client == null:
		return {}
	var account := str(online_client.user_id)
	if not server_manager_income_active or not OnlineClient.valid_account_id(account) or tap_chest_busy:
		return {}
	tap_chest_busy = true
	if claim and pending_tap_chest_nonce(account).is_empty():
		var deadline := Time.get_ticks_msec() + 3500
		while (confirmed_tap_draining or confirmed_tap_busy) and Time.get_ticks_msec() < deadline and account == str(online_client.user_id):
			await get_tree().process_frame
		if confirmed_tap_draining or confirmed_tap_busy or account != str(online_client.user_id):
			tap_chest_busy = false
			return {}
	var generation := personal_wallet_request_generation
	var nonce := ensure_personal_upgrade_nonce(account,"tap_chest") if claim else ""
	var arguments := {"p_request":nonce} if claim else {}
	var response: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_tap_chest_v2",arguments,true,background)
	tap_chest_busy = false
	if account != str(online_client.user_id) or not server_manager_income_active:
		return {}
	var status: Variant = response.get("data")
	if not response.get("ok",false) or not status is Dictionary:
		return {}
	if not bool(status.get("enabled",false)) or int(status.get("goal",0)) != 1000 or not status.has("next_reward") or not status.has("used_taps") or not status.has("confirmed_taps"):
		return {}
	tap_chest_account = account
	tap_chest_data = status
	if claim:
		clear_personal_upgrade_nonce(account,"tap_chest",nonce)
	if bool(status.get("opened",false)):
		if claim:
			play_reward_sound(int(status.get("reward_coins",0)),bool(status.get("replayed",false)))
		if generation == personal_wallet_request_generation:
			set_verified_personal_balance(int(status.wallet_balance))
			personal_wallet_balance_fresh = true
			personal_wallet_status = "server"
			personal_wallet_request_generation += 1
			personal_wallet_status_busy = false
			if confirmed_tap_queue.is_empty():
				tap_preview_base = personal_wallet_balance
			update_personal_wallet_hud()
		else:
			refresh_personal_wallet_status.call_deferred(account)
	update_tapper_balance_preview()
	return status

func close_tap_chest_window() -> void:
	if not tap_chest_busy and is_instance_valid(tap_chest_window):
		tap_chest_window.queue_free()
		tap_chest_window = null

func open_chest_page() -> void:
	if not is_instance_valid(tap_chest_window):
		var dialog := preload("res://ui/tap_chest_page.gd").new()
		tap_chest_window = dialog.display(self)
		register_window_sound(tap_chest_window)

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
	var page_title := upgrade_heading("Строительство",40 if from_upgrades else 38)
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
	var details := ["Строительная техника и материалы", "Главный символ города", "Дороги и связь", "Парки, освещение и зоны отдыха"]
	var atlas_cells := [0,5,4,2]
	for index in range(names.size()):
		var level := development_level(index)
		var image := TextureRect.new()
		var thumbnail := AtlasTexture.new()
		thumbnail.atlas = CONSTRUCTION_ART
		thumbnail.region = Rect2(Vector2(CONSTRUCTION_CELLS[atlas_cells[index]])*192,Vector2(192,192))
		thumbnail.filter_clip = true
		image.texture = thumbnail
		image.custom_minimum_size = Vector2(100,91)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var columns := upgrade_card_columns(image)
		var info: VBoxContainer = columns.info
		info.add_child(upgrade_heading(names[index],24))
		var detail := label(details[index],18,Color("#dbe7f3"))
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(detail)
		var income_text := label("",18,Color("#fff0b5"))
		income_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(income_text)
		var level_label := label("Ур. %d" % level,18,Color("#edf7ff"))
		level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(level_label)
		var progress := upgrade_card_meter(level,10)
		info.add_child(progress)
		var action: VBoxContainer = columns.action
		var price := upgrade_card_price(action,"",true)
		var purchase := workshop_style_button("Улучшить",purchase_development.bind(index,personal_wallet_account_id),"upgrade")
		purchase.name = "DevelopmentPurchase%d" % index
		development_purchase_buttons[index] = purchase
		development_rows[index] = {"amount":price.price,"income":income_text,"level_label":level_label,"bar":progress,"coin":price.coin}
		action.add_child(purchase)
	refresh_development_purchase_buttons()

func accept_development_catalog(data: Dictionary, account: String) -> void:
	server_development = {}
	if not data.get("development") is Dictionary:
		return
	var catalog: Dictionary = data.development
	for field in ["levels","prices","rates"]:
		if not catalog.get(field) is Array or catalog[field].size() != 4:
			return
	var total := 0
	for i in range(4):
		for field in ["levels","prices","rates"]:
			var value: Variant = catalog[field][i]
			if not (value is int or value is float) or float(value) != floorf(float(value)):
				return
		var level := int(catalog.levels[i])
		if level < 0 or level > 10:
			return
		var expected := Economy.price(Economy.DEVELOPMENT_COSTS[i],level) if level < 10 else 0
		if int(catalog.prices[i]) != expected or int(catalog.rates[i]) != Economy.development_rate(i,level):
			return
		total += int(catalog.rates[i])
	if catalog.get("hourly") == total:
		server_development = catalog.duplicate(true)
		server_development.owner = account

func development_ready() -> bool:
	return server_manager_income_active and personal_wallet_status == "server" and personal_income_upgrade_fresh \
		and personal_upgrade_account_current() and server_development.get("owner","") == personal_wallet_account_id

func server_development_rate() -> int:
	return int(server_development.hourly) if development_ready() else 0

func development_level(index: int) -> int:
	if personal_wallet_blocks_local_economy():
		return int(server_development.levels[index]) if development_ready() else 0
	return development_levels[index]

func development_cost(index: int) -> int:
	if personal_wallet_blocks_local_economy():
		return int(server_development.prices[index])*maxi(1,income_price_multiplier) if development_ready() else 0
	return Economy.price(Economy.DEVELOPMENT_COSTS[index], development_levels[index])

func purchase_server_development(index: int) -> void:
	if not development_ready() or development_pending.has(index) or not personal_wallet_balance_fresh:
		return
	var owner := personal_wallet_account_id
	var level := development_level(index)
	var quoted_price := development_cost(index)
	if level >= 10 or personal_wallet_balance < quoted_price:
		return
	var action := "dev:%d:%d:%s" % [index,level,owner]
	development_pending[index] = action
	refresh_development_purchase_buttons()
	while (personal_income_upgrade_busy or personal_income_upgrade_status_busy) and development_pending.get(index) == action:
		await get_tree().process_frame
	if development_pending.get(index) != action:
		return
	if development_ready() and owner == personal_wallet_account_id and level == development_level(index) and quoted_price == development_cost(index) and personal_wallet_balance >= quoted_price:
		await perform_personal_income_upgrade_action(action,quoted_price)
	if development_pending.get(index) == action:
		development_pending.erase(index)
		refresh_development_purchase_buttons()

func purchase_development(index: int, displayed_owner: Variant = null):
	if displayed_owner != null and displayed_owner != personal_wallet_account_id:
		return
	if index < 0 or index >= development_levels.size():
		return
	if personal_wallet_blocks_local_economy():
		await purchase_server_development(index)
		return
	if development_levels[index] >= 10:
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
	if city_coming_soon():
		show_city_coming_soon()
		return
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
	TapReference.add_live_reflection(status_panel,14,0.60)
	var status = label("ПРЕДПРОСМОТР • ТЕСТОВЫЕ УРОВНИ" if VisualPreview.active() else "ЗАГРУЗКА ОБЩЕГО ПРОГРЕССА…",15,GOLD)
	status.name = "MapProgressStatus"
	status_panel.add_child(status)
	if VisualPreview.active():
		status.text = "ПРЕДПРОСМОТР • УРОВЕНЬ %d / 20" % map_city_level(city)
		return
	map_request_serial += 1
	var serial = map_request_serial
	var background := false
	while is_instance_valid(map_area) and map_area.is_inside_tree() and serial == map_request_serial:
		var result = await OnlineClient.request_rpc(online_client,"city_leaderboard",{},false,background)
		background = true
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
	var initial_values = ["—", "—", "—", "…"] if entry.is_empty() else [str(entry.get("rank","—")),str(entry.get("member_count","—")),compact_stat(int(entry.get("total_contribution",0))),str(entry.get("online_count","—"))]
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
			stat_values[2].text = compact_stat(int(entry.get("total_contribution",0)))
			stat_values[3].text = str(entry.get("online_count","нет данных"))
			stats_status.text = "ГОРОД В СЕТИ  •  ОБНОВЛЕНИЕ РЕЙТИНГА"
		else:
			title.text = "Нет подтверждённых данных города"
			stats_status.text = "Статистика появится после регистрации жителей"
	else:
		stats_status.text = "НЕТ СВЯЗИ  •  ПОВТОРНАЯ ПРОВЕРКА" if entry.is_empty() else "ПОСЛЕДНИЕ СОХРАНЁННЫЕ ДАННЫЕ"

func server_tap_achievements_page() -> void:
	add_task_tabs()
	if personal_server_periodic_tasks_fresh and not personal_super_gift_task.is_empty():
		task_card("Подари другу 1 000 супермонет",int(personal_super_gift_task.progress),1000,int(personal_super_gift_task.reward),bool(personal_super_gift_task.claimed),claim_personal_periodic_tap_task.bind("gift_supercoins_1000"))
	if not personal_server_tap_achievements_fresh or personal_wallet_status != "server":
		task_connection_notice()
		return
	for goal in [100,1000,10000,50000,100000]:
		task_card("Всего тапов: %s" % format_number(goal),personal_server_confirmed_taps,goal,goal*2,goal in personal_server_tap_achievements_claimed,claim_achievement.bind(goal),0)

func add_server_task_navigation(_compact: bool = false) -> void:
	add_task_tabs()

func add_task_tabs() -> void:
	body.add_theme_constant_override("separation",9)
	task_fixed_header = VBoxContainer.new()
	task_fixed_header.name = "TaskFixedHeader"
	task_fixed_header.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	task_fixed_header.custom_minimum_size.x = maxf(0.0,size.x-40.0)
	task_fixed_header.add_theme_constant_override("separation",8)
	root.add_child(task_fixed_header)
	root.move_child(task_fixed_header,scroll_view.get_index())
	var titles := fixed_section_titles(task_fixed_header,"TaskFixedTitle")
	const TITLES := ["Ежедневные задания","Еженедельные задания","Особые задания","Мини-игры"]
	var heading := upgrade_heading(TITLES[quest_filter],36)
	heading.name = "TaskSectionTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prepare_fixed_section_label(heading)
	titles.add_child(heading)
	var subtitle := label("Решай головоломки и улучшай рекорд" if quest_filter == MINIGAMES_QUEST_TAB else "Выполняй задания и получай награды",18,Color("#bfc1cc"))
	prepare_fixed_section_label(subtitle)
	titles.add_child(subtitle)
	var tabs := HBoxContainer.new()
	tabs.name = "TaskSectionTabs"
	tabs.add_theme_constant_override("separation",4)
	task_fixed_header.add_child(tabs)
	install_section_scroll_wrapper("TaskScrollContent")
	for i in range(QUEST_TAB_NAMES.size()):
		var tab := workshop_style_button(QUEST_TAB_NAMES[i],switch_task_tab.bind(i),"amber" if i == quest_filter else "navy",14 if i == 1 else 16)
		tab.set_meta("selected",i == quest_filter)
		tab.size_flags_stretch_ratio = 1.24 if i == 1 else 1.0
		var title_width := UI_FONT.get_string_size(tab.text,HORIZONTAL_ALIGNMENT_LEFT,-1,tab.get_theme_font_size("font_size")).x
		tab.custom_minimum_size = Vector2(ceilf(title_width)+8.0,FIXED_SECTION_TAB_HEIGHT)
		add_reward_dot(tab,task_category_has_reward(i),10.0,5.0,4.0)
		tabs.add_child(tab)

func switch_task_tab(index: int) -> void:
	if current != 2 or index == quest_filter or index < 0 or index >= QUEST_TAB_NAMES.size():
		return
	var direction := 1 if index > quest_filter else -1
	open_quests(index)
	slide_upgrade_content(task_fixed_header,direction)

func server_daily_tasks_page() -> void:
	add_server_task_navigation(true)
	var list_header := HBoxContainer.new()
	body.add_child(list_header)
	list_header.add_child(DailyTaskBoard.ornament(self))
	var list_title := upgrade_heading("На сегодня",24)
	list_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_header.add_child(list_title)
	var reset_label := label("Обновление · 00:00 UTC",15,Color("#aebdcb"))
	reset_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	list_header.add_child(reset_label)
	if not personal_server_daily_task_fresh or personal_wallet_status != "server":
		task_connection_notice()
		return
	task_card("Ежедневный вход",1,1,500,personal_server_daily_login_claimed,claim_personal_daily_login,0)
	if not personal_server_periodic_tasks_fresh:
		body.add_child(label("Не удалось обновить прогресс тапов и ускорений.",16,Color("#e8c86c")))
		return
	task_card("1 000 тапов",personal_server_daily_confirmed_taps,1000,3000,personal_server_daily_taps_claimed,claim_personal_periodic_tap_task.bind("daily_confirmed_taps_1000"),0)
	task_card("Активировать ускорение",mini(personal_server_daily_boost_count,1),1,750,personal_server_daily_boost_claimed,claim_personal_periodic_tap_task.bind("daily_boost"),0)
	body.add_child(label("Чем выше достигнутое звание, тем больше награда",15,Color("#aebdcb")))

func refresh_daily_tasks_after_utc_rollover() -> void:
	if personal_daily_rollover_busy or current != 2 or not game_unlocked or personal_wallet_status != "server":
		return
	if personal_server_daily_period.is_empty() or personal_server_daily_period >= Time.get_date_string_from_system(true):
		return
	var account_id := personal_wallet_account_id
	if account_id.is_empty() or account_id != str(online_client.user_id):
		return
	personal_daily_rollover_busy = true
	await refresh_personal_daily_tasks_status(account_id,true)
	personal_daily_rollover_busy = false

const DailyTaskBoard := preload("res://ui/daily_task_board.gd")

func mini_game_daily_queue() -> void:
	if personal_wallet_status != "server":
		return
	var hunter_available := personal_server_coin_hunter_status_fresh and personal_server_coin_hunter_enabled
	var tower_available := personal_server_tower_guard_status_fresh and personal_server_tower_guard_enabled
	var completed := int(hunter_available and personal_server_coin_hunter_claimed) + int(tower_available and personal_server_tower_guard_claimed)
	body.add_child(DailyTaskBoard.queue_header(self,completed,int(hunter_available)+int(tower_available)))
	if hunter_available and not personal_server_coin_hunter_claimed:
		coin_hunter_daily_task_card()
		return
	if tower_available and not personal_server_tower_guard_claimed:
		tower_guard_daily_task_card(hunter_available and personal_server_coin_hunter_claimed)
		return
	if not hunter_available and not tower_available and personal_server_coin_hunter_status_fresh and personal_server_tower_guard_status_fresh:
		task_unavailable_card("Охотник за монетами", "Поймай монету. Сервер пока не принимает прохождения для награды.")
		task_unavailable_card("Страж башни", "Отрази волну. Сервер пока не принимает прохождения для награды.")
		return
	var title := "Задания мини-игр пока закрыты"
	var detail := "В мини-игры можно играть в обычном режиме."
	if not personal_server_coin_hunter_status_fresh or not personal_server_tower_guard_status_fresh:
		if personal_server_daily_task_fresh:
			task_connection_notice()
		return
	elif hunter_available or tower_available:
		title = "На сегодня всё выполнено"
		detail = "Новые задания появятся в 00:00 UTC."
		var complete := PanelContainer.new()
		complete.name = "MiniGameTasksDone"
		complete.add_theme_stylebox_override("panel",task_panel_style(false,true))
		body.add_child(complete)
		var message := VBoxContainer.new()
		message.add_theme_constant_override("separation",6)
		complete.add_child(message)
		message.add_child(label(title,19,Color("#64d9c4")))
		message.add_child(label(detail,15,Color("#d4e4ee")))
		return
	task_unavailable_card(title,detail)

func coin_hunter_daily_task_card() -> void:
	var progress := clampi(personal_server_coin_hunter_runs_today,0,1)
	var claim := progress == 1
	body.add_child(DailyTaskBoard.hero(self,
		"CoinHunterTask", "Охотник за монетами", "Поймай особую монету и заверши забег.",
		progress, format_number(personal_server_coin_hunter_reward), "Получить" if claim else "Играть",
		claim_personal_coin_hunter_task if claim else open_native_coin_hunter.bind(true), false, not claim))

func tower_guard_daily_task_card(prior_paid: bool) -> void:
	body.add_child(DailyTaskBoard.hero(self,
		"TowerGuardTask", "Страж башни", "Отрази одну зачётную волну осколков.",
		clampi(personal_server_tower_guard_qualified_today,0,1), format_number(personal_server_tower_guard_reward),
		"Начать волну", start_personal_tower_guard_task, prior_paid))

func server_weekly_tasks_page() -> void:
	add_server_task_navigation()
	var ready := personal_server_periodic_tasks_fresh and personal_wallet_status == "server"
	var detail := "Сделай 15 000 тапов за неделю. Сброс прогресса: понедельник, 00:00 UTC."
	if ready and not personal_server_week_start.is_empty():
		detail += "\nТекущая неделя с %s" % personal_server_week_start
	task_card("15 000 тапов",personal_server_weekly_confirmed_taps,15000,12000,personal_server_weekly_taps_claimed,claim_personal_periodic_tap_task.bind("weekly_confirmed_taps_15000"),0,detail,ready)
	if not ready:
		task_connection_notice()


func task_unavailable_card(title: String, detail: String) -> void:
	var shell := PanelContainer.new()
	shell.custom_minimum_size.y = 92
	shell.theme = preload("res://ui/visual_refresh/theme.tres")
	shell.add_theme_stylebox_override("panel",task_panel_style(false,false))
	body.add_child(shell)
	TapReference.add_live_reflection(shell,26,0.62)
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
	if current == 2 and quest_filter != filter:
		play_page_flip()
	quest_filter = filter
	var missing := not personal_server_periodic_tasks_fresh or not personal_server_daily_task_fresh
	if filter == MINIGAMES_QUEST_TAB:
		missing = not personal_server_coin_hunter_status_fresh or not personal_server_tower_guard_status_fresh
	elif filter == 2:
		missing = missing or not personal_server_tap_achievements_fresh
	if server_manager_income_active and not personal_wallet_status_busy and not task_reload_busy and (personal_wallet_status != "server" or missing):
		reload_task_board(true)
	else:
		show_screen(2)

func reload_task_board(opening := false) -> void:
	if task_reload_busy or personal_wallet_status_busy:
		return
	task_reload_busy = true
	if opening:
		show_screen(2)
	else:
		redraw_task_board()
	var account := str(online_client.user_id)
	var filter: int = quest_filter
	if personal_wallet_status != "server":
		await refresh_personal_wallet_status(account)
	elif filter == 0:
		await refresh_personal_daily_tasks_status(account)
	elif filter == 1:
		await load_periodic_tasks_status(account,personal_wallet_request_generation)
	elif filter == MINIGAMES_QUEST_TAB:
		var mini := TaskBoardMiniReads.new()
		finish_task_board_mini_read(refresh_personal_coin_hunter_task_status.bind(account,-1,true),mini)
		finish_task_board_mini_read(refresh_personal_tower_guard_task_status.bind(account,-1,true),mini)
		if mini.pending > 0:
			await mini.done
	else:
		var reads := TaskBoardMiniReads.new()
		finish_task_board_mini_read(refresh_personal_tap_achievements_status.bind(account),reads)
		await load_periodic_tasks_status(account,personal_wallet_request_generation)
		if reads.pending > 1:
			redraw_task_board()
			reads.finish()
			await reads.done
	task_reload_busy = false
	if current == 2 and account == str(online_client.user_id) and account == personal_wallet_account_id:
		redraw_task_board()
		if quest_filter != filter:
			open_quests.call_deferred(quest_filter)

func task_card(title: String, value: int, goal: int, reward: int, done: bool, action: Callable, super_reward: int = 0, detail: String = "", available: bool = true):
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
	var claimable := available and not done and value >= goal
	var icon_name := "calendar" if title == "Зайди в игру" else ("build" if title.begins_with("Строитель") or title.begins_with("Внеси вклад") else ("coin" if title.begins_with("Потратить") else ("tap" if title.contains("нажат") or title.begins_with("Мастер") else "tasks")))
	if title.begins_with("Пригласи") or title.begins_with("Поделись"):
		icon_name = "friends"
	elif title.begins_with("Используй буст"):
		icon_name = "energy"
	var task_icon := texture_view(REDESIGN_ASSETS+"icons/%s.svg" % icon_name,Vector2(100,91))
	if icon_name != "coin":
		task_icon.set_meta("theme_ink",true)
	var columns := upgrade_card_columns(task_icon,task_panel_style(claimable,done))
	columns.card.name = "TaskCard"
	var info: VBoxContainer = columns.info
	info.add_theme_constant_override("separation",4)
	var caption := upgrade_heading(title,21)
	caption.custom_minimum_size.y = 27
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.add_child(caption)
	if not detail.is_empty():
		var description := label(detail,15,Color("#bfcee0"))
		description.name = "TaskDescription"
		description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(description)
	var reward_row := HBoxContainer.new()
	reward_row.custom_minimum_size.y = 22
	reward_row.add_theme_constant_override("separation",3)
	info.add_child(reward_row)
	var reward_coin := resource_icon(REDESIGN_ASSETS+"icons/coin.svg",Vector2(21,21))
	reward_row.add_child(reward_coin)
	var reward_amount := label("+"+compact_stat(reward),17,Color("#f0c66d"))
	reward_amount.autowrap_mode = TextServer.AUTOWRAP_OFF
	reward_row.add_child(reward_amount)
	if super_reward > 0:
		var super_icon := resource_icon(REDESIGN_ASSETS+"icons/shop/gem.svg",Vector2(18,18))
		reward_row.add_child(super_icon)
		var super_amount := label("+"+format_number(super_reward),16,Color("#dbc98f"))
		super_amount.autowrap_mode = TextServer.AUTOWRAP_OFF
		reward_row.add_child(super_amount)

	var status: VBoxContainer = columns.action
	var progress_label := label("%s / %s" % [compact_stat(mini(value,goal)),compact_stat(goal)],16,Color("#d5e3ef"))
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	progress_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	info.add_child(progress_label)
	var progress := upgrade_card_meter(value,goal)
	progress.name = "TaskProgress"
	info.add_child(progress)
	if done:
		var badge := claimed_reward_badge("✓ Получено")
		badge.name = "TaskClaimedFrame"
		status.add_child(badge)
	else:
		var claim_button := workshop_style_button("Получить",action,"upgrade",17)
		claim_button.name = "TaskClaim"
		claim_button.disabled = not claimable
		claim_button.add_theme_color_override("font_hover_color",Color("#102033"))
		claim_button.add_theme_color_override("font_pressed_color",Color("#102033"))
		add_reward_dot(claim_button,claimable,12.0,7.0,5.0)
		status.add_child(claim_button)

func task_panel_style(claimable: bool, done: bool) -> StyleBoxFlat:
	var panel := upgrade_glass_card_style()
	panel.border_color = Color("#cba45e") if claimable else (Color("#4e947e") if done else panel.border_color)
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
	panel.bg_color = Color("#172a3d")
	panel.border_color = Color("#55697e")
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
	if quest_filter == MINIGAMES_QUEST_TAB:
		mini_games_page()
		return
	if server_manager_income_active and quest_filter == 0:
		server_daily_tasks_page()
		return
	if server_manager_income_active and quest_filter == 1:
		server_weekly_tasks_page()
		return
	if server_manager_income_active and quest_filter == 2:
		server_tap_achievements_page()
		return
	add_task_tabs()
	if quest_filter == 0:
		task_card("Зайди в игру",1,1,500,daily_reward_day == day,claim_daily,1)
		var tap_bonus := tap_task_reward(FEATURED_TASK_REWARD)
		task_card("Сделай 1 000 нажатий",daily_taps,FEATURED_TASK_GOAL,tap_bonus,FEATURED_TASK_ID in claimed,claim.bind(FEATURED_TASK_ID,tap_bonus,2,10),10)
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
	play_reward_sound()
	save_game()
	show_screen(2)

func claim_personal_server_tap_achievement(goal: int) -> void:
	var account_id := str(online_client.user_id)
	if personal_server_tap_achievement_busy or not personal_server_tap_achievements_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		return
	if goal not in [100, 1000, 10000, 50000, 100000] or goal in personal_server_tap_achievements_claimed or personal_server_confirmed_taps < goal:
		return
	personal_server_tap_achievement_busy = true
	next_task_read("achievements")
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
	set_verified_personal_balance(int(data.balance))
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
		play_reward_sound(int(data.get("reward_coins",0)))
		notify("Начислено достижение: +%s монет" % format_number(int(data.get("reward_coins",0))))
	show_screen(2)

func claim_personal_daily_login() -> void:
	var account_id := str(online_client.user_id)
	if personal_server_daily_claim_busy or not personal_server_daily_task_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		return
	if personal_server_daily_login_claimed or personal_server_daily_period.is_empty():
		return
	personal_server_daily_claim_busy = true
	next_task_read("periodic")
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
	set_verified_personal_balance(int(data.balance))
	personal_wallet_balance_fresh = true
	personal_server_daily_period = str(data.period_start)
	personal_server_daily_period_ends_at = str(data.period_ends_at)
	personal_server_daily_login_claimed = true
	personal_server_daily_task_fresh = true
	update_personal_wallet_hud()
	if bool(data.get("replayed", false)):
		notify("Ежедневная награда уже получена за этот UTC-день")
	else:
		play_reward_sound(int(data.get("reward_coins",0)))
		notify("Начислено +%s личных монет" % format_number(int(data.get("reward_coins",0))))
	show_screen(2)

func claim_personal_periodic_tap_task(task_id: String) -> void:
	var account_id := str(online_client.user_id)
	if personal_server_periodic_task_claim_busy or not personal_server_periodic_tasks_fresh or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		return
	if task_id not in ["daily_confirmed_taps_1000","daily_boost","weekly_confirmed_taps_15000","gift_supercoins_1000"]:
		return
	personal_server_periodic_task_claim_busy = true
	next_task_read("periodic")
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
	set_verified_personal_balance(int(data.balance))
	personal_wallet_balance_fresh = true
	personal_wallet_request_generation += 1
	personal_wallet_status_busy = false
	if bool(data.get("replayed",false)):
		notify("Задание за этот серверный период уже было оплачено.")
	else:
		play_reward_sound(int(data.get("reward_coins",0)))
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
	next_task_read("hunter")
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
	set_verified_personal_balance(int(data.balance))
	personal_wallet_balance_fresh = true
	personal_server_coin_hunter_claimed = true
	personal_server_coin_hunter_status_fresh = true
	if data.has("reward_rank_index"):
		personal_server_reward_rank_index = clampi(int(data.reward_rank_index),0,10)
		remember_verified_personal_rank(personal_server_reward_rank_index)
		personal_server_reward_multiplier = clampi(int(data.get("reward_multiplier",personal_server_reward_rank_index+1)),1,11)
	personal_wallet_request_generation += 1
	personal_wallet_status_busy = false
	update_personal_wallet_hud()
	if bool(data.get("replayed",false)):
		notify("Награда за забег уже была зачислена сервером.")
	else:
		play_reward_sound(int(data.get("reward_coins",0)))
		notify("Награда за забег: +%s личных монет." % format_number(int(data.reward_coins)))
	await refresh_personal_coin_hunter_task_status(account_id)
	show_screen(2)

func change_rank_filter(index: int):
	if rank_filter != index:
		play_page_flip()
	rank_filter = index
	show_screen(4)

func online_page(mode: String):
	if mode == "admin":
		if is_instance_valid(get_node_or_null("OwnerConsole")):
			return
		var console := preload("res://ui/admin_console.gd").new()
		add_child(console)
		console.setup(self,online_client)
		register_window_sound(console)
		return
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

func display_build_version() -> String:
	if OS.get_name() == "Android" and Engine.has_singleton("CityVoice"):
		var bridge := Engine.get_singleton("CityVoice")
		if bridge.has_method("installedVersionName"):
			var installed := str(bridge.installedVersionName()).strip_edges()
			if not installed.is_empty():
				return installed
	return str(ProjectSettings.get_setting("application/config/version","—"))

func sync_gift_mute() -> bool:
	var bridge := gift_notification_bridge()
	return not is_instance_valid(bridge) or not bridge.has_method("setGiftNoticesMuted") or bool(bridge.setGiftNoticesMuted(not gift_notifications_enabled))

func toggle_gift_notifications() -> void:
	gift_notifications_enabled = not gift_notifications_enabled
	if not sync_gift_mute():
		gift_notifications_enabled = not gift_notifications_enabled
		notify("Не удалось изменить уведомления о переводах.")
		refresh_settings()
		return
	save_gameplay_settings()
	update_transfer_notice_dot()
	refresh_settings()
	transfer_push_next_ms = 0
	if gift_notifications_enabled:
		sync_transfer_push.call_deferred()

func toggle_text_chat():
	text_chat_enabled = not text_chat_enabled
	save_gameplay_settings()
	refresh_settings()

func queue_appearance_node(node: Node) -> void:
	if is_instance_valid(get_node_or_null("OwnerConsole")) and get_node("OwnerConsole").is_ancestor_of(node):
		return
	if game_unlocked and is_ancestor_of(node):
		apply_added_appearance.call_deferred(node.get_instance_id())

func apply_added_appearance(id: int) -> void:
	var node := instance_from_id(id) as Node
	if is_instance_valid(node) and is_ancestor_of(node):
		appearance.apply_node(node)

func change_game_appearance(mode: int) -> void:
	if not GameAppearance.NAMES.has(mode) or mode == appearance_mode:
		return
	appearance_mode = mode
	appearance.mode = mode
	save_gameplay_settings()
	appearance.apply_tree(self)

func settings_page():
	if is_instance_valid(settings_overlay):
		return
	settings_overlay = preload("res://ui/settings_overlay.gd").new()
	add_child(settings_overlay)
	settings_overlay.setup(self)
	register_window_sound(settings_overlay)

func can_offer_account_sign_out() -> bool:
	return game_unlocked and not wizard_active and not VisualPreview.active() 			and is_instance_valid(online_client) and OnlineClient.valid_account_id(str(online_client.user_id))

func sign_out_current_account() -> void:
	if not can_offer_account_sign_out() or get_tree().current_scene != self:
		return
	if login_busy or online_client.auth_busy or transfer_busy or cloud_sync_busy 			or confirmed_tap_draining or confirmed_tap_busy or personal_upgrade_busy 			or personal_income_upgrade_busy or personal_ordinary_manager_busy:
		report_sign_out_error("Подожди завершения операции и попробуй снова.")
		return
	if not city.is_empty() and not save_game():
		report_sign_out_error("Не удалось сохранить прогресс. Ты всё ещё в аккаунте.")
		return
	var push_bridge := gift_notification_bridge()
	if is_instance_valid(push_bridge) and push_bridge.has_method("clearGiftPushBinding") and not push_bridge.clearGiftPushBinding():
		report_sign_out_error("Не удалось отключить уведомления этого аккаунта. Попробуй выйти ещё раз.")
		return
	if not online_client.clear_local_google_session():
		report_sign_out_error("Не удалось завершить сеанс на этом устройстве. Попробуй снова.")
		return
	game_unlocked = false
	login_timer.stop()
	# Reload rather than carrying account state or callbacks into another sign-in.
	if get_tree().reload_current_scene() != OK:
		login_screen()
		login_busy = true
		set_login_ui(true, "Ты вышел из аккаунта. Перезапусти игру.", false, false)

func report_sign_out_error(message: String) -> void:
	if is_instance_valid(settings_overlay):
		settings_overlay.show_sign_out_error(message)
	else:
		notify(message)

func close_settings():
	if is_instance_valid(settings_overlay):
		settings_overlay.queue_free()
	settings_overlay = null

func about_page():
	clear()
	card("Возрождение ЧР","Развивай свой город вместе с жителями")
	card("Ранняя версия","Локальный прогресс и онлайн-рейтинг пока не синхронизированы.")
	body.add_child(button("Политика конфиденциальности",open_privacy,60,20))


func toggle_snow() -> void:
	snow_enabled = not snow_enabled
	save_gameplay_settings()
	refresh_settings()

func toggle_effects():
	effects_enabled = not effects_enabled
	sync_camera_island_activity()
	if not effects_enabled:
		place_navigation_lens(false)
	save_game()
	refresh_settings()

func update_tapper_admin_entry(screen: Control) -> void:
	var account := str(online_client.user_id)
	if VisualPreview.active() or not OnlineClient.valid_account_id(account):
		return
	if tapper_owner_account != account:
		var result := await OnlineClient.request_rpc(online_client,"game_is_owner",{},true,true)
		if account != str(online_client.user_id) or not result.get("ok",false):
			return
		tapper_owner_account = account
		tapper_owner_allowed = result.get("data",false) == true
	if tapper_owner_allowed and is_instance_valid(screen) and screen == tap_reference:
		screen.add_admin_shortcut()

func open_tapper_admin() -> void:
	if tapper_owner_allowed and tapper_owner_account == str(online_client.user_id) and current == 3:
		online_page("admin")

func open_bottom_shop():
	if shop_screen_open:
		return
	play_page_flip()
	shop_return_screen = 3
	shop_screen_open = true
	current = 8
	rank_page_open = false
	if is_instance_valid(scroll_view):
		scroll_view.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	header_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	apply_game_backdrop()
	set_navigation_visible(true)
	update_shared_hud_bounds()
	set_header_visible(true)
	update_shared_hud_values()
	update_navigation_bounds()
	cosmetics_page()
	if not VisualPreview.active() and personal_wallet_status == "server":
		read_supercoin_shop()
		if not personal_coin_cosmetics_ready():
			refresh_personal_coin_cosmetics_status(str(online_client.user_id),true)

func close_cosmetics_shop():
	if shop_return_screen == 8:
		profile_page()
	else:
		show_screen(shop_return_screen)

func apply_game_backdrop() -> void:
	get_node("GameAppearanceVeil").show()
	appearance.apply_node(shade_layer)
	appearance.apply_panorama(city_art)
	city_art.show()
	shade_layer.material = null
	shade_layer.color = Color("#07112060")

func open_profile(return_tab: int):
	profile_return_tab = return_tab
	shop_screen_open = false
	current = 8
	rank_page_open = false
	apply_game_backdrop()
	set_navigation_visible(true)
	update_shared_hud_bounds()
	update_shared_hud_values()
	update_navigation_bounds()
	profile_page()

func profile_page():
	if personal_wallet_status == "server":
		refresh_personal_tap_achievements_status.call_deferred(str(online_client.user_id),true)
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
	edit_style.bg_color = Color("#101c2ad9")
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
	name_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	name_label.custom_minimum_size.x = 0
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	name_label.clip_text = false
	if equipped_cosmetics.name != Cosmetics.DEFAULTS.name:
		Cosmetics.style_name(name_label,equipped_cosmetics.name)
	name_row.add_child(name_label)
	var edit_name := button("",rename_page,40,20)
	edit_name.name = "ProfileEditNickname"
	edit_name.custom_minimum_size.x = 34
	edit_name.size_flags_horizontal = Control.SIZE_SHRINK_END
	var name_edit_icon := resource_icon(REDESIGN_ASSETS+"icons/profile/pencil.svg",Vector2(22,22))
	name_edit_icon.modulate = Color("#dce8f4")
	edit_name.add_child(name_edit_icon)
	name_edit_icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	name_edit_icon.position = Vector2(-11,-11)
	name_row.add_child(edit_name)

	var location_row := HBoxContainer.new()
	location_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	location_row.add_theme_constant_override("separation",5)
	details.add_child(location_row)
	var location_icon := TextureRect.new()
	location_icon.texture = TapReference.hud_icon(8)
	location_icon.set_meta("theme_ink",true)
	location_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	location_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	location_icon.custom_minimum_size = Vector2(20,24)
	location_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	level_badge_style.bg_color = Color("#10283ad9")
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
	profile_player_level_label = upgrade_heading(profile_level_text(),16)
	profile_player_level_label.add_theme_color_override("font_color",Color("#bdeefa"))
	profile_player_level_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	level_badge_row.add_child(profile_player_level_label)
	details.add_child(level_badge)
	add_profile_rank()
	var actions := HBoxContainer.new()
	actions.name = "ProfileCoinActions"
	actions.add_theme_constant_override("separation",8)
	body.add_child(actions)
	var gift := profile_link_row("Подарить монеты","profile/coins",open_personal_gift_page)
	gift.get_child(0).modulate = Color("#ffce69")
	gift.name = "ProfileGiftCoins"
	gift.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(gift)
	var exchange := profile_link_row("Обмен монет","profile/city",open_profile_coin_exchange)
	exchange.get_child(0).modulate = Color("#87dcf2")
	exchange.name = "ProfileExchangeCoins"
	exchange.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(exchange)
	var summary := HBoxContainer.new()
	summary.name = "ProfileWallets"
	summary.add_theme_constant_override("separation",6)
	body.add_child(summary)
	profile_balance_value = profile_wallet_card(summary,"Баланс монет",personal_wallet_display_text(),price_currency_icon(false,30))
	profile_balance_value.name = "ProfileCoins"
	profile_super_value = profile_wallet_card(summary,"Баланс супермонет",display_super_balance(),price_currency_icon(true,30))
	profile_super_value.name = "ProfileSuperCoins"
	var city_value := profile_wallet_card(summary,"Городские монеты","—",profile_city_currency_icon())
	city_value.name = "ProfileCityCoins"
	body.add_child(upgrade_heading("Статистика",25))
	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel",profile_card_style())
	body.add_child(stats_panel)
	TapReference.add_live_reflection(stats_panel,14,0.65)
	var stats_rows := VBoxContainer.new()
	stats_rows.add_theme_constant_override("separation",0)
	stats_panel.add_child(stats_rows)
	var stat_values := [
		["Всего нажатий",compact_stat(taps),"profile/taps"],
		["Доход в час",display_hourly_income(),"profile/income-bars"],
		["Домов построено","—","build","ProfileBuiltHomes"],
		["Построено м²","—","profile/city","ProfileBuiltArea"],
		["Приглашения сегодня",format_number(daily_invites),"profile/group"],
		["Выполнено заданий",format_number(completed_tasks_total),"profile/trophy"],
		["Достижений получено","%d / 5" % achievements.size(),"profile/medal"]
	]
	var homes: Label
	var area: Label
	for index in range(stat_values.size()):
		var entry: Array = stat_values[index]
		var value := profile_stat_row(stats_rows,entry[0],entry[1],entry[2])
		if entry.size() > 3:
			value.name = entry[3]
			if entry[3] == "ProfileBuiltHomes":
				homes = value
			else:
				area = value
		if index < stat_values.size()-1:
			var divider := ColorRect.new()
			divider.color = Color("#71839a")
			divider.custom_minimum_size = Vector2(1,2)
			divider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stats_rows.add_child(divider)
	var crew := profile_link_row("Нанятые специалисты: —","profile/group",open_profile_specialists)
	crew.name = "ProfileHiredSpecialistsButton"
	crew.disabled = true
	body.add_child(crew)
	refresh_profile_construction.call_deferred(stats_panel,city_value,homes,area,crew)
	body.add_child(profile_link_row("Достижения","profile/medal",open_quests.bind(2)))
	body.add_child(profile_link_row("Реферальная программа","profile/group",copy_game_invite))
	apply_profile_font_tree(body)
	apply_profile_font_tree(nav_shell)

func open_profile_coin_exchange() -> void:
	open_construction_page("exchange")
	var page := body.get_child(0) as ConstructionPage
	page.return_to = profile_page
	page_back_action = profile_page
	var back := button("Назад в профиль",profile_page,45,17)
	back.name = "ReturnFromProfileExchange"
	body.add_child(back)

func set_profile_balance(value: Label, amount: String) -> void:
	if is_instance_valid(value):
		value.text = compact_balance(amount)
		value.accessibility_name = amount
		if value.has_meta("profile_wallet_amount"):
			fit_profile_wallet_amount(value)

func profile_hired_specialists(snapshot: Dictionary) -> Array:
	var result: Array = []
	for specialist in snapshot.get("specialists",[]):
		if specialist is Dictionary and int(specialist.get("level",0)) > 0:
			result.append(specialist)
	return result

func refresh_profile_construction(section: Control, balance: Label, homes: Label, area: Label, crew: Button) -> void:
	var response: Dictionary = await read_city_snapshot("private_build_view_v1")
	if not is_instance_valid(section) or not section.is_inside_tree() or section.is_queued_for_deletion():
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		return
	var snapshot: Dictionary = response.data
	set_profile_balance(balance,city_wallet_text(snapshot))
	var count := 0
	var meters := 0
	for home in snapshot.get("homes",[]) + construction_state.get("homes",[]):
		if home is Dictionary and home.get("completed_at") != null and str(home.completed_at) not in ["","0"]:
			count += 1
			meters += int(home.get("area",0))*maxi(1,int(home.get("floors",1)))
	homes.text = compact_stat(count)
	area.text = "%s м²" % compact_stat(meters)
	crew.get_child(1).text = "Нанятые специалисты: %d" % profile_hired_specialists(snapshot).size()
	crew.disabled = false

func open_profile_specialists() -> void:
	clear()
	page_back_action = profile_page
	body.add_child(upgrade_heading("Нанятые специалисты",30))
	var surface := PanelContainer.new()
	surface.add_theme_stylebox_override("panel",profile_card_style())
	body.add_child(surface)
	TapReference.add_live_reflection(surface,14,0.65)
	var roster := VBoxContainer.new()
	roster.name = "ProfileSpecialistsRoster"
	surface.add_child(roster)
	body.add_child(profile_link_row("Назад в профиль","profile/group",profile_page))
	var response: Dictionary = await read_city_snapshot("private_build_view_v1")
	if not is_instance_valid(roster) or not roster.is_inside_tree() or roster.is_queued_for_deletion():
		return
	if not response.get("ok",false) or not response.get("data") is Dictionary:
		body.add_child(label("Не удалось загрузить список.",18,Color("#edf3fc")))
		return
	for specialist in profile_hired_specialists(response.data):
		var id := int(specialist.get("specialist",-1))
		if id < 0:
			continue
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 42
		row.add_theme_constant_override("separation",8)
		roster.add_child(row)
		var icon_cell := CenterContainer.new()
		icon_cell.custom_minimum_size.x = 36
		row.add_child(icon_cell)
		var icon := resource_icon(REDESIGN_ASSETS+"icons/profile/group.svg",Vector2(25,25))
		icon.modulate = Color("#e6bc66")
		icon_cell.add_child(icon)
		var title := label(ConstructionRules.specialist_name(id),20,Color("#edf3fc"))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		var level := label("Уровень %d" % int(specialist.level),19,Color("#edf3fc"))
		level.name = "ProfileSpecialist%d" % id
		level.autowrap_mode = TextServer.AUTOWRAP_OFF
		level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(level)
	if roster.get_child_count() == 0:
		body.add_child(label("Пока нет нанятых специалистов.",18,Color("#edf3fc")))

func open_personal_gift_page() -> void:
	clear()
	set_header_visible(false)
	page_back_action = profile_page
	var page := preload("res://ui/supercoin_gift.gd").new()
	body.add_child(page)
	page.setup(self)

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

func load_server_celebration_state(account_id: String) -> void:
	rank_prize_serial += 1
	rank_prize_status.clear()
	rank_prize_reading = false
	rank_prize_retry_at = 0
	server_celebration_rank = 0
	server_celebration_goal = 0
	if not server_celebration_kind.is_empty() and is_instance_valid(rank_dialog):
		rank_dialog.queue_free()
		rank_dialog = null
	server_celebration_kind = ""
	if account_id.is_empty() or VisualPreview.active():
		return
	var config := ConfigFile.new()
	if config.load("user://server_celebrations.cfg") == OK:
		server_celebration_rank = clampi(int(config.get_value(account_id,"rank",0)),0,PlayerRanks.NAMES.size()-1)
		server_celebration_goal = maxi(0,int(config.get_value(account_id,"tap_goal",0)))

func show_server_celebration() -> void:
	if VisualPreview.active():
		return
	var account := personal_wallet_account_id
	if account.is_empty() or account != str(online_client.user_id) or personal_wallet_status != "server" or not personal_wallet_balance_fresh:
		return
	if is_instance_valid(settings_overlay) or is_instance_valid(rank_dialog) or is_instance_valid(cloud_conflict_dialog) or is_instance_valid(home_chat_overlay) or is_instance_valid(coin_hunter_overlay) or is_instance_valid(tower_guard_overlay):
		return
	var rank := maxi(personal_wallet_current_rank(),personal_server_reward_rank_index)
	var quoted_rank := int(rank_prize_status.get("rank_index",0))
	var amount := int(rank_prize_status.get("reward_coins",0))
	if amount > 0 and quoted_rank in range(1,PlayerRanks.NAMES.size()):
		_open_server_rank_prize(account,quoted_rank,amount)
		return
	if rank > quoted_rank and not rank_prize_reading and Time.get_ticks_msec() >= rank_prize_retry_at:
		_read_server_rank_prize(account)
	var goal := 0
	for threshold in [100,1000,10000,50000,100000]:
		if personal_server_confirmed_taps >= threshold:
			goal = threshold
	if goal <= server_celebration_goal:
		return
	server_celebration_kind = "tap_goal"
	rank_dialog = preload("res://ui/rank_reward.gd").new()
	add_child(rank_dialog)
	register_window_sound(rank_dialog,false)
	var message := "Награда в разделе «Задания»"
	if goal in personal_server_tap_achievements_claimed:
		message = "Награда уже получена"
	rank_dialog.setup(rank,"",effects_enabled,"Новое достижение!",format_number(goal)+" нажатий",message,"Продолжить",preload("res://assets/ui/rewards/achievement_cup.svg"))
	rank_dialog.continued.connect(acknowledge_server_celebration.bind(account,"tap_goal",goal),CONNECT_ONE_SHOT)

func _read_server_rank_prize(account: String) -> void:
	rank_prize_reading = true
	var ticket := rank_prize_serial
	var response := await OnlineClient.request_rpc(online_client,"game_personal_rank_prize_v1",{},true,true)
	if ticket != rank_prize_serial:
		return
	rank_prize_reading = false
	if account != str(online_client.user_id) or account != personal_wallet_account_id:
		return
	var result: Variant = response.get("data")
	if not response.get("ok",false) or not result is Dictionary or not result.get("ok",false):
		rank_prize_retry_at = Time.get_ticks_msec()+5000
		return
	rank_prize_status = result
	rank_prize_retry_at = Time.get_ticks_msec()+5000
	remember_verified_personal_rank(clampi(int(result.get("rank_index",0)),0,PlayerRanks.NAMES.size()-1))
	# Run after the caller has had a chance to show a pending tap achievement.
	show_server_celebration.call_deferred()

func _open_server_rank_prize(account: String, rank: int, amount: int) -> void:
	server_celebration_kind = "rank"
	var window := preload("res://ui/rank_reward.gd").new()
	rank_dialog = window
	add_child(window)
	register_window_sound(window,false)
	window.setup(rank,format_number(amount),effects_enabled,"Новое звание!","","","Получить")
	var button := window.find_child("RewardContinue",true,false) as Button
	window.continued.connect(_claim_server_rank_prize.bind(account,rank,window,button))

func _claim_server_rank_prize(account: String, rank: int, window: Control, button: Button) -> void:
	if button.disabled or rank_dialog != window or account != str(online_client.user_id) or account != personal_wallet_account_id:
		return
	button.disabled = true
	button.text = "Получаем…"
	var generation := personal_wallet_request_generation
	var ticket := rank_prize_serial
	var response := await OnlineClient.request_rpc(online_client,"game_personal_rank_prize_v1",{"p_rank":rank},true,false)
	if ticket != rank_prize_serial or rank_dialog != window or not is_instance_valid(window) or account != str(online_client.user_id) or account != personal_wallet_account_id:
		return
	var result: Variant = response.get("data")
	if not response.get("ok",false) or not result is Dictionary or not result.get("ok",false) or int(result.get("rank_index",0)) != rank or not result.has("balance") or int(result["balance"]) < 0:
		button.text = "Повторить"
		button.disabled = false
		return
	if generation == personal_wallet_request_generation:
		set_verified_personal_balance(int(result["balance"]))
		personal_wallet_balance_fresh = true
		personal_wallet_request_generation += 1
		personal_wallet_status_busy = false
	else:
		refresh_personal_wallet_status.call_deferred(account,true)
	play_reward_sound(int(result.get("reward_coins",0)),bool(result.get("replayed",false)))
	rank_prize_status = {"rank_index":rank,"reward_coins":0}
	acknowledge_server_celebration(account,"rank",rank)
	update_personal_wallet_hud()
	refresh()

func acknowledge_server_celebration(account: String, kind: String, reached: int) -> void:
	if not is_instance_valid(rank_dialog) or kind != server_celebration_kind:
		return
	rank_dialog.queue_free()
	rank_dialog = null
	server_celebration_kind = ""
	if account != str(online_client.user_id) or account != personal_wallet_account_id:
		return
	if kind == "rank":
		server_celebration_rank = maxi(server_celebration_rank,reached)
	else:
		server_celebration_goal = maxi(server_celebration_goal,reached)
	if not VisualPreview.active():
		var config := ConfigFile.new()
		config.load("user://server_celebrations.cfg")
		config.set_value(account,"rank",server_celebration_rank)
		config.set_value(account,"tap_goal",server_celebration_goal)
		config.save("user://server_celebrations.cfg")

func show_rank_promotion():
	if personal_wallet_blocks_local_economy():
		show_server_celebration()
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
	register_window_sound(rank_dialog,false)
	rank_dialog.setup(index,format_number(rank_reward_amount(index)),effects_enabled,"","","","Получить")
	rank_dialog.continued.connect(acknowledge_rank.bind(index))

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
	play_reward_sound(reward)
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
	var shell := button("",ranks_page,118)
	profile_rank_card = shell
	profile_rank_card_index = index
	shell.name = "ProfileRankButton"
	shell.accessibility_name = "Звания"
	var style := profile_rank_style()
	shell.add_theme_stylebox_override("normal",style)
	var highlighted := style.duplicate() as StyleBoxFlat
	highlighted.bg_color = style.bg_color.lightened(0.055)
	for state in ["hover","pressed","focus"]:
		shell.add_theme_stylebox_override(state,highlighted)
	body.add_child(shell)
	TapReference.add_live_reflection(shell,style.corner_radius_top_left,0.60)
	var inset := MarginContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left","top","right","bottom"]:
		inset.add_theme_constant_override("margin_"+side,10)
	shell.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	inset.add_child(row)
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
	profile_rank_level_label = label(profile_level_text(true),18,Color("#dce8f4"))
	profile_rank_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rank_column.add_child(profile_rank_level_label)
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
	var arrow := label("›",32,Color("#f2f5fb"))
	arrow.custom_minimum_size.x = 34
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(arrow)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in row.find_children("*","Control",true,false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE

func rank_page_progress_index() -> int:
	if personal_wallet_status == "local":
		return personal_wallet_current_rank()
	if personal_wallet_status == "server" and personal_wallet_balance_fresh:
		return personal_wallet_current_rank()
	if not personal_wallet_account_id.is_empty() and personal_wallet_account_id == str(online_client.user_id):
		return personal_attained_rank_index
	return -1

func ranks_page():
	if not rank_page_open:
		play_window_sound(true)
	clear()
	rank_page_open = true
	set_header_visible(false)
	set_navigation_visible(false)
	set_page_top_margin(16.0)
	page_back_action = close_ranks_page
	rank_page_index = rank_page_progress_index()
	var active := rank_page_index
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 20)
	body.add_child(title_row)
	var back := button("‹ Назад", close_ranks_page, 56, 20)
	back.name = "RankPageBack"
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size.x = 130
	title_row.add_child(back)
	var title := upgrade_heading("Звания", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	add_rank_goal_card(active)
	var catalog := upgrade_heading("Лестница званий", 25)
	catalog.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.add_child(catalog)
	for index in range(PlayerRanks.NAMES.size()):
		var shell := PanelContainer.new()
		var style := NavigationArt.selection(true) if index == active else NavigationArt.panel()
		style.set_content_margin_all(12.0)
		shell.add_theme_stylebox_override("panel", style)
		body.add_child(shell)
		TapReference.add_live_reflection(shell,style.corner_radius_top_left,0.36 if index == active else 0.60)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		shell.add_child(row)
		row.add_child(PlayerRanks.badge(index, 62))
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(info)
		var rank_title := label(PlayerRanks.NAMES[index], 23, PlayerRanks.COLORS[index])
		rank_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(rank_title)
		var threshold := "Порог: %s монет" % format_number(PlayerRanks.THRESHOLDS[index])
		var subtitle := label(threshold, 17, Color("#b7cde4"))
		subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(subtitle)
		if index == active:
			var tag_shell := PanelContainer.new()
			tag_shell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var tag_style := StyleBoxFlat.new()
			tag_style.bg_color = Color("#40331f")
			tag_style.border_color = Color("#80633a")
			tag_style.set_border_width_all(1)
			tag_style.set_corner_radius_all(16)
			tag_style.set_content_margin_all(8)
			tag_shell.add_theme_stylebox_override("panel", tag_style)
			row.add_child(tag_shell)
			var tag := label("✓  ТЕКУЩЕЕ", 15, Color("#ffda77"))
			tag.add_theme_font_override("font", get_profile_bold_font())
			tag.name = "RankStatusTag"
			tag.autowrap_mode = TextServer.AUTOWRAP_OFF
			tag_shell.add_child(tag)
	update_shared_hud_bounds()
	update_shared_hud_values()
	update_rank_detail_progress()

func add_rank_goal_card(active: int) -> void:
	rank_path_card = preload("res://ui/rank_path_card.gd").new()
	rank_path_card.setup(active, get_profile_bold_font(), shop_font(), effects_enabled)
	body.add_child(rank_path_card)

func refresh_open_rank_page():
	if rank_page_open:
		ranks_page()

func update_rank_detail_progress():
	var active := personal_wallet_current_rank()
	if rank_page_open:
		active = rank_page_progress_index()
		if active != rank_page_index:
			rank_page_index = active
			refresh_open_rank_page.call_deferred()
			return
	if rank_page_open:
		if active >= 0 and is_instance_valid(rank_path_card):
			var balance := personal_wallet_current_balance()
			var values := rank_progress_values(active)
			var wallet_visible := personal_wallet_status == "local" or personal_wallet_balance_fresh
			var unknown := String.chr(8212)
			rank_path_card.update_values(values[0], values[1], compact_stat(balance) if wallet_visible else unknown,
					compact_stat(values[1] - values[0]) if wallet_visible else unknown, compact_stat(values[1]))
		return
	if is_instance_valid(profile_rank_card) and profile_rank_card_index != active:
		var slot := profile_rank_card.get_index()
		body.remove_child(profile_rank_card)
		profile_rank_card.queue_free()
		rank_detail_progress = null
		rank_detail_percent = null
		rank_remaining_coins = null
		add_profile_rank()
		body.move_child(profile_rank_card,slot)
		return
	if not is_instance_valid(rank_detail_progress) or not is_instance_valid(rank_detail_percent):
		return
	var values := rank_progress_values(active)
	rank_detail_progress.max_value = values[1]
	rank_detail_progress.value = values[0]
	rank_detail_percent.text = "%d%%" % int(floor(float(values[0]) / float(values[1]) * 100.0))
	if is_instance_valid(rank_remaining_coins):
		rank_remaining_coins.text = compact_stat(values[1] - values[0])

func close_ranks_page():
	play_window_sound(false)
	rank_page_open = false
	set_navigation_visible(true)
	if current == 3:
		show_screen(3)
	else:
		profile_page()

func cosmetic_portrait(diameter: int, frame_id: String = "") -> Control:
	var selected = equipped_cosmetics.frame if frame_id.is_empty() else frame_id
	return Cosmetics.portrait(Characters.view(avatar_id,str(online_client.user_id),0),diameter,selected,effects_enabled)

func profile_avatar_portrait(diameter: int) -> Control:
	return cosmetic_portrait(diameter)

func select_shop_category(group: String) -> void:
	if cosmetics_current_group != group:
		play_page_flip()
	cosmetics_page(group)

func cosmetics_page(group: String = "frame"):
	if group == "world":
		group = "frame"
	cosmetics_current_group = group
	clear()
	if shop_screen_open:
		set_header_visible(false)
		set_page_top_margin(8.0)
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
	title_panel.anchor_left = 0.12
	title_panel.anchor_right = 0.88
	var title_overlay := Control.new()
	title_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_panel.add_child(title_overlay)
	title_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title_ornament := TextureRect.new()
	title_ornament.texture = load(REDESIGN_ASSETS+"ui/shop_plaque.svg")
	title_ornament.set_meta("appearance_plate","chrome")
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
	wallet.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	wallet.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	body.add_child(wallet)
	var balances := HBoxContainer.new()
	balances.add_theme_constant_override("separation",8)
	wallet.add_child(balances)
	balances.add_child(shop_balance_row(false))
	balances.add_child(shop_balance_row(true))
	var tabs := HBoxContainer.new()
	tabs.name = "ShopCategories"
	tabs.add_theme_constant_override("separation",4)
	body.add_child(tabs)
	for key in Cosmetics.GROUPS:
		var primary_selected: bool = key == group
		var tab := shop_category_button(Cosmetics.GROUPS[key],select_shop_category.bind(key),primary_selected,18)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.name = "CosmeticGroup_"+key
		tabs.add_child(tab)
	body.add_child(shop_section_heading(group))
	show_overlay_close_button(close_cosmetics_shop,Color("#162e45ed"))
	if group in ["frame","tap"]:
		shop_tile_grid(group)
	elif group in ["chat","chat_bg","name"]:
		shop_compact_grid(group)
	refresh_shop_values()
	call_deferred("update_shop_layout")

func shop_font(_bold: bool = false) -> Font:
	return UI_FONT

func shop_label(text: String, font_size: int, color: Color, bold: bool = false) -> Label:
	var caption := label(text,font_size,color)
	caption.add_theme_font_override("font",shop_font(bold))
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.add_theme_color_override("font_outline_color",Color("#081525"))
	caption.add_theme_constant_override("outline_size",1)
	caption.add_theme_color_override("font_shadow_color",Color("#06101c"))
	caption.add_theme_constant_override("shadow_offset_y",1)
	return caption

func style_shop_amount(caption: Label):
	if shop_currency_font == null:
		shop_currency_font = FontVariation.new()
		shop_currency_font.base_font = shop_font(true)
		shop_currency_font.opentype_features = {"lnum":1,"tnum":1}
	caption.add_theme_font_override("font",shop_currency_font)
	caption.add_theme_color_override("font_outline_color",Color("#071426"))
	caption.add_theme_constant_override("outline_size",2)
	caption.add_theme_color_override("font_shadow_color",Color("#030b16cc"))
	caption.add_theme_constant_override("shadow_offset_x",0)
	caption.add_theme_constant_override("shadow_offset_y",2)

func shop_balance_row(crystals: bool) -> Control:
	var pill := PanelContainer.new()
	pill.name = "ShopCrystalBalance" if crystals else "ShopCoinBalance"
	pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pill.custom_minimum_size = Vector2(214,52)
	pill.add_theme_stylebox_override("panel",status_glass_style())
	TapReference.add_live_reflection(pill,12,0.60)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",8)
	pill.add_child(row)
	var currency := price_currency_icon(crystals,26)
	currency.name = "ShopBalanceIcon"
	currency.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var caption := shop_label("Супермонеты" if crystals else "Монеты",15,Color("#ead6a5"))
	caption.name = "ShopBalanceCaption"
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(caption)
	row.add_child(currency)
	var exact := display_super_balance() if crystals else personal_wallet_display_text()
	var value := shop_label(compact_balance(exact),22,Color("#fff7e2"))
	value.accessibility_name = exact
	style_shop_amount(value)
	value.name = "ShopBalanceValue"
	shop_currency_labels["crystals" if crystals else "coins"] = value
	value.clip_text = true
	value.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value)
	pill.resized.connect(fit_shop_balance.bind(value))
	return pill

func compact_stat(value: int) -> String:
	var exact := format_number(value)
	if exact.length() <= 9:
		return exact
	return ("-" if value < 0 else "") + compact_balance(exact.trim_prefix("-"))

func compact_balance(exact: String) -> String:
	var raw := exact.replace(" ","").replace(",",".")
	if not raw.is_valid_float() or raw.to_float() < 1000.0:
		return exact
	var amount := raw.to_float()
	var suffixes := ["K","M","B","T","P","E"]
	var index := 0
	amount /= 1000.0
	while amount >= 999.995 and index < suffixes.size()-1:
		amount /= 1000.0
		index += 1
	return ("%.2f" % amount).rstrip("0").rstrip(".").replace(".",",") + suffixes[index]

func fit_shop_balance(value: Label) -> void:
	if not is_instance_valid(value) or value.is_queued_for_deletion():
		return
	var row := value.get_parent() as HBoxContainer
	var pill := row.get_parent() as PanelContainer
	var caption := row.get_node("ShopBalanceCaption") as Label
	var coin := row.get_node("ShopBalanceIcon") as TextureRect
	var space := pill.size.x - 18.0 - coin.custom_minimum_size.x - caption.get_combined_minimum_size().x - 2*row.get_theme_constant("separation")
	fit_shop_label(value,22,12,maxf(26.0,space))
	var number_width := value.get_theme_font("font").get_string_size(value.text,HORIZONTAL_ALIGNMENT_LEFT,-1,value.get_theme_font_size("font_size")).x
	var target_width := ceilf(minf(number_width+2.0,maxf(26.0,space)))
	if value.custom_minimum_size.x != target_width:
		value.custom_minimum_size.x = target_width

func refresh_shop_values():
	if not shop_screen_open:
		return
	var display_wallet := personal_wallet_display_text()
	var coins_changed: bool = shop_last_coins != personal_wallet_current_balance() or shop_last_wallet_display != display_wallet
	var display_super := display_super_balance()
	var crystals_changed := shop_last_super_display != display_super
	if not coins_changed and not crystals_changed:
		return
	shop_last_coins = personal_wallet_current_balance()
	shop_last_wallet_display = display_wallet
	shop_last_super_display = display_super
	for key in shop_currency_labels:
		var caption: Label = shop_currency_labels[key]
		if is_instance_valid(caption):
			var exact := display_super if key == "crystals" else display_wallet
			caption.text = compact_balance(exact)
			caption.accessibility_name = exact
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
	for compact in body.find_children("ShopCompactGrid_*","GridContainer",false,false):
		compact.columns = 1 if compact.name == "ShopCompactGrid_chat" or body.size.x < 620 else 2
	var title := body.find_child("ShopTitleText",true,false) as Label
	if title != null:
		title.add_theme_font_size_override("font_size",clampi(roundi(body.size.x*0.062),30,48))
	var section_plate := body.find_child("ShopSectionPlaque",true,false) as Control
	if section_plate != null:
		section_plate.custom_minimum_size.x = minf(360.0,body.size.x*0.53)
		if body.get_node_or_null("ShopCompactGrid_chat") != null:
			section_plate.custom_minimum_size.x = minf(480.0,body.size.x-180.0)
	var section_title := body.find_child("ShopSectionTitle",true,false) as Label
	if section_title != null:
		fit_shop_label(section_title,27,18)
	for balance in body.find_children("ShopBalanceValue","Label",true,false):
		fit_shop_balance(balance)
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
		panel.custom_minimum_size.x = shop_preview_width()
		var artwork := panel.find_child("ShopPreviewArtwork",true,false) as Control
		artwork.custom_minimum_size.y = clampf(get_viewport_rect().size.y*0.25,140.0,240.0)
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
	for state in ["normal","hover","pressed","disabled","focus"]:
		hit.add_theme_stylebox_override(state,shop_action_style(false))
	parent.add_child(hit)
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func shop_preview_width() -> float:
	return clampf(get_viewport_rect().size.x*0.72,248.0,380.0)

func open_shop_item_preview(id: String):
	if not shop_screen_open or not Cosmetics.ITEMS.has(id) or Cosmetics.ITEMS[id].group == "world":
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
	register_window_sound(shop_preview_layer)
	shop_preview_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blur := ColorRect.new()
	blur.name = "ShopBackdropBlur"
	blur.set_meta("appearance_modal_blur",3.0)
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blur_material := ShaderMaterial.new()
	blur_material.shader = load("res://ui/shop_backdrop_blur.gdshader")
	blur.material = blur_material
	shop_preview_layer.add_child(blur)
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := button("",close_shop_item_preview,1,1)
	var veil := ColorRect.new()
	veil.color = Color("#050c1780")
	veil.set_meta("appearance_modal_dim",veil.color)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_preview_layer.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := StyleBoxEmpty.new()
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
	panel.set_meta("appearance_modal_panel",true)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.custom_minimum_size.x = shop_preview_width()
	var surface := upgrade_glass_card_style()
	surface.bg_color = Color("#101d30ed")
	surface.border_color = Color("#cba45e")
	surface.set_corner_radius_all(15)
	surface.set_content_margin_all(16.0)
	panel.add_theme_stylebox_override("panel",surface)
	center.add_child(panel)
	TapReference.add_live_reflection(panel,surface.corner_radius_top_left,0.60)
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
	apply_upgrade_reference_button(close,"navy")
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
		if item.has("texture"):
			var image := TextureRect.new()
			image.texture = load(str(item.texture))
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			image.mouse_filter = Control.MOUSE_FILTER_IGNORE
			artwork.add_child(image)
			image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			if item.group == "chat":
				image.anchor_top = 0.3
				image.anchor_bottom = 0.7
				image.stretch_mode = TextureRect.STRETCH_SCALE
		if item.group != "chat_bg":
			var sample := shop_label("Возрождение ЧР",28,item.get("ink",item.get("color",Color("#fff3d4"))))
			sample.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			artwork.add_child(sample)
			sample.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var description := shop_label(str(item.detail),17,Color("#d6e5f2"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(description)
	shop_preview_status = shop_label("",16,Color("#c1def3"))
	shop_preview_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(shop_preview_status)
	var action := shop_price_button(id)
	action.set_meta("preview_action",true)
	apply_upgrade_reference_button(action,"upgrade")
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
	var missing: int = maxi(0,item.price-shop_wallet_amount(uses_coins))
	var server_purchase_blocked := uses_coins and personal_wallet_blocks_local_economy() and (not personal_coin_cosmetics_ready() or not personal_coin_cosmetic_catalog_matches(shop_preview_item_id))
	if cosmetic_is_equipped(shop_preview_item_id):
		shop_preview_status.text = "Сейчас используется"
	elif personal_coin_cosmetic_busy:
		shop_preview_status.text = "Проверяем покупку…"
	elif server_purchase_blocked:
		if personal_coin_cosmetic_loading or personal_wallet_status_busy:
			shop_preview_status.text = "Загружаем данные магазина…"
		elif personal_coin_cosmetics_ready():
			shop_preview_status.text = "Сервер не подтвердил цену этого фона. Монеты не списаны."
		else:
			shop_preview_status.text = "Не удалось загрузить данные магазина. Монеты не списаны."
	elif not uses_coins and not owned and server_shop_supercoins() and not server_super_ready:
		shop_preview_status.text = "Серверный баланс пока недоступен."
	elif owned:
		shop_preview_status.text = "Бесплатный предмет" if item.price == 0 else "Уже куплено · повторное надевание бесплатно"
	elif missing > 0:
		shop_preview_status.text = "Не хватает %s %s" % [format_number(missing),"монет" if uses_coins else "супермонет"]
	else:
		shop_preview_status.text = "Покупка за монеты" if uses_coins else "Покупка за супермонеты"
	shop_preview_status.add_theme_color_override("font_color",Color("#e8b3a5") if server_purchase_blocked or (not owned and missing > 0) else Color("#c1def3"))
	if appearance.mode == GameAppearance.WHITE:
		appearance.apply_node(shop_preview_status)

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
		TapReference.add_live_reflection(card,15,0.54)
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
	var currency_icon := price_currency_icon(not uses_coins,24)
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
	var balance := shop_wallet_amount(uses_coins)
	var server_purchase_blocked := uses_coins and personal_wallet_blocks_local_economy() and (not personal_coin_cosmetics_ready() or not personal_coin_cosmetic_catalog_matches(id))
	price.disabled = equipped or personal_coin_cosmetic_busy or server_purchase_blocked or (not owned and balance < item.price)
	var caption := price.get_node("PriceLine/PriceCaption") as Label
	caption.text = "Надето ✓" if equipped else ("Бесплатно" if item.price == 0 else ("Надеть" if owned else format_number(item.price)))
	if bool(price.get_meta("preview_action",false)) and not equipped:
		caption.text = ("Надеть бесплатно" if item.price == 0 else "Надеть") if owned else "Купить  "+format_number(item.price)
	caption.add_theme_color_override("font_color",Color("#f2d794") if equipped else (Color("#d2c8b2") if price.disabled else Color("#fff3d4")))
	if appearance.mode == GameAppearance.WHITE:
		appearance.apply_node(caption)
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
		TapReference.add_live_reflection(card,card_style.corner_radius_top_left,0.54)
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
			price_surface.bg_color = Color("#0d2034f2")
			price_surface.border_color = Color("#7d9bb4")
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
		return []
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
	box.bg_color = Color("#13273de8")
	box.border_color = Color("#fff0ad") if selected else Color("#6a8da8")
	box.set_border_width_all(2)
	box.set_corner_radius_all(16)
	box.set_content_margin_all(4.0)
	box.shadow_color = Color("#e9b33a40") if selected else Color("#030c1880")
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

func status_glass_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#14243bd9")
	box.border_color = Color("#b89a5f")
	box.set_border_width_all(1)
	box.set_corner_radius_all(12)
	box.set_content_margin_all(9.0)
	return box

func claimed_reward_badge(text: String) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.custom_minimum_size.y = 54
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel",status_glass_style())
	TapReference.add_live_reflection(badge,12,0.50)
	var caption := shop_label(text,16,Color("#d6eddf"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(caption)
	return badge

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
	box.bg_color = Color("#142b456e")
	box.border_color = Color("#ffe18a") if selected else Color("#6f91aa")
	box.set_border_width_all(2 if selected else 1)
	box.set_corner_radius_all(17)
	box.set_content_margin_all(7.0)
	box.shadow_color = Color("#d7a94055") if selected else Color("#081a2e66")
	box.shadow_size = 5 if selected else 3
	box.shadow_offset = Vector2.ZERO
	return box

func shop_category_button(caption: String, action: Callable, selected: bool, font_size: int) -> Button:
	var tab := Button.new()
	tab.text = ""
	tab.set_meta("caption",caption)
	tab.set_meta("selected",selected)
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
		tab_icon.set_meta("theme_ink",true)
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
	tab_caption.add_theme_color_override("font_outline_color",Color("#071426"))
	tab_caption.add_theme_constant_override("outline_size",1)
	tab_content.add_child(tab_caption)
	tab.pressed.connect(action,CONNECT_DEFERRED)
	for state in ["normal","hover","pressed","focus"]:
		tab.add_theme_stylebox_override(state,shop_button_style(selected or state != "normal"))
	return tab

func shop_category_icon(caption: String) -> Texture2D:
	# Keep the original atlas offsets, skipping the retired panorama slot.
	var index: int = ["Рамки","","Медальоны","Эффекты текста","Цвет текста"].find(caption)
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
	if not game_unlocked or transfer_busy or personal_coin_cosmetic_busy or not Cosmetics.ITEMS.has(id):
		return
	if Cosmetics.ITEMS[id].group == "world":
		return
	check_day()
	var item: Dictionary = Cosmetics.ITEMS[id]
	var uses_coins: bool = item.get("currency", "super_coins") == "coins"
	if personal_wallet_blocks_local_economy() and uses_coins:
		if not personal_coin_cosmetics_ready() or not personal_coin_cosmetic_catalog_matches(id):
			notify("Не удалось проверить товар. Монеты не списаны.")
			return
		var action := "equip" if personal_coin_cosmetics_owned.has(id) else "purchase"
		var result: Dictionary = await perform_personal_coin_cosmetic_action(action,id)
		if not result.get("ok",false):
			return
		if action == "purchase":
			notify("Фон куплен и выбран")
		else:
			notify("Фон выбран")
		refresh()
		return
	var previous: String = equipped_cosmetics[item.group]
	if cosmetic_is_equipped(id):
		return
	var price: int = 0 if cosmetic_is_owned(id) else item.price
	var server_bought := not uses_coins and price > 0 and server_shop_supercoins()
	if server_bought:
		personal_coin_cosmetic_busy = true
		update_shop_purchase_controls()
		var confirmed := await read_supercoin_shop(id)
		personal_coin_cosmetic_busy = false
		update_shop_purchase_controls()
		if not confirmed:
			return
		price = 0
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
	if price > 0 or server_bought or (supercoin_shop_account == str(online_client.user_id) and id in supercoin_shop_owned):
		owned_cosmetics[id] = true
	pending_shop_equipment.erase(item.group)
	equipped_cosmetics[item.group] = id
	if not save_game() and not server_bought and (not VisualPreview.active() or not SAVE_FILE.is_empty()):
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
	if price > 0 or server_bought:
		notify("Покупка сохранена")
	if shop_screen_open:
		var previous_scroll := scroll_view.scroll_vertical if is_instance_valid(scroll_view) else 0
		cosmetics_page(cosmetics_current_group)
		if is_instance_valid(scroll_view):
			scroll_view.set_deferred("scroll_vertical",previous_scroll)
	refresh()

func restore_verified_shop_equipment() -> void:
	if pending_shop_equipment.is_empty() or supercoin_shop_account != str(online_client.user_id):
		return
	var restored := false
	for group in pending_shop_equipment:
		var id: String = pending_shop_equipment[group]
		if id in supercoin_shop_owned and equipped_cosmetics.get(group) == Cosmetics.DEFAULTS.get(group):
			owned_cosmetics[id] = true
			equipped_cosmetics[group] = id
			restored = true
	pending_shop_equipment.clear()
	if restored:
		# Loading a save may still be restoring other player fields.
		save_game.call_deferred()
		if shop_screen_open:
			apply_game_backdrop.call_deferred()
		refresh.call_deferred()

func load_cosmetics(data: Dictionary):
	owned_cosmetics.clear()
	pending_shop_equipment.clear()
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
			if not id is String or not Cosmetics.ITEMS.has(id) or Cosmetics.ITEMS[id].group != group:
				continue
			if Cosmetics.ITEMS[id].price == 0 or owned_cosmetics.has(id):
				equipped_cosmetics[group] = id
			elif not cosmetic_uses_personal_coins(id):
				pending_shop_equipment[group] = id
	if not pending_shop_equipment.is_empty() and personal_wallet_status == "server":
		if supercoin_shop_account == str(online_client.user_id):
			restore_verified_shop_equipment()
		else:
			read_supercoin_shop.call_deferred()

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

var profile_city_token: Texture2D

func profile_city_currency_icon() -> TextureRect:
	if profile_city_token == null:
		# Use the actual golden tower coin from the exchange panel's wallet badge.
		var plate := load("res://ui/city_exchange_plate.webp") as Texture2D
		profile_city_token = ImageTexture.create_from_image(plate.get_image().get_region(Rect2i(652,113,49,49)))
	var coin := price_currency_icon(false,30)
	coin.texture = profile_city_token
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment() { COLOR.a *= 1.0-smoothstep(0.47, 0.49, distance(UV,vec2(0.5))); }"
	var mask := ShaderMaterial.new()
	mask.shader = shader
	coin.material = mask
	return coin

func profile_wallet_card(parent: Control, title: String, value: String, icon: TextureRect) -> Label:
	var shell := PanelContainer.new()
	shell.custom_minimum_size.y = 105
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.add_theme_stylebox_override("panel",profile_wallet_style())
	parent.add_child(shell)
	TapReference.add_live_reflection(shell,14,0.70)
	var row := VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",3)
	shell.add_child(row)
	icon.name = "ProfileWalletIcon"
	row.add_child(icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation",2)
	row.add_child(info)
	var caption := label(title,17,Color("#dce8f4"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(caption)
	var amount := upgrade_heading(compact_balance(value),28)
	amount.accessibility_name = value
	amount.set_meta("profile_wallet_amount",true)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount.autowrap_mode = TextServer.AUTOWRAP_OFF
	amount.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amount.clip_text = true
	info.add_child(amount)
	amount.resized.connect(fit_profile_wallet_amount.bind(amount),CONNECT_DEFERRED)
	return amount

func fit_profile_wallet_amount(value: Label) -> void:
	if not is_instance_valid(value) or value.size.x < 1.0:
		return
	var font := value.get_theme_font("font")
	var size := 28
	while size > 15 and font.get_string_size(value.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > value.size.x-4.0:
		size -= 1
	value.add_theme_font_size_override("font_size",size)

func profile_stat_row(parent: Control, title: String, value: String, icon_name: String) -> Label:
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
	icon.set_meta("theme_ink",true)
	icon.name = "ProfileStatsIcon"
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
	return amount

func profile_link_row(title: String, icon_name: String, action: Callable) -> Button:
	var entry := Button.new()
	entry.set_meta("appearance_glass_button",true)
	entry.custom_minimum_size.y = 66
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.add_theme_stylebox_override("normal",profile_card_style())
	entry.add_theme_stylebox_override("hover",profile_card_style(true))
	entry.add_theme_stylebox_override("pressed",profile_card_style(true))
	entry.add_theme_stylebox_override("focus",profile_card_style(true))
	entry.pressed.connect(action,CONNECT_DEFERRED)
	TapReference.add_live_reflection(entry,14,0.58)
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
	card.bg_color = Color("#303e35e6") if selected else Color("#24312bd4")
	card.border_color = Color("#ab9c75") if selected else Color("#516459")
	card.set_border_width_all(1)
	card.set_corner_radius_all(14)
	card.set_content_margin_all(12.0)
	return card

func profile_wallet_style() -> StyleBoxFlat:
	var card := profile_card_style()
	card.set_content_margin(SIDE_LEFT,12.0)
	card.set_content_margin(SIDE_RIGHT,12.0)
	card.set_content_margin(SIDE_TOP,10.0)
	card.set_content_margin(SIDE_BOTTOM,10.0)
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
	register_window_sound(rename_overlay)
	var blur := ColorRect.new()
	blur.name = "RenameBackdropBlur"
	blur.set_meta("appearance_modal_blur",2.0)
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blur_material := ShaderMaterial.new()
	blur_material.shader = load("res://ui/shop_backdrop_blur.gdshader")
	blur_material.set_shader_parameter("blur_lod",2.0)
	blur.material = blur_material
	rename_overlay.add_child(blur)
	var dim := ColorRect.new()
	dim.color = Color("#07111dd9")
	dim.set_meta("appearance_modal_dim",dim.color)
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
	panel.set_meta("appearance_modal_panel",true)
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
	TapReference.add_live_reflection(panel,panel_style.corner_radius_top_left,0.57)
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
		"От 2 до 8 символов; имя должно быть свободно.",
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
	rename_name_field.max_length = MAX_NICKNAME_LENGTH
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
	if value.length() < 2 or value.length() > MAX_NICKNAME_LENGTH or "<" in value or ">" in value:
		if is_instance_valid(rename_status_label):
			rename_status_label.text = "Введите ник от 2 до 8 символов, без знаков < и >."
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
	if server_manager_income_active:
		body.add_theme_constant_override("separation",7)
		var workshop_title := upgrade_heading("Мастерские",40)
		workshop_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(workshop_title)
		body.add_child(label("Пассивный доход в супермонетах",17,Color("#bfc1cc")))
		add_upgrade_tabs("Мастерские")
		show_server_workshops(body)
		return
	body.add_child(workshop_style_button("Профильные менеджеры",open_construction_page.bind("specialists"),"navy",19))
	body.add_theme_constant_override("separation",13)
	var title := upgrade_heading("Улучшения",40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	body.add_child(label("Нанимайте менеджеров и увеличивайте пассивный доход",21,Color("#bfc1cc")))
	add_upgrade_tabs("Мастерские")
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
	apply_upgrade_reference_button(manager_hire_button,"bronze")
	manager_hire_button.custom_minimum_size.y = 54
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
	apply_upgrade_reference_button(manager_training_button,"bronze")
	manager_training_button.custom_minimum_size.y = 54
	manager_training_button.disabled = manager_training_button.disabled or server_manager_income_active

func remember_workshop_status(account: String, data: Dictionary, force_save: bool = false) -> void:
	if not OnlineClient.valid_account_id(account) or account != str(online_client.user_id) or not data.get("enabled",false):
		return
	if workshop_cached_account != account:
		workshop_cache_written_at = -1
	workshop_cached_account = account
	workshop_cached_status = data.duplicate(true)
	for key in ["request","action","replayed","amount","super_balance"]:
		workshop_cached_status.erase(key)
	workshop_cached_at = int(Time.get_unix_time_from_system())
	var now := Time.get_ticks_msec()
	if not force_save and workshop_cache_written_at >= 0 and now-workshop_cache_written_at < 30000:
		return
	var file := ConfigFile.new()
	file.set_value("view","account",account)
	file.set_value("view","snapshot",workshop_cached_status)
	file.set_value("view","checked_at",workshop_cached_at)
	if file.save("user://workshop_display.cfg") == OK:
		workshop_cache_written_at = now

func cached_workshop_status(account: String) -> Dictionary:
	if not OnlineClient.valid_account_id(account) or account != str(online_client.user_id):
		return {}
	var snapshot := workshop_cached_status.duplicate(true) if workshop_cached_account == account else {}
	var checked_at := workshop_cached_at
	if snapshot.is_empty():
		var file := ConfigFile.new()
		if file.load("user://workshop_display.cfg") != OK or str(file.get_value("view","account","")) != account:
			return {}
		var saved: Variant = file.get_value("view","snapshot",{})
		if not saved is Dictionary or not saved.get("enabled",false) or not saved.get("levels") is Array or not saved.get("cycles") is Array:
			return {}
		snapshot = saved
		checked_at = int(file.get_value("view","checked_at",0))
	var elapsed := maxi(0,int(Time.get_unix_time_from_system())-checked_at)
	for cycle in snapshot.get("cycles",[]):
		cycle.remaining_seconds = maxi(0,int(cycle.get("remaining_seconds",0))-elapsed)
	return snapshot

func show_server_workshops(content: VBoxContainer) -> void:
	var account := str(online_client.user_id)
	var panel := VBoxContainer.new()
	panel.name = "WorkshopPanel"
	panel.add_theme_constant_override("separation",12)
	content.add_child(panel)

	var status := label("",17,Color("#ffe4ac"))
	status.name = "WorkshopStatus"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	status.hide()
	panel.add_child(status)

	var hero := workshop_shell(panel,true)
	var summary := HBoxContainer.new()
	summary.add_theme_constant_override("separation",12)
	hero.add_child(summary)
	var hero_art := workshop_picture(preload("res://assets/workshops/workshop-hero-v2.png"),Vector2(0,169))
	hero_art.name = "WorkshopHeroArtwork"
	hero_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_art.size_flags_stretch_ratio = 1.52
	summary.add_child(hero_art)
	add_workshop_divider(summary,true)
	var takings := VBoxContainer.new()
	takings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	takings.alignment = BoxContainer.ALIGNMENT_CENTER
	takings.add_theme_constant_override("separation",10)
	summary.add_child(takings)
	var claim_title := label("Всего к сбору",21,Color("#f2f5fb"))
	claim_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	takings.add_child(claim_title)
	var claimable := workshop_amount(takings,"—",51,true,true,"",39)
	claimable.name = "WorkshopClaimable"
	claimable.add_theme_color_override("font_color",Color("#f5f1ff"))
	claimable.get_parent().add_theme_constant_override("separation",8)
	add_workshop_divider(hero,false)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation",12)
	hero.add_child(stats)
	var daily_income := workshop_metric(stats,"Доход за сутки","WorkshopDailyValue")
	var active := workshop_metric(stats,"В работе","WorkshopActiveCount",false)
	var paused := workshop_metric(stats,"Остановлено","WorkshopPausedCount",false)
	active.add_theme_color_override("font_color",Color("#9adcc9"))
	paused.add_theme_color_override("font_color",Color("#efcb85"))

	var heading := HBoxContainer.new()
	panel.add_child(heading)
	var title := upgrade_heading("Мои мастерские",26)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var count := label("— / 12",16,Color("#efcb85"))
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.add_child(count)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation",11)
	panel.add_child(rows)
	panel.set_meta("parts",{"status":status,"rows":rows,"count":count,"daily":daily_income,"claimable":claimable,"active":active,"paused":paused})
	panel.set_meta("account",account)
	var config := ConfigFile.new()
	if config.load("user://workshop_requests.cfg") == OK:
		panel.set_meta("pending",config.get_value("requests",account,{}))
	var cached := cached_workshop_status(account)
	if not cached.is_empty():
		render_workshop_state(panel,cached,false)
	await workshop_status(panel)
	if is_instance_valid(panel) and panel.is_inside_tree() and not panel.is_queued_for_deletion():
		poll_workshop_status(panel,account)

func poll_workshop_status(panel: VBoxContainer, account: String) -> void:
	while is_instance_valid(panel) and panel.is_inside_tree() and account == str(online_client.user_id):
		await get_tree().create_timer(5.0).timeout
		if not is_instance_valid(panel) or not panel.is_inside_tree() or panel.is_queued_for_deletion() or account != str(online_client.user_id):
			return
		await workshop_status(panel,true)

func set_workshop_activity(panel: VBoxContainer, message: String) -> void:
	var status: Label = panel.get_meta("parts").status
	status.text = message
	status.visible = not message.is_empty()

func workshop_status(panel: VBoxContainer, background: bool = false) -> void:
	if panel.get_meta("busy",false) or panel.get_meta("reading",false):
		return
	panel.set_meta("reading",true)
	if not background:
		set_workshop_activity(panel,"")
	var revision := int(panel.get_meta("revision",0))
	var account := str(panel.get_meta("account",""))
	var old: Dictionary = panel.get_meta("pending",{})
	var settled := false
	var cancelled := false
	var now := Time.get_ticks_msec()
	var pending_id := str(old.get("p_request",""))
	if not pending_id.is_empty() and not workshop_inflight.has(account) and (not background or now-int(panel.get_meta("receipt_checked_at",-10000)) >= 10000):
		panel.set_meta("receipt_checked_at",now)
		var receipt: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_workshop_resolve_v1",{"p_request":pending_id})
		settled = bool(receipt.get("ok",false)) and receipt.get("data") == "confirmed"
		cancelled = bool(receipt.get("ok",false)) and receipt.get("data") == "cancelled"
		if settled or cancelled:
			forget_workshop_request(account,pending_id)
		if not is_instance_valid(panel) or not panel.is_inside_tree() or panel.is_queued_for_deletion() or account != str(online_client.user_id):
			return
		if revision != int(panel.get_meta("revision",0)):
			panel.set_meta("reading",false)
			return
	var result: Dictionary = await OnlineClient.request_rpc(online_client,"game_personal_workshops_v3",{},true,background)
	if not is_instance_valid(panel) or not panel.is_inside_tree() or panel.is_queued_for_deletion() or panel.get_meta("account","") != str(online_client.user_id):
		return
	panel.set_meta("reading",false)
	if revision != int(panel.get_meta("revision",0)):
		return
	var remembered := ConfigFile.new()
	if remembered.load("user://workshop_requests.cfg") == OK:
		panel.set_meta("pending",remembered.get_value("requests",panel.get_meta("account",""),{}))
	if not result.get("ok",false) or not result.get("data") is Dictionary or not result.data.get("enabled",false):
		panel.set_meta("stale",true)
		set_workshop_activity(panel,"Нет связи. Мастерские обновятся автоматически.")
		update_workshop_rows(panel)
		return
	remember_workshop_status(str(panel.get_meta("account","")),result.data)
	render_workshop_state(panel,result.data)
	if cancelled:
		notify("Прошлый запрос не выполнен. Можно нажать нужную кнопку заново.")
	if settled:
		refresh_personal_wallet_status.call_deferred(account,true)
		refresh_server_super_coins.call_deferred(account,true)

func render_workshop_state(panel: VBoxContainer, data: Dictionary, live: bool = true) -> void:
	panel.set_meta("latest",data)
	panel.set_meta("stale",not live)
	var parts: Dictionary = panel.get_meta("parts")
	var levels: Array = data.get("levels",[])
	var claimable := int(data.get("claimable",0))
	parts.count.text = "%d / 12" % levels.size()
	parts.daily.text = workshop_decimal(workshop_daily_income(data))
	parts.claimable.text = format_number(claimable)
	var cycles: Array = data.get("cycles",[])
	var working := 0
	for state in cycles:
		if int(state.get("remaining_seconds",0)) > 0:
			working += 1
	parts.active.text = str(working)
	parts.paused.text = str(maxi(0,levels.size()-working))
	set_workshop_activity(panel,"")
	var pending: Dictionary = panel.get_meta("pending",{})
	var types: Array = data.get("workshop_types",[])
	var offers: Array = data.get("opening_offers",[])
	var chosen := int(panel.get_meta("selected_workshop_type",0))
	var offer_index := offers.find_custom(func(offer): return int(offer.type) == chosen) if not offers.is_empty() else -1
	if offer_index < 0 and not offers.is_empty():
		offer_index = 0
	var next_type := int(offers[offer_index].type) if offer_index >= 0 else levels.size()+1
	var next_price := int(offers[offer_index].price) if offer_index >= 0 else int(data.get("next_price",0))
	var open_affordable := int(data.get("balance",0)) >= next_price
	var signature := JSON.stringify([levels,types,offers,next_type,next_price,open_affordable,clampi(int(data.get("confirmed_taps",0)),0,1000),data.get("legacy_due",0),pending,data.get("daily_base_numerators",[])])
	var rows: VBoxContainer = parts.rows
	if signature == panel.get_meta("signature",""):
		update_workshop_rows(panel)
		return
	panel.set_meta("signature",signature)
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	for n in range(levels.size()):
		var kind := int(types[n]) if n < types.size() else n+1
		add_workshop_row(panel,rows,n+1,int(levels[n]),kind,workshop_level_income(data,kind))
	if levels.size() < 12:
		add_workshop_offer(panel,rows,data,levels.size(),offers,offer_index,next_type,next_price,pending.is_empty())
	if int(data.get("legacy_due",0)) > 0:
		var legacy := workshop_style_button("Прежняя выручка · %s монет" % format_number(int(data.legacy_due)),func(): workshop_action(panel,"legacy"),"navy",15)
		legacy.set_meta("workshop_available",true)
		rows.add_child(legacy)
	update_workshop_rows(panel)

func flip_workshop_offer(panel: VBoxContainer, offers: Array, selected: int, direction: int) -> void:
	if not is_instance_valid(panel) or not panel.is_inside_tree() or panel.get_meta("stale",true) or panel.get_meta("busy",false) or not panel.get_meta("pending",{}).is_empty():
		return
	var next := posmod(selected+direction,offers.size())
	panel.set_meta("selected_workshop_type",int(offers[next].type))
	panel.set_meta("workshop_slide_direction",direction)
	play_page_flip()
	render_workshop_state(panel,panel.get_meta("latest"))

func workshop_slide_enter(frame: Control, direction: int) -> void:
	if not is_instance_valid(frame) or not frame.is_inside_tree():
		return
	var heading := frame.get_child(0) as Control
	heading.position.x = frame.size.x * direction
	var tween := heading.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	heading.set_meta("slide_tween",tween)
	tween.tween_property(heading,"position:x",0.0,0.22)

func add_workshop_offer(panel: VBoxContainer, rows: VBoxContainer, data: Dictionary, owned: int, offers: Array, selected: int, kind: int, price: int, idle: bool) -> void:
	var card := workshop_shell(rows)
	card.name = "WorkshopUpcoming"
	if offers.size() > 1:
		var picker := HBoxContainer.new()
		picker.add_theme_constant_override("separation",8)
		card.add_child(picker)
		for direction in [-1,1]:
			var arrow := workshop_style_button("‹" if direction < 0 else "›",flip_workshop_offer.bind(panel,offers,selected,direction),"navy",27)
			arrow.name = "WorkshopPrevious" if direction < 0 else "WorkshopNext"
			arrow.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			arrow.custom_minimum_size = Vector2(63,45)
			arrow.disabled = not idle
			picker.add_child(arrow)
			if direction < 0:
				var counter: Label = label("Выбрать мастерскую  ·  %d / %d" % [selected+1,offers.size()],17,Color("#edf2fa"))
				counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				picker.add_child(counter)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",12)
	if offers.size() > 1:
		var frame := Control.new()
		frame.name = "WorkshopSlideFrame"
		frame.clip_contents = true
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.custom_minimum_size.y = 144
		card.add_child(frame)
		frame.add_child(heading)
		heading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		workshop_slide_frame = frame
		if idle:
			frame.set_meta("flip",func(direction: int): flip_workshop_offer(panel,offers,selected,direction))
		var incoming := int(panel.get_meta("workshop_slide_direction",0))
		if incoming != 0:
			panel.remove_meta("workshop_slide_direction")
			workshop_slide_enter.call_deferred(frame,incoming)
	else:
		card.add_child(heading)
	var art := workshop_picture(workshop_slot_art(kind),Vector2(0,140))
	art.name = "WorkshopUpcomingArt"
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(art)
	add_workshop_divider(heading,true)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation",6)
	heading.add_child(details)
	var eyebrow: Label = label("К открытию" if selected >= 0 else "Следующая мастерская",15,Color("#ffcf72"))
	# The slide frame starts out narrow during layout; never grow the heading
	# to many wrapped lines before it has its final width.
	eyebrow.autowrap_mode = TextServer.AUTOWRAP_OFF
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.add_child(eyebrow)
	var title := upgrade_heading(workshop_name(kind),27)
	title.name = "WorkshopUpcomingName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	details.add_child(title)
	title.resized.connect(workshop_fit_title.bind(title))
	workshop_fit_title.call_deferred(title)
	var cycle: Label = label("Уровень 1 · цикл 24 ч",15,Color("#a8c0da"))
	cycle.autowrap_mode = TextServer.AUTOWRAP_OFF
	cycle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.add_child(cycle)
	var income := workshop_amount(details,workshop_decimal(workshop_level_income(data,kind)),23,true,true,"за сутки",21)
	income.name = "WorkshopUpcomingIncome"
	var taps := maxi(0,int(data.get("confirmed_taps",0)))
	var balance := int(data.get("balance",0))
	var offer_text := "Открыть мастерскую · %s" % format_number(price) if price > 0 else "Цена открытия недоступна"
	var open := workshop_style_button(offer_text,func(): workshop_action(panel,"open_choice" if selected >= 0 else "open",kind if selected >= 0 else 0,owned,price))
	open.name = "WorkshopOpen"
	open.set_meta("workshop_available",taps >= 1000 and price > 0 and balance >= price)
	set_workshop_price_button(open,"Открыть мастерскую",price,true)
	card.add_child(open)
	if taps < 1000 or (price > 0 and balance < price):
		var hint_text := "Для открытия: %s / 1 000 тапов" % format_number(taps) if taps < 1000 else "Не хватает %s монет" % format_number(price-balance)
		var hint: Label = label(hint_text,15,Color("#c5d3e2"))
		hint.name = "WorkshopUpcomingHint"
		card.add_child(hint)

func add_workshop_row(panel: VBoxContainer, rows: VBoxContainer, slot: int, level: int, kind: int, daily_per_level: float) -> void:
	var card := workshop_shell(rows)
	card.name = "WorkshopCard%d" % slot
	card.add_theme_constant_override("separation",7)

	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",12)
	card.add_child(heading)
	var card_art := workshop_picture(workshop_slot_art(kind),Vector2(0,141))
	card_art.name = "WorkshopCardArtwork"
	card_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_art.size_flags_stretch_ratio = 0.47
	heading.add_child(card_art)

	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation",6)
	heading.add_child(words)
	var caption := HBoxContainer.new()
	caption.add_theme_constant_override("separation",8)
	words.add_child(caption)
	var title := upgrade_heading(workshop_name(kind),27)
	title.name = "WorkshopName"
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.add_child(title)
	title.resized.connect(workshop_fit_title.bind(title))
	workshop_fit_title.call_deferred(title)
	var grade := label("Ур. %d / 5" % level,17,Color("#edf2fa"))
	grade.name = "WorkshopLevel"
	grade.autowrap_mode = TextServer.AUTOWRAP_OFF
	grade.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caption.add_child(grade)
	var steps := HBoxContainer.new()
	steps.name = "WorkshopLevelSteps"
	steps.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	steps.custom_minimum_size.x = 142
	steps.add_theme_constant_override("separation",4)
	words.add_child(steps)
	for step in range(5):
		var bar := Panel.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size.y = 16
		bar.add_theme_stylebox_override("panel",workshop_level_surface(step < level))
		steps.add_child(bar)
	var timing := HBoxContainer.new()
	timing.add_theme_constant_override("separation",8)
	words.add_child(timing)
	var cycle := label("—",14,Color("#f0f3f8"))
	cycle.name = "WorkshopRowCycle"
	cycle.autowrap_mode = TextServer.AUTOWRAP_OFF
	cycle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cycle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timing.add_child(cycle)
	var duration := label("Цикл: 24 ч",13,Color("#a8c4e0"))
	duration.autowrap_mode = TextServer.AUTOWRAP_OFF
	timing.add_child(duration)
	var meter := ProgressBar.new()
	meter.name = "WorkshopCycleMeter"
	meter.max_value = 86400
	meter.show_percentage = false
	meter.custom_minimum_size.y = 17
	meter.add_theme_stylebox_override("background",workshop_cycle_surface(false))
	meter.add_theme_stylebox_override("fill",workshop_cycle_surface(true))
	words.add_child(meter)
	add_workshop_divider(card,false)

	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override("separation",7)
	card.add_child(metrics)
	var current_income := workshop_metric(metrics,"Сейчас за сутки","WorkshopIncome")
	current_income.text = workshop_decimal(daily_per_level*level)
	var next_income := workshop_metric(metrics,"После улучшения","WorkshopNextIncome",level < 5)
	next_income.text = workshop_decimal(daily_per_level*(level+1)) if level < 5 else "Ур. 5/5"
	if level >= 5:
		next_income.add_theme_font_size_override("font_size",19)
	var gain := workshop_metric(metrics,"За сутки","WorkshopIncomeGain",false)
	gain.get_parent().name = "WorkshopGainMetric"
	gain.text = "+" + workshop_decimal(daily_per_level) if level < 5 else workshop_decimal(daily_per_level*level)
	gain.add_theme_color_override("font_color",Color("#42e1ca"))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",6)
	card.add_child(actions)
	var collect := workshop_style_button("Забрать выручку",func(): workshop_action(panel,"collect",slot),"amber",16)
	collect.name = "WorkshopRowCollect"
	collect.autowrap_mode = TextServer.AUTOWRAP_WORD
	collect.disabled = true
	actions.add_child(collect)
	var revenue_shell := PanelContainer.new()
	revenue_shell.name = "WorkshopRevenue"
	revenue_shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	revenue_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var payout_style := upgrade_reference_surface("workshop").duplicate() as StyleBoxTexture
	payout_style.set_content_margin_all(4.0)
	revenue_shell.add_theme_stylebox_override("panel",payout_style)
	actions.add_child(revenue_shell)
	var revenue := VBoxContainer.new()
	revenue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	revenue.alignment = BoxContainer.ALIGNMENT_CENTER
	revenue.add_theme_constant_override("separation",0)
	revenue_shell.add_child(revenue)
	var revenue_caption := label("К сбору",17,Color.WHITE)
	revenue_caption.name = "WorkshopRevenueCaption"
	revenue_caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	revenue_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	revenue.add_child(revenue_caption)
	var revenue_line := HBoxContainer.new()
	revenue_line.alignment = BoxContainer.ALIGNMENT_CENTER
	revenue_line.add_theme_constant_override("separation",4)
	revenue_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	revenue.add_child(revenue_line)
	var payout_coin := price_currency_icon(true,21)
	payout_coin.name = "WorkshopRevenueCoin"
	payout_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	revenue_line.add_child(payout_coin)
	var earnings := label("—",26,Color("#42e1ca"))
	earnings.autowrap_mode = TextServer.AUTOWRAP_OFF
	earnings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	earnings.name = "WorkshopRowClaimable"
	revenue_line.add_child(earnings)
	# Size for a full level-five cycle, including a possible fractional carry.
	var max_amount := format_number(ceili(daily_per_level * 5.0))
	var amount_font := earnings.get_theme_font("font")
	var amount_font_size := earnings.get_theme_font_size("font_size")
	var max_amount_width := 0.0
	for digit in "0123456789":
		var sample := max_amount
		for i in range(sample.length()):
			if sample[i] != " ":
				sample[i] = digit
		max_amount_width = maxf(max_amount_width,amount_font.get_string_size(sample,HORIZONTAL_ALIGNMENT_LEFT,-1,amount_font_size).x)
	revenue_shell.custom_minimum_size.x = maxf(78.0,ceilf(max_amount_width + payout_coin.custom_minimum_size.x + 4.0 + 8.0))
	var parts := {"cycle":cycle,"meter":meter,"earnings":earnings,"collect":collect}
	if level < 5:
		var upgrade := workshop_style_button("Улучшить",func():
			var quote := int(card.get_meta("current_quote",0))
			if quote>0:
				workshop_action(panel,"upgrade",slot,level,quote),"bronze",16)
		upgrade.name = "WorkshopUpgrade"
		upgrade.autowrap_mode = TextServer.AUTOWRAP_WORD
		set_workshop_price_button(upgrade,"Улучшить",0)
		upgrade.disabled = true
		actions.add_child(upgrade)
		parts.upgrade = upgrade
	card.set_meta("parts",parts)

func set_workshop_price_button(button: Button, title: String, amount: int, inline := false) -> void:
	var centre := button.get_node_or_null("WorkshopButtonContent") as CenterContainer
	if centre == null:
		centre = CenterContainer.new()
		centre.name = "WorkshopButtonContent"
		centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(centre)
		centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for color_name in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color","font_hover_pressed_color","font_outline_color"]:
			button.add_theme_color_override(color_name,Color.TRANSPARENT)
		var content: BoxContainer = HBoxContainer.new() if inline else VBoxContainer.new()
		content.add_theme_constant_override("separation",7 if inline else 0)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		centre.add_child(content)
		var caption := upgrade_heading(title,16)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(caption)
		var price := upgrade_card_price(content,"—",true,16)
		price.price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price.coin.custom_minimum_size = Vector2(16,16)
		price.price.get_parent().mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.set_meta("WorkshopPrice",price)
	var parts: Dictionary = button.get_meta("WorkshopPrice")
	parts.price.text = format_number(amount) if amount > 0 else "—"
	parts.coin.visible = amount > 0
	centre.modulate.a = 0.60 if button.disabled else 1.0
	button.text = ("%s · %s" % [title,format_number(amount)]) if amount > 0 else "Цена недоступна"

func update_workshop_rows(panel: VBoxContainer) -> void:
	var data: Dictionary = panel.get_meta("latest",{})
	var rows: VBoxContainer = panel.get_meta("parts").rows
	var prices: Array = data.get("upgrade_prices",[])
	var pending: Dictionary = panel.get_meta("pending",{})
	var locked := bool(panel.get_meta("stale",true)) or bool(panel.get_meta("busy",false)) or not pending.is_empty()
	for transaction in rows.find_children("*","Button",true,false):
		if transaction.has_meta("workshop_available"):
			transaction.disabled = locked or not bool(transaction.get_meta("workshop_available"))
			var content := transaction.get_node_or_null("WorkshopButtonContent") as Control
			if content != null:
				content.modulate.a = 0.60 if transaction.disabled else 1.0
	for state in data.get("cycles",[]):
		var slot := int(state.slot)
		var card := rows.find_child("WorkshopCard%d" % slot,true,false)
		if card == null:
			continue
		var parts: Dictionary = card.get_meta("parts")
		var remaining := int(state.remaining_seconds)
		var claimable := int(state.claimable)
		var stopped := remaining <= 0
		parts.cycle.text = workshop_cycle_caption(remaining)
		parts.meter.value = 86400 - clampi(remaining,0,86400)
		var fill: StyleBoxFlat = parts.meter.get_theme_stylebox("fill")
		fill.bg_color = Color("#eaa323") if stopped else WORKSHOP_CYCLE_ACTIVE_FILL
		fill.border_color = Color("#ffd572") if stopped else WORKSHOP_CYCLE_ACTIVE_BORDER
		parts.cycle.add_theme_color_override("font_color",Color("#ffcf72") if stopped else Color("#eef3fc"))
		parts.earnings.text = format_number(claimable)
		var same_collection: bool = pending.get("p_action","") == "collect" and int(pending.get("p_slot",0)) == slot
		parts.collect.text = "Забираем…" if same_collection and panel.get_meta("busy",false) else (("Забрать и запустить" if claimable > 0 else "Запустить снова") if stopped else "Забрать выручку")
		parts.collect.disabled = locked or (not stopped and claimable <= 0)
		if parts.has("upgrade"):
			var price := int(prices[slot-1]) if slot > 0 and slot <= prices.size() else 0
			var can_buy := not locked and price > 0 and int(data.get("balance",0)) >= price
			parts.upgrade.disabled = not can_buy
			set_workshop_price_button(parts.upgrade,"Улучшить",price)
			card.set_meta("current_quote",price if can_buy else 0)

func workshop_cycle_caption(remaining: int) -> String:
	if remaining <= 0:
		return "Остановлено"
	var minutes := ceili(remaining/60.0)
	return "До остановки: %d ч %02d мин" % [floori(minutes/60.0),minutes%60]

func workshop_cycle_surface(filled: bool) -> StyleBoxFlat:
	return workshop_surface(WORKSHOP_CYCLE_ACTIVE_FILL if filled else Color("#1a293d"),WORKSHOP_CYCLE_ACTIVE_BORDER if filled else Color("#38516b"),5,0)

func workshop_level_surface(filled: bool) -> StyleBoxFlat:
	return workshop_surface(Color("#dca447") if filled else Color("#2a405a"),Color("#eac477") if filled else Color("#334e6b"),4,0)

func workshop_surface(fill: Color, edge: Color, radius: int, inset: int) -> StyleBoxFlat:
	var frame := NavigationArt.panel()
	frame.bg_color = fill
	frame.border_color = edge
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(radius)
	frame.set_content_margin_all(inset)
	return frame

func workshop_shell(parent: Control, featured: bool = false) -> VBoxContainer:
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel",upgrade_reference_surface("workshop").duplicate())
	var frame := shell.get_theme_stylebox("panel")
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		frame.set_content_margin(side,13 if featured else 11)
	parent.add_child(shell)
	TapReference.add_live_reflection(shell,15,0.60)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",9)
	shell.add_child(content)
	return content

const WORKSHOP_NAMES := ["Кузница","Водяная мельница","Столярная","Гончарная","Каменотёсная","Ткацкая","Бондарная","Литейная","Стеклодувная","Шорная","Часовая","Мозаичная"]

func workshop_name(slot: int) -> String:
	return WORKSHOP_NAMES[clampi(slot,1,WORKSHOP_NAMES.size())-1]

func workshop_slot_art(slot: int) -> AtlasTexture:
	var source := preload("res://assets/workshops/workshop-atlas-12.png")
	var size := source.get_size() / Vector2(4,3)
	var index := clampi(slot,1,12) - 1
	var tile := Vector2(index%4,floori(index/4.0))
	var art := AtlasTexture.new()
	art.atlas = source
	art.region = Rect2(tile*size + Vector2(3,3),size - Vector2(6,6))
	art.filter_clip = true
	return art

func workshop_picture(texture: Texture2D, minimum: Vector2) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.custom_minimum_size = minimum
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture

func workshop_amount(parent: Control, amount: String, points: int, supercoin: bool, centered: bool = true, suffix: String = "", icon_points: int = 0) -> Label:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER if centered else BoxContainer.ALIGNMENT_BEGIN
	parent.add_child(row)
	var icon_size := icon_points if icon_points > 0 else points
	var token := price_currency_icon(supercoin,icon_size)
	row.add_child(token)
	var value := label(amount,points,Color("#e2cef9") if supercoin else Color("#f5e1b5"))
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(value)
	if not suffix.is_empty():
		var small := label(suffix,16,Color("#c5d3e2"))
		small.autowrap_mode = TextServer.AUTOWRAP_OFF
		small.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(small)
	return value

func add_workshop_divider(parent: Control, vertical: bool) -> void:
	var separator: Separator = VSeparator.new() if vertical else HSeparator.new()
	var line := StyleBoxLine.new()
	line.vertical = vertical
	line.color = Color("#ad8d548f") if vertical else Color("#61819970")
	line.thickness = 1
	separator.add_theme_stylebox_override("separator",line)
	separator.add_theme_constant_override("separation",2)
	parent.add_child(separator)

func workshop_fit_title(title: Label) -> void:
	if not is_instance_valid(title) or title.size.x <= 0.0:
		return
	var point_size := 27
	while point_size > 13 and UI_FONT.get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x > title.size.x - 1.0:
		point_size -= 1
	if point_size != title.get_theme_font_size("font_size"):
		title.add_theme_font_size_override("font_size",point_size)

func workshop_metric(metrics: HBoxContainer, caption: String, key: String, coin: bool = true) -> Label:
	if metrics.get_child_count() > 0:
		add_workshop_divider(metrics,true)
	var shell := PanelContainer.new()
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var transparent := StyleBoxEmpty.new()
	transparent.set_content_margin_all(4)
	shell.add_theme_stylebox_override("panel",transparent)
	metrics.add_child(shell)
	var column := VBoxContainer.new()
	shell.add_child(column)
	var legend := label(caption,15,Color("#c5d3e2"))
	legend.autowrap_mode = TextServer.AUTOWRAP_OFF
	if key == "WorkshopDailyValue":
		legend.name = "WorkshopDailyCaption"
	column.add_child(legend)
	var amount: Label = workshop_amount(column,"—",23,true) if coin else label("—",23,Color("#f5e1b5"))
	if not coin:
		column.add_child(amount)
	amount.name = key
	return amount

func workshop_decimal(amount: float) -> String:
	return ("%.2f" % amount).replace(".",",")

func workshop_daily_income(data: Dictionary) -> float:
	return float(data.get("daily_numerator",0))/maxf(1.0,float(data.get("daily_denominator",60)))

func workshop_level_income(data: Dictionary, slot: int) -> float:
	var rates: Array = data.get("daily_base_numerators",[])
	if slot > 0 and slot <= rates.size():
		return float(rates[slot-1])/maxf(1.0,float(data.get("daily_denominator",60)))
	var total := 0
	for level in data.get("levels",[]):
		total += int(level)
	return workshop_daily_income(data)/float(total) if total > 0 else 5800.0/60.0

func forget_workshop_request(account: String, request: String) -> bool:
	var config := ConfigFile.new()
	if config.load("user://workshop_requests.cfg") != OK:
		return false
	var stored: Variant = config.get_value("requests",account,{})
	if stored is Dictionary and stored.is_empty():
		return true
	if not stored is Dictionary or str(stored.get("p_request","")) != request:
		return false
	config.erase_section_key("requests",account)
	return config.save("user://workshop_requests.cfg") == OK



func workshop_action(panel: VBoxContainer, action: String, slot: int = 0, expected: int = 0, price: int = 0) -> void:
	var account := str(online_client.user_id)
	if panel.get_meta("busy",false) or workshop_inflight.has(account) or account.is_empty() or account != personal_wallet_account_id or panel.get_meta("account","") != account:
		return
	var config := ConfigFile.new()
	config.load("user://workshop_requests.cfg")
	var payload: Dictionary = config.get_value("requests",account,{})
	if not payload.is_empty():
		panel.set_meta("pending",payload)
		update_workshop_rows(panel)
		workshop_status(panel)
		return
	if payload.is_empty() and panel.get_meta("stale",true):
		return
	if payload.is_empty():
		payload = {"p_action":action,"p_request":new_personal_request_uuid(),"p_slot":slot,"p_expected":expected,"p_quoted_price":price}
		config.set_value("requests",account,payload)
		if config.save("user://workshop_requests.cfg") != OK:
			set_workshop_activity(panel,"Не удалось сохранить запрос. Попробуй ещё раз.")
			return
	panel.set_meta("pending",payload)
	panel.set_meta("busy",true)
	panel.set_meta("revision",int(panel.get_meta("revision",0))+1)
	set_workshop_activity(panel,"")
	update_workshop_rows(panel)
	workshop_inflight[account] = payload.p_request
	var result: Dictionary = await online_client.call_rpc("game_personal_workshops_v3",payload)
	workshop_inflight.erase(account)
	var data: Dictionary = result.get("data") if result.get("data") is Dictionary else {}
	var confirmed: bool = result.get("ok",false) and data.get("enabled",false) and str(data.get("request","")) == str(payload.p_request)
	var rejected: bool = str(result.get("error_code","")) in ["22023","23514","28000"]
	if confirmed or rejected:
		forget_workshop_request(account,str(payload.p_request))
	if account != str(online_client.user_id) or account != personal_wallet_account_id:
		return
	if confirmed:
		if data.has("balance"):
			set_verified_personal_balance(int(data.balance))
			update_personal_wallet_hud()
		if data.has("super_balance"):
			read_confirmed_super_balance(data.super_balance,account)
		remember_workshop_status(account,data,true)
		if action in ["collect","legacy"]:
			play_reward_sound(int(data.get("amount",0)),bool(data.get("replayed",false)))
	if not is_instance_valid(panel) or not panel.is_inside_tree() or panel.is_queued_for_deletion():
		return
	panel.set_meta("busy",false)
	if confirmed or rejected:
		panel.set_meta("pending",{})
	if confirmed:
		render_workshop_state(panel,data)
		if action == "collect" and int(data.get("amount",0)) > 0:
			notify("+%s супермонет зачислено" % format_number(int(data.amount)))
	else:
		panel.set_meta("signature","")
		panel.set_meta("stale",true)
		update_workshop_rows(panel)
		await workshop_status(panel)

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
	var hire := workshop_style_button("Нанять менеджера",perform_personal_ordinary_manager_action.bind("hire"),"bronze",17)
	hire.name = "OrdinaryManagerHireButton"
	content.add_child(hire)
	var claim := workshop_style_button("Забрать доход",perform_personal_ordinary_manager_action.bind("claim"),"amber",17)
	claim.name = "OrdinaryManagerClaimButton"
	content.add_child(claim)
	var refresh_button := workshop_style_button("Проверить сервер",func(): refresh_personal_ordinary_manager_status(str(online_client.user_id)),"navy",17)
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
			reasons.append("До найма: ещё %s тапов." % format_number(remaining_taps))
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
	action_button.add_theme_font_override("font",UI_FONT)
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
	if is_instance_valid(settings_overlay) or is_instance_valid(tap_chest_window):
		return
	if is_instance_valid(rank_dialog):
		return
	if transfer_busy or not game_unlocked or paused_at > 0 or not is_instance_valid(tap_btn) or not tap_btn.is_inside_tree() or tap_btn.is_queued_for_deletion():
		return
	if viewport_position == Vector2.INF:
		var hit_transform := tap_btn.get_global_transform_with_canvas()
		viewport_position = tap_mouse_press_position
		if viewport_position == Vector2.INF or not Rect2(Vector2.ZERO, tap_btn.size).has_point(hit_transform.affine_inverse() * viewport_position):
			viewport_position = hit_transform * (tap_btn.size * 0.5)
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
	play_tap_sound()
	play_tap_haptic()
	var now_ms = Time.get_ticks_msec()
	combo = mini(50,combo+1) if now_ms-last_tap_ms < 700 else 1
	last_tap_ms = now_ms
	if is_instance_valid(tap_reference):
		tap_reference.combo_meter.register_press()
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
		tap_reference.show_tap_feedback(viewport_position,earned,critical)
		if is_instance_valid(tap_sparks):
			tap_sparks.burst(critical)

	refresh()

func server_power_reward(level: int) -> int:
	return TAP_PREVIEW_COINS + Economy.stepped_reward(level-1,10)

func tap_reward(server_combo: int = 0) -> int:
	if server_manager_income_active:
		var base_server := server_power_reward(upgrade_level("power"))
		@warning_ignore("integer_division")
		var combo_bonus := base_server * clampi(server_combo,0,50) / 100
		var boost_bonus := base_server if personal_server_boost_fresh and boost_until > Time.get_unix_time_from_system() else 0
		return base_server + combo_bonus + boost_bonus
	var base := Economy.tap_value(power)
	var amount := base + floori(base * combo / 100.0)
	return amount + base if int(Time.get_unix_time_from_system()) < boost_until else amount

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
	if server_manager_income_active and kind == "income" and personal_income_upgrade_fresh:
		return personal_income_upgrade_price * maxi(1,income_price_multiplier)
	var starting_level := 0 if kind in ["income","critical"] else 1
	return Economy.price(Economy.BASE_PRICES[kind], upgrade_level(kind) - starting_level)

func upgrade_available(kind: String) -> bool:
	if not UPGRADE_LIMITS.has(kind) or upgrade_level(kind) >= UPGRADE_LIMITS[kind] or upgrade_cost(kind) < 0:
		return false
	if server_manager_income_active and kind == "income":
		return personal_wallet_status == "server" and personal_wallet_balance_fresh and personal_income_upgrade_fresh and not personal_income_purchase_pending and personal_upgrade_account_current() and personal_wallet_balance >= upgrade_cost(kind)
	if server_manager_income_active and kind in ["energy", "regen", "power"]:
		return personal_wallet_status == "server" and personal_wallet_balance_fresh and personal_upgrade_levels_fresh and pending_upgrade_kind != kind and personal_upgrade_account_current() and personal_wallet_balance >= upgrade_cost(kind)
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
	if kind not in ["energy", "regen", "power"] or not server_manager_income_active:
		return
	if not personal_upgrade_account_current() or personal_wallet_status != "server" or not personal_wallet_balance_fresh or not personal_upgrade_levels_fresh:
		personal_wallet_status = "offline_active"
		personal_wallet_balance_fresh = false
		update_personal_wallet_hud()
		notify("Серверные данные не подтверждены; покупка отключена. Локальные монеты не списывались.")
		return
	if personal_upgrade_busy:
		notify("Дождитесь подтверждения покупки")
		return
	if upgrade_level(kind) >= UPGRADE_LIMITS[kind]:
		return
	if personal_wallet_balance < upgrade_cost(kind):
		notify("На серверном балансе недостаточно монет")
		return
	personal_upgrade_busy = true
	pending_upgrade_kind = kind
	refresh()
	await finish_personal_upgrade(account_id, kind, from_upgrades)
	if account_id == str(online_client.user_id) and account_id == personal_wallet_account_id:
		personal_upgrade_busy = false
		pending_upgrade_kind = ""
		refresh()

func finish_personal_upgrade(account_id: String, kind: String, from_upgrades: bool) -> void:
	var nonce := ensure_personal_upgrade_nonce(account_id, kind)
	var wallet_generation := personal_wallet_request_generation
	var response: Dictionary = await online_client.call_rpc("game_purchase_personal_energy_upgrade_v1", {"p_request": nonce, "p_upgrade": kind})
	if account_id != str(online_client.user_id) or account_id != personal_wallet_account_id:
		return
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
	if int(data.levels.get(kind, 0)) != int(data.get("level", -1)) or not apply_personal_energy_upgrade_levels(data.levels):
		personal_wallet_balance_fresh = false
		personal_upgrade_levels_fresh = false
		personal_wallet_status = "offline_active"
		update_personal_wallet_hud()
		refresh()
		return
	if kind == "power":
		clear_personal_upgrade_nonce(account_id,kind,nonce)
		if wallet_generation == personal_wallet_request_generation:
			set_verified_personal_balance(int(data.balance))
			personal_wallet_request_generation += 1
			personal_wallet_status_busy = false
			update_personal_wallet_hud()
		else:
			refresh_personal_wallet_status.call_deferred(account_id)
		refresh()
		return
	set_verified_personal_balance(int(data.balance))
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
	set_verified_personal_balance(int(energy_response.data.balance))
	clear_personal_upgrade_nonce(account_id, kind, nonce)
	update_personal_wallet_hud()
	if is_instance_valid(personal_upgrade_status_label):
		personal_upgrade_status_label.text = "Уровень и списание подтверждены сервером"
	if not from_upgrades:
		energy_page()
	refresh()

func purchase_personal_income_upgrade() -> void:
	if not upgrade_available("income"):
		return
	var account := str(online_client.user_id)
	var quoted_price := upgrade_cost("income")
	personal_income_purchase_pending = true
	refresh()
	while (personal_income_upgrade_busy or personal_income_upgrade_status_busy) and account == str(online_client.user_id):
		await get_tree().process_frame
	if account != str(online_client.user_id):
		return
	await perform_personal_income_upgrade_action("purchase",quoted_price)
	if account == str(online_client.user_id):
		personal_income_purchase_pending = false
		refresh()

func buy(kind: String, from_upgrades: bool = false):
	if kind == "critical" and personal_wallet_blocks_local_economy():
		await sync_critical_upgrade(true)
		return
	if server_manager_income_active and kind == "income":
		await purchase_personal_income_upgrade()
		return
	if server_manager_income_active and kind in ["energy", "regen", "power"]:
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
	play_reward_sound()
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
	play_reward_sound()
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
	play_reward_sound(maxi(0,reward)+maxi(0,super_reward))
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
		gift_notifications_enabled = bool(settings.get("gift_notifications",gift_notifications_enabled))
		text_chat_enabled = bool(settings.get("text_chat",text_chat_enabled))
		home_chat_collapsed = bool(settings.get("home_chat_collapsed",false))
		snow_enabled = bool(settings.get("snow_enabled",true))
		appearance_mode = GameAppearance.saved_mode(int(settings.get("appearance_mode",0)))
		appearance.mode = appearance_mode

func save_gameplay_settings():
	if VisualPreview.web():
		return
	var f = FileAccess.open(GAMEPLAY_SETTINGS,FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"daily_notifications":daily_notifications_enabled,"city_notifications":city_notifications_enabled,"gift_notifications":gift_notifications_enabled,"text_chat":text_chat_enabled,"home_chat_collapsed":home_chat_collapsed,"snow_enabled":snow_enabled,"appearance_mode":appearance_mode}))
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
	if is_instance_valid(reward_audio):
		reward_audio.volume_db = -80.0 if effects_volume == 0 else linear_to_db(effects_volume/100.0)-5.0
		if effects_volume == 0:
			reward_audio.stop()
	if is_instance_valid(click_audio):
		click_audio.volume_db = -80.0 if effects_volume == 0 else linear_to_db(effects_volume/100.0)-15.0
	if is_instance_valid(page_flip_audio):
		page_flip_audio.volume_db = interface_sound_volume_db()
		if effects_volume == 0:
			page_flip_audio.stop()
	if is_instance_valid(tap_audio):
		tap_audio.volume_db = -80.0 if effects_volume == 0 else linear_to_db(effects_volume/100.0)-14.0
		if effects_volume == 0:
			tap_audio.stop()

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
	if not sound_on and is_instance_valid(page_flip_audio):
		page_flip_audio.stop()
	if not sound_on and is_instance_valid(tap_audio):
		tap_audio.stop()
	if not sound_on and is_instance_valid(reward_audio):
		reward_audio.stop()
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
	for kind in upgrade_buttons:
		if is_instance_valid(upgrade_buttons[kind]):
			upgrade_buttons[kind].disabled = not upgrade_available(kind)
			if kind in ["power","energy","regen"]:
				upgrade_buttons[kind].text = "…" if kind == pending_upgrade_kind else "Улучшить"
	for kind in upgrade_card_values:
		var row: Dictionary = upgrade_card_values[kind]
		var level := upgrade_level(kind)
		var limit: int = UPGRADE_LIMITS[kind]
		row.description.text = upgrade_preview(kind)
		row.level.text = "Ур. %d / %d" % [level,limit]
		row.bar.value = level
		row.price.text = upgrade_price_text(kind)
		row.coin.visible = level < limit
	set_profile_balance(profile_balance_value,personal_wallet_display_text())
	set_profile_balance(profile_super_value,display_super_balance())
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
	update_profile_level_labels()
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
		boost_label.text = boost_status_text(remaining)
	if is_instance_valid(boost_timer_progress):
		var remaining := maxi(0,boost_until-int(Time.get_unix_time_from_system()))
		boost_timer_progress.value = remaining
		boost_timer_progress.visible = remaining > 0
	update_critical_upgrade_card()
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
	update_boost_buy_button()
	if is_instance_valid(manager_hire_button):
		manager_hire_button.disabled = personal_wallet_blocks_local_economy() or player_level() < 10 or coins < manager_hire_cost()
	if is_instance_valid(manager_training_button):
		manager_training_button.disabled = personal_wallet_blocks_local_economy() or managers == 0 or coins < manager_training_cost()

func refresh_development_purchase_buttons():
	for index in development_purchase_buttons:
		var purchase := development_purchase_buttons[index]
		var row: Dictionary = development_rows[index]
		var online := personal_wallet_blocks_local_economy()
		var known := not online or development_ready()
		var level := development_level(index)
		var cost := development_cost(index)
		var balance: int = personal_wallet_balance if online else coins
		var pending := development_pending.has(index)
		purchase.disabled = pending or not known or (online and not personal_wallet_balance_fresh) or level >= 10 or balance < cost
		purchase.text = "…" if pending else "Улучшить"
		row.bar.value = level
		row.coin.visible = known and level < 10
		row.level_label.text = "Ур. %d" % level if known else "Ур. —"
		row.amount.text = ("Максимум" if level >= 10 else format_number(cost)) if known else "—"
		if known:
			var rate := int(server_development.rates[index]) if online else Economy.development_rate(index,level)
			var shown_rate := rate if level >= 10 else Economy.development_rate(index,level+1) - rate
			row.income.text = "+" + compact_stat(shown_rate) + " " + "монет/ч"
		else:
			row.income.text = "Нет данных сервера"

func _process(delta):
	cloud_sync_clock += delta
	if cloud_sync_clock >= 10.0:
		cloud_sync_clock = 0.0
		call_deferred("refresh_daily_tasks_after_utc_rollover")
		if game_unlocked and not wizard_active and not transfer_busy and not cloud_conflict_deferred:
			call_deferred("sync_cloud_save")
	music_check_clock += delta
	if music_check_clock >= 0.3:
		music_check_clock = 0.0
		sync_music()
	if game_unlocked and not str(online_client.user_id).is_empty():
		personal_wallet_status_clock += delta
		var wallet_check_interval := 5.0 if personal_wallet_status in ["offline_active","offline_unknown"] else 30.0
		if personal_wallet_status_clock >= wallet_check_interval and not personal_wallet_status_busy:
			personal_wallet_status_clock = 0.0
			call_deferred("refresh_personal_wallet_status", str(online_client.user_id),true)
	if not game_unlocked or paused_at > 0 or wizard_active or transfer_busy or city.is_empty():
		return
	update_personal_income_upgrade_tick(delta)
	server_progress_clock += delta
	if server_progress_clock >= 15.0:
		server_progress_clock = 0.0
		refresh_server_city(true)
		sync_transfer_push.call_deferred()
		refresh_transfer_notices()
		refresh_owner_bulletins()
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

func handle_upgrade_slide(event: InputEvent) -> bool:
	var pointer := -2
	var point := Vector2.ZERO
	var phase := 0
	var canceled := false
	if event is InputEventScreenTouch:
		pointer = event.index
		point = event.position
		phase = 1 if event.pressed else 2
		canceled = event.canceled
	elif event is InputEventScreenDrag:
		pointer = event.index
		point = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		pointer = -1
		point = event.position
		phase = 1 if event.pressed else 2
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		pointer = -1
		point = event.position
	if pointer == -2:
		return false
	if phase == 1:
		if workshop_slide_pointer != -2 or not scroll_point_is_inside(point):
			return false
		if pointer >= 0 and not OS.has_feature("android") and (point.x <= 42 or point.x >= get_viewport_rect().size.x-42):
			return false
		upgrade_swipe_header = null
		if is_instance_valid(workshop_slide_frame) and workshop_slide_frame.is_visible_in_tree() and workshop_slide_frame.get_global_rect().has_point(point):
			# The nested workshop catalog owns swipes on its preview area.
			if not workshop_slide_frame.has_meta("flip"):
				return false
			workshop_slide_tracking = workshop_slide_frame
		else:
			var section_header: Control = task_fixed_header if current == 2 else upgrade_fixed_header
			if not is_instance_valid(section_header) or not section_header.is_visible_in_tree():
				return false
			workshop_slide_tracking = scroll_view
			upgrade_swipe_header = section_header
		workshop_slide_origin = point
		workshop_slide_pointer = pointer
		workshop_slide_horizontal = false
		return false
	if workshop_slide_pointer != pointer:
		return false
	var page_swipe := workshop_slide_tracking == scroll_view
	var task_swipe := page_swipe and current == 2
	var section_header: Control = task_fixed_header if task_swipe else upgrade_fixed_header
	var tab_index := int(quest_filter) if task_swipe else upgrade_tab_index
	var tab_count := QUEST_TAB_NAMES.size() if task_swipe else UPGRADE_TAB_NAMES.size()
	if not is_instance_valid(workshop_slide_tracking) or not workshop_slide_tracking.is_inside_tree() or (page_swipe and (not is_instance_valid(upgrade_swipe_header) or upgrade_swipe_header != section_header)) or (not page_swipe and workshop_slide_tracking != workshop_slide_frame):
		workshop_slide_pointer = -2
		return false
	var delta := point - workshop_slide_origin
	if not workshop_slide_horizontal and not canceled:
		if absf(delta.y) >= 14 and absf(delta.y) >= absf(delta.x)*0.8:
			workshop_slide_pointer = -2
			return false
		if absf(delta.x) >= 24 and absf(delta.y) < absf(delta.x)*0.65:
			workshop_slide_horizontal = true
			var moving: Control = body if page_swipe else workshop_slide_tracking.get_child(0) as Control
			if moving.has_meta("slide_tween"):
				var tween: Tween = moving.get_meta("slide_tween")
				tween.kill()
			if page_swipe:
				block_scroll_start_buttons(workshop_slide_origin)
			# The gesture owns this pointer now, not the vertical scroll.
			if pointer < 0:
				scroll_mouse_active = false
			else:
				scroll_touch_active = false
	var heading: Control = body if page_swipe else workshop_slide_tracking.get_child(0) as Control
	if phase == 2:
		workshop_slide_pointer = -2
		if not workshop_slide_horizontal:
			return false
		var direction := 1 if delta.x < 0.0 else -1
		var next_tab := tab_index + direction
		var should_flip := not canceled and absf(delta.x) >= 58 and absf(delta.y) < absf(delta.x)*0.8
		if page_swipe:
			restore_scroll_start_buttons.call_deferred()
			if should_flip and next_tab >= 0 and next_tab < tab_count:
				if task_swipe:
					switch_task_tab.call_deferred(next_tab)
				else:
					open_upgrade_tab.call_deferred(next_tab)
			else:
				should_flip = false
		elif should_flip:
			var flip: Callable = workshop_slide_tracking.get_meta("flip")
			flip.call_deferred(direction)
		if not should_flip:
			var tween := heading.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			heading.set_meta("slide_tween",tween)
			tween.tween_property(heading,"position:x",0.0,0.15)
		get_viewport().set_input_as_handled()
		return true
	if workshop_slide_horizontal:
		var move_x := delta.x
		if page_swipe and ((tab_index == 0 and move_x > 0) or (tab_index == tab_count-1 and move_x < 0)):
			move_x *= 0.2
		heading.position.x = clampf(move_x,-workshop_slide_tracking.size.x,workshop_slide_tracking.size.x)
		get_viewport().set_input_as_handled()
		return true
	return false

func _input(event):
	if is_instance_valid(get_node_or_null("OwnerConsole")) or is_instance_valid(get_node_or_null("PlayerCityRanking")):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		tap_mouse_press_position = event.position if event.pressed else Vector2.INF
	# The save picker owns all touches until its choice is resolved.
	if is_instance_valid(cloud_conflict_dialog):
		return
	# The modal chat shade must receive every touch itself; otherwise the
	# gameplay-level tap handler can reward touches that land under the chat.
	if is_instance_valid(chat_rules_layer):
		return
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
	if upgrade_tab_leaving and (event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag) and scroll_point_is_inside(event.position):
		get_viewport().set_input_as_handled()
		return
	if handle_upgrade_slide(event):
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
	var ranking := get_node_or_null("PlayerCityRanking")
	if is_instance_valid(ranking) and not ranking.is_queued_for_deletion():
		ranking.close_screen()
		return true
	var owner_console := get_node_or_null("OwnerConsole")
	if is_instance_valid(owner_console):
		owner_console.navigate_back()
		return true
	if is_instance_valid(chat_rules_layer):
		chat_rules_layer.queue_free()
		return true
	if is_instance_valid(tap_chest_window):
		close_tap_chest_window()
		return true
	if is_instance_valid(cloud_conflict_dialog):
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
		if is_instance_valid(fast_start):
			return fast_start.go_back()
		if wizard_step == 2 and is_instance_valid(wizard_city_page):
			if not wizard_loading:
				wizard_city_page.go_back()
			return true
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
		if current == 8 and page_back_action == profile_page:
			profile_page()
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

static func fit_desktop_rect(bounds: Rect2i, screens: Array[Rect2i]) -> Rect2i:
	if screens.is_empty() or not bounds.has_area():
		return bounds
	var target := screens[0]
	var overlap := 0
	for area in screens:
		var covered := bounds.intersection(area).get_area()
		if covered > overlap:
			overlap = covered
			target = area
	var fitted_size := bounds.size.min(target.size)
	var far_edge := target.end - fitted_size
	var fitted_position := bounds.position.clamp(target.position,far_edge)
	if overlap == 0:
		fitted_position = target.position + (target.size-fitted_size)/2
	return Rect2i(fitted_position,fitted_size)

func setup_desktop_window_layout() -> void:
	remember_desktop_window = true
	var layout := ConfigFile.new()
	if layout.load(DESKTOP_WINDOW_LAYOUT) == OK:
		var bounds: Variant = layout.get_value("window","client_rect",Rect2i())
		if bounds is Rect2i and bounds.size.x >= 240 and bounds.size.y >= 300:
			var primary := DisplayServer.get_primary_screen()
			var areas: Array[Rect2i] = [DisplayServer.screen_get_usable_rect(primary)]
			for index in DisplayServer.get_screen_count():
				if index != primary:
					areas.append(DisplayServer.screen_get_usable_rect(index))
			var fitted := fit_desktop_rect(bounds,areas)
			get_window().size = fitted.size
			get_window().position = fitted.position
			saved_desktop_rect = bounds
	var watch := Timer.new()
	watch.wait_time = 2.0
	watch.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(watch)
	watch.timeout.connect(save_desktop_window_layout)
	watch.start()

func save_desktop_window_layout() -> void:
	if not remember_desktop_window or get_window().mode != Window.MODE_WINDOWED:
		return
	var bounds := Rect2i(get_window().position,get_window().size)
	if bounds == saved_desktop_rect or bounds.size.x < 240 or bounds.size.y < 300:
		return
	var layout := ConfigFile.new()
	layout.set_value("window","client_rect",bounds)
	if layout.save(DESKTOP_WINDOW_LAYOUT) == OK:
		saved_desktop_rect = bounds

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_desktop_window_layout()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and OS.get_cmdline_user_args().has("--desktop-auto-update"):
		if game_unlocked and not city.is_empty() and not wizard_active and not transfer_busy:
			save_game()
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back_action()
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		music_foreground = false
		sync_music()
		save_audio_settings()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		music_foreground = true
		update_shared_hud_bounds.call_deferred()
		sync_music()
		sync_transfer_push.call_deferred()
		if game_unlocked and personal_wallet_status in ["offline_active","offline_unknown"]:
			refresh_personal_wallet_status.call_deferred(str(online_client.user_id),true)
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

func refresh_server_city(background: bool = false):
	if server_progress_busy or city.is_empty() or transfer_busy or wizard_active:
		return
	server_progress_busy = true
	var origin = city
	var result = await OnlineClient.request_rpc(online_client,"city_my_progress",{},true,background)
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
	if city_coming_soon():
		show_city_coming_soon()
		return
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

func push_cloud_save(payload: Dictionary, expected_revision: int, background: bool = false) -> Dictionary:
	var result: Dictionary = await OnlineClient.request_rpc(online_client,"game_save_sync",{"p_save":payload,"p_revision":expected_revision},true,background)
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
	register_window_sound(dialog)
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
	var pull: Dictionary = await OnlineClient.request_rpc(online_client,"game_save_sync",{"p_save":null,"p_revision":cloud_revision},true,not force)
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
		var seeded := await push_cloud_save(local_save,0,not force)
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
		var synced := await push_cloud_save(local_save, remote_revision,not force)
		cloud_sync_busy = false
		return synced.ok
	if remote_revision == cloud_revision:
		if not cloud_dirty:
			cloud_sync_warning_shown = false
			cloud_sync_busy = false
			return true
		var pushed := await push_cloud_save(local_save,cloud_revision,not force)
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
	f.store_string(JSON.stringify({"city":city,"city_archive":city_archive,"private_construction":ConstructionRules.pack(construction_state),"coins":coins,"super_coins":0 if legacy_super_retired else super_coins,"taps":taps,"earned_coins":earned_coins,"completed_tasks_total":completed_tasks_total,"player_level_rewarded":level_rewarded,"level_progress_start":level_progress_start,"contribution":contribution,"power":power,"capacity":capacity,"reserve_level":reserve_level,"energy":energy,"energy_refills":energy_refills,"regen":regen,"managers":managers,"stage":stage,"day":day,"daily_taps":daily_taps,"daily_spent":daily_spent,"daily_contributions":daily_contributions,"daily_invites":daily_invites,"daily_boosts":daily_boosts,"claimed":claimed,"music":music_on,"sound":sound_on,"buildings":buildings,"development_levels":development_levels,"building_funds":building_funds,"selected_building":selected_building,"achievements":achievements,"boost_until":boost_until,"nickname":nickname,"avatar_id":avatar_id,"manager_level":manager_level,"passive_upgrade_level":passive_upgrade_level,"milestones":milestones,"volume":volume,"earned_rank":earned_rank,"announced_rank":announced_rank,"total_spent":total_spent,"critical_level":critical_level,"critical_hits":critical_hits,"old_nickname":old_nickname,"renamed_at":renamed_at,"nickname_next_change_epoch":nickname_next_change_epoch,"weekly_taps":weekly_taps,"week_key":week_key,"weekly_claimed":weekly_claimed,"vibration":vibration,"daily_builds":daily_builds,"daily_reward_day":daily_reward_day,"last_saved":saved_at,"effects_enabled":effects_enabled,"owned_cosmetics":owned_cosmetics.keys(),"equipped_cosmetics":equipped_cosmetics}))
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
