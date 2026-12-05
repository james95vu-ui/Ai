extends TextureRect

const Cosmetics = preload("res://ui/cosmetics.gd")
const GLOW = preload("res://ui/chat_text_glow.gdshader")

func configure(id: String, animate: bool):
	name = "ChatTextDecoration"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	var item: Dictionary = Cosmetics.ITEMS.get(id,{})
	if item.get("group","") != "chat" or not item.has("texture"):
		return
	texture = load(item.texture)
	if animate:
		var glow := ShaderMaterial.new()
		glow.shader = GLOW
		material = glow
