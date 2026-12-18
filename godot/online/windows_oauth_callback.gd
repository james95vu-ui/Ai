extends RefCounted
## Windows browser OAuth return. Loopback-only; Supabase PKCE verifies the actual code.
const HOST := "127.0.0.1"
const PORT := 38765
const CALLBACK_PATH := "/vozrozhdenie/auth/callback"
const REDIRECT := "http://127.0.0.1:38765/vozrozhdenie/auth/callback"
const MAX_HEADER := 8192
const REQUEST_TIMEOUT_MS := 2500
const LOGIN_TIMEOUT_MS := 180000

var server := TCPServer.new()
var peer: StreamPeerTCP
var request := PackedByteArray()
var result := ""
var expires_at := 0
var peer_expires_at := 0

func start() -> Error:
	stop()
	result = ""
	var status := server.listen(PORT,HOST)
	if status == OK:
		expires_at = Time.get_ticks_msec() + LOGIN_TIMEOUT_MS
	return status

func stop() -> void:
	if peer != null:
		peer.disconnect_from_host()
		peer = null
	server.stop()
	request.clear()
	expires_at = 0

func take_result() -> String:
	var value := result
	result = ""
	return value

func poll() -> void:
	if not server.is_listening():
		return
	var now := Time.get_ticks_msec()
	if now >= expires_at:
		stop()
		result = "error:expired"
		return
	if peer == null:
		if not server.is_connection_available():
			return
		peer = server.take_connection()
		if peer == null:
			return
		peer.set_no_delay(true)
		peer_expires_at = now + REQUEST_TIMEOUT_MS
		request.clear()
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or now >= peer_expires_at:
		drop_peer()
		return
	var count := peer.get_available_bytes()
	if count == 0:
		return
	if count + request.size() > MAX_HEADER:
		respond(false)
		drop_peer()
		return
	var chunk := peer.get_data(count)
	if chunk[0] != OK:
		drop_peer()
		return
	request.append_array(chunk[1])
	var header := request.get_string_from_utf8()
	if header.find("\r\n\r\n") < 0:
		return
	var callback := parse_request(header)
	respond(callback != "")
	drop_peer()
	if callback != "":
		stop()
		result = callback

func drop_peer() -> void:
	if peer != null:
		peer.disconnect_from_host()
		peer = null
	request.clear()

func respond(ok: bool) -> void:
	if peer == null:
		return
	var body := "Ответ получен. Вернитесь в игру." if ok else "Этот адрес используется только для возврата в игру."
	var status := "200 OK" if ok else "404 Not Found"
	var content := body.to_utf8_buffer()
	var head := ("HTTP/1.1 %s\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nX-Content-Type-Options: nosniff\r\n\r\n" % [status,content.size()]).to_utf8_buffer()
	head.append_array(content)
	peer.put_partial_data(head)

static func parse_request(header: String) -> String:
	var end := header.find("\r\n\r\n")
	if end < 0 or end > MAX_HEADER:
		return ""
	var lines := header.substr(0,end).split("\r\n")
	if lines.is_empty():
		return ""
	var line := lines[0].split(" ")
	if line.size() != 3 or line[0] != "GET" or line[2] not in ["HTTP/1.0","HTTP/1.1"]:
		return ""
	var host_found := false
	for i in range(1,lines.size()):
		if not lines[i].to_lower().begins_with("host:"):
			continue
		if host_found or lines[i].substr(5).strip_edges() != "%s:%d" % [HOST,PORT]:
			return ""
		host_found = true
	if not host_found:
		return ""
	var target := line[1].split("?",true,1)
	if target.size() != 2 or target[0] != CALLBACK_PATH:
		return ""
	var code := ""
	var has_error := false
	for pair in target[1].split("&",false):
		var kv := pair.split("=",true,1)
		if kv.size() != 2:
			continue
		if kv[0] == "code":
			if not code.is_empty():
				return ""
			code = kv[1].uri_decode()
			if not valid_code(code):
				return ""
		elif kv[0] == "error":
			has_error = not kv[1].is_empty()
	if code != "" and not has_error:
		return "code:"+code
	return "error:denied" if has_error and code.is_empty() else ""

static func valid_code(code: String) -> bool:
	if code.length() < 12 or code.length() > 512:
		return false
	for i in range(code.length()):
		var point := code.unicode_at(i)
		if not ((point >= 48 and point <= 57) or (point >= 65 and point <= 90) or (point >= 97 and point <= 122) or point in [45,46,95,126]):
			return false
	return true
