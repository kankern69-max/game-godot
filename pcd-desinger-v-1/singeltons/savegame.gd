extends Node

const SAVE_DIR: String = "user://saves"
const SAVE_PASS: String = "8b082533d86371730b0e79906130097245ca82960cb728bc669b0b1788f55d6e" #python -c "import secrets; print(secrets.token_hex(32))"
const GAME_SCENE: String = "res://mainSystems/game.tscn"
const SETTINGS_PATH: String = "user://settings.cfg"

const SLOT_COUNT: int = 5
const AUTOSAVE_INTERVAL: float = 180.0
var autosave_enabled: bool = false
var _autosave_timer: float = 0.0

func _process(delta) -> void:
	if not autosave_enabled:
		return
	_autosave_timer += delta
	if _autosave_timer >= AUTOSAVE_INTERVAL:
		_autosave_timer = 0.0
		save()

func _slot_path(slot: int) -> String:
	return "%s/slot_%d.save" % [SAVE_DIR, slot]

func _slot_key(slot: int) -> String:
	return "savegame_%d" % slot

func _ready():
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	load_settings()
	refresh_slots()

func save(slot: int = -1) -> void:
	if slot < 0:
		slot = Global.loaded_save_index
	var data: Dictionary = {
		"save_name": "Slot %d" % (slot + 1),
		"timestamp": int(Time.get_unix_time_from_system()),
		"money": Global.money,
		"mode": Global.current_mode,
		"state": _collect_state(),
	}
	var f := FileAccess.open_encrypted_with_pass(_slot_path(slot), FileAccess.WRITE, SAVE_PASS)
	if f == null:
		push_error("Failed to open save slot %d for writing" % slot)
		return
	f.store_var(data)
	f.close()
	Global.loaded_save_index = slot
	refresh_slots()

func load_game(slot: int = 0) -> void:
	var data = recover(slot)
	if data.is_empty():
		print("No save file found in slot %d" % slot)
		return
	Global.loaded_save_index = slot
	autosave_enabled = true
	_reset_runtime_state()
	
	var state: Dictionary = data.get("state", {})
	Global.money = state.get("money", 0.0)
	Global.reaserch_points = state.get("reaserch_points", 0)
	Global.current_mode = state.get("mode", Global.MODE.CARRER)
	Global.unlocked_components = state.get("unlocked_components", [])
	Global.unlocked_techs = state.get("unlocked_techs", [preload("res://ui/techtree/stages/base_tech.tres")])
	Global.pending_load = state
	
	get_tree().change_scene_to_file(GAME_SCENE)

func recover(slot: int = 0) -> Dictionary:
	if not FileAccess.file_exists(_slot_path(slot)):
		return {}
	var f := FileAccess.open_encrypted_with_pass(_slot_path(slot), FileAccess.READ, SAVE_PASS)
	if f == null:
		push_error("Failed to open save slot %d (wrong password or corrupt file)" % slot)
		return {}
	var data = f.get_var()
	f.close()
	return data

func refresh_slots() -> void:
	Global.save_games.clear()
	for slot in SLOT_COUNT:
		var data = recover(slot)
		var info: Dictionary = {"slot": slot, "exists": false}
		if data is Dictionary and not data.is_empty():
			info["exists"] = true
			info["name"] = data.get("save_name", "Slot %d" % (slot + 1))
			info["timestamp"] = data.get("timestamp", 0)
			info["money"] = data.get("money", 0.0)
			info["mode"] = data.get("mode", Global.MODE.CARRER)
		Global.save_games.append(info)

func delete_slot(slot: int) -> void:
	if FileAccess.file_exists(_slot_path(slot)):
		DirAccess.remove_absolute(_slot_path(slot))
	refresh_slots()

