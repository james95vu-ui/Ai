extends Node

signal request_activity_changed(active: int)
var _active_api_requests := 0

const BASE = "https://nrvciropjgzdgvhbpukv.supabase.co"
const KEY = "sb_publishable_MLBA_fGmPAXxf33gU8W6kA__A6zrgI6"

var access = ""
var refresh_token = ""
var expires_at = 0
var auth_busy = false
var user_id = ""
const REDIRECT = "vozrozhdenie://auth/callback"
const PENDING = "user://google_pkce.json"
const SESSION_GOOGLE = "user://google_session.json"
const WindowsCallback := preload("res://online/windows_oauth_callback.gd")
var windows_callback: WindowsCallback
var _tap_transport := preload("res://online/tap_http_transport.gd").new()

static func valid_account_id(id: String) -> bool:
	var parts := id.split("-")
	var lengths := [8,4,4,4,12]
	if parts.size() != lengths.size():
		return false
	for i in range(parts.size()):
		if parts[i].length() != lengths[i] or not parts[i].is_valid_hex_number(false):
			return false
		if parts[i].begins_with("+"):
			return false
	return true

func _ready():
	if VisualPreview.active():
		return
	if FileAccess.file_exists(SESSION_GOOGLE):
		var f = FileAccess.open(SESSION_GOOGLE,FileAccess.READ)
		if f:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			if data is Dictionary:
				var cached_token = data.get("refresh_token")
				refresh_token = cached_token if cached_token is String else ""
				var cached_id := str(data.get("user_id",""))
				if not refresh_token.is_empty() and valid_account_id(cached_id):
					user_id = cached_id

func failure(message: String) -> Dictionary:
	return {"ok":false,"error":message}

static func request_rpc(client: Node, name: String, payload: Dictionary = {}, authenticated: bool = true, background: bool = false) -> Dictionary:
	if background and client.has_method("call_background_rpc"):
		return await client.call_background_rpc(name,payload,authenticated)
	if authenticated:
		return await client.call_rpc(name,payload)
	return await client.call_rpc(name,payload,false)

func call_background_rpc(name: String, payload: Dictionary = {}, authenticated: bool = true) -> Dictionary:
	return await call_rpc(name,payload,authenticated,false)

func call_api(path: String, payload: Dictionary, use_session: bool = false, show_activity: bool = true) -> Dictionary:
	if VisualPreview.active():
		return failure("Локальный предпросмотр: сервер отключён")
	if use_session and access.is_empty():
		return failure("Войдите в аккаунт повторно.")
	if not show_activity:
		return await _perform_api(path,payload,use_session)
	_active_api_requests += 1
	request_activity_changed.emit(_active_api_requests)
	var result := await _perform_api(path,payload,use_session)
	_active_api_requests -= 1
	request_activity_changed.emit(_active_api_requests)
	return result

func _perform_api(path: String, payload: Dictionary, use_session: bool) -> Dictionary:
	var headers = PackedStringArray(["apikey: "+KEY,"Content-Type: application/json"])
	if use_session and access != "":
		headers.append("Authorization: Bearer "+access)
	var response_status: int
	var response_bytes: PackedByteArray
	var body := JSON.stringify(payload)
	var tap_path: bool = path in ["/rest/v1/rpc/city_record_confirmed_tap_v3", "/rest/v1/rpc/city_record_confirmed_taps_v4"] and use_session and not OS.has_feature("web")
	var native_result: Dictionary = {}
	if tap_path:
		native_result = await _tap_transport.post(get_tree(), BASE.trim_prefix("https://"), 443, TLSOptions.client(), path, headers, body, 4000)
	if not native_result.is_empty():
		response_status = native_result.status
		response_bytes = native_result.body
	else:
		# Only the two tap RPCs above may retry here: the exact same request IDs
		# make replay safe even if the server handled a POST whose reply was lost.
		if tap_path:
			headers.append("Connection: close")
		var request = HTTPRequest.new()
		add_child(request)
		request.timeout = 5.0 if tap_path else 12.0
		request.body_size_limit = 2 * 1024 * 1024
		request.max_redirects = 0
		var code = request.request(BASE+path,headers,HTTPClient.METHOD_POST,body)
		if code != OK:
			request.queue_free()
			return failure("Не удалось начать запрос")
		var response = await request.request_completed
		request.queue_free()
		if response[0] != HTTPRequest.RESULT_SUCCESS:
			return failure("Нет связи с сервером")
		response_status = response[1]
		response_bytes = response[3]
	var data = JSON.parse_string(response_bytes.get_string_from_utf8())
	if response_status < 200 or response_status >= 300:
		if response_status == 401 and use_session and headers.has("Authorization: Bearer "+access):
			access = ""
		var message = "Ошибка сервера "+str(response_status)
		if data is Dictionary:
			message = str(data.get("message",data.get("msg",data.get("error_description",data.get("error",message)))))
		var failure_result: Dictionary = failure(message)
		failure_result["http_status"] = int(response_status)
		if data is Dictionary:
			failure_result["error_code"] = str(data.get("code",""))
		return failure_result
	return {"ok":true,"data":data}

