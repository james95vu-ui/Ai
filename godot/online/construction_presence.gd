extends Node

const OnlineClient = preload("res://online/client.gd")

signal job_finished
signal network_changed(message: String)

var client: Node
var jobs: Dictionary = {}
var actor := ""
var waited := 0.0
var sending := false
var paused := false
var focused := true
var generation := 0
var restore := true
var idle_sync := 0.0

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			paused = true
		NOTIFICATION_APPLICATION_RESUMED:
			paused = false
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			focused = false
		NOTIFICATION_APPLICATION_FOCUS_IN:
			focused = true
		_:
			return
	generation += 1
	restore = true
	waited = 0.0

func observe(snapshot: Dictionary) -> void:
	jobs.clear()
	for job in snapshot.get("my_jobs", []):
		if job.status == "active" and job.get("mine", false):
			jobs[int(job.id)] = int(job.last_beat_seq)

func _process(delta: float) -> void:
	if not is_instance_valid(client) or paused or not focused or sending:
		return
	var current := str(client.user_id)
	if current != actor:
		actor = current
		jobs.clear()
		restore = true
		generation += 1
	if actor.is_empty():
		return
	waited += delta
	idle_sync += delta
	if waited < 5.0 or (jobs.is_empty() and not restore and idle_sync < 60.0):
		return
	waited = 0.0
	sending = true
	await tick(generation)
	sending = false

func tick(epoch: int) -> void:
	if restore or jobs.is_empty():
		var view: Dictionary = await OnlineClient.request_rpc(client,"private_build_view_v1",{},true,true)
		if not valid_epoch(epoch) or not view.ok or not view.data is Dictionary:
			return
		observe(view.data)
		idle_sync = 0.0
	var resume := restore
	for id in jobs.keys():
		if not valid_epoch(epoch) or not jobs.has(id):
			return
		var seq := int(jobs[id]) + 1
		var result: Dictionary = await OnlineClient.request_rpc(client,"private_build_work_v1",{"p_order": id, "p_seq": seq, "p_resume": resume},true,true)
		if not valid_epoch(epoch):
			return
		if not result.ok:
			network_changed.emit("Связь с сервером прервана. Повторяем запрос…")
			restore = true
			return
		network_changed.emit("Присутствие подтверждено сервером")
		if result.data.status == "active":
			jobs[id] = seq
		else:
			jobs.erase(id)
			job_finished.emit()
	restore = false

func valid_epoch(epoch: int) -> bool:
	return epoch == generation and not paused and focused and actor == str(client.user_id)
