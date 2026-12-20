extends SceneTree

const ADMIN = preload("res://ui/admin_console.gd")
const ACCOUNT := "10000000-0000-4000-8000-000000000075"
const TARGET := "10000000-0000-4000-8000-000000000076"
class Fixture extends Node:
	var user_id := "10000000-0000-4000-8000-000000000075"
	var owner_access := false
	var writes: Array = []
	var rate_revision := 0
	var rate := {"min":30,"max":120,"minutes":20,"fee":5}
	func call_rpc(method: String, data: Dictionary = {}) -> Dictionary:
		await get_tree().process_frame
		match method:
			"game_is_owner": return {"ok":true,"data":owner_access}
			"game_owner_console_read_v1":
				match data.get("p_view"):
					"overview": return {"ok":true,"data":{"users":12846,"chat_reports":12,"coin_total":"24800000","super_total":"56430","city_total":"1204700","activity":[[1,5,4,6,9,15,12,16,19],[3,4,7,3,7,9,5,11,12]],"cities":[{"id":"grozny","name":"Грозный","points":"2000","budget":"55000"}]}}
					"search": return {"ok":true,"data":[{"player_id":"10000000-0000-4000-8000-000000000076","nickname":"Адам","city":"Аргун","rank":3}]}
					"player": return {"ok":true,"data":{"coins":"5000","super":"310","city_coins":"95.5","history":[{"kind":"tap","amount":"26","at":"2026-12-20T00:00:00Z"}],"transfers":[{"kind":"super_received","amount":100,"at":"2026-12-20T00:00:00Z"}]}}
			"game_owner_rule_state_v1":
				var key: String = data.get("p_key","")
				var defaults := {"limits":{"city_limit":1000,"city_hours":5,"gift_limit":1000,"gift_min":100},"rewards":{"daily_login":500,"daily_taps":3000,"daily_boost":750,"weekly_taps":12000,"gift":3000}}
				if key == "rate": return {"ok":true,"data":{"revision":rate_revision,"value":rate.duplicate()}}
				return {"ok":true,"data":{"revision":0,"value":defaults.get(key,{"open_price":10000,"upgrades":[2500,5625,10000,17500],"daily_numerator":4320})}}
			"game_owner_apply_rule_v1":
				writes.append([method,data])
				if data["p_expected"]!=rate_revision:
					return {"ok":true,"data":{"ok":false,"error":"revision_changed"}}
				rate_revision += 1
				rate = data["p_value"].duplicate()
				return {"ok":true,"data":{"ok":true}}
			"game_owner_publications_v1": return {"ok":true,"data":[]}
			"game_owner_publish_v1":
				writes.append([method,data])
				return {"ok":true,"data":{"ok":true,"id":2}}
			"game_owner_chat_reports": return {"ok":true,"data":[{"report_id":23,"author":"10000000-0000-4000-8000-000000000076","reason":"Проверка правил чата","body":"Тестовый пример сообщения","created_at":"2026-12-20T00:00:00Z"}]}
			"game_owner_audit": return {"ok":true,"data":[{"action":"chat_report_hidden","note":"Причина решения","created_at":"2026-12-20T00:00:00Z"}]}
			"game_city_super_exchange_status_v1": return {"ok":true,"data":{"rate":81,"fee_percent":5}}
			"game_public_settings": return {"ok":true,"data":{"events_enabled":true}}
			"game_owner_review_chat_report","game_owner_sanction","game_owner_set_setting","game_owner_action":
				writes.append([method,data])
				return {"ok":true,"data":true}
		return {"ok":false}

class Host extends Control:
	var requests := 0
	func new_personal_request_uuid() -> String:
		requests += 1
		return "20000000-0000-4000-8000-%012d" % requests

	const WORKSHOP_NAMES := ["Кузница","Водяная мельница","Столярная","Гончарная","Каменотёсная","Ткацкая","Бондарная","Литейная","Стеклодувная","Шорная","Часовая","Мозаичная"]
	func format_number(value: int) -> String:
		var digits := str(value)
		var grouped := ""
		for i in range(digits.length()):
			if i > 0 and (digits.length()-i)%3 == 0:
				grouped += " "
			grouped += digits[i]
		return grouped

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func settle() -> void:
	for _index in range(5):
		await process_frame

