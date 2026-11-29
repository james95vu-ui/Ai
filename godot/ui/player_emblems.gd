extends RefCounted

# Original heraldic player emblems. Identity-based selection gives each player
# a stable illustration without downloading photos or exposing account data.
static var cache: Dictionary = {}

static func portrait(identity: String, variant: int = -1) -> Texture2D:
	var index = posmod(identity.hash(),8) if variant < 0 else posmod(variant,10)
	if cache.has(index):
		return cache[index]
	var palettes = [
		["#285c46","#0b2920","#d5a85b"],["#395775","#101f35","#b7d4ee"],
		["#744c36","#291b18","#e8ba81"],["#53653c","#1a2e20","#e0ce8b"],
		["#66485b","#241c2a","#e0b2a1"],["#3f6767","#133134","#9bd9cf"],
		["#5b5140","#25261e","#e8c773"],["#35434b","#0e232b","#a9c2c8"],
		["#365a4e","#142b25","#c5e1b4"],["#5a3c48","#251a26","#e7c68b"]
	]
	var p: Array = palettes[index]
	var motifs = [
		'<path d="M37 78 43 29 60 17 77 29 83 78Z"/><path d="M50 39h6v11h-6zM50 55h6v10h-6zM65 39h5v11h-5zM65 55h5v10h-5z" fill="#172a20" stroke="none"/>',
		'<path d="M20 75 43 38 56 57 74 28 101 75Z"/><path d="m43 38-9 15 9-5 8 6Zm31-10-12 20 12-6 10 5Z" fill="#fff3d4"/>',
		'<path d="M32 40 60 26 88 40v20Q88 83 60 94 32 83 32 60Z"/><path d="m60 40 9 15 17 5-17 5-9 16-9-16-17-5 17-5Z" fill="#264330"/>',
		'<path d="M25 79v-23l17-14 17 14v23zm36 0V39l18-15 17 15v40Z"/><path d="M35 64h7v10h-7zm38-13h8v11h-8z" fill="#193229" stroke="none"/>',
		'<path d="M60 24 72 44 95 48 80 66 83 89 60 78 37 89 40 66 25 48 48 44Z"/><circle cx="60" cy="60" r="13" fill="#284237"/>',
		'<path d="M26 76q34-18 68 0V43Q60 25 26 43Z"/><path d="M60 38v40M35 49l16 7m18 0 16-7M35 61l16 7m18 0 16-7" fill="none" stroke="#1b332d" stroke-width="3"/>',
		'<path d="M60 25q-23 23-25 43 0 18 25 24 25-6 25-24-2-20-25-43Z"/><path d="M60 48v36m0-16-13-10m13 19 14-13" fill="none" stroke="#263b26" stroke-width="4"/>',
		'<path d="M23 77 42 48 60 61 78 34 98 77Z"/><circle cx="34" cy="33" r="9" fill="#fff1bc"/><path d="M31 83h58" fill="none" stroke="#ebcc90" stroke-width="3"/>',
		'<path d="M22 76h76L60 23Z"/><path d="M60 45v26M39 61h42M29 79q31 18 62 0" fill="none" stroke="#1b4331" stroke-width="4"/>',
		'<path d="M23 70h74v12H23zM32 70V43l28-18 28 18v27"/><path d="M52 70V50q8-11 16 0v20M39 48h5v12h-5zM76 48h5v12h-5z" fill="#2c2530" stroke="none"/>'
	]
	var svg = '<svg xmlns="http://www.w3.org/2000/svg" width="120" height="120" viewBox="0 0 120 120"><defs><radialGradient id="a" cx=".35" cy=".2" r=".85"><stop stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient><linearGradient id="g" x2=".8" y2="1"><stop stop-color="#fff0bd"/><stop offset=".45" stop-color="%s"/><stop offset="1" stop-color="#88602d"/></linearGradient></defs><circle cx="60" cy="63" r="56" fill="#020c09" opacity=".8"/><circle cx="60" cy="60" r="55" fill="url(#a)" stroke="url(#g)" stroke-width="4"/><circle cx="60" cy="60" r="47" fill="none" stroke="#f3e3b2" stroke-opacity=".35"/><g fill="url(#g)" stroke="#fff1bd" stroke-width=".8" stroke-linejoin="round">%s</g><path d="M23 91q37 28 74 0" fill="none" stroke="url(#g)" stroke-width="1.5"/><path d="m55 104 5-5 5 5-5 5Z" fill="#eac477"/></svg>' % [p[0],p[1],p[2],motifs[index]]
	var image = Image.new()
	if image.load_svg_from_string(svg) != OK:
		return null
	var texture = ImageTexture.create_from_image(image)
	cache[index] = texture
	return texture

static func view(identity: String, diameter: int, variant: int = -1) -> TextureRect:
	var rect = TextureRect.new()
	rect.texture = portrait(identity,variant)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(diameter,diameter)
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