func _collect_state() -> Dictionary:
	var comp_list: Array[Dictionary] = []
	var comp_mgr := _get_components_manager()
	var nodes_to_save: Array = []
	
	if comp_mgr and "placed_components" in comp_mgr and not comp_mgr.placed_components.is_empty():
		nodes_to_save = comp_mgr.placed_components
	else:
		nodes_to_save = get_tree().get_nodes_in_group("circuit_components")

	for comp in nodes_to_save:
		if not is_instance_valid(comp) or comp.is_queued_for_deletion() or comp.get("is_ghost") == true:
			continue
		if not comp.component_data:
			continue
		if Global.current_view == Global.ViewMode.SCHEMATIC:
			comp.sch_position = comp.position
			comp.sch_rotation_steps = comp.rotation_steps
		else:
			comp.pcb_position = comp.position
			comp.pcb_rotation_steps = comp.rotation_steps
		
		comp_list.append({
			"id": comp.component_data.component_id,
			"res_path": comp.component_data.resource_path,
			"pcb_pos": comp.pcb_position,
			"pcb_rot": comp.pcb_rotation_steps,
			"sch_pos": comp.sch_position,
			"sch_rot": comp.sch_rotation_steps,
			"is_closed": comp.get("is_closed") if "is_closed" in comp else false,
		})

	var wire_list: Array[Dictionary] = []
	var cable_mgr := _get_cables_manager()
	if cable_mgr and "SavedCables" in cable_mgr:
		for cable in cable_mgr.SavedCables:
			if not is_instance_valid(cable) or cable.is_queued_for_deletion():
				continue
			var line: Line2D = cable.get_node_or_null("Line2D") if not (cable is Line2D) else cable
			if not line or line.points.size() < 2:
				continue
			var global_pts := PackedVector2Array()
			for pt in line.points:
				global_pts.append(cable.to_global(pt))
			
			wire_list.append({
				"layer_key": cable.get("layer_key") if "layer_key" in cable else "",
				"color": line.default_color,
				"points": global_pts,
				"waypoints": cable_mgr.cable_waypoints_dict.get(cable, PackedVector2Array()),
				"corners": cable_mgr.cable_corners_dict.get(cable, PackedVector2Array()),
			})

	return {
		"money": Global.money,
		"mode": Global.current_mode,
		"unlocked_techs": Global.unlocked_techs.duplicate(),
		"unlocked_components": Global.unlocked_components.duplicate(),
		"current_view": Global.current_view,
		"reaserch_points": Global.reaserch_points,
		"components": comp_list,
		"wires": wire_list,
	}

func _reset_runtime_state() -> void:
	Global.unlocked_components.clear()
	Global.unlocked_techs.clear()
	Global.unlock_default_techs()

func apply_pending_load() -> void:
	var s: Dictionary = Global.pending_load
	if s.is_empty():
		return
	Global.pending_load = {}
	
	var comp_mgr := _get_components_manager()
	var cable_mgr := _get_cables_manager()
	if not comp_mgr or not cable_mgr:
		push_warning("SaveGame: Could not find BuildingGrid/components or BuildingGrid/cables")
		return

	for c_data in s.get("components", []):
		var res := _find_component_resource(c_data.get("res_path", ""), c_data.get("id", ""))
		if not res:
			push_warning("SaveGame: Missing component resource for id: " + str(c_data.get("id", "")))
			continue
		
		var comp: Base_component = comp_mgr.component_scene.instantiate()
		comp.component_data = res
		comp.position = c_data.get("pcb_pos", Vector2.ZERO)
		comp.rotation_steps = c_data.get("pcb_rot", 0)
		comp_mgr.add_child(comp)
		
		comp.pcb_position = c_data.get("pcb_pos", Vector2.ZERO)
		comp.pcb_rotation_steps = c_data.get("pcb_rot", 0)
		comp.sch_position = c_data.get("sch_pos", comp.pcb_position)
		comp.sch_rotation_steps = c_data.get("sch_rot", comp.pcb_rotation_steps)
		if "is_closed" in comp:
			comp.is_closed = c_data.get("is_closed", false)
		
		comp_mgr.placed_components.append(comp)

		var saved_view = Global.current_view
		Global.current_view = Global.ViewMode.PCB
		comp.position = comp.pcb_position
		comp.rotation_steps = comp.pcb_rotation_steps
		comp_mgr._mark_occupied(comp_mgr._to_cell(comp.pcb_position), comp_mgr._get_footprint(comp), comp)
		
		Global.current_view = Global.ViewMode.SCHEMATIC
		comp.position = comp.sch_position
		comp.rotation_steps = comp.sch_rotation_steps
		comp_mgr._mark_occupied(comp_mgr._to_cell(comp.sch_position), comp_mgr._get_footprint(comp), comp)
		Global.current_view = saved_view
		
		comp._apply_view_transform(Global.current_view == Global.ViewMode.SCHEMATIC)

	for w_data in s.get("wires", []):
		var pts: PackedVector2Array = w_data.get("points", PackedVector2Array())
		if pts.size() < 2:
			continue
		var layer_key: String = w_data.get("layer_key", "")
		var trace: Node2D = cable_mgr.TraceScene.instantiate()
		trace.layer_key = layer_key
		cable_mgr.get_layer_by_key(layer_key).add_child(trace)
		trace.set_cable_color(w_data.get("color", Color.RED))
		
		cable_mgr.cableCounter += 1
		trace.setup_trace(cable_mgr.to_local(pts[0]), cable_mgr.cableCounter)
		var line: Line2D = cable_mgr._get_line2d(trace)
		if line:
			line.clear_points()
			for pt in pts:
				line.add_point(trace.to_local(pt))
		
		cable_mgr.SavedCables.append(trace)
		var wps: PackedVector2Array = w_data.get("waypoints", PackedVector2Array())
		if wps.size() >= 2:
			cable_mgr.cable_waypoints_dict[trace] = wps
			cable_mgr.cable_legs_dict[trace] = cable_mgr.build_legs_from_waypoints(wps)
		var corners: PackedVector2Array = w_data.get("corners", PackedVector2Array())
		if corners.size() >= 2:
			cable_mgr.cable_corners_dict[trace] = corners
			trace.set("corner_waypoints", corners)

	cable_mgr.update_cable_weights()
	
	var target_view = s.get("current_view", Global.ViewMode.PCB)
	Global.current_view = Global.ViewMode.SCHEMATIC
	get_tree().call_group("circuit_components", "_on_view_mode_changed", true)
	Base_component.update_all_circuits(get_tree())
	
	Global.current_view = target_view
	var is_sch: bool = (target_view == Global.ViewMode.SCHEMATIC)
	get_tree().call_group("circuit_components", "_on_view_mode_changed", is_sch)
	cable_mgr._on_view_mode_changed(is_sch)
	cable_mgr.notify_circuit_update()
	Base_component.update_all_circuits(get_tree())

