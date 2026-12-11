extends CharacterBody3D

signal interact_requested
signal state_changed(state_name: String)

@export var walk_speed: float = 2.65
@export var run_speed: float = 5.20
@export var acceleration: float = 13.0
@export var deceleration: float = 16.0
@export var jump_velocity: float = 7.4
@export var turn_speed: float = 9.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var camera_yaw: float = 0.0
var camera_pitch: float = -0.26
var camera_sens: float = 1.0
var invert_camera_y: bool = false
var camera_distance: float = 6.8

var virtual_move: Vector2 = Vector2.ZERO
var virtual_run: bool = false
var is_zoomed: bool = false
var is_demo_controlled: bool = false
var near_interactable: bool = false

var was_in_air: bool = false
var land_timer: float = 0.0
var interact_timer: float = 0.0
var celebrate_timer: float = 0.0
var hug_timer: float = 0.0
var turn_timer: float = 0.0
var current_state: String = "Idle"

@onready var visual_root: Node3D = $VisualRoot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera_pivot: Node3D = $CameraPivot

var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var state_machine: AnimationNodeStateMachinePlayback
var skeleton: Skeleton3D
var bone_ids: Dictionary = {}

var expression_meshes: Array[MeshInstance3D] = []
var active_expression: String = "Smile"
var blink_timer: float = 2.6

# Damped spring secondary physics state
var sec_pitch: float = 0.0
var sec_pitch_vel: float = 0.0
var sec_roll: float = 0.0
var sec_roll_vel: float = 0.0
var prev_yaw: float = 0.0

func _ready() -> void:
	floor_snap_length = 0.28
	floor_max_angle = deg_to_rad(46.0)
	_collect_expression_meshes(visual_root)
	skeleton = _find_skeleton(visual_root)
	if skeleton:
		for bname in ["HairL", "HairR", "HairBackL", "HairBackR", "CapeBack", "CapeL", "CapeR", "SkirtF", "SkirtB"]:
			var idx := skeleton.find_bone(bname)
			if idx >= 0:
				bone_ids[bname] = idx
	_setup_animation_tree()
	set_expression("Smile", 0.65)
	prev_yaw = visual_root.rotation.y

func _collect_expression_meshes(node: Node) -> void:
	if node is MeshInstance3D and node.get_blend_shape_count() > 0:
		expression_meshes.append(node)
	for c in node.get_children():
		_collect_expression_meshes(c)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var res := _find_skeleton(c)
		if res:
			return res
	return null

func set_expression(expr_name: String, weight: float = 1.0) -> void:
	active_expression = expr_name
	for m in expression_meshes:
		for i in range(m.get_blend_shape_count()):
			var bname := str(m.mesh.get_blend_shape_name(i))
			if bname == "Blink":
				continue
			m.set_blend_shape_value(i, weight if bname == expr_name else 0.0)

func _setup_animation_tree() -> void:
	anim_player = _find_anim_player(visual_root)
	if not anim_player:
		return

	for anim_name in anim_player.get_animation_list():
		var anim := anim_player.get_animation(anim_name)
		if anim:
			if anim_name in ["Idle", "Walk", "Run", "Fall", "Celebrate"]:
				anim.loop_mode = Animation.LOOP_LINEAR
			else:
				anim.loop_mode = Animation.LOOP_NONE

	anim_tree = AnimationTree.new()
	add_child(anim_tree)
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)

	var sm := AnimationNodeStateMachine.new()

	# Locomotion BlendTree = BlendSpace1D -> TimeScale (prevents foot sliding!)
	var loco_bt := AnimationNodeBlendTree.new()
	var loco_bs := AnimationNodeBlendSpace1D.new()
	loco_bs.min_space = 0.0
	loco_bs.max_space = 1.0

	var n_idle := AnimationNodeAnimation.new()
	n_idle.animation = &"Idle"
	loco_bs.add_blend_point(n_idle, 0.0)

	var n_walk := AnimationNodeAnimation.new()
	n_walk.animation = &"Walk"
	loco_bs.add_blend_point(n_walk, 0.50)

	var n_run := AnimationNodeAnimation.new()
	n_run.animation = &"Run"
	loco_bs.add_blend_point(n_run, 1.0)

	var loco_scale := AnimationNodeTimeScale.new()
	loco_bt.add_node(&"Blend", loco_bs, Vector2(-220, 0))
	loco_bt.add_node(&"Scale", loco_scale, Vector2(40, 0))
	loco_bt.connect_node(&"Scale", 0, &"Blend")
	loco_bt.connect_node(&"output", 0, &"Scale")
	sm.add_node(&"Locomotion", loco_bt)

	for st in ["Jump", "Fall", "Land", "Turn", "Interact", "Celebrate", "Hug"]:
		if anim_player.has_animation(st):
			var node := AnimationNodeAnimation.new()
			node.animation = StringName(st)
			sm.add_node(StringName(st), node)

	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", &"Locomotion", start_tr)

	for st in ["Jump", "Fall", "Land", "Turn", "Interact", "Celebrate", "Hug"]:
		if sm.has_node(StringName(st)):
			var t_to := AnimationNodeStateMachineTransition.new()
			t_to.xfade_time = 0.16
			sm.add_transition(&"Locomotion", StringName(st), t_to)

			var t_back := AnimationNodeStateMachineTransition.new()
			t_back.xfade_time = 0.20
			sm.add_transition(StringName(st), &"Locomotion", t_back)

	if sm.has_node(&"Jump") and sm.has_node(&"Fall"):
		var t_jf := AnimationNodeStateMachineTransition.new()
		t_jf.xfade_time = 0.16
		sm.add_transition(&"Jump", &"Fall", t_jf)

	if sm.has_node(&"Fall") and sm.has_node(&"Land"):
		var t_fl := AnimationNodeStateMachineTransition.new()
		t_fl.xfade_time = 0.10
		sm.add_transition(&"Fall", &"Land", t_fl)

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

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		rotate_camera(-event.relative.x * 0.005, -event.relative.y * 0.004)
	elif event.is_action_pressed("interact"):
		interact_requested.emit()

