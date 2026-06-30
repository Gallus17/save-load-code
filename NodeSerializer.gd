class_name NodeSerializer

const ANIM_META_KEY := "_saved_anim_state"

# ---------------------------------------------------------------------------
# SERIALIZE
# Snapshots AnimationPlayer states, detaches runtime nodes, packs, saves,
# then re-attaches runtime nodes so the live node keeps working.
# Works on any Node subtree.
# ---------------------------------------------------------------------------
static func serialize_to_tscn(node: Node, save_path: String) -> void:
	print('save path ', save_path)
	DirAccess.make_dir_recursive_absolute(save_path.get_base_dir())
	_snapshot_animation_players(node)

	var runtime_nodes: Array[Node] = []
	_collect_runtime_nodes(node, runtime_nodes)

	var exempt_nodes: Array[Node] = []
	_collect_exempt_nodes(node, exempt_nodes)

	var detached := runtime_nodes + exempt_nodes
	for n in detached:
		n.get_parent().remove_child(n)

	_set_owner_recursive(node, node)

	var packed := PackedScene.new()
	var pack_result := packed.pack(node)
	if pack_result == OK:
		var save_result := ResourceSaver.save(packed, save_path)
		if save_result != OK:
			push_error("NodeSerializer: ResourceSaver.save failed (err %d) path=%s"
				% [save_result, save_path])
	else:
		push_error("NodeSerializer: PackedScene.pack failed (err %d) path=%s"
			% [pack_result, save_path])

	for n in detached:
		node.add_child(n)

# ---------------------------------------------------------------------------
# DESERIALIZE — call AFTER add_child() so AnimationPlayers are in the tree
# ---------------------------------------------------------------------------
static func restore_animation_players(node: Node) -> void:
	_restore_animation_players(node)

# ---------------------------------------------------------------------------
# PRIVATE HELPERS
# ---------------------------------------------------------------------------
static func _snapshot_animation_players(node: Node) -> void:
	for child in node.get_children():
		if child is AnimationPlayer:
			var ap := child as AnimationPlayer
			ap.set_meta(ANIM_META_KEY, {
				"animation":  ap.current_animation,
				"position":   ap.current_animation_position,
				"is_playing": ap.is_playing()
			})
		_snapshot_animation_players(child)

static func _restore_animation_players(node: Node) -> void:
	for child in node.get_children():
		if child is AnimationPlayer:
			var ap := child as AnimationPlayer
			if ap.has_meta(ANIM_META_KEY):
				var state: Dictionary = ap.get_meta(ANIM_META_KEY)
				var anim_name: String = state.get("animation", "")
				var anim_pos: float   = state.get("position",  0.0)
				var was_playing: bool = state.get("is_playing", false)

				if anim_name != "" and ap.has_animation(anim_name):
					ap.play(anim_name)
					ap.seek(anim_pos, true)
					if not was_playing:
						ap.pause()

				ap.remove_meta(ANIM_META_KEY)
		_restore_animation_players(child)

static func _set_owner_recursive(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		_set_owner_recursive(child, owner_node)

static func _collect_runtime_nodes(node: Node, out: Array[Node]) -> void:
	for child in node.get_children():
		if child.has_meta("runtime_spawned"):
			out.append(child)
		else:
			_collect_runtime_nodes(child, out)

# Collects nodes in the SaveExempt group. Stops descending into a branch once
# a SaveExempt node is found, since its children will be detached with it.
static func _collect_exempt_nodes(node: Node, out: Array[Node]) -> void:
	for child in node.get_children():
		if child.is_in_group("SaveExempt"):
			out.append(child)
		else:
			_collect_exempt_nodes(child, out)

# ---------------------------------------------------------------------------
# Load a node from a saved .tscn if it exists, otherwise instantiate from
# fallback_scene. Returns null on failure.
# Call mark_fn (if provided) BEFORE add_child, restore AFTER.
# ---------------------------------------------------------------------------
static func load_or_instantiate(
	save_path:      String,
	fallback_scene: PackedScene,
	before_add_fn:  Callable = Callable(),  # called on instance before add_child
) -> Node:
	var instance: Node = null

	if FileAccess.file_exists(save_path):
		var packed := ResourceLoader.load(
			save_path, "", ResourceLoader.CACHE_MODE_IGNORE
		) as PackedScene
		if packed == null:
			push_error("NodeSerializer: failed to load packed scene: " + save_path)
			return null
		instance = packed.instantiate()
		if before_add_fn.is_valid():
			before_add_fn.call(instance)
	else:
		if fallback_scene == null:
			push_error("NodeSerializer: no save found and no fallback scene provided.")
			return null
		instance = fallback_scene.instantiate()

	return instance

# ---------------------------------------------------------------------------
# Call this AFTER add_child() to restore AnimationPlayer states.
# Wraps restore_animation_players so callers don't need to import NodeSerializer.
# ---------------------------------------------------------------------------
static func finalize_load(instance: Node) -> void:
	restore_animation_players(instance)