func start_new_game(slot: int) -> void:
	Global.loaded_save_index = slot
	_reset_runtime_state()
	Global.money = 50.0
	Global.reaserch_points = 0
	Global.pending_load = {}
	autosave_enabled = true
	get_tree().change_scene_to_file(GAME_SCENE)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("display", "theme", Global.current_theme_name)
	cfg.set_value("display", "fullscreen", Global.is_fullscreen)
	cfg.set_value("audio", "master_volume", Global.master_volume)
	cfg.set_value("gameplay", "autosave", Global.autosave_setting)
	cfg.save(SETTINGS_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var saved_theme: String = cfg.get_value("display", "theme", "retro")
		if Global.THEMES.has(saved_theme):
			Global.current_theme_name = saved_theme
		
		Global.is_fullscreen = cfg.get_value("display", "fullscreen", false)
		Global.master_volume = cfg.get_value("audio", "master_volume", 1.0)
		Global.autosave_setting = cfg.get_value("gameplay", "autosave", true)
	
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if Global.is_fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)
	AudioServer.set_bus_volume_db(0, linear_to_db(Global.master_volume))
	AudioServer.set_bus_mute(0, Global.master_volume <= 0.001)
	autosave_enabled = Global.autosave_setting

func _get_components_manager() -> Node:
	var game := get_tree().current_scene
	if game and game.has_node("BuildingGrid/components"):
		return game.get_node("BuildingGrid/components")
	return get_tree().root.get_node_or_null("Game/BuildingGrid/components")

func _get_cables_manager() -> Node:
	var game := get_tree().current_scene
	if game and game.has_node("BuildingGrid/cables"):
		return game.get_node("BuildingGrid/cables")
	return get_tree().root.get_node_or_null("Game/BuildingGrid/cables")

func _find_component_resource(res_path: String, comp_id: String) -> Component:
	if res_path != "" and ResourceLoader.exists(res_path):
		var loaded := load(res_path)
		if loaded is Component:
			return loaded
	return _search_component_in_dir("res://components", comp_id)

func _search_component_in_dir(dir_path: String, comp_id: String) -> Component:
	var dir := DirAccess.open(dir_path)
	if not dir:
		return null
	for file_name in dir.get_files():
		if file_name.ends_with(".tres"):
			var res := load(dir_path.path_join(file_name))
			if res is Component and res.component_id == comp_id:
				return res
	for sub_dir in dir.get_directories():
		var found := _search_component_in_dir(dir_path.path_join(sub_dir), comp_id)
		if found:
			return found
	return null
