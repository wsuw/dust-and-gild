class_name UiTheme
extends RefCounted

const COL_BG_DARK := Color(0.10, 0.08, 0.07, 0.92)
const COL_CARD := Color(0.15, 0.12, 0.10, 0.95)
const COL_GOLD := Color(0.88, 0.69, 0.30, 1.0)
const COL_GOLD_DIM := Color(0.55, 0.42, 0.20, 0.85)
const COL_CREAM := Color(0.96, 0.92, 0.84, 1.0)
const COL_MUTED := Color(0.70, 0.64, 0.56, 1.0)
const COL_EMERALD := Color(0.32, 0.84, 0.58, 1.0)
const COL_ROSE := Color(0.92, 0.38, 0.36, 1.0)


static func make_panel(bg: Color = COL_BG_DARK, border: Color = COL_GOLD_DIM, radius: int = 12, pad: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 10
	return sb


static func style_button(btn: Button, accent: Color = COL_GOLD, filled: bool = false) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = accent if filled else Color(0.18, 0.14, 0.11, 0.95)
	normal.border_color = accent
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(9)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = accent.lightened(0.12) if filled else Color(0.25, 0.20, 0.15, 0.98)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = accent.darkened(0.12) if filled else Color(0.13, 0.10, 0.08, 0.98)

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.13, 0.11, 0.10, 0.55)
	disabled.border_color = Color(0.32, 0.28, 0.24, 0.5)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", Color(0.08, 0.06, 0.04) if filled else COL_CREAM)
	btn.add_theme_color_override("font_hover_color", Color(0.06, 0.04, 0.02) if filled else Color(1, 0.97, 0.9))
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.41, 0.36))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
