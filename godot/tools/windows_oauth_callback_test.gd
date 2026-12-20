extends SceneTree
const Callback := preload("res://online/windows_oauth_callback.gd")
const TEST_CODE := "12345678-2222-4333-8444-555555555555"

func _init() -> void:
	call_deferred("_test")

func incoming(uri: String, host: String = "127.0.0.1:38765", method: String = "GET") -> String:
	return "%s %s HTTP/1.1\r\nHost: %s\r\n\r\n" % [method,uri,host]

func check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition

func _test() -> void:
	var route := Callback.CALLBACK_PATH
	if not check(Callback.parse_request(incoming(route + "?code="+TEST_CODE)) == "code:"+TEST_CODE, "PKCE callback parsing"):
		return
	if not check(Callback.parse_request(incoming(route+"?code="+TEST_CODE,"example.test:38765")) == "", "Only the loopback host is accepted"):
		return
	if not check(Callback.parse_request(incoming("/favicon.ico?code="+TEST_CODE)) == "", "Only the exact callback path is accepted"):
		return
	if not check(Callback.parse_request(incoming(route+"?code="+TEST_CODE+"&code="+TEST_CODE)) == "", "Duplicate code is rejected"):
		return
	if not check(Callback.parse_request(incoming(route+"?code=invalid%0D%0Acodeabc")) == "", "Control characters in a code are rejected"):
		return
	if not check(Callback.parse_request(incoming(route+"?error=access_denied")) == "error:denied", "User cancellation returns a safe message"):
		return
	if "--parse-only" in OS.get_cmdline_user_args():
		print("PASS Windows OAuth callback parser")
		quit()
		return
	var browser_return := Callback.new()
	if not check(browser_return.start() == OK and browser_return.server.is_listening(), "Loopback listener did not start"):
		return
	var peer := StreamPeerTCP.new()
	if not check(peer.connect_to_host(Callback.HOST,Callback.PORT) == OK, "Could not connect to test listener"):
		browser_return.stop()
		return
	for i in range(60):
		peer.poll()
		if peer.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			break
		await process_frame
	if not check(peer.get_status() == StreamPeerTCP.STATUS_CONNECTED, "Loopback connection did not reach connected state"):
		browser_return.stop()
		return
	if not check(peer.put_data(incoming(route+"?code="+TEST_CODE).to_utf8_buffer()) == OK, "Failed sending fictional callback fixture"):
		browser_return.stop()
		return
	for i in range(60):
		browser_return.poll()
		if not browser_return.result.is_empty():
			break
		await process_frame
	peer.disconnect_from_host()
	if not check(browser_return.take_result() == "code:"+TEST_CODE and not browser_return.server.is_listening(), "Callback must return once and close the port"):
		browser_return.stop()
		return
	if not check(browser_return.start() == OK, "Can retry after a return"):
		return
	browser_return.expires_at = Time.get_ticks_msec()
	browser_return.poll()
	if not check(browser_return.take_result() == "error:expired" and not browser_return.server.is_listening(), "The listener must close after timeout"):
		return
	print("PASS Windows OAuth parser, local HTTP return, one-time close, restart and timeout")
	quit()
