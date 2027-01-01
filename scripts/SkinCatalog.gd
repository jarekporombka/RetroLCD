# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name SkinCatalog
extends RefCounted

## Katalog gotowych skinow obudowy RetroLCD (czyste TextureRect, modulate = Color(1, 1, 1, 1)).

const STYLE_BRICK: String = "brick"
const STYLE_GAMEBOY: String = "gameboy"

const LCD_BG_CLASSIC: Color = Color("#9fb185")
const LCD_ON_CLASSIC: Color = Color("#111910")
const LCD_OFF_CLASSIC: Color = Color("#8fa176")
const LCD_GHOST_CLASSIC: Color = Color("#586949")


static func _make_brick_skin(
	id: String,
	name_key: String,
	shell_tex: String,
	swatch_color: Color,
	label_col: Color = Color("#F4F8FC")
) -> Dictionary:
	return {
		"id": id,
		"name_key": name_key,
		"style": STYLE_BRICK,
		"shell_tex": shell_tex,
		"label_col": label_col,
		"lcd_bg": LCD_BG_CLASSIC,
		"lcd_on": LCD_ON_CLASSIC,
		"lcd_off": LCD_OFF_CLASSIC,
		"lcd_ghost": LCD_GHOST_CLASSIC,
		"swatch_color": swatch_color,
		"swatch_accent": Color("#FFC107"),
	}


static func _make_gameboy_skin(
	id: String,
	name_key: String,
	shell_tex: String,
	swatch_color: Color,
	swatch_accent: Color,
	dpad_set: String,
	ab_set: String,
	label_col: Color,
	title_y: float
) -> Dictionary:
	return {
		"id": id,
		"name_key": name_key,
		"style": STYLE_GAMEBOY,
		"shell_tex": shell_tex,
		"dpad_set": dpad_set,
		"ab_set": ab_set,
		"label_col": label_col,
		"title_y": title_y,
		"lcd_bg": LCD_BG_CLASSIC,
		"lcd_on": LCD_ON_CLASSIC,
		"lcd_off": LCD_OFF_CLASSIC,
		"lcd_ghost": LCD_GHOST_CLASSIC,
		"swatch_color": swatch_color,
		"swatch_accent": swatch_accent,
	}


static func get_all_skins() -> Array[Dictionary]:
	return [
		# --- CLASSIC BRICK ---
		_make_brick_skin("skin_blue", "skin_blue", "res://assets/skins/skin_blue.jpg", Color("#206CC4"), Color("#F4F8FC")),
		_make_brick_skin("skin_orange", "skin_orange", "res://assets/skins/skin_orange.jpg", Color("#D15B1B"), Color("#FFF8F0")),
		_make_brick_skin("skin_green", "skin_green", "res://assets/skins/skin_green.jpg", Color("#1E7B42"), Color("#F2FAF3")),
		_make_brick_skin("skin_red", "skin_red", "res://assets/skins/skin_red.jpg", Color("#C82622"), Color("#FFF2F2")),
		_make_brick_skin("skin_white", "skin_white", "res://assets/skins/skin_white.jpg", Color("#D5D8DC"), Color("#1C2228")),
		_make_brick_skin("skin_purple", "skin_purple", "res://assets/skins/skin_purple.jpg", Color("#8A72B5"), Color("#F8F0FC")),
		_make_brick_skin("skin_silver", "skin_silver", "res://assets/skins/skin_silver.jpg", Color("#B6BEC4"), Color("#1C2228")),
		_make_brick_skin("skin_teal", "skin_teal", "res://assets/skins/skin_teal.jpg", Color("#1F8796"), Color("#F0FFFD")),
		_make_brick_skin("skin_olive", "skin_olive", "res://assets/skins/skin_olive.jpg", Color("#727F48"), Color("#F5F8EC")),

		# --- GAMEBOY STYLE ---
		# gameboy (1): czarna obudowa -> zolte strzalki + zolte A/B
		_make_gameboy_skin("gb_black", "skin_gb_black", "res://assets/skins/gb_black.jpg", Color("#2A2D31"), Color("#E6B81A"), "yellow", "yellow", Color("#E8EDF2"), 0.063),
		# gameboy (2): zolta obudowa -> czarny D-Pad + zolte A/B
		_make_gameboy_skin("gb_yellow", "skin_gb_yellow", "res://assets/skins/gb_yellow.jpg", Color("#EBB91B"), Color("#22252A"), "black", "yellow", Color("#1E2226"), 0.059),
		# gameboy (3): przezroczysty fiolet -> czarny D-Pad + zolte A/B
		_make_gameboy_skin("gb_atomic", "skin_gb_atomic", "res://assets/skins/gb_atomic.jpg", Color("#7D6E96"), Color("#E6B81A"), "black", "yellow", Color("#F4F0FC"), 0.069),
		# gameboy (4): klasyczny szary -> czarny D-Pad + bordowe A/B
		_make_gameboy_skin("gb_gray", "skin_gb_gray", "res://assets/skins/gb_gray.jpg", Color("#CBC7BC"), Color("#8F2134"), "black", "maroon", Color("#262A30"), 0.0645),
	]


static func get_skins_by_style(style: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in get_all_skins():
		if str(s.get("style", STYLE_BRICK)) == style:
			out.append(s)
	return out


static func get_skin_by_id(id: String) -> Dictionary:
	for s in get_all_skins():
		if s["id"] == id:
			return s
	return get_all_skins()[0]
