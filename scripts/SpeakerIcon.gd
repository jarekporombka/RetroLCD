# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name SpeakerIcon
extends Control

## Proceduralna ikona glosnika (ON/OFF) — spojna z HogDrop.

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

	draw_rect(Rect2(w * 0.14, h * 0.36, w * 0.18, h * 0.28), col)
	var cone := PackedVector2Array([
		Vector2(w * 0.30, h * 0.36),
		Vector2(w * 0.56, h * 0.16),
		Vector2(w * 0.56, h * 0.84),
		Vector2(w * 0.30, h * 0.64),
	])
	draw_colored_polygon(cone, col)

	if is_on:
		var origin := Vector2(w * 0.58, h * 0.50)
		draw_arc(origin, w * 0.15, -0.78, 0.78, 16, col, 3.2, true)
		draw_arc(origin, w * 0.27, -0.82, 0.82, 18, col, 3.2, true)
	else:
		draw_line(Vector2(w * 0.14, h * 0.16), Vector2(w * 0.86, h * 0.84), Color("#C93B43"), 4.5, true)
