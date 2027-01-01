# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name UIStyle
extends RefCounted

## Klasyczny styl Retro Commodore C64 OS / GEOS (lata 80./90.):
## - Jasnoszary ekran okna (#E2E1DC) z ostrymi czarnymi ramkami 2-3px
## - Gorny pasek tytulowy w klasycznym Commodore Teal (#3B8E9B) z poziomymi paskami okna!
## - Aktywny przycisk w klasycznym Commodore Blue-Purple (#5452B0).

const BG_WARM := Color("#C9C8C2")           # Szara rama monitora Commodore / DMG
const CARD_BG := Color("#ECEBE6")           # Jasne wnetrze okna retro OS
const CARD_BORDER := Color("#16181C")       # Ostra czarna ramka pikselowa
const HEADER_BG := Color("#3B8E9B")         # Klasyczny Commodore C64 OS Teal!
const TITLE_DARK := Color("#14161A")        # Czarny ostry tytul
const TEXT_MAIN := Color("#1A1C22")         # Ciemny tekst
const TEXT_MUTED := Color("#555963")        # Stonowany szary opis
const ACCENT_PRIMARY := Color("#5452B0")    # Klasyczny Commodore Blue-Purple
const ACCENT_PRIMARY_HOVER := Color("#6563C7")
const ACCENT_PRIMARY_PRESSED := Color("#424094")
const ACCENT_GREEN := Color("#5452B0")      # Aktywny przycisk w stylu C64 OS (niebiesko-fioletowy)
const ACCENT_GREEN_HOVER := Color("#6563C7")
const ACCENT_RED := Color("#A6343E")        # Retro czerwony (RESET)
const ACCENT_RED_HOVER := Color("#BF3F4A")
const BTN_NEUTRAL := Color("#D8D7D0")       # Klasyczny szary przycisk okna OS
const BTN_NEUTRAL_HOVER := Color("#E4E3DC")
const BTN_NEUTRAL_PRESSED := Color("#C4C3BB")
const BTN_NEUTRAL_BORDER := Color("#23262E")


static func make_panel(bg: Color, border: Color = Color.TRANSPARENT, _radius: int = 8, border_w: int = 3, shadow: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(maxi(border_w, 3) if border != Color.TRANSPARENT else 0)
	sb.set_corner_radius_all(6)
	if shadow > 0:
		# Twardy, klasyczny 8-bitowy cien bez rozmycia!
		sb.shadow_color = Color(0.10, 0.11, 0.13, 0.35)
		sb.shadow_size = 0
		sb.shadow_offset = Vector2(5, 5)
	return sb


static func style_button(btn: Button, bg: Color, hover: Color, pressed: Color, text_col: Color, _radius: int = 8, border_col: Color = Color.TRANSPARENT, border_w: int = 3, font_size: int = 34) -> void:
	var b_col := border_col if border_col != Color.TRANSPARENT else CARD_BORDER
	var normal_sb := make_panel(bg, b_col, 6, maxi(border_w, 3), 1)
	normal_sb.content_margin_left = 20
	normal_sb.content_margin_right = 20
	normal_sb.content_margin_top = 14
	normal_sb.content_margin_bottom = 14

	var hover_sb := make_panel(hover, b_col, 6, maxi(border_w, 3), 1)
	hover_sb.content_margin_left = 20
	hover_sb.content_margin_right = 20
	hover_sb.content_margin_top = 14
	hover_sb.content_margin_bottom = 14

	var pressed_sb := make_panel(pressed, b_col, 6, maxi(border_w, 3), 0)
	pressed_sb.content_margin_left = 20
	pressed_sb.content_margin_right = 20
	pressed_sb.content_margin_top = 16
	pressed_sb.content_margin_bottom = 12

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_font_size_override("font_size", font_size)


static func style_tactile_button(btn: Button, bg: Color, hover: Color, pressed: Color, text_col: Color, _radius: int = 8, font_size: int = 34) -> void:
	var normal_sb := StyleBoxFlat.new()
	normal_sb.bg_color = bg
	normal_sb.border_color = CARD_BORDER
	normal_sb.border_width_left = 3
	normal_sb.border_width_right = 3
	normal_sb.border_width_top = 3
	normal_sb.border_width_bottom = 8
	normal_sb.set_corner_radius_all(6)
	normal_sb.shadow_color = Color(0.10, 0.11, 0.13, 0.35)
	normal_sb.shadow_size = 0
	normal_sb.shadow_offset = Vector2(4, 4)
	normal_sb.content_margin_left = 20
	normal_sb.content_margin_right = 20
	normal_sb.content_margin_top = 12
	normal_sb.content_margin_bottom = 16

	var hover_sb := normal_sb.duplicate()
	hover_sb.bg_color = hover

	var pressed_sb := StyleBoxFlat.new()
	pressed_sb.bg_color = pressed
	pressed_sb.border_color = CARD_BORDER
	pressed_sb.border_width_left = 3
	pressed_sb.border_width_right = 3
	pressed_sb.border_width_top = 4
	pressed_sb.border_width_bottom = 3
	pressed_sb.set_corner_radius_all(6)
	pressed_sb.content_margin_left = 20
	pressed_sb.content_margin_right = 20
	pressed_sb.content_margin_top = 18
	pressed_sb.content_margin_bottom = 10

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_font_size_override("font_size", font_size)


static func apply_safe_margins(margin_container: MarginContainer, base_top: int = 64, base_bottom: int = 48, base_sides: int = 36) -> void:
	var top_pad := base_top
	var bottom_pad := base_bottom
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var win_size := DisplayServer.window_get_size()
		if win_size.y > 0 and safe.size.y > 0:
			var scale_y := 1920.0 / float(win_size.y)
			var safe_top := int(round(float(safe.position.y) * scale_y))
			var safe_bottom := int(round(float(win_size.y - (safe.position.y + safe.size.y)) * scale_y))
			top_pad = maxi(base_top, safe_top + 24)
			bottom_pad = maxi(base_bottom, safe_bottom + 24)
	margin_container.add_theme_constant_override("margin_top", top_pad)
	margin_container.add_theme_constant_override("margin_bottom", bottom_pad)
	margin_container.add_theme_constant_override("margin_left", base_sides)
	margin_container.add_theme_constant_override("margin_right", base_sides)
