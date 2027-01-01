# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name CoffeeIcon
extends Control

## Proceduralna ikonka parujacej filizanki kawy (do przycisku Ko-fi) — spojna z HogDrop.

@export var icon_color: Color = Color.WHITE:
	set(v):
		icon_color = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 8.0 or h <= 8.0:
		return

	var steam_col := Color(icon_color.r, icon_color.g, icon_color.b, 0.85)
	for sx in [w * 0.34, w * 0.52]:
		var pts := PackedVector2Array([
			Vector2(sx, h * 0.30),
			Vector2(sx - w * 0.04, h * 0.21),
			Vector2(sx + w * 0.04, h * 0.12),
		])
		draw_polyline(pts, steam_col, 2.4, true)

	var cup_rect := Rect2(w * 0.16, h * 0.38, w * 0.52, h * 0.42)
	var cup_sb := StyleBoxFlat.new()
	cup_sb.bg_color = icon_color
	cup_sb.corner_radius_top_left = 4
	cup_sb.corner_radius_top_right = 4
	cup_sb.corner_radius_bottom_left = int(w * 0.16)
	cup_sb.corner_radius_bottom_right = int(w * 0.16)
	draw_style_box(cup_sb, cup_rect)

	var hc := cup_rect.get_center() + Vector2(0, 1.0)
	var hr := w * 0.075
	draw_circle(hc + Vector2(-hr * 0.65, -hr * 0.3), hr * 0.72, Color("#FF5E5B"))
	draw_circle(hc + Vector2(hr * 0.65, -hr * 0.3), hr * 0.72, Color("#FF5E5B"))
	draw_colored_polygon(
		PackedVector2Array([
			hc + Vector2(-hr * 1.32, -hr * 0.05),
			hc + Vector2(hr * 1.32, -hr * 0.05),
			hc + Vector2(0, hr * 1.45),
		]),
		Color("#FF5E5B")
	)

	draw_arc(
		Vector2(cup_rect.end.x - 1.0, cup_rect.position.y + cup_rect.size.y * 0.44),
		h * 0.15,
		-PI * 0.5,
		PI * 0.5,
		16,
		icon_color,
		3.6,
		true
	)

	draw_line(
		Vector2(w * 0.14, h * 0.87),
		Vector2(w * 0.74, h * 0.87),
		icon_color,
		3.4,
		true
	)
