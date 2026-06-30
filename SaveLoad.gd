extends Node

signal StartGame

var save_path = str("user://saves/" + GlobalData.version + "_saveload")
var save_location := str("user://saves/" + GlobalData.version + "_saveload1.json")

var save_contents := {
	"scene_path": "",
	
	"player_position": {"x": 0.0, "y": 0.0},
	"player_inventory": [],
	"player_quests": {},
	"player_squirrel": "",
	"player_health": 100,
	"current_interactable": '',
	'interacting': false,
	'E visible': false,
	
	'respawn_pos': Vector2(0,0),
	'respawn_scene': 'res://testing/test.tscn',
	
	'equipped_weapon': '',
	'equipped_hat': '',
	'equipped_armor': '',
	
	"chest_data": {},
	
	"time": 800,
	"stretch_factor": 1,
	"degree": 0.0,
	"days_passed": 0,
	
	"GLOBAL_NPC_DATA": {},
	"npc_data": {},
	
	'weather': '',
	
	'maser_volume': 0,
	'sfx_volume': 0,
}
var timer = Timer.new()

var loaded = false

var intialized_world = false

var player_respawn_scene = 'res://scenes/buildings/squirrel_haven.tscn'
var player_respawn_position = Vector2(409.0,45.0)
var respawning: bool = false

func _ready():
	timer.autostart = true
	timer.wait_time = 120
	timer.connect('timeout', timeout)
	timer.start()

func timeout():
	print('save timer timeout')
	if GlobalData.player_node.get_parent() is RoomSingleton:
		_save(true)
	else:
		_save()
		
func _save(singlton:bool = false):
	if !singlton and GlobalData.player_node.get_parent() != null:
		
		for child in GlobalData.player_node.get_parent().get_children():
			if 'Chunk' in child.name:
				for chunk in child.get_child(0).get_children():
					child.save_node_to_disk(chunk)
			
	else:
		NodeSerializer.serialize_to_tscn(GlobalData.player_node.get_parent(), GlobalData.player_node.get_parent().save_path)	
				
	save_contents["player_position"] = {
		"x": GlobalData.player_node.global_position.x,
		"y": GlobalData.player_node.global_position.y
	}
	
	if GlobalData.player_node.get_parent() != null:
		save_contents["scene_path"] = GlobalData.player_node.get_parent().scene_file_path
	else:
		save_contents["scene_path"] = 'res://testing/test.tscn'
		
	
	save_contents["player_quests"] = GlobalData.player_node.quests
	save_contents["chest_data"] = StorageManager.chest_data
	save_contents["player_squirrel"] = GlobalData.PlayerCharPath
	save_contents["player_health"] = GlobalData.player_node.health
	save_contents['current_interactable'] = GlobalData.player_node.current_interactable.get_path() if GlobalData.player_node.current_interactable != null else null
	save_contents['interacting'] = GlobalData.player_node.can_interact
	save_contents['E visible'] =  GlobalData.player_node.E.visible
	save_contents["squirrels"] = GlobalData.past_squirrels
	
	save_contents['respawn_pos'] = player_respawn_position
	save_contents['respawn_scene'] = player_respawn_scene
	
	save_contents['equipped_weapon'] = GlobalData.equipped_weapon
	print(save_contents['equipped_weapon'])
	save_contents['equipped_hat'] = GlobalData.equipped_hat
	save_contents['equipped_armor'] = GlobalData.equipped_armor
	
	save_contents['time'] = Clock.military_time
	save_contents['stretch_factor'] = Clock.stretch_factor
	save_contents['degree'] = Clock.degree
	save_contents['days_passed'] = Clock.days_passed
	
	save_contents['GLOBAL_NPC_DATA'] = GlobalData.npc_data
	save_contents['npc_data'] = StorageManager.npc_data
	
	save_contents['camera_limit_left'] = GlobalData.player_node.get_node('Camera2D').limit_left
	save_contents['camera_limit_right'] = GlobalData.player_node.get_node('Camera2D').limit_right
	save_contents['camera_limit_top'] = GlobalData.player_node.get_node('Camera2D').limit_top
	save_contents['camera_limit_bottom'] = GlobalData.player_node.get_node('Camera2D').limit_bottom

	save_contents['weather'] = GlobalData.current_weather
	
	var master_index = AudioServer.get_bus_index("Master")
	save_contents['master_volume'] = AudioServer.get_bus_volume_db(master_index)
	
	var sfx_index = AudioServer.get_bus_index("Master")
	save_contents['sfx_volume'] = AudioServer.get_bus_volume_db(sfx_index)

	#<---Save inventory--->
	save_contents["player_inventory"] = []
	for i in GlobalData.inventory:
		if i != null:
			save_contents["player_inventory"].append(
				
				{
					"name": i['name'],
					"quantity": i['quantity']
				}
			)
		
	#<---Save Chest Data--->
	save_contents["chest_data"] = {}
	for i in StorageManager.chest_data:
		if i != null:
			
			var items = [
				
			]
	
			if 'inventory' in StorageManager.chest_data[i].keys():
				for j in StorageManager.chest_data[i]['inventory']:
					if j != null:
						items.append(
							
						{
								"name": j['name'],
								"quantity": j['quantity']
							}
							
						)
			
			
		
		
				save_contents["chest_data"][i] = {
					"health": StorageManager.chest_data[i]['health'],
					"items": items
				}
					
	
	#<---Save Npc data--->
	DirAccess.make_dir_recursive_absolute("user://saves/")
	
	var file := FileAccess.open(save_location, FileAccess.WRITE)
	
	if file == null:
		push_error("Save failed: " + str(FileAccess.get_open_error()))
		return
	
	
	file.store_string(JSON.stringify(save_contents))
	file.flush()
	file.close()
	
