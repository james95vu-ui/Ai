extends RefCounted

const Online = preload("res://online/client.gd")
const Snapshots = preload("res://online/read_snapshots.gd")
const STORE = &"player_rank_feed"

static func cache_for(host: Control) -> RefCounted:
	if not host.has_meta(STORE):
		host.set_meta(STORE,Snapshots.new())
	var cache: RefCounted = host.get_meta(STORE)
	cache.for_scope(str(host.online_client.user_id))
	return cache

static func cache_key(city: Variant) -> String:
	return "all" if city == null else "city:"+str(city)

static func peek(host: Control, city: Variant) -> Dictionary:
	return cache_for(host).peek(cache_key(city))

static func player_key(entry: Dictionary) -> String:
	return str(entry.get("nickname","")).strip_edges().to_lower()+"|"+str(entry.get("city",""))

static func refresh(host: Control, city: Variant, force := true) -> Dictionary:
	var actor := str(host.online_client.user_id)
	if actor.is_empty():
		return {"ok":false}
	var cache := cache_for(host)
	var same_account := func() -> bool:
		return is_instance_valid(host) and host.is_inside_tree() and str(host.online_client.user_id) == actor
	var request := func(_key: String) -> Dictionary:
		var r := await Online.request_rpc(host.online_client,"game_player_city_ranking_v1",{"p_city":city,"p_limit":20},true,true)
		var data: Variant = r.get("data")
		return r if r.get("ok",false) and data is Dictionary and data.get("rows") is Array else {"ok":false}
	return await cache.read(cache_key(city),request,same_account,force)
