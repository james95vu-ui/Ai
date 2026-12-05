extends RefCounted

const PLATE = preload("res://assets/ui/icon_jade_background.webp")
const SIZE = 192
static var badges: Dictionary = {}
static var tile_style: StyleBoxTexture

static func surface() -> StyleBoxTexture:
	if tile_style == null:
		tile_style = StyleBoxTexture.new()
		tile_style.texture = PLATE
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			tile_style.set_texture_margin(side,43)
			tile_style.set_content_margin(side,0)
	return tile_style

static func badge(symbol: Texture2D) -> Texture2D:
	if symbol == null:
		return null
	if badges.has(symbol):
		return badges[symbol]
	var glyph := symbol.get_image()
	if glyph == null or glyph.is_empty():
		return symbol
	if glyph.is_compressed() and glyph.decompress() != OK:
		return symbol
	glyph.convert(Image.FORMAT_RGBA8)
	var content := glyph.get_used_rect()
	if not content.has_area():
		return symbol
	glyph = glyph.get_region(content)
	var zoom := 0.80 * float(SIZE) / maxf(glyph.get_width(),glyph.get_height())
	var width := maxi(1,roundi(glyph.get_width() * zoom))
	var height := maxi(1,roundi(glyph.get_height() * zoom))
	glyph.resize(width,height,Image.INTERPOLATE_LANCZOS)
	var image := PLATE.get_image()
	image.convert(Image.FORMAT_RGBA8)
	var offset := Vector2i((SIZE-width) >> 1,(SIZE-height) >> 1)
	image.blend_rect(glyph,Rect2i(Vector2i.ZERO,glyph.get_size()),offset)
	var texture := ImageTexture.create_from_image(image)
	badges[symbol] = texture
	return texture
