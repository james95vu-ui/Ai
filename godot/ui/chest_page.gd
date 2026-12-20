extends VBoxContainer

const VisualPreview = preload("res://tools/visual_preview.gd")
const PlayerRanks = preload("res://ui/player_ranks.gd")
const GOLD := Color("#f0c77c")
const LIGHT := Color("#d0e3ef")
const TEAL := Color("#65ded1")

var game: Node
var busy := false
var server_mode := ""
var balance := 0
var total_opened := 0
var remaining_seconds := -1
var elapsed_since_status := 0.0
var pending_nonce := ""
var pending_nonce_account := ""
var wallet_label: Label
var cooldown_label: Label
var status_label: Label
var reward_rank_label: Label
var open_button: Button

func _ready() -> void:
	add_theme_constant_override("separation", 12)
	var title := _label("Сундук наград", 30, GOLD)
	add_child(title)
	var intro := _label("Сундук открывается раз в 4 часа. Награда зачисляется на серверный личный баланс.", 16, LIGHT)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(intro)
	reward_rank_label = _label("Server-earned reward rank: waiting for verified status",15,LIGHT)
	reward_rank_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(reward_rank_label)
	wallet_label = _label("Серверный баланс: —", 20, TEAL)
	add_child(wallet_label)
	cooldown_label = _label("До следующего открытия: проверяем…", 18, LIGHT)
	add_child(cooldown_label)
	var panel := PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#0d1a2b")
	panel_style.border_color = Color("#277f83")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(14)
	panel_style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.custom_minimum_size.y = 118
	add_child(panel)
	status_label = _label("Подключаемся к серверу сундуков…", 16, LIGHT)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(status_label)
	open_button = Button.new()
	open_button.name = "OpenChestButton"
	open_button.text = "Открыть сундук"
	open_button.custom_minimum_size.y = 58
	open_button.add_theme_font_size_override("font_size", 19)
	open_button.pressed.connect(open_chest)
	add_child(open_button)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	add_child(actions)
	var refresh_button := Button.new()
	refresh_button.name = "RefreshChestButton"
	refresh_button.text = "Проверить статус"
	refresh_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refresh_button.pressed.connect(refresh_status)
	actions.add_child(refresh_button)
	var back_button := Button.new()
	back_button.name = "BackChestButton"
	back_button.text = "Назад"
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_button.pressed.connect(game.show_screen.bind(2))
	actions.add_child(back_button)
	call_deferred("refresh_status")

func _process(delta: float) -> void:
	if remaining_seconds > 0:
		elapsed_since_status += delta
		remaining_seconds = maxi(0, remaining_seconds - int(elapsed_since_status))
		elapsed_since_status = fmod(elapsed_since_status, 1.0)
		_update_countdown()
	_update_button()