func _load():
	if not FileAccess.file_exists(save_location):

		return

	call_deferred("load_data") 

func load_data():
	loaded = true
	StorageManager.loading = false

	var file := FileAccess.open(save_location, FileAccess.READ)
	if file == null:
		push_error("Load failed: " + str(FileAccess.get_open_error()))
		return

	var parsed = JSON.parse_string(file.get_as_text())
	file.close()

	if parsed == null:
		push_error("Save file corrupted or invalid JSON")
		return

	get_tree().change_scene_to_file(parsed["scene_path"])
	await get_tree().process_frame

	GlobalData.player_node.global_position = Vector2(
		_get_key(parsed, "player_position", {"x": 0.0, "y": 0.0})["x"],
		_get_key(parsed, "player_position", {"x": 0.0, "y": 0.0})["y"]
	)

	GlobalData.player_node.quests    = _get_key(parsed, "player_quests", {})
	GlobalData.PlayerCharPath        = _get_key(parsed, "player_squirrel", "")
	GlobalData.player_node._update_sprites()
	GlobalData.player_node.health    = _get_key(parsed, "player_health", 100)

	# BUG FIX: original code assigned all three to equipped_armor
	GlobalData.equipped_weapon = _get_key(parsed, "equipped_weapon", "")
	GlobalData.equipped_hat    = _get_key(parsed, "equipped_hat", "")
	GlobalData.equipped_armor  = _get_key(parsed, "equipped_armor", "")

	GlobalData.current_weather = _get_key(parsed, "weather", "")

	GlobalData.player_node.E.visible = _get_key(parsed, "E visible", false)
	GlobalData.player_node.can_interact = _get_key(parsed, "interacting", false)
	GlobalData.past_squirrels = _get_key(parsed, "squirrels", ['basic'])

	player_respawn_position = _get_key(parsed, 'respawn_pos', Vector2(0,0))
	player_respawn_scene = _get_key(parsed, 'respawn_scene', 'res://testing/test.tscn')
	
	var interactable_path = _get_key(parsed, "current_interactable", null)
	if interactable_path != null:
		var node_name = interactable_path.get_file()
		if  GlobalData.player_node.get_parent() is not RoomSingleton:
			var node = await GlobalData.player_node.get_parent().get_node("ChunkManager").get_npc(node_name)
			if node != null:
				GlobalData.player_node.current_interactable = node.get_node(str(node.name))
		else:
			GlobalData.player_node.current_interactable = GlobalData.player_node.get_parent().get_node(node_name)

	Clock.military_time = _get_key(parsed, "time", 800)
	Clock.stretch_factor = _get_key(parsed, "stretch_factor", 1)
	Clock.degree = _get_key(parsed, 'degree', 0.0)
	Clock.days_passed = _get_key(parsed, 'days_passed', 0)

	GlobalData.npc_data = _get_key(parsed, "GLOBAL_NPC_DATA", {})
	for npc in GlobalData.npc_data:
		var NPC = GlobalData.npc_data[npc]
		if NPC.has("texture_path"):
			NPC["texture"] = load(NPC["texture_path"])
	StorageManager.npc_data = _get_key(parsed, "npc_data", {})
	
	
	GlobalData.player_node.get_node('Camera2D').limit_left = _get_key(parsed, 'camera_limit_left', -10000000)
	GlobalData.player_node.get_node('Camera2D').limit_right = _get_key(parsed, 'camera_limit_right', 10000000)
	GlobalData.player_node.get_node('Camera2D').limit_top = _get_key(parsed, 'camera_limit_top', -10000000)
	GlobalData.player_node.get_node('Camera2D').limit_bottom = _get_key(parsed, 'camera_limit_bottom', 10000000)
	
	# Chest data
	var chest_index = 0
	for i in _get_key(parsed, "chest_data", {}):
		if i != null:
			var loaded_items = []
			var index = 1
			for j in parsed["chest_data"][i]["items"]:
				if j != null:
					var item = GlobalData.item_data[j["name"]].duplicate(true)
					item["quantity"] = int(j["quantity"])
					loaded_items.append(item)
					index += 1
			if index <= 12:
				for k in range(13 - index):
					loaded_items.append(null)
			StorageManager.chest_data[parsed["chest_data"].keys()[chest_index]] = {
				"health": parsed["chest_data"][i]["health"],
				"inventory": loaded_items
			}
			chest_index += 1

	# Inventory
	GlobalData.inventory.clear()
	GlobalData.inventory.resize(12)
	for idx in range(GlobalData.inventory.size()):
		GlobalData.inventory[idx] = null

	for i in _get_key(parsed, "player_inventory", []):
		if i != null:
			var item = GlobalData.item_data[i["name"].replace(" ", "_").replace("'s", "")].duplicate(true)
			item["quantity"] = int(i["quantity"])
			GlobalData.add_item(item)

