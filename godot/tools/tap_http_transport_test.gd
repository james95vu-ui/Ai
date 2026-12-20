extends SceneTree

const TRANSPORT = preload("res://online/tap_http_transport.gd")
var server := TCPServer.new()
var peer: StreamPeerTCP
var accepts := 0
var requests := 0
var buffer := ""
var seen: Array[String] = []
var running := true

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	if server.listen(0, "127.0.0.1") != OK:
		_fail("Could not start isolated loopback fixture")
		return
	var transport := TRANSPORT.new()
	_serve()
	var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer synthetic"])
	for expected in range(1,4):
		var result: Dictionary = await transport.post(self, "127.0.0.1", server.get_local_port(), null, "/tap", headers, '{"nonce":"%d"}' % expected, 1600)
		if int(result.get("status", 0)) != 200 or result.body.get_string_from_utf8() != '{"receipt":%d}' % expected:
			_fail("Failed to parse loopback response %d: %s" % [expected, result])
			return
	if accepts != 2 or requests != 3 or not seen[0].contains("synthetic") or not seen[2].contains('"nonce":"3"'):
		_fail("Expected requests 1 and 2 to share a connection and 3 to reconnect after the chunked reply")
		return
	var timeout: Dictionary = await transport.post(self, "127.0.0.1", server.get_local_port(), null, "/tap", headers, '{"nonce":"4"}', 120)
	if not timeout.is_empty() or requests != 4:
		_fail("An ambiguous timeout must not replay the POST")
		return
	running = false
	print("PASS persistent tap transport: same socket for bounded replies, fresh connection after chunked reply, no blind replay")
	quit(0)

func _serve() -> void:
	while running:
		if server.is_connection_available():
			peer = server.take_connection()
			accepts += 1
			buffer = ""
		if peer != null:
			peer.poll()
			if peer.get_available_bytes() > 0:
				buffer += peer.get_utf8_string(peer.get_available_bytes())
			var boundary := buffer.find("\r\n\r\n")
			if boundary >= 0 and buffer.length() >= boundary + 4 + 13:
				seen.append(buffer)
				buffer = ""
				requests += 1
				if requests != 4:
					var payload := '{"receipt":%d}' % requests
					var conn := "keep-alive"
					if requests == 2:
						peer.put_data(("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: keep-alive\r\n\r\n%x\r\n%s\r\n0\r\n\r\n" % [payload.length(),payload]).to_utf8_buffer())
					else:
						peer.put_data(("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: %s\r\n\r\n%s" % [payload.length(),conn,payload]).to_utf8_buffer())
		await process_frame

func _fail(message: String) -> void:
	running = false
	push_error(message)
	quit(1)
