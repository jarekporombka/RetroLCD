# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name FlagIcon
extends Control

## Proceduralnie rysowane flagi panstw (pl, en, de) w proporcjach 3:2 — spojne z HogDrop.

@export var country_code: String = "pl":
	set(v):
		country_code = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	var avail_w := size.x - 4.0
	var avail_h := size.y - 4.0
	if avail_w <= 6.0 or avail_h <= 4.0:
		return

	var target_ratio := 1.55
	var w := avail_w
	var h := w / target_ratio
	if h > avail_h:
		h = avail_h
		w = h * target_ratio

	var p := (size - Vector2(w, h)) * 0.5
	var rect := Rect2(p, Vector2(w, h))

	draw_rect(Rect2(p + Vector2(1.5, 2.0), Vector2(w, h)), Color(0.0, 0.0, 0.0, 0.16))

	match country_code:
		"pl":
			draw_rect(Rect2(p, Vector2(w, h * 0.5)), Color("#FFFFFF"))
			draw_rect(Rect2(p + Vector2(0, h * 0.5), Vector2(w, h * 0.5)), Color("#DC143C"))
		"de":
			draw_rect(Rect2(p, Vector2(w, h / 3.0)), Color("#1A1A1A"))
			draw_rect(Rect2(p + Vector2(0, h / 3.0), Vector2(w, h / 3.0)), Color("#DD0000"))
			draw_rect(Rect2(p + Vector2(0, h * 2.0 / 3.0), Vector2(w, h / 3.0)), Color("#FFCE00"))
		"en":
			draw_rect(rect, Color("#012169"))
			var diag_w := maxf(2.0, h * 0.15)
			draw_line(p, p + Vector2(w, h), Color("#FFFFFF"), diag_w * 1.5, true)
			draw_line(p + Vector2(w, 0), p + Vector2(0, h), Color("#FFFFFF"), diag_w * 1.5, true)
			draw_line(p, p + Vector2(w, h), Color("#C8102E"), diag_w * 0.72, true)
			draw_line(p + Vector2(w, 0), p + Vector2(0, h), Color("#C8102E"), diag_w * 0.72, true)
			draw_rect(Rect2(p + Vector2(w * 0.39, 0), Vector2(w * 0.22, h)), Color("#FFFFFF"))
			draw_rect(Rect2(p + Vector2(0, h * 0.34), Vector2(w, h * 0.32)), Color("#FFFFFF"))
			draw_rect(Rect2(p + Vector2(w * 0.44, 0), Vector2(w * 0.12, h)), Color("#C8102E"))
			draw_rect(Rect2(p + Vector2(0, h * 0.41), Vector2(w, h * 0.18)), Color("#C8102E"))
		_:
			draw_rect(rect, Color("#CCCCCC"))

	draw_rect(rect, Color(0.18, 0.20, 0.18, 0.42), false, 1.8)
