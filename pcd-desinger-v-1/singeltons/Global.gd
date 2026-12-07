extends Node

signal cableLayerChanged(layer_color: Color)
signal toolChanged(toolName: String)
signal componentPlaced
signal theme_changed
signal component_unlocked(component_id: String)
signal tech_unlocked(tech_id: String)
signal view_mode_changed(is_schematic: bool)
signal money_changed(new_amount: float)
signal research_points_changed(new_points: int)

var save_games: Array[Dictionary]
var loaded_save_index: int
var pending_load: Dictionary = {}

enum MODE {SANDBOX, CARRER, SCIENCE}
enum ViewMode { PCB, SCHEMATIC }

var current_mode: MODE = MODE.CARRER
var reaserch_points: int = 0:
	set(value):
		reaserch_points = value
		research_points_changed.emit(value)

var money: float = 50.0:
	set(value):
		money = maxf(value, 0.0)
		money_changed.emit(money)

var is_fullscreen: bool = false
var master_volume: float = 1.0
var autosave_setting: bool = true

var CableColor: Color = Color(1.0, 0.0, 0.0, 1.0):
	set(value):
		CableColor = value
		cableLayerChanged.emit(value)

var current_view: ViewMode = ViewMode.PCB:
	set(value):
		if current_view != value:
			current_view = value
			view_mode_changed.emit(current_view == ViewMode.SCHEMATIC)

var selected_component: Component

const components_paths: Dictionary = {
	"resistor_220": preload("res://components/component_resources/resistors/resistor_220.tres"),
	"resistor_330": preload("res://components/component_resources/resistors/resistor_330.tres"), 
	"resistor_1k": preload("res://components/component_resources/resistors/resistor_1k.tres"),
	"resistor_4k7": preload("res://components/component_resources/resistors/resistor_4k7.tres"),
	"resistor_10k": preload("res://components/component_resources/resistors/resistor_10k.tres"), 
	"resistor_100k": preload("res://components/component_resources/resistors/resistor_100k.tres"),
	"capacitor_100n_cer": preload("res://components/component_resources/capacitors/capacitor_100n_cer.tres"),
	"capacitor_10n_cer": preload("res://components/component_resources/capacitors/capacitor_10n_cer.tres"),
	"capacitor_10u_elec": preload("res://components/component_resources/capacitors/capacitor_10u_elec.tres"),
	"capacitor_100u_elec": preload("res://components/component_resources/capacitors/capacitor_100u_elec.tres"),
	"capacitor_470u_elec": preload("res://components/component_resources/capacitors/capacitor_470u_elec.tres"),
	"inductor_10u": preload("res://components/component_resources/inductors/inductor_10u.tres"),
	"inductor_100u": preload("res://components/component_resources/inductors/inductor_100u.tres"),
	"inductor_1m": preload("res://components/component_resources/inductors/inductor_1m.tres"),
	"diode_1n4001": preload("res://components/component_resources/Diodes/1N4001 Diode (rectifier).tres"),
	"diode_1n4148": preload("res://components/component_resources/Diodes/1N4148 Diode (signal).tres"),
	"led_blue_5mm": preload("res://components/component_resources/LED/Blue LED (5mm).tres"),
	"led_green_5mm": preload("res://components/component_resources/LED/Green LED (5mm).tres"),
	"led_red_5mm": preload("res://components/component_resources/LED/Red LED (5mm).tres"),
	"battery_5v": preload("res://components/component_resources/Power/5V Battery (USB-style).tres"),
	"switch_pushbutton": preload("res://components/component_resources/Switches/Pushbutton Switch.tres"),
	"switch_toggle": preload("res://components/component_resources/Switches/Toggle Switch.tres")
}

