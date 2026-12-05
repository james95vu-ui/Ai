extends Node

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

func _ready():
	if VisualPreview.active():
		return
	if FileAccess.file_exists(SESSION_GOOGLE):
		var f = FileAccess.open(SESSION_GOOGLE,FileAccess.READ)
		if f:
			var data = JSON.parse_string(f.get_as_text())
			if data is Dictionary:
				refresh_token = str(data.get("refresh_token",""))
				user_id = str(data.get("user_id",""))
	if user_id.is_empty() and not refresh_token.is_empty():
		var local_dir = DirAccess.open("user://")
		if local_dir:
			var saved_accounts: Array[String] = []
			for filename in local_dir.get_files():
				if not filename.begins_with("player_") or not filename.ends_with(".json") or filename.ends_with(".backup.json") or filename.ends_with(".tmp.json"):
					continue
				var candidate_id = filename.substr(7,filename.length()-12)
				if candidate_id.length() != 36 or not candidate_id.is_valid_filename():
					continue
				var save = FileAccess.open("user://"+filename,FileAccess.READ)
				if save == null:
					continue
				var saved_text = save.get_as_text()
				save.close()
				var saved_data = JSON.parse_string(saved_text)
				if saved_data is Dictionary and not str(saved_data.get("city","")).is_empty() and not str(saved_data.get("avatar_id","")).is_empty():
					saved_accounts.append(candidate_id)
			if saved_accounts.size() == 1:
				user_id = saved_accounts[0]

func failure(message: String) -> Dictionary:
	return {"ok":false,"error":message}

func call_api(path: String, payload: Dictionary, use_session: bool = false) -> Dictionary:
	if VisualPreview.active():
		return failure("Локальный предпросмотр: сервер отключён")
	var request = HTTPRequest.new()
	add_child(request)
	request.timeout = 12.0
	var headers = PackedStringArray(["apikey: "+KEY,"Content-Type: application/json"])
	if use_session and access != "":
		headers.append("Authorization: Bearer "+access)
	var code = request.request(BASE+path,headers,HTTPClient.METHOD_POST,JSON.stringify(payload))
	if code != OK:
		request.queue_free()
		return failure("Не удалось начать запрос")
	var response = await request.request_completed
	request.queue_free()
	if response[0] != HTTPRequest.RESULT_SUCCESS:
		return failure("Нет связи с сервером")
	var data = JSON.parse_string(response[3].get_string_from_utf8())
	if response[1] < 200 or response[1] >= 300:
		var message = "Ошибка сервера "+str(response[1])
		if data is Dictionary:
			message = str(data.get("message",data.get("msg",data.get("error_description",data.get("error",message)))))
		var voice_errors = {"account_required":"Для голосового чата войдите в аккаунт через Google.","city_membership_required":"Аккаунт не состоит в этом городе.","room_unavailable":"Голосовая комната недоступна.","restricted":"Доступ к чату ограничен.","voice_not_configured":"Голосовой сервер не настроен.","login_required":"Войдите в аккаунт повторно."}
		return failure(str(voice_errors.get(message,message)))
	return {"ok":true,"data":data}

func store_session(data: Variant) -> Dictionary:
	if not data is Dictionary or str(data.get("access_token","")) == "" or str(data.get("refresh_token","")) == "":
		return failure("Сервер не выдал сессию")
	var user = data.get("user",{})
	if not user is Dictionary or bool(user.get("is_anonymous",true)):
		return failure("Требуется аккаунт Google")
	var meta = user.get("app_metadata",{})
	if not meta is Dictionary or not ("google" in meta.get("providers",[]) or str(meta.get("provider","")) == "google"):
		return failure("Требуется аккаунт Google")
	var id = str(user.get("id",""))
	if id.length() != 36 or not id.is_valid_filename():
		return failure("Неверный профиль")
	user_id = id
	access = str(data["access_token"])
	refresh_token = str(data["refresh_token"])
	expires_at = int(Time.get_unix_time_from_system())+int(data.get("expires_in",3600))
	var f = FileAccess.open(SESSION_GOOGLE,FileAccess.WRITE)
	if f == null:
		return failure("Не удалось сохранить сессию")
	f.store_string(JSON.stringify({"refresh_token":refresh_token,"user_id":user_id}))
	f.flush()
	return {"ok":true}

func begin_google() -> Dictionary:
	if auth_busy:
		return failure("Подключение уже выполняется")
	if not Engine.has_singleton("CityVoice"):
		return failure("Для входа нужна Android-сборка")
	var bridge = Engine.get_singleton("CityVoice")
	bridge.takeGoogleCallback()
	var verifier = Crypto.new().generate_random_bytes(48).hex_encode()
	var challenge = Marshalls.raw_to_base64(verifier.sha256_buffer()).replace("+","-").replace("/","_").replace("=","")
	var f = FileAccess.open(PENDING,FileAccess.WRITE)
	if f == null:
		return failure("Не удалось начать вход")
	f.store_string(JSON.stringify({"verifier":verifier,"created":int(Time.get_unix_time_from_system())}))
	f.close()
	var url = BASE+"/auth/v1/authorize?provider=google&redirect_to="+REDIRECT.uri_encode()+"&code_challenge="+challenge+"&code_challenge_method=s256"
	if OS.shell_open(url) != OK:
		return failure("Не удалось открыть браузер")
	return {"ok":true}

func has_google_callback() -> bool:
	return Engine.has_singleton("CityVoice") and bool(Engine.get_singleton("CityVoice").hasGoogleCallback())

func finish_google() -> Dictionary:
	if auth_busy:
		return failure("Подключение уже выполняется")
	if not has_google_callback():
		return failure("Ожидается вход через Google")
	var callback = str(Engine.get_singleton("CityVoice").takeGoogleCallback())
	if not callback.begins_with("code:"):
		return failure("Вход отменён или отклонён. Попробуйте снова.")
	var f = FileAccess.open(PENDING,FileAccess.READ)
	if f == null:
		return failure("Начните вход заново")
	var pending = JSON.parse_string(f.get_as_text())
	f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PENDING))
	if not pending is Dictionary or int(Time.get_unix_time_from_system())-int(pending.get("created",0)) > 900:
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

func ensure_session() -> Dictionary:
	# Concurrent city, chat and tap requests share the same refresh operation.
	var deadline = Time.get_ticks_msec()+13000
	while auth_busy and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	if auth_busy:
		return failure("Подключение уже выполняется")
	if access != "" and user_id != "" and expires_at > int(Time.get_unix_time_from_system())+60:
		return {"ok":true}
	if user_id == "" and has_google_callback():
		return await finish_google()
	if refresh_token == "":
		return failure("Войдите через Google")
	auth_busy = true
	var result = await call_api("/auth/v1/token?grant_type=refresh_token",{"refresh_token":refresh_token})
	if result.ok:
		result = store_session(result.data)
	auth_busy = false
	return result

func call_rpc(name: String, payload: Dictionary = {}, authenticated: bool = true) -> Dictionary:
	if authenticated:
		var session = await ensure_session()
		if not session.ok:
			return session
	return await call_api("/rest/v1/rpc/"+name,payload,authenticated)

func voice_token(room_id: int) -> Dictionary:
	var session = await ensure_session()
	if not session.ok:
		return session
	return await call_api("/functions/v1/livekit-token",{"room_id":room_id},true)
