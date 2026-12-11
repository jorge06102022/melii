extends CharacterBody3D

@export var target_path: NodePath
@export var follow_distance: float = 2.0
@export var walk_speed: float = 4.2
@export var run_speed: float = 6.8

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var target_node: Node3D
var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var state_machine: AnimationNodeStateMachinePlayback
var celebrate_timer: float = 0.0

@onready var visual_root: Node3D = $VisualRoot

func _ready() -> void:
	if target_path:
		target_node = get_node_or_null(target_path)
	_setup_animation_tree()

func _setup_animation_tree() -> void:
	anim_player = _find_anim_player(visual_root)
	if not anim_player:
		return

	for anim_name in anim_player.get_animation_list():
		var anim := anim_player.get_animation(anim_name)
		if anim:
			anim.loop_mode = Animation.LOOP_LINEAR

	anim_tree = AnimationTree.new()
	add_child(anim_tree)
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)

	var sm := AnimationNodeStateMachine.new()
	for st in ["Sit", "Idle", "Walk", "Run", "Celebrate"]:
		if anim_player.has_animation(st):
			var node := AnimationNodeAnimation.new()
			node.animation = StringName(st)
			sm.add_node(StringName(st), node)

	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", &"Sit", start_tr)

	for a in ["Sit", "Idle", "Walk", "Run", "Celebrate"]:
		for b in ["Sit", "Idle", "Walk", "Run", "Celebrate"]:
			if a != b and sm.has_node(StringName(a)) and sm.has_node(StringName(b)):
				var tr := AnimationNodeStateMachineTransition.new()
				tr.xfade_time = 0.22
				sm.add_transition(StringName(a), StringName(b), tr)

	anim_tree.tree_root = sm
	anim_tree.active = true
	state_machine = anim_tree.get("parameters/playback")

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var res := _find_anim_player(c)
		if res:
			return res
	return null

func trigger_celebrate() -> void:
	celebrate_timer = 2.2

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	var next_anim := "Sit"
	if target_node:
		var to_player := target_node.global_position - global_position
		var flat := Vector3(to_player.x, 0.0, to_player.z)
		var dist := flat.length()

		if dist > follow_distance:
			var dir := flat.normalized()
			var spd := run_speed if dist > 5.2 else walk_speed
			velocity.x = move_toward(velocity.x, dir.x * spd, 12.0 * delta)
			velocity.z = move_toward(velocity.z, dir.z * spd, 12.0 * delta)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(dir.x, dir.z), 9.0 * delta)
			next_anim = "Run" if dist > 5.2 else "Walk"
		else:
			velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(flat.x, flat.z), 6.0 * delta)
			if celebrate_timer > 0.0:
				celebrate_timer -= delta
				next_anim = "Celebrate"
			elif dist < 3.0:
				next_anim = "Idle"

	move_and_slide()
	if state_machine and anim_player and anim_player.has_animation(next_anim):
		if state_machine.get_current_node() != StringName(next_anim):
			state_machine.travel(StringName(next_anim))
