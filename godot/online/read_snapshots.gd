extends RefCounted
## In-memory, read-only snapshots. Money and mutations still go through their RPCs.
const MAX_AGE_MS := 20000
const RETRY_DELAY_MS := 4000

class Flight extends RefCounted:
	signal done(result: Dictionary)

var _scope := ""
var _serial := 0
var _entries: Dictionary = {}
var _pending: Dictionary = {}

func for_scope(value: String) -> void:
	if value == _scope:
		return
	_scope = value
	invalidate()

func invalidate() -> void:
	_serial += 1
	_entries.clear()
	_pending.clear()

func peek(method: String) -> Dictionary:
	return _entries.get(method, {}).get("data", {}).duplicate(true)

func fresh(method: String) -> bool:
	var entry: Dictionary = _entries.get(method, {})
	return entry.has("data") and not entry.has("retry_at") and Time.get_ticks_msec() - int(entry.at) < MAX_AGE_MS

func read(method: String, request: Callable, still_current: Callable, force := false) -> Dictionary:
	if _scope.is_empty() or not still_current.call():
		return {"ok": false}
	if _pending.has(method):
		var pending: Flight = _pending[method]
		var shared: Dictionary = await pending.done
		return shared
	if not force and fresh(method):
		return {"ok": true, "data": peek(method)}
	var previous: Dictionary = _entries.get(method, {})
	if not force and Time.get_ticks_msec() < int(previous.get("retry_at", 0)):
		return {"ok": false}
	var generation := _serial
	var flight := Flight.new()
	_pending[method] = flight
	var result: Dictionary = await request.call(method)
	if generation != _serial or not still_current.call():
		result = {"ok": false}
	else:
		_pending.erase(method)
		if result.get("ok", false) and result.get("data") is Dictionary:
			_entries[method] = {"data": result.data.duplicate(true), "at": Time.get_ticks_msec()}
		else:
			result = {"ok": false}
			previous["retry_at"] = Time.get_ticks_msec() + RETRY_DELAY_MS
			_entries[method] = previous
	flight.done.emit(result)
	return result