func store_session(data: Variant, expected_user_id: String = "") -> Dictionary:
	if not data is Dictionary or str(data.get("access_token","")) == "" or str(data.get("refresh_token","")) == "":
		return failure("Сервер не выдал сессию")
	var user = data.get("user",{})
	if not user is Dictionary or bool(user.get("is_anonymous",true)):
		return failure("Требуется аккаунт Google")
	var meta = user.get("app_metadata")
	if not meta is Dictionary:
		return failure("Требуется аккаунт Google")
	var providers = meta.get("providers")
	if meta.get("provider") != "google" and not (providers is Array and "google" in providers):
		return failure("Требуется аккаунт Google")
	var id = str(user.get("id",""))
	if not valid_account_id(id):
		return failure("Неверный профиль")
	if not expected_user_id.is_empty() and id != expected_user_id:
		return failure("Сессия принадлежит другому аккаунту. Войдите повторно.")
	user_id = id
	access = str(data["access_token"])
	refresh_token = str(data["refresh_token"])
	expires_at = Time.get_ticks_msec()+int(data.get("expires_in",3600))*1000
	var pending_path := SESSION_GOOGLE + ".tmp"
	var f = FileAccess.open(pending_path,FileAccess.WRITE)
	if f == null:
		return failure("Не удалось сохранить сессию")
	f.store_string(JSON.stringify({"refresh_token":refresh_token,"user_id":user_id}))
	f.flush()
	var write_error := f.get_error()
	f.close()
	if write_error != OK or DirAccess.rename_absolute(pending_path, SESSION_GOOGLE) != OK:
		return failure("Не удалось сохранить сессию")
	return {"ok":true}

func begin_google() -> Dictionary:
	if VisualPreview.active():
		return failure("Локальный предпросмотр: сервер отключён")
	if auth_busy:
		return failure("Подключение уже выполняется")
	var redirect := REDIRECT
	if Engine.has_singleton("CityVoice"):
		Engine.get_singleton("CityVoice").takeGoogleCallback()
	elif OS.get_name() == "Windows":
		if windows_callback == null:
			windows_callback = WindowsCallback.new()
		if windows_callback.server.is_listening():
			return failure("Завершите вход в браузере или дождитесь окончания попытки.")
		if windows_callback.start() != OK:
			return failure("Не удалось открыть локальный адрес входа. Закройте другие окна игры и попробуйте снова.")
		redirect = WindowsCallback.REDIRECT
	else:
		return failure("Вход доступен в Android-сборке или Godot на Windows.")
	var verifier = Crypto.new().generate_random_bytes(48).hex_encode()
	var challenge = Marshalls.raw_to_base64(verifier.sha256_buffer()).replace("+","-").replace("/","_").replace("=","")
	var f = FileAccess.open(PENDING,FileAccess.WRITE)
	if f == null:
		stop_windows_callback()
		return failure("Не удалось начать вход")
	f.store_string(JSON.stringify({"verifier":verifier,"created":int(Time.get_unix_time_from_system())}))
	f.flush()
	var write_error := f.get_error()
	f.close()
	if write_error != OK:
		stop_windows_callback()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PENDING))
		return failure("Не удалось сохранить данные входа")
	var url = BASE+"/auth/v1/authorize?provider=google&redirect_to="+redirect.uri_encode()+"&code_challenge="+challenge+"&code_challenge_method=s256"
	if OS.shell_open(url) != OK:
		stop_windows_callback()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PENDING))
		return failure("Не удалось открыть браузер")
	return {"ok":true}

