extends VBoxContainer

const FONT = preload("res://ui/visual_refresh/fonts/RussoOne-Regular.ttf")
const IVORY := Color("#f5f3eb")
const GOLD := Color("#efcb85")
const MUTED := Color("#bfcac0")

var game: Node
var status := Label.new()
var progress := ProgressBar.new()
var claim_button: Button
var secondary_button: Button
var status_retry_attempts := 0
var busy := false
var receipt_card := PanelContainer.new()
var amount := Label.new()
var wallet := Label.new()
var heading := Label.new()
var note := Label.new()
var receipt_shown := false
var art := preload("res://ui/tap_chest_art.gd").new()

static func surface(fill: Color, stroke: Color, radius: int, margin := 0) -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = fill
	frame.border_color = stroke
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(radius)
	frame.set_content_margin_all(margin)
	return frame

func display(host: Control) -> Control:
	var overlay := Control.new()
	overlay.name = "TapChestWindow"
	overlay.z_index = 114
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var blur := ColorRect.new()
	var effect := ShaderMaterial.new()
	effect.shader = preload("res://ui/shop_backdrop_blur.gdshader")
	effect.set_shader_parameter("blur_lod", 3.0)
	blur.material = effect
	blur.set_meta("appearance_modal_blur",3.0)
	overlay.add_child(blur)
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color("#07101ba6")
	dim.set_meta("appearance_modal_dim",dim.color)
	overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.name = "ChestWindowPanel"
	panel.set_meta("appearance_modal_panel",true)
	var frame := surface(Color("#202b25f7"),Color("#a29776"),28,27)
	frame.shadow_color = Color("#0d1612be")
	frame.shadow_size = 12
	panel.add_theme_stylebox_override("panel",frame)
	center.add_child(panel)
	preload("res://ui/tap_reference.gd").add_live_reflection(panel,frame.corner_radius_top_left,0.48)
	var resize := func():
		panel.custom_minimum_size.x = clampf(overlay.size.x - 60.0,260.0,552.0)
	overlay.resized.connect(resize)
	resize.call()

	name = "PersonalChestPage"
	game = host
	panel.add_child(self)
	return overlay

func _ready() -> void:
	var sheet := Theme.new()
	sheet.default_font = FONT
	sheet.default_font_size = 21
	theme = sheet
	add_theme_constant_override("separation",13)

	var title_row := HBoxContainer.new()
	add_child(title_row)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	set_caption(heading,"Сундук за тапы",28,IVORY)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_row.add_child(heading)
	var close := Button.new()
	close.text = "×"
	close.accessibility_name = "Закрыть окно"
	close.custom_minimum_size = Vector2(49,46)
	style_button(close,false)
	title_row.add_child(close)
	close.pressed.connect(game.close_tap_chest_window)
	close.grab_focus()

	var line := HSeparator.new()
	var brass := StyleBoxLine.new()
	brass.color = Color("#8d8263")
	brass.thickness = 2
	line.add_theme_stylebox_override("separator",brass)
	add_child(line)
	add_child(art)

	receipt_card.add_theme_stylebox_override("panel",surface(Color("#132722"),Color("#827457"),17,16))
	add_child(receipt_card)
	var receipt := VBoxContainer.new()
	receipt_card.add_child(receipt)
	var caption := Label.new()
	set_caption(caption,"НАГРАДА ЗАЧИСЛЕНА",18,MUTED)
	receipt.add_child(caption)
	amount.name = "TapChestRewardAmount"
	set_caption(amount,"",42,GOLD)
	receipt.add_child(amount)
	set_caption(wallet,"",18,IVORY)
	receipt.add_child(wallet)
	receipt_card.hide()

	set_caption(status,"",24,IVORY)
	add_child(status)
	progress.max_value = 1000
	progress.show_percentage = false
	progress.custom_minimum_size.y = 13
	progress.add_theme_stylebox_override("background",surface(Color("#121f1a"),Color("#657366"),8))
	progress.add_theme_stylebox_override("fill",surface(Color("#d1a256"),Color("#f5d490"),8))
	add_child(progress)
	set_caption(note,"",18,GOLD)
	add_child(note)
	note.hide()
	claim_button = Button.new()
	claim_button.name = "OpenTapChestButton"
	style_button(claim_button,true)
	claim_button.custom_minimum_size.y = 65
	claim_button.pressed.connect(fetch.bind(true))
	add_child(claim_button)
	secondary_button = Button.new()
	secondary_button.text = "Готово"
	secondary_button.custom_minimum_size.y = 51
	style_button(secondary_button,true)
	secondary_button.pressed.connect(game.close_tap_chest_window)
	add_child(secondary_button)
	secondary_button.hide()
	draw_status()
	fetch.call_deferred(false)

