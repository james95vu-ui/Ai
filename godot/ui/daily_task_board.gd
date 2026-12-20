extends RefCounted

const HUNTER := preload("res://assets/ui/mini_game_tasks/quest-hunter.webp")
const TOWER := preload("res://assets/ui/mini_game_tasks/quest-tower.webp")
const IVORY := Color("#fff1d2")
const GOLD := Color("#f6cb76")
const GREEN := Color("#b2e68e")

const FINISH := preload("res://assets/ui/mini_game_tasks/daily-panels.svg")
const HERO_REGION := Rect2(0,0,512,225)
const HEADER_REGION := Rect2(0,228,512,83)
const ROW_REGION := Rect2(0,312,512,55)
const BUTTON_REGION := Rect2(0,371,512,65)

static func glazed(region: Rect2, slice: float, padding: float, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = FINISH
	style.region_rect = region
	style.modulate_color = tint
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		style.set_texture_margin(side,slice)
		style.set_content_margin(side,padding)
	return style

static func daily_surface(is_claimable: bool) -> StyleBoxTexture:
	return glazed(ROW_REGION,14,9,Color("#ffe6bd") if is_claimable else Color.WHITE)

static func ornament(host: Control) -> Control:
	var strip := HBoxContainer.new()
	strip.custom_minimum_size.x = 53
	strip.add_theme_constant_override("separation",4)
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(30,2)
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.color = Color("#997748")
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(rule)
	var gem: Label = host.label("◆",11,Color("#e2b566"))
	gem.autowrap_mode = TextServer.AUTOWRAP_OFF
	strip.add_child(gem)
	return strip

static func surface(fill: Color, edge: Color, radius: int, margin: int) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = fill
	panel.border_color = edge
	panel.set_corner_radius_all(radius)
	panel.set_border_width_all(2)
	panel.set_content_margin_all(margin)
	return panel

static func pill(host: Control, message: String, fill: Color, border: Color, color: Color, font_size: int) -> PanelContainer:
	var badge := PanelContainer.new()
	var background := surface(fill,border,10,5)
	background.content_margin_left = 10
	background.content_margin_right = 10
	badge.add_theme_stylebox_override("panel",background)
	var title: Label = host.label(message,font_size,color)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	badge.add_child(title)
	return badge

static func queue_header(host: Control, completed: int, available: int) -> Control:
	var panel := PanelContainer.new()
	panel.name = "MiniGameQueueHeader"
	panel.add_theme_stylebox_override("panel",host.task_panel_style(false,false))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",9)
	panel.add_child(stack)
	var row := HBoxContainer.new()
	stack.add_child(row)
	var title: Label = host.upgrade_heading("Мини-игры дня",24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	if available == 0:
		return panel
	var total := pill(host,"%d из %d" % [completed, available],Color("#121e2c"),Color("#58687b"),IVORY,17)
	row.add_child(total)
	var track := HBoxContainer.new()
	track.alignment = BoxContainer.ALIGNMENT_CENTER
	track.add_theme_constant_override("separation",7)
	stack.add_child(track)
	for i in range(available):
		if i > 0:
			var line := ColorRect.new()
			line.custom_minimum_size = Vector2(102,3)
			line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.color = Color("#d0ab63") if i <= completed else Color("#76818d")
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			track.add_child(line)
		var done := i < completed
		var marker := pill(host,"✓" if done else str(i+1),Color("#213b2d") if done else Color("#101d2c"),
				Color("#9bd873") if done else Color("#e0c58c"),GREEN if done else IVORY,17)
		track.add_child(marker)
	return panel

static func hero(host: Control, node_name: String, title: String, objective: String,
		progress: int, amount: String, action_text: String, action: Callable, prior_paid: bool, show_locked_claim: bool = false) -> PanelContainer:
	var shell := PanelContainer.new()
	shell.name = node_name
	var frame: StyleBox = host.task_panel_style(progress >= 1,false)
	shell.add_theme_stylebox_override("panel",frame)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",10)
	shell.add_child(content)
	if prior_paid:
		var notice: PanelContainer = host.claimed_reward_badge("✓ Награда получена")
		notice.name = "MiniGamePreviousPaid"
		notice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		content.add_child(notice)
	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation",9)
	content.add_child(hero_row)
	var text_column := VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_column.add_theme_constant_override("separation",9)
	hero_row.add_child(text_column)
	var caption: Label = host.upgrade_heading(title,32)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_color_override("font_color",IVORY)
	text_column.add_child(caption)
	var detail: Label = host.label(objective,19,Color("#dce4ef"))
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text_column.add_child(detail)
	var progress_badge := pill(host,"%d / 1" % progress,Color("#244532") if progress == 1 else Color("#101c2a"),
			Color("#80b96f") if progress == 1 else Color("#738397"),GREEN if progress == 1 else IVORY,19)
	progress_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	text_column.add_child(progress_badge)
	var reward_row := HBoxContainer.new()
	reward_row.add_theme_constant_override("separation",6)
	text_column.add_child(reward_row)
	reward_row.add_child(host.resource_icon("res://assets/redesign/icons/coin.svg",Vector2(29,29)))
	var reward: Label = host.label("+%s монет" % amount,23,GOLD)
	reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	reward.autowrap_mode = TextServer.AUTOWRAP_OFF
	reward_row.add_child(reward)
	var art := TextureRect.new()
	art.name = "MiniGameHeroArt"
	art.texture = HUNTER if node_name == "CoinHunterTask" else TOWER
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(256,228)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_row.add_child(art)
	var button: Button = host.button(action_text,action,57,23)
	button.name = node_name + "Action"
	button.add_theme_constant_override("outline_size",0)
	button.add_theme_stylebox_override("normal",glazed(BUTTON_REGION,16,10))
	button.add_theme_stylebox_override("hover",glazed(BUTTON_REGION,16,10,Color("#fff1cc")))
	button.add_theme_stylebox_override("pressed",glazed(BUTTON_REGION,16,10,Color("#e8bf83")))
	button.add_theme_stylebox_override("focus",surface(Color.TRANSPARENT,Color("#fff3c9"),12,9))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,Color("#231800"))
	if show_locked_claim:
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation",8)
		content.add_child(actions)
		actions.add_child(button)
		var claim: Button = host.workshop_style_button("Получить",func(): pass,"upgrade",18)
		claim.name = "MiniGameClaimLocked"
		claim.disabled = true
		actions.add_child(claim)
	else:
		content.add_child(button)
	return shell