func clear_local_google_session() -> bool:
	# Leave account saves alone. Only forget the credentials on this device.
	if auth_busy:
		return false
	for path in [PENDING, SESSION_GOOGLE + ".tmp", SESSION_GOOGLE]:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			return false
	stop_windows_callback()
	windows_callback = null
	if Engine.has_singleton("CityVoice"):
		Engine.get_singleton("CityVoice").takeGoogleCallback()
	access = ""
	refresh_token = ""
	expires_at = 0
	user_id = ""
	return true

func stop_windows_callback() -> void:
	if windows_callback != null:
		windows_callback.stop()

func has_google_callback() -> bool:
	if VisualPreview.active():
		return false
	if Engine.has_singleton("CityVoice"):
		return bool(Engine.get_singleton("CityVoice").hasGoogleCallback())
	if windows_callback == null:
		return false
	windows_callback.poll()
	return windows_callback.result != ""

func finish_google() -> Dictionary:
	if auth_busy:
		return failure("Подключение уже выполняется")
	if not has_google_callback():
		return failure("Ожидается вход через Google")
	var callback := str(Engine.get_singleton("CityVoice").takeGoogleCallback()) if Engine.has_singleton("CityVoice") else windows_callback.take_result()
	if callback == "error:expired":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PENDING))
		return failure("Время входа истекло. Нажмите «Войти через Google» ещё раз.")
	if not callback.begins_with("code:"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PENDING))
		return failure("Вход отменён или отклонён. Попробуйте снова.")
	var f = FileAccess.open(PENDING,FileAccess.READ)
	if f == null:
		return failure("Начните вход заново")
	var pending = JSON.parse_string(f.get_as_text())
	f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PENDING))
	if not pending is Dictionary or not (pending.get("created") is float or pending.get("created") is int):
		return failure("Начните вход заново")
	var age := int(Time.get_unix_time_from_system())-int(pending["created"])
	if age < 0 or age > 900:
		return failure("Время входа истекло")
	var verifier = str(pending.get("verifier",""))
	if verifier.length() != 96:
		return failure("Начните вход заново")
	auth_busy = true
	var result = await call_api("/auth/v1/token?grant_type=pkce",{"auth_code":callback.substr(5),"code_verifier":verifier})
	if result.ok:
		result = store_session(result.data)
	auth_busy = false
	return result

func ensure_session(prefer_google_callback: bool = false, show_activity: bool = true) -> Dictionary:
	# Concurrent city, chat and tap requests share the same refresh operation.
	var deadline = Time.get_ticks_msec()+13000
	while auth_busy and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	if auth_busy:
		return failure("Подключение уже выполняется")
	if prefer_google_callback and has_google_callback():
		return await finish_google()
	if access != "" and user_id != "" and expires_at > Time.get_ticks_msec()+60000:
		return {"ok":true}
	if user_id == "" and has_google_callback():
		return await finish_google()
	if refresh_token == "":
		return failure("Войдите через Google")
	auth_busy = true
	var result = await call_api("/auth/v1/token?grant_type=refresh_token",{"refresh_token":refresh_token},false,show_activity)
	if result.ok:
		result = store_session(result.data,user_id)
	auth_busy = false
	return result

func call_rpc(name: String, payload: Dictionary = {}, authenticated: bool = true, show_activity: bool = true) -> Dictionary:
	# Taps and periodic income settlement should not flash the foreground loader.
	if name in ["city_record_confirmed_tap_v3","city_record_confirmed_taps_v4"] or (name.begins_with("game_personal_income_upgrade_action_") and payload.get("p_action") == "settle"):
		show_activity = false
	if authenticated:
		var session = await ensure_session(false,show_activity)
		if not session.ok:
			return session
	return await call_api("/rest/v1/rpc/"+name,payload,authenticated,show_activity)