func rotate_camera(dx: float, dy: float) -> void:
	var y_sign := -1.0 if invert_camera_y else 1.0
	camera_yaw += dx * camera_sens
	camera_pitch = clamp(camera_pitch + dy * camera_sens * y_sign, -0.78, 0.15)

func trigger_jump() -> void:
	if is_on_floor() and not is_zoomed:
		velocity.y = jump_velocity

func trigger_interact() -> void:
	interact_timer = 0.90
	celebrate_timer = 1.6

func trigger_celebrate() -> void:
	celebrate_timer = 2.0

func trigger_hug() -> void:
	hug_timer = 1.4

func set_zoom_cinematic(zoom: bool) -> void:
	is_zoomed = zoom

func _physics_process(delta: float) -> void:
	camera_pivot.rotation.y = lerp_angle(camera_pivot.rotation.y, camera_yaw, delta * 12.0)
	camera_pivot.rotation.x = lerp(camera_pivot.rotation.x, camera_pitch, delta * 12.0)
	var target_len := 2.8 if is_zoomed else camera_distance
	spring_arm.spring_length = lerp(spring_arm.spring_length, target_len, delta * 6.0)

	if not is_on_floor():
		velocity.y -= gravity * delta
		was_in_air = true
	elif was_in_air:
		was_in_air = false
		land_timer = 0.24

	var input_vec := virtual_move
	if not is_demo_controlled:
		var kb := Vector2(
			Input.get_axis("move_left", "move_right"),
			Input.get_axis("move_forward", "move_back")
		)
		if kb.length() > 0.08:
			input_vec = kb
		if Input.is_action_just_pressed("jump"):
			trigger_jump()

	var is_running := Input.is_action_pressed("run") or virtual_run or virtual_move.length() > 0.88
	var target_speed := run_speed if is_running else walk_speed

	if input_vec.length() > 0.08 and not is_zoomed:
		var mag := clampf(input_vec.length(), 0.0, 1.0)
		var cam_basis := Basis(Vector3.UP, camera_yaw)
		var dir := (cam_basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
		velocity.x = move_toward(velocity.x, dir.x * target_speed * mag, acceleration * delta)
		velocity.z = move_toward(velocity.z, dir.z * target_speed * mag, acceleration * delta)

		var target_yaw := atan2(dir.x, dir.z)
		var angle_diff := wrapf(target_yaw - visual_root.rotation.y, -PI, PI)
		if absf(angle_diff) > 1.85 and Vector2(velocity.x, velocity.z).length() < 0.85:
			turn_timer = 0.32
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, turn_speed * delta)
		visual_root.rotation.z = lerpf(visual_root.rotation.z, clampf(-angle_diff * 0.14, -0.12, 0.12), delta * 8.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)
		visual_root.rotation.z = lerpf(visual_root.rotation.z, 0.0, delta * 10.0)

	move_and_slide()
	if is_on_floor():
		var fn := get_floor_normal()
		var local_n := visual_root.global_transform.basis.inverse() * fn
		visual_root.rotation.x = lerpf(visual_root.rotation.x, clampf(local_n.z * 0.25, -0.18, 0.18), delta * 8.0)
	else:
		visual_root.rotation.x = lerpf(visual_root.rotation.x, 0.0, delta * 8.0)

	_update_animations(delta)
	_update_expressions(delta)
	_update_secondary_physics(delta)

