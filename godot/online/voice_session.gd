extends Node

# Single voice connection owned by the game, never by a transient screen.
const ROOM_IDS = {"achkhoy_martan":11,"argun":12,"grozny":13,"gudermes":14,"kurchaloy":15,"oyskhara":16,"sernovodskoye":17,"shali":18,"shatoy":19,"urus_martan":20}
var api: Node
var bridge: Object
var phase = "idle"
var error = ""
var room_city = ""
var serial = 0
var deadline = 0
var foreground = true
var clock = 0.0
var retry_city = ""
var connected_since = 0
var leave_error = ""

func configure(client: Node):
	api = client
	if Engine.has_singleton("CityVoice"):
		bridge = Engine.get_singleton("CityVoice")

func available() -> bool:
	return is_instance_valid(bridge)

func active() -> bool:
	return phase in ["token","joining","connecting","connected","reconnecting","disconnecting"]

func connected() -> bool:
	return phase == "connected" and available() and str(bridge.getVoiceState()) == "connected"

func join(city_id: String):
	if not available() or not foreground or active():
		return
	var room_id = int(ROOM_IDS.get(city_id,0))
	if room_id == 0:
		phase = "error"
		error = "Голосовая комната города не найдена"
		return
	serial += 1
	var attempt = serial
	room_city = city_id
	retry_city = city_id
	leave_error = ""
	connected_since = 0
	phase = "token"
	error = ""
	var response = await api.voice_token(room_id)
	if attempt != serial or not foreground or not is_inside_tree():
		return
	if not response.ok or not response.data is Dictionary:
		phase = "error"
		error = str(response.get("error","Не удалось подключиться"))
		room_city = ""
		return
	var url = str(response.data.get("url",""))
	var token = str(response.data.get("token",""))
	if not url.begins_with("wss://") or token.is_empty():
		phase = "error"
		error = "Неверные параметры голосовой комнаты"
		room_city = ""
		return
	phase = "joining"
	deadline = Time.get_ticks_msec()+25000
	bridge.joinRoom(url,token)

func leave(reason: String = ""):
	serial += 1
	error = reason
	leave_error = reason
	connected_since = 0
	room_city = ""
	if available() and (phase in ["joining","connecting","connected","reconnecting","disconnecting"] or str(bridge.getVoiceState()) in ["connecting","connected","reconnecting","disconnecting"]):
		phase = "disconnecting"
		deadline = Time.get_ticks_msec()+3000
		bridge.leaveRoom()
	else:
		phase = "error" if not reason.is_empty() else "idle"

func mic_enabled() -> bool:
	return connected() and bool(bridge.isMicEnabled())

func speaker_muted() -> bool:
	return connected() and bridge.has_method("isSpeakerMuted") and bool(bridge.isSpeakerMuted())

func mic_busy() -> bool:
	return connected() and bridge.has_method("isMicBusy") and bool(bridge.isMicBusy())

func speaker_busy() -> bool:
	return connected() and bridge.has_method("isSpeakerBusy") and bool(bridge.isSpeakerBusy())

func toggle_mic():
	if not connected() or mic_busy():
		return
	if not mic_enabled() and not bool(bridge.hasMicPermission()):
		bridge.requestMicPermission()
		return
	bridge.setMicEnabled(not mic_enabled())

func toggle_speaker():
	if connected() and not speaker_busy() and bridge.has_method("setVoiceSpeakerMuted"):
		bridge.setVoiceSpeakerMuted(not speaker_muted())

func participants() -> int:
	return int(bridge.getParticipantCount()) if connected() else 0

func speaking_count() -> int:
	if connected() and bridge.has_method("getSpeakingCount"):
		return clampi(int(bridge.getSpeakingCount()),0,participants())
	return 0

func duration_seconds() -> int:
	return maxi(0,int((Time.get_ticks_msec()-connected_since)/1000.0)) if connected_since > 0 else 0

func _process(delta):
	clock += delta
	if clock < 0.15 or not available():
		return
	clock = 0.0
	var native = str(bridge.getVoiceState())
	if phase == "disconnecting":
		if native in ["idle","error"]:
			phase = "error" if not leave_error.is_empty() else "idle"
		elif Time.get_ticks_msec() >= deadline:
			bridge.leaveRoom()
			deadline = Time.get_ticks_msec()+3000
		return
	if phase in ["joining","connecting"]:
		if native == "connected":
			phase = "connected"
			connected_since = Time.get_ticks_msec()
		elif native == "connecting":
			phase = "connecting"
		elif native == "error":
			phase = "error"
			error = "Не удалось подключиться к голосовой комнате"
			room_city = ""
		if phase in ["joining","connecting"] and Time.get_ticks_msec() >= deadline:
			leave("Время подключения истекло. Попробуйте снова.")
	elif phase == "connected" and native == "reconnecting":
		phase = "reconnecting"
		deadline = Time.get_ticks_msec()+30000
	elif phase == "reconnecting":
		if native == "connected":
			phase = "connected"
		elif native in ["error","idle","disconnecting"]:
			leave("Голосовая связь прервана. Подключитесь снова.")
		elif Time.get_ticks_msec() >= deadline:
			leave("Не удалось восстановить связь. Подключитесь снова.")
	elif phase == "connected" and native != "connected":
		leave("Голосовая связь прервана. Подключитесь снова.")

func _notification(what):
	if what == NOTIFICATION_APPLICATION_PAUSED:
		foreground = false
		leave()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		foreground = true

func _exit_tree():
	leave()