func _label(text: String, size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = text
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	return result

func _first_row(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	if value is Array and not value.is_empty() and value[0] is Dictionary:
		return value[0]
	return {}

func refresh_status() -> void:
	if busy or not is_inside_tree():
		return
	busy = true
	var status_account := str(game.online_client.user_id)
	server_mode = "bigint" if game.server_manager_income_active else "legacy"
	_update_button()
	var method := "game_personal_chest_status_v1" if server_mode == "bigint" else "game_chest_status"
	var response: Dictionary = await game.online_client.call_rpc(method)
	if not is_inside_tree():
		return
	busy = false
	if str(game.online_client.user_id) != status_account:
		return
	if server_mode == "bigint" and not game.server_manager_income_active:
		return
	if not response.get("ok", false):
		remaining_seconds = -1
		status_label.text = "Не удалось получить статус сундука. Проверьте сеть и повторите запрос."
		_update_button()
		return
	var data := _first_row(response.get("data"))
	if data.is_empty():
		remaining_seconds = -1
		status_label.text = "Сервер вернул пустой ответ. Локальное начисление не выполнялось."
		_update_button()
		return
	if server_mode == "bigint":
		if not bool(data.get("enabled", false)):
			remaining_seconds = -1
			status_label.text = "Серверный личный кошелёк недоступен. Переподключитесь; старый кошелёк не используется."
			_update_button()
			return
		if not data.has("attained_rank_index") or not data.has("reward_multiplier") or not data.has("reward_source") or not data.has("chest_reward_min") or not data.has("chest_reward_max"):
			remaining_seconds = -1
			status_label.text = "Ranked chest status is incomplete; no local reward is available. Refresh when connected."
			_update_button()
			return
		var earned_rank := clampi(int(data.attained_rank_index),0,10)
		var reward_multiplier := clampi(int(data.reward_multiplier),1,11)
		reward_rank_label.text = "Server-earned %s · ×%d · chest prize %s–%s coins" % [PlayerRanks.NAMES[earned_rank],reward_multiplier,game.format_number(int(data.chest_reward_min)),game.format_number(int(data.chest_reward_max))]
		balance = int(data.get("wallet_balance", balance))
		game.remember_server_manager_income_activation(true)
		status_label.text = "Источник наград: bigint-кошелёк этого аккаунта. Открыто сундуков: %d." % int(data.get("total_opened", 0))
	else:
		balance = int(data.get("wallet_coins", balance))
		status_label.text = "Совместимый серверный сундук. Открыто сундуков: %d." % int(data.get("total_opened", 0))
	total_opened = int(data.get("total_opened", total_opened))
	remaining_seconds = maxi(0, int(data.get("remaining_seconds", 0)))
	elapsed_since_status = 0.0
	wallet_label.text = ("Личный bigint-баланс: " if server_mode == "bigint" else "Старый серверный баланс: ") + game.format_number(balance)
	_update_countdown()
	_update_button()

func _update_countdown() -> void:
	if remaining_seconds < 0:
		cooldown_label.text = "До следующего открытия: неизвестно"
	elif remaining_seconds == 0:
		cooldown_label.text = "Сундук готов к открытию"
	else:
		var hours := remaining_seconds / 3600
		var minutes := (remaining_seconds % 3600 + 59) / 60
		cooldown_label.text = "До следующего открытия: %d ч %d мин" % [hours, minutes]

func _update_button() -> void:
	if not is_instance_valid(open_button):
		return
	open_button.disabled = busy or remaining_seconds < 0 or remaining_seconds > 0
	if busy:
		open_button.text = "Запрос к серверу…"
	elif remaining_seconds > 0:
		open_button.text = "Сундук перезаряжается"
	else:
		open_button.text = "Открыть сундук"

func chest_nonce() -> String:
	var account_id := str(game.online_client.user_id)
	if pending_nonce_account != account_id:
		pending_nonce = ""
		pending_nonce_account = account_id
	if pending_nonce.is_empty() and not VisualPreview.active() and not account_id.is_empty():
		var config := ConfigFile.new()
		if config.load("user://personal_chest_nonce.cfg") == OK:
			pending_nonce = str(config.get_value("accounts", account_id, ""))
	if pending_nonce.is_empty():
		var bytes := Crypto.new().generate_random_bytes(16)
		bytes[6] = (bytes[6] & 15) | 64
		bytes[8] = (bytes[8] & 63) | 128
		var hex := bytes.hex_encode()
		pending_nonce = "%s-%s-%s-%s-%s" % [hex.substr(0,8),hex.substr(8,4),hex.substr(12,4),hex.substr(16,4),hex.substr(20)]
	_save_nonce(pending_nonce)
	return pending_nonce

func _save_nonce(value: String) -> void:
	if VisualPreview.active():
		return
	var account_id := str(game.online_client.user_id)
	if account_id.is_empty():
		return
	var config := ConfigFile.new()
	config.load("user://personal_chest_nonce.cfg")
	config.set_value("accounts", account_id, value)
	config.save("user://personal_chest_nonce.cfg")

func open_chest() -> void:
	if busy or remaining_seconds != 0:
		return
	busy = true
	_update_button()
	var request_account := str(game.online_client.user_id)
	var request_id := chest_nonce() if server_mode == "bigint" else ""
	var rpc_name := "game_personal_open_chest_v1" if server_mode == "bigint" else "game_open_chest"
	var payload := {"p_request": request_id} if server_mode == "bigint" else {}
	var response: Dictionary = await game.online_client.call_rpc(rpc_name, payload)
	if not is_inside_tree():
		return
	busy = false
	if str(game.online_client.user_id) != request_account:
		return
	if not response.get("ok", false):
		remaining_seconds = -1
		status_label.text = "Неизвестен результат открытия. Награда не начисляется локально; повторите запрос."
		_update_button()
		return
	var data := _first_row(response.get("data"))
	if data.is_empty():
		remaining_seconds = -1
		status_label.text = "Пустой ответ сервера. Награда не начисляется локально."
		_update_button()
		return
	if server_mode == "bigint":
		if not bool(data.get("enabled", false)):
			remaining_seconds = -1
			status_label.text = "Серверный кошелёк недоступен. Старый кошелёк не используется."
			_update_button()
			return
		if not bool(data.get("opened", false)):
			remaining_seconds = maxi(0, int(data.get("remaining_seconds", -1)))
			balance = int(data.get("wallet_balance", balance))
			status_label.text = "Сервер отказал: сундук ещё перезаряжается."
			_update_countdown()
			_update_button()
			return
		balance = int(data.get("wallet_balance", balance))
		game.remember_server_manager_income_activation(true)
		pending_nonce = ""
		_save_nonce("")
	else:
		balance = int(data.get("wallet_coins", balance))
	total_opened = int(data.get("total_opened", total_opened + 1))
	if server_mode == "bigint" and data.has("reward_rank_index") and data.has("reward_multiplier"):
		var earned_rank := clampi(int(data.reward_rank_index),0,10)
		reward_rank_label.text = "Server-earned %s · ×%d · paid %s (base %s)" % [PlayerRanks.NAMES[earned_rank],int(data.reward_multiplier),game.format_number(int(data.get("reward_coins",0))),game.format_number(int(data.get("base_reward_coins",0)))]
	remaining_seconds = maxi(0, int(data.get("remaining_seconds", 14400)))
	elapsed_since_status = 0.0
	wallet_label.text = ("Личный bigint-баланс: " if server_mode == "bigint" else "Старый серверный баланс: ") + game.format_number(balance)
	status_label.text = "Сундук открыт: +%s личных монет. Это серверное начисление." % game.format_number(int(data.get("reward_coins", 0)))
	_update_countdown()
	_update_button()
