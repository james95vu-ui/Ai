extends RefCounted

static func panel(color: Color, accent: Color, radius: int, border: int) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = accent
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0,0,0,0.65)
	s.shadow_size = 7
	s.content_margin_left = 7
	s.content_margin_right = 7
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s