func _update_animations(delta: float) -> void:
	if not anim_tree or not state_machine:
		return

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var blend_val := 0.0
	var time_scale := 1.0
	if horiz_speed > 0.12:
		if horiz_speed <= walk_speed:
			blend_val = clampf(0.25 + (horiz_speed / walk_speed) * 0.25, 0.0, 0.50)
		else:
			blend_val = clampf(0.50 + ((horiz_speed - walk_speed) / maxf(0.1, run_speed - walk_speed)) * 0.50, 0.50, 1.0)
		var natural_clip_speed := lerpf(1.70, 3.68, clampf((blend_val - 0.50) * 2.0, 0.0, 1.0))
		time_scale = clampf(horiz_speed / natural_clip_speed, 0.35, 2.10)

	anim_tree.set("parameters/Locomotion/Blend/blend_position", blend_val)
	anim_tree.set("parameters/Locomotion/Scale/scale", time_scale)

	if hug_timer > 0.0:
		hug_timer -= delta
		_travel_to("Hug")
	elif interact_timer > 0.0:
		interact_timer -= delta
		_travel_to("Interact")
	elif celebrate_timer > 0.0 and is_on_floor() and horiz_speed < 0.4:
		celebrate_timer -= delta
		_travel_to("Celebrate")
	elif not is_on_floor():
		if velocity.y > 0.4:
			_travel_to("Jump")
		else:
			_travel_to("Fall")
	elif land_timer > 0.0:
		land_timer -= delta
		_travel_to("Land")
	elif turn_timer > 0.0:
		turn_timer -= delta
		_travel_to("Turn")
	else:
		_travel_to("Locomotion")

	var label := "Idle"
	if hug_timer > 0.0:
		label = "Hug"
	elif not is_on_floor():
		label = "Jump" if velocity.y > 0.4 else "Fall"
	elif interact_timer > 0.0:
		label = "Interact"
	elif celebrate_timer > 0.0 and horiz_speed < 0.4:
		label = "Celebrate"
	elif horiz_speed > run_speed * 0.72:
		label = "Run"
	elif horiz_speed > 0.25:
		label = "Walk"
	if label != current_state:
		current_state = label
		state_changed.emit(label)

func _update_expressions(delta: float) -> void:
	if is_zoomed or hug_timer > 0.0:
		if active_expression != "Tender":
			set_expression("Tender", 0.92)
	elif celebrate_timer > 0.0:
		if active_expression != "Laugh":
			set_expression("Laugh", 0.95)
	elif not is_on_floor() and velocity.y > 0.5:
		if active_expression != "Surprise":
			set_expression("Surprise", 0.65)
	elif near_interactable:
		if active_expression != "Curious":
			set_expression("Curious", 0.75)
	elif active_expression != "Smile":
		set_expression("Smile", 0.65)

	blink_timer -= delta
	var blink_val := 0.0
	if blink_timer <= 0.0:
		if blink_timer > -0.15:
			blink_val = sin((-blink_timer / 0.15) * PI)
		else:
			blink_timer = randf_range(2.4, 4.8)
	for m in expression_meshes:
		var idx := m.find_blend_shape_by_name("Blink")
		if idx >= 0:
			m.set_blend_shape_value(idx, blink_val)

func _update_secondary_physics(delta: float) -> void:
	if not skeleton or bone_ids.is_empty():
		return
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var turn_rate := wrapf(visual_root.rotation.y - prev_yaw, -PI, PI) / maxf(delta, 0.001)
	prev_yaw = visual_root.rotation.y

	var target_pitch := clampf(horiz_speed * 0.045 - velocity.y * 0.04, -0.25, 0.42)
	var target_roll := clampf(turn_rate * 0.035, -0.28, 0.28)

	# Damped spring integration
	var stiffness := 42.0
	var damping := 8.5
	sec_pitch_vel += ((target_pitch - sec_pitch) * stiffness - sec_pitch_vel * damping) * delta
	sec_pitch += sec_pitch_vel * delta
	sec_roll_vel += ((target_roll - sec_roll) * stiffness - sec_roll_vel * damping) * delta
	sec_roll += sec_roll_vel * delta

	for bname in ["HairBackL", "HairBackR", "CapeBack"]:
		if bone_ids.has(bname):
			var bid: int = bone_ids[bname]
			var q := Quaternion.from_euler(Vector3(sec_pitch, 0.0, sec_roll))
			skeleton.set_bone_pose_rotation(bid, skeleton.get_bone_pose_rotation(bid) * q)
	for bname in ["CapeL", "CapeR", "HairL", "HairR"]:
		if bone_ids.has(bname):
			var bid: int = bone_ids[bname]
			var s := -1.0 if bname.ends_with("L") else 1.0
			var q := Quaternion.from_euler(Vector3(sec_pitch * 0.65, 0.0, sec_roll * 0.7 + s * horiz_speed * 0.015))
			skeleton.set_bone_pose_rotation(bid, skeleton.get_bone_pose_rotation(bid) * q)

func _travel_to(node_name: String) -> void:
	if state_machine and anim_player and anim_player.has_animation(node_name):
		if state_machine.get_current_node() != StringName(node_name):
			state_machine.travel(StringName(node_name))
