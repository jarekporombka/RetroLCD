# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name VibrateIcon
extends Control

## Proceduralna ikona telefonu z falami wibracji (ON/OFF) — spojna z HogDrop.

@export var is_on: bool = true:
	set(v):
		is_on = v
		queue_redraw()

@export var icon_color: Color = Color("#232B24"):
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

	var col := icon_color if is_on else icon_color.lerp(Color("#8E958E"), 0.55)

	var phone_w := w * 0.34
	var phone_h := h * 0.72
	var phone_rect := Rect2((w - phone_w) * 0.5, (h - phone_h) * 0.5, phone_w, phone_h)
	var phone_sb := StyleBoxFlat.new()
	phone_sb.bg_color = Color.TRANSPARENT
	phone_sb.border_color = col
	phone_sb.set_border_width_all(3)
	phone_sb.set_corner_radius_all(6)
	draw_style_box(phone_sb, phone_rect)

	draw_line(
		Vector2(w * 0.45, phone_rect.end.y - 6.0),
		Vector2(w * 0.55, phone_rect.end.y - 6.0),
		col,
		2.5,
		true
	)

	if is_on:
		var left_c := Vector2(phone_rect.position.x + 2.0, h * 0.50)
		var right_c := Vector2(phone_rect.end.x - 2.0, h * 0.50)
		draw_arc(left_c, w * 0.14, PI - 0.75, PI + 0.75, 14, col, 3.0, true)
		draw_arc(left_c, w * 0.24, PI - 0.70, PI + 0.70, 14, col, 2.8, true)
		draw_arc(right_c, w * 0.14, -0.75, 0.75, 14, col, 3.0, true)
		draw_arc(right_c, w * 0.24, -0.70, 0.70, 14, col, 2.8, true)
	else:
		draw_line(Vector2(w * 0.14, h * 0.16), Vector2(w * 0.86, h * 0.84), Color("#C93B43"), 4.5, true)
