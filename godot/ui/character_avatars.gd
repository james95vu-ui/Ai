extends RefCounted

const Emblems = preload("res://ui/player_emblems.gd")
const GROUPS = ["08_11","12_14","15_17","18_21","22_25"]
const AGE_NAMES = ["8–11","12–14","15–17","18–21","22–25"]
static var cache: Dictionary = {}
static var portrait_material: ShaderMaterial
static var default_portrait: AtlasTexture

static func valid(id: String) -> bool:
	var parts = id.split("_")
	if parts.size() != 4 or parts[0] not in ["m","f"]:
		return false
	if parts[1]+"_"+parts[2] not in GROUPS:
		return false
	return parts[3] in ["1","2","3","4","5"]

static func id_for(gender: String, group: int, slot: int) -> String:
	return "%s_%s_%d" % [gender,GROUPS[clampi(group,0,4)],clampi(slot,1,5)]

static func age_text(id: String) -> String:
	if not valid(id):
		return "Не выбран"
	var parts = id.split("_")
	var index = GROUPS.find(parts[1]+"_"+parts[2])
	return AGE_NAMES[index]+" лет" if index >= 0 else "Не выбран"

static func texture(id: String, identity: String = "") -> Texture2D:
	if not valid(id):
		if default_portrait == null:
			default_portrait = AtlasTexture.new()
			default_portrait.atlas = preload("res://assets/redesign/ui/rank-badges.webp")
			default_portrait.region = Rect2(576,384,192,192)
			default_portrait.filter_clip = true
		return default_portrait
	if cache.has(id):
		return cache[id]
	var path = "res://assets/redesign/avatars/"+id+".webp"
	if ResourceLoader.exists(path):
		var result = load(path) as Texture2D
		if result != null:
			cache[id] = result
			return result
	return Emblems.portrait(identity)

static func view(id: String, identity: String, diameter: int) -> TextureRect:
	var rect = TextureRect.new()
	rect.texture = texture(id,identity)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(diameter,diameter)
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func add_gold_ring(rect: TextureRect) -> void:
	if portrait_material == null:
		portrait_material = ShaderMaterial.new()
		portrait_material.shader = preload("res://ui/portrait_ring.gdshader")
	rect.material = portrait_material
