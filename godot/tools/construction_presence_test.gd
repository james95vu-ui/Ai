extends SceneTree

const Presence = preload("res://online/construction_presence.gd")

class FakeRpc extends Node:
	signal response_ready
	var user_id := "helper-a"
	var calls: Array[Dictionary] = []
	var last_seq := 4
	var fail_work := false
	var hold_work := false
	var work_status := "active"

	func call_rpc(method: String, data: Dictionary = {}) -> Dictionary:
		calls.append({"method": method, "data": data.duplicate(true)})
		if method == "private_build_view_v1":
			return {"ok": true, "data": {"my_jobs": [
				{"id": 8, "status": "active", "mine": true, "last_beat_seq": last_seq},
				{"id": 9, "status": "active", "mine": false, "last_beat_seq": 10}]}}
		if hold_work:
			await response_ready
		if fail_work:
			fail_work = false
			return {"ok": false}
		last_seq = int(data.p_seq)
		return {"ok": true, "data": {"status": work_status}}

func _init() -> void:
	call_deferred("_test")

func check(condition: bool, detail: String) -> bool:
	if not condition:
		push_error(detail)
		quit(1)
	return condition

func _test() -> void:
	var rpc := FakeRpc.new()
	root.add_child(rpc)
	var tracker := Presence.new()
	root.add_child(tracker)
	tracker.set_process(false)
	tracker.client = rpc
	tracker._process(5.1)
	if not check(rpc.calls.size() == 2 and rpc.calls.back().data == {"p_order": 8, "p_seq": 5, "p_resume": true}, "First foreground tick must restore the worker's own job and mark resume"):
		return
	tracker._process(5.1)
	if not check(rpc.calls.size() == 3 and rpc.calls.back().data.p_seq == 6 and not rpc.calls.back().data.p_resume, "Second tick must advance one sequence without resume"):
		return
	tracker.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	tracker._process(70.0)
	if not check(rpc.calls.size() == 3, "Background application must not call the server"):
		return
	tracker.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	tracker.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	tracker._process(70.0)
	if not check(rpc.calls.size() == 3, "Unfocused application must not call the server"):
		return
	tracker.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	tracker._process(5.1)
	if not check(rpc.calls.size() == 5 and rpc.calls.back().data.p_resume and rpc.calls.back().data.p_seq == 7, "Return to foreground must start a fresh interval"):
		return
	rpc.fail_work = true
	tracker._process(5.1)
	if not check(tracker.restore and int(tracker.jobs[8]) == 7, "A connection failure must not advance the local sequence"):
		return
	tracker._process(5.1)
	if not check(rpc.calls.size() == 8 and rpc.calls.back().data.p_resume and int(tracker.jobs[8]) == 8, "Reconnect must refresh the job and send a fresh resume"):
		return
	rpc.hold_work = true
	tracker._process(5.1)
	tracker.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	rpc.hold_work = false
	rpc.response_ready.emit()
	await process_frame
	if not check(int(tracker.jobs[8]) == 8 and tracker.restore, "A reply from the old foreground session must not mutate derived client state"):
		return
	tracker.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	rpc.work_status = "finished"
	tracker._process(5.1)
	if not check(tracker.jobs.is_empty(), "A finished assignment must no longer send heartbeats"):
		return
	print("PASS construction presence: foreground, pause, focus, retry, stale reply and completion")
	quit()
