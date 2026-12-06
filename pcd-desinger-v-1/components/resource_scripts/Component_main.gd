extends Resource
class_name Component

enum type {resistor, capacitor, inductor, diode, led, transistor, ic, switch, battery, ground, fuse, buzzer, motor}

@export var component_id: String
@export var component_name: String
@export var component_type: type
@export var description: String
@export var footprint: Vector2i
@export var atlas_coords: Vector2i
@export var pin_footprint: Vector2i
@export var pin_offset: Vector2i
@export var cost: float
@export var power_rating: float #w
@export var use_custom_symbol_sprite: bool = false
@export var symbol_atlas_coords: Vector2i = Vector2i.ZERO
@export var symbol_size: Vector2i = Vector2i(32, 16)
@export var symbol_pin_offsets: Array[Vector2] = [Vector2(0, 8), Vector2(32, 8)]
