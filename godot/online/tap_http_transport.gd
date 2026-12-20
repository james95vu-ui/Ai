extends RefCounted

# One native HTTP connection for the serialized tap RPC. Never resend a POST here.
const BODY_LIMIT := 2 * 1024 * 1024
var _client := HTTPClient.new()
var _busy := false

func post(tree: SceneTree, host: String, port: int, tls: TLSOptions, path: String, headers: PackedStringArray, body: String, timeout_ms: int) -> Dictionary:
	if _busy:
		return {}
	_busy = true
	var result := await _post(tree, host, port, tls, path, headers, body, Time.get_ticks_msec() + timeout_ms)
	_busy = false
	if result.is_empty():
		reset_connection()
	return result

func reset_connection() -> void:
	_client.close()
	# close() does not clear a partly read chunk header in Godot.
	_client = HTTPClient.new()

func _post(tree: SceneTree, host: String, port: int, tls: TLSOptions, path: String, headers: PackedStringArray, body: String, deadline: int) -> Dictionary:
	if _client.get_status() == HTTPClient.STATUS_CONNECTED:
		_client.poll()
	if _client.get_status() != HTTPClient.STATUS_CONNECTED:
		_client.close()
		if _client.connect_to_host(host, port, tls) != OK:
			return {}
		while _client.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]:
			if Time.get_ticks_msec() >= deadline or _client.poll() != OK:
				return {}
			await tree.process_frame
	if _client.get_status() != HTTPClient.STATUS_CONNECTED:
		return {}
	if _client.request(HTTPClient.METHOD_POST, path, headers, body) != OK:
		return {}
	while _client.get_status() == HTTPClient.STATUS_REQUESTING:
		if Time.get_ticks_msec() >= deadline or _client.poll() != OK:
			return {}
		await tree.process_frame
	if not _client.has_response():
		return {}
	var status := _client.get_response_code()
	var expected_length := _client.get_response_body_length()
	var response_headers := _client.get_response_headers_as_dictionary()
	var data := PackedByteArray()
	if expected_length > BODY_LIMIT:
		return {}
	while _client.get_status() == HTTPClient.STATUS_BODY:
		if Time.get_ticks_msec() >= deadline or _client.poll() != OK:
			return {}
		var chunk := _client.read_response_body_chunk()
		data.append_array(chunk)
		if data.size() > BODY_LIMIT:
			return {}
		if chunk.is_empty() and _client.get_status() == HTTPClient.STATUS_BODY:
			await tree.process_frame
	if expected_length >= 0 and expected_length != data.size():
		return {}
	if _client.get_status() != HTTPClient.STATUS_CONNECTED:
		return {}
	if expected_length < 0 or str(response_headers.get("Connection", response_headers.get("connection", ""))).to_lower() == "close":
		reset_connection()
	return {"status":status,"body":data}