const THEMES: Dictionary = {
	"retro": {
		"bg": Color(0.502, 0.502, 0.502),
		"board": Color(0.0, 0.592, 0.0),
		"board_border": Color(0.0, 0.334, 0.0),
		"show_grid": true,
		"grid": Color(0.0, 0.334, 0.0),
		"dot": Color(0.073, 0.073, 0.073),
		"panel": Color(0.753, 0.753, 0.753),
		"panel_border": Color(0.25, 0.25, 0.25),
		"btn": Color(0.86, 0.86, 0.86),
		"btn_pressed": Color(0.60, 0.60, 0.60),
		"btn_border": Color(0.22, 0.22, 0.22),
		"font": Color(0.08, 0.08, 0.08),
		"icon": Color(0.12, 0.12, 0.12),
		"comp": Color(0.0, 0.718, 0.357),
		"comp_border": Color(0.0, 0.35, 0.17),
		"order": Color(0.897, 0.468, 0.0),
		"order_border": Color(0.45, 0.22, 0.0),
		"swatch_border": Color(0.753, 0.753, 0.753),
		"menu_btn": Color(0.039, 0.220, 0.122),
		"menu_btn_hover": Color(0.067, 0.322, 0.180),
		"menu_btn_pressed": Color(0.024, 0.141, 0.075),
		"menu_btn_border": Color(0.831, 0.686, 0.216),
		"menu_btn_font": Color(0.95, 0.95, 0.95),
		"border_width": 2,
		"radius": 0,
		"drawer_radius": 10,
		"swatch_radius": 0,
		"shadow": true,
	},
	"kicad_dark": {
		"bg": Color(0.08, 0.085, 0.09),
		"board": Color(0.13, 0.14, 0.15),
		"board_border": Color(0.28, 0.30, 0.33),
		"show_grid": false,
		"grid": Color.TRANSPARENT,
		"dot": Color(0.45, 0.48, 0.52),
		"panel": Color(0.16, 0.17, 0.19, 0.96),
		"panel_border": Color(0.30, 0.32, 0.36),
		"btn": Color(0.22, 0.24, 0.27),
		"btn_pressed": Color(0.12, 0.13, 0.15),
		"btn_border": Color(0.34, 0.36, 0.40),
		"font": Color(0.90, 0.91, 0.93),
		"icon": Color(0.90, 0.91, 0.93),
		"comp": Color(0.04, 0.56, 0.32, 0.98),
		"comp_border": Color(0.14, 0.80, 0.48),
		"order": Color(0.84, 0.36, 0.08, 0.98),
		"order_border": Color(1.0, 0.56, 0.24),
		"swatch_border": Color(0.30, 0.32, 0.36),
		"menu_btn": Color(0.16, 0.17, 0.19),
		"menu_btn_hover": Color(0.22, 0.24, 0.27),
		"menu_btn_pressed": Color(0.11, 0.12, 0.14),
		"menu_btn_border": Color(0.34, 0.36, 0.40),
		"menu_btn_font": Color(0.90, 0.91, 0.93),
		"border_width": 1,
		"radius": 4,
		"drawer_radius": 8,
		"swatch_radius": 5,
		"shadow": false,
	},
	"kicad_light": {
		"bg": Color(0.91, 0.92, 0.94),
		"board": Color(0.98, 0.985, 0.99),
		"board_border": Color(0.68, 0.71, 0.76),
		"show_grid": false,
		"grid": Color.TRANSPARENT,
		"dot": Color(0.58, 0.61, 0.66),
		"panel": Color(0.94, 0.95, 0.96, 0.96),
		"panel_border": Color(0.75, 0.78, 0.82),
		"btn": Color(0.86, 0.88, 0.91),
		"btn_pressed": Color(0.76, 0.79, 0.83),
		"btn_border": Color(0.68, 0.71, 0.76),
		"font": Color(0.12, 0.14, 0.17),
		"icon": Color(0.15, 0.17, 0.20),
		"comp": Color(0.05, 0.62, 0.35, 0.98),
		"comp_border": Color(0.02, 0.42, 0.22),
		"order": Color(0.90, 0.40, 0.06, 0.98),
		"order_border": Color(0.64, 0.26, 0.02),
		"swatch_border": Color(0.75, 0.78, 0.82),
		"menu_btn": Color(0.96, 0.97, 0.98),
		"menu_btn_hover": Color(0.88, 0.90, 0.93),
		"menu_btn_pressed": Color(0.80, 0.83, 0.87),
		"menu_btn_border": Color(0.68, 0.71, 0.76),
		"menu_btn_font": Color(0.12, 0.14, 0.17),
		"border_width": 1,
		"radius": 4,
		"drawer_radius": 8,
		"swatch_radius": 5,
		"shadow": false,
	}
}

var unlocked_techs: Array[String] = []

var unlocked_components: Array[String] = []

func _ready():
	unlock_default_techs()

func unlock_default_techs() -> void:
	var base_tech: TechNodeResource = preload("res://ui/techtree/stages/base_tech.tres")
	unlock_tech(base_tech)

func is_component_unlocked(comp_id: String) -> bool:
	return unlocked_components.has(comp_id)

func unlock_component(comp_id: String) -> void:
	if not unlocked_components.has(comp_id):
		unlocked_components.append(comp_id)
		component_unlocked.emit(comp_id)

func unlock_tech(tech: TechNodeResource) -> bool:
	if unlocked_techs.has(tech.id) or not tech.can_unlock():
		return false
	
	if Global.current_mode != Global.MODE.SANDBOX:
		reaserch_points -= int(tech.research_cost)
		
	unlocked_techs.append(tech.id)
	
	for comp_id in tech.unlocked_components:
		if comp_id not in unlocked_components:
			unlocked_components.append(comp_id)
		
	for order_id in tech.unlocked_orders:
		Orders.unlock_order(order_id)
	
	if tech.id.begins_with("board_expansion"):
		get_tree().call_group("pcb_board", "expand_board", 0.10)
	
	tech_unlocked.emit(tech.id)
	return true
	

var current_theme_name: String = "retro":
	set(value):
		if THEMES.has(value) and current_theme_name != value:
			current_theme_name = value
			theme_changed.emit()

func get_active_theme() -> Dictionary:
	return THEMES.get(current_theme_name, THEMES["retro"])

func cycle_theme() -> void:
	var keys := THEMES.keys()
	var idx := (keys.find(current_theme_name) + 1) % keys.size()
	current_theme_name = keys[idx]
	Savegame.save_settings()

func make_box(bg: Color, border: Color, border_w: int, radius: int, shadow: bool = false, margin: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(radius)
	if margin > 0:
		box.set_content_margin_all(margin)
	if shadow:
		box.shadow_color = Color(0.15, 0.15, 0.15, 0.45)
		box.shadow_size = 2
		box.shadow_offset = Vector2(2, 2)
	return box

func toggle_view_mode() -> void:
	current_view = ViewMode.SCHEMATIC if current_view == ViewMode.PCB else ViewMode.PCB
