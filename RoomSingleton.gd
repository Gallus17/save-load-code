extends Node
class_name RoomSingleton

var save_path: String

func _ready() -> void:
	
	#print(SaveLoad.respawning)
	if !SaveLoad.respawning:
		if GlobalData.player_Start_position != Vector2.ZERO:
			GlobalData.player_node.position = GlobalData.player_Start_position
	
	var ui_instance = load("res://scenes/GUIs/player_ui.tscn").instantiate()
	add_child(ui_instance)
	
	$'playerUI/transition_shader/AnimationPlayer'.play("circle_show_animation")
	await get_tree().process_frame
	$"playerUI/cover up".hide()
	$"playerUI/health_bar".max_value = GlobalData.player_node.max_health
	$"playerUI/health_bar".value = GlobalData.player_node.health
	
	for i in GlobalData.inventory:
		if i != null:
			if i['name'] == 'acorn':
				$"playerUI/Label".text = '     '+str(i['quantity'])
	
	# Build path after node is in tree so `name` is correct
	var slot := _slot_from_save_location()
	var folder := "user://saves/" + GlobalData.version \
		+ "_saveload" + str(slot) + "/RoomSingletons/"
	DirAccess.make_dir_recursive_absolute(folder)
	save_path = folder + str(name) + ".tscn"
	print('room_save path = ', save_path)
	if !has_meta("loaded_from_save"):
		print('no meta')
		return
	
	if !SaveLoad.intialized_world:
		SaveLoad.intialized_world = true
		SaveLoad._save(true)
		
	if not FileAccess.file_exists(save_path):
		print('no file')
		return

	var instance := NodeSerializer.load_or_instantiate(
		save_path,
		null,
		func(n): n.set_meta("loaded_from_save", true)
	)
	if instance == null:
		return
	

	get_parent().add_child(instance)
	NodeSerializer.finalize_load(instance)
	queue_free()


func _slot_from_save_location() -> int:
	var path: String = SaveLoad.save_location
	var file_base := path.get_file().get_basename()
	var after := file_base.get_slice("saveload", 1)
	var slot := after.to_int()
	return slot if slot > 0 else 1
