extends Node

const BASE = "https://nrvciropjgzdgvhbpukv.supabase.co"
const KEY = "sb_publishable_MLBA_fGmPAXxf33gU8W6kA__A6zrgI6"
const SESSION = "user://online_session.json"
var access = ""
var refresh_token = ""
var expires_at = 0
var auth_busy = false

func _ready():
	if FileAccess.file_exists(SESSION):
		var f = FileAccess.open(SESSION,FileAccess.READ)
		if f:
			var data = JSON.parse_string(f.get_as_text())
			if data is Dictionary:
				refresh_token = str(data.get("refresh_token",""))

func failure(message: String) -> Dictionary:
	return {"ok":false,"error":message}

func call_api(path: String, payload: Dictionary, use_session: bool = false) -> Dictionary:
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
		var voice_errors = {"account_required":"Для голосового чата войдите в аккаунт через email, гостевой вход не подходит.","city_membership_required":"Аккаунт не состоит в этом городе.","room_unavailable":"Голосовая комната недоступна.","restricted":"Доступ к чату ограничен.","voice_not_configured":"Голосовой сервер не настроен.","login_required":"Войдите в аккаунт повторно."}
		return failure(str(voice_errors.get(message,message)))
	return {"ok":true,"data":data}

func store_session(data: Variant) -> Dictionary:
	if not data is Dictionary or str(data.get("access_token","")) == "" or str(data.get("refresh_token","")) == "":
		return failure("Сервер не выдал сессию")
	access = str(data["access_token"])
	refresh_token = str(data["refresh_token"])
	expires_at = int(Time.get_unix_time_from_system())+int(data.get("expires_in",3600))
	var f = FileAccess.open(SESSION,FileAccess.WRITE)
	if f == null:
		return failure("Не удалось сохранить сессию")
	f.store_string(JSON.stringify({"refresh_token":refresh_token}))
	f.flush()
	return {"ok":true}

func ensure_session(create_guest: bool = false) -> Dictionary:
	if access != "" and expires_at > int(Time.get_unix_time_from_system())+60:
		return {"ok":true}
	if auth_busy:
		return failure("Подключение уже выполняется")
	if refresh_token == "" and not create_guest:
		return failure("Сначала войдите в онлайн-режим")
	auth_busy = true
	var result: Dictionary
	if refresh_token != "":
		result = await call_api("/auth/v1/token?grant_type=refresh_token",{"refresh_token":refresh_token})
	else:
		result = await call_api("/auth/v1/signup",{"data":{}})
	if result.ok:
		result = store_session(result.data)
	auth_busy = false
	return result

func send_code(email: String) -> Dictionary:
	return await call_api("/auth/v1/otp",{"email":email,"create_user":false})

func verify_code(email: String, code: String) -> Dictionary:
	if auth_busy:
		return failure("Подключение уже выполняется")
	auth_busy = true
	var result = await call_api("/auth/v1/verify",{"email":email,"token":code,"type":"email"})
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