func _get_key(parsed: Dictionary, key: String, default: Variant) -> Variant:
	return parsed[key] if parsed.has(key) else default

func set_spawn() -> void:
	player_respawn_position = GlobalData.player_node.global_position
	player_respawn_scene = GlobalData.player_node.get_parent().scene_file_path
	
	GlobalData.player_node.velocity = Vector2.ZERO
	GlobalData.player_node.can_move = true
	GlobalData.player_node.health = GlobalData.player_node.max_health
	
	GlobalData.player_node.get_parent().get_node("playerUI/health_bar").value = GlobalData.player_node.max_health 
	GlobalData.player_node.anim_player.play("idle")
	

func respawn() -> void:

	respawning = true
	_save()
	var drop_position = GlobalData. player_node.global_position
	var drop_offset = Vector2(0, 50)
	
	var old_spawn_pos = player_respawn_position
	#await get_tree().scene_changed
	await get_tree().process_frame
	GlobalData.player_node.global_position = old_spawn_pos
	#print(GlobalData.player_node.position)
	#print('spawn pos:', player_respawn_position)
	#print('old sp: ', old_spawn_pos)
	
	for item in GlobalData.inventory:
		if item != null:
			for i in range(item['quantity']):
				drop_offset = drop_offset.rotated(GlobalData.player_node.rotation)
				GlobalData.drop_item(item, drop_position + drop_offset)
				GlobalData.remove_item(item['name'])
				
	GlobalData.player_node.get_parent().get_node("playerUI/transition_shader/AnimationPlayer").play("circle_show_animation")
	get_tree().paused = false
	
	while GlobalData.player_node.get_parent() == null:
		await get_tree().process_frame	
	
	if player_respawn_scene != str(GlobalData.player_node.get_parent().scene_file_path):
		get_tree().change_scene_to_file(player_respawn_scene)
	else:
		get_tree().reload_current_scene()