func capture(key: String) -> void:
	var folder := OS.get_environment("VOZ_QA_OUTPUT")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join("admin-"+key+".png"))

func run() -> void:
	var host := Host.new()
	root.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var api := Fixture.new()
	host.add_child(api)
	var admin := ADMIN.new()
	host.add_child(admin)
	admin.setup(host,api)
	await settle()
	if not check(not admin.allowed and admin.body.get_child_count() == 3,"No owner controls without server confirmation"):
		return
	admin.queue_free()
	await settle()
	api.owner_access = true
	admin = ADMIN.new()
	host.add_child(admin)
	admin.setup(host,api)
	await settle()
	if not check(admin.allowed and admin.overview_data.get("users") == 12846,"Overview uses the server; never the mockup values"):
		return
	for page in ["overview","players","reports","economy","rate","limits","rewards","cities","workshops","events","notices","server","audit"]:
		admin.open(page)
		await settle()
		if not check(admin.page == page and admin.body.get_child_count() >= 2,"Missing screen "+page):
			return
		if not check(admin.body.size.x <= admin.scroll.size.x + 0.1,"Horizontal overflow on "+page):
			return
		var expected := {"cities":"Грозный","workshops":"Кузница","audit":"Сообщение скрыто"}
		if expected.has(page):
			var found := false
			# The unfiltered view must render rows, not just keep the data in memory.
			for node in admin.body.find_children("*","",true,false):
				if (node is Label or node is Button) and expected[page] in node.text:
					found = true
					break
			if not check(found,"Unfiltered "+page+" must contain its real row"):
				return
		await capture(page)
	admin.open("players")
	await admin._search("Адам")
	await capture("players")
	admin._pick_player(admin.query_result[0])
	await settle()
	if not check(admin.selected_player.get("super") == "310","Search opens authoritative player balances"):
		return
	await capture("player")
	admin.open("reports")
	await settle()
	admin._open_report(admin.report_rows[0])
	await settle()
	if not check(admin.find_child("AdminSheetSpacer",true,false) != null,"Decision renders as a separate review sheet"):
		return
	await capture("decision")
	var reason := admin.find_child("AdminDecisionReason",true,false) as LineEdit
	reason.text = "Тестовое решение по жалобе"
	for button in admin.body.find_children("*","Button",true,false):
		if button.text == "Проверить решение":
			button.pressed.emit()
			break
	await settle()
	if not check(admin.page == "confirm" and api.writes.is_empty(),"Opening a review must not write"):
		return
	await capture("confirm")
	var apply := admin.find_child("AdminApply",true,false) as Button
	apply.pressed.emit()
	await settle()
	if not check(api.writes.size() == 1 and api.writes[0][0] == "game_owner_review_chat_report","One confirmation sends one owner mutation"):
		return
	admin._preview_change({"label":"Курс","after":"60–110"},"rate")
	await settle()
	apply = admin.find_child("AdminApply",true,false) as Button
	apply.pressed.emit()
	await settle()
	if not check(api.writes.size() == 1 and admin.drafts.has("rate"),"Economy drafts never change the live rules"):
		return
	admin.open("rate")
	await settle()
	if not check(admin._rule_values("rate").get("min") == 30,"Editor loads live rate settings"):
		return
	admin._rule_preview("rate","Курс",{"min":31,"max":120,"minutes":20,"fee":7},"30 / 5%","31 / 7%","rate")
	await settle()
	if not check(api.writes.size()==1,"Preview does not apply the rate"):
		return
	var rate_reason := admin.find_child("AdminConfirmReason",true,false) as LineEdit
	rate_reason.text = "Тест безопасного изменения курса"
	apply = admin.find_child("AdminApply",true,false) as Button
	apply.pressed.emit()
	await settle()
	if not check(api.writes.size()==2 and api.rate["fee"]==7 and admin._rule_values("rate").get("min")==31,
			"Confirmed rate uses the last revision and reloads the committed value"):
		return
	admin.open("notices")
	await settle()
	var compose := admin.find_child("AdminComposeNotice",true,false) as Button
	if not check(compose != null,"The notices page exposes a dedicated compose button"):
		return
	compose.pressed.emit()
	await settle()
	var text_box := admin.find_child("AdminNoticeBody",true,false) as TextEdit
	var audience := admin.find_child("AdminNoticeAudience",true,false) as OptionButton
	var review := admin.find_child("AdminNoticePreview",true,false) as Button
	if not check(text_box != null and audience != null and review != null and audience.selected == 0 and review.disabled,
			"Compose defaults to a private test and cannot preview an empty message"):
		return
	var long_notice := "Первая строка\nПроверяем уведомление с произвольным текстом."
	text_box.text = long_notice
	text_box.text_changed.emit()
	if not check(not review.disabled,"Valid text enables the preview"):
		return
	review.pressed.emit()
	await settle()
	if not check(admin.page == "confirm" and api.writes.size() == 2,"Preview never publishes"):
		return
	var request: String = admin.change.args.p_request
	admin.go_back()
	await settle()
	text_box = admin.find_child("AdminNoticeBody",true,false) as TextEdit
	if not check(text_box != null and text_box.text == long_notice,"Back preserves the typed text"):
		return
	review = admin.find_child("AdminNoticePreview",true,false) as Button
	review.pressed.emit()
	await settle()
	if not check(admin.change.args.p_request == request,"Unchanged draft keeps the same idempotency key"):
		return
	apply = admin.find_child("AdminApply",true,false) as Button
	if not check(apply.text == "Отправить себе тест","Confirmation clearly shows the recipient"):
		return
	apply.pressed.emit()
	apply.pressed.emit()
	await settle()
	if not check(api.writes.size() == 3 and api.writes.back()[0] == "game_owner_publish_v1","Publication writes once and only after confirmation"):
		return
	var payload: Dictionary = api.writes.back()[1].p_data
	if not check(payload.body == long_notice and payload.title == "Возрождение ЧР" and payload.audience == "test" and payload.channel == "in_game",
			"Server receives exact custom text for the owner only"):
		return
	compose = admin.find_child("AdminComposeNotice",true,false) as Button
	compose.pressed.emit()
	await settle()
	text_box = admin.find_child("AdminNoticeBody",true,false) as TextEdit
	if not check(text_box.text.is_empty(),"A successful send clears the draft"):
		return
	var city := admin.find_child("AdminNoticeCity",true,false) as OptionButton
	audience = admin.find_child("AdminNoticeAudience",true,false) as OptionButton
	review = admin.find_child("AdminNoticePreview",true,false) as Button
	text_box.text = "В городе началось событие."
	text_box.text_changed.emit()
	audience.select(2)
	audience.item_selected.emit(2)
	if not check(city.visible and review.disabled,"City announcements require an explicit city"):
		return
	city.select(1)
	city.item_selected.emit(1)
	review.pressed.emit()
	await settle()
	payload = admin.change.args.p_data
	if not check(payload.audience == "city" and payload.city_id == "grozny" and api.writes.size() == 3,
			"Preview shows the real city without publishing"):
		return
	admin.go_back()
	await settle()
	audience = admin.find_child("AdminNoticeAudience",true,false) as OptionButton
	audience.select(1)
	audience.item_selected.emit(1)
	review = admin.find_child("AdminNoticePreview",true,false) as Button
	review.pressed.emit()
	await settle()
	apply = admin.find_child("AdminApply",true,false) as Button
	payload = admin.change.args.p_data
	if not check(apply.text == "Отправить всем" and payload.audience == "all" and not payload.has("city_id") and api.writes.size() == 3,
			"Sending to everyone must be explicit; preview does not publish"):
		return
	api.user_id = TARGET
	await settle()
	if not check(not is_instance_valid(admin),"Changing accounts hides the owner console"):
		return
	print("PASS owner gate, 16 routes, player search, review, single confirmed RPC, drafts and account switch")
	quit()