func set_caption(label: Label, value: String, points: int, tint: Color) -> void:
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",tint)

func style_button(button: Button, primary: bool) -> void:
	var border := Color("#d4ae68") if primary else Color("#8d8263")
	button.add_theme_stylebox_override("normal",surface(Color("#bf8a43") if primary else Color("#20302a"),border,14,9))
	button.add_theme_stylebox_override("hover",surface(Color("#f0c476") if primary else Color("#32433a"),Color("#ebd29e"),14,9))
	button.add_theme_stylebox_override("pressed",surface(Color("#a97332") if primary else Color("#263b30"),border,14,9))
	button.add_theme_stylebox_override("disabled",surface(Color("#29332a"),Color("#5e6455"),14,9))
	var focus := surface(Color.TRANSPARENT,Color("#fff1c8"),14)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus",focus)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,Color("#211600") if primary else IVORY)
	button.add_theme_color_override("font_disabled_color",Color("#a4ada1"))

func draw_status(notice: String = "") -> void:
	var account := str(game.online_client.user_id)
	var data: Dictionary = game.tap_chest_data if account == game.tap_chest_account else {}
	var count: int = game.tap_chest_progress()
	var pending: bool = not game.pending_tap_chest_nonce(account).is_empty()
	progress.value = maxi(0,count)
	claim_button.disabled = busy or (count < 1000 and not pending)
	claim_button.text = "Повторить открытие" if pending else "Открыть сундук"
	secondary_button.disabled = busy
	if data.is_empty():
		status.text = "Проверяем прогресс…" if busy else "Прогресс пока недоступен."
	elif data.get("next_reward") == null:
		status.text = "У вас высшее звание."
	else:
		status.text = "%s / 1 000 тапов\nНаграда: %s монет" % [game.format_number(count),game.format_number(int(data.next_reward))]
	note.text = notice
	note.visible = not notice.is_empty()

func show_receipt(result: Dictionary) -> void:
	receipt_shown = true
	heading.text = "Сундук открыт"
	amount.text = "+" + game.format_number(int(result.reward_coins))
	wallet.text = "Баланс: %s монет" % game.compact_stat(int(result.wallet_balance))
	status.hide()
	note.hide()
	progress.hide()
	receipt_card.show()
	claim_button.hide()
	secondary_button.show()
	secondary_button.grab_focus()

func fetch(claim: bool) -> void:
	if busy or receipt_shown:
		return
	busy = true
	draw_status()
	var animated: bool = game.effects_enabled
	if claim:
		claim_button.text = "Открываем…"
		if animated:
			art.press()
	if not claim and not game.server_manager_income_active:
		await game.refresh_personal_wallet_status()
		if not is_inside_tree() or is_queued_for_deletion():
			return
	var result: Dictionary = await game.fetch_tap_chest(claim)
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if bool(result.get("opened",false)):
		await art.reveal(animated)
		if not is_inside_tree() or is_queued_for_deletion():
			return
		busy = false
		show_receipt(result)
		# The next cycle is already confirmed, even while the receipt is visible.
		progress.value = maxi(0,game.tap_chest_progress())
		secondary_button.disabled = false
		return
	busy = false
	var notice := ""
	if result.is_empty() and not game.server_manager_income_active and game.personal_wallet_status == "local":
		notice = "Для этого аккаунта ещё не подключён серверный кошелёк."
	elif result.is_empty():
		notice = "Не удалось получить ответ сундука. Попробуй ещё раз." if claim else ("Проверяем связь…" if status_retry_attempts < 3 else "Нет ответа от сервера. Открой сундук позже.")
	draw_status(notice)
	if not claim and result.is_empty() and status_retry_attempts < 3:
		status_retry_attempts += 1
		get_tree().create_timer(4.0 * status_retry_attempts).timeout.connect(fetch.bind(false),CONNECT_ONE_SHOT)
