extends Node3D

@onready var player: CharacterBody3D = $MeliPlayer
@onready var milo: CharacterBody3D = $MiloCompanion
@onready var pedestal: Node3D = $MemoryPedestal
@onready var pedestal_gem: MeshInstance3D = $MemoryPedestal/FloatingGem
@onready var water_pool: MeshInstance3D = $WaterPool
@onready var waterfall_mesh: MeshInstance3D = $Waterfall

@onready var metrics_label: Label = $HUD/TopBar/MetricsLabel
@onready var interact_prompt: Button = $HUD/InteractPrompt
@onready var memory_panel: PanelContainer = $HUD/MemoryPanel
@onready var memory_title: Label = $HUD/MemoryPanel/VBox/Title
@onready var memory_caption: Label = $HUD/MemoryPanel/VBox/Caption
@onready var memory_tex_rect: TextureRect = $HUD/MemoryPanel/VBox/PhotoRect
@onready var close_btn: Button = $HUD/MemoryPanel/VBox/CloseBtn

@onready var touch_pad: Control = $HUD/TouchJoystick
@onready var touch_knob: ColorRect = $HUD/TouchJoystick/Knob
@onready var touch_jump_btn: Button = $HUD/TouchJumpBtn
@onready var touch_interact_btn: Button = $HUD/TouchInteractBtn

var memories: Array = []
var load_time_ms: int = 0
var is_near_pedestal: bool = false
var joy_touch_idx: int = -1

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	_load_memories()
	_setup_water_shaders()

	player.interact_requested.connect(_on_interact)
	interact_prompt.pressed.connect(_on_interact)
	touch_interact_btn.pressed.connect(_on_interact)
	touch_jump_btn.pressed.connect(func(): player.trigger_jump())
	close_btn.pressed.connect(_on_close_memory)

	memory_panel.visible = false
	interact_prompt.visible = false
	touch_interact_btn.visible = false

	# Start Kirby's Idle animation if present
	var kirby_ap := _find_anim_player($KirbyWaiter)
	if kirby_ap and kirby_ap.has_animation("Idle"):
		var a := kirby_ap.get_animation("Idle")
		if a:
			a.loop_mode = Animation.LOOP_LINEAR
		kirby_ap.play("Idle")

	load_time_ms = Time.get_ticks_msec() - t0

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var res := _find_anim_player(c)
		if res:
			return res
	return null

func _load_memories() -> void:
	if FileAccess.file_exists("res://data/memories.json"):
		var f := FileAccess.open("res://data/memories.json", FileAccess.READ)
		var json := JSON.new()
		if json.parse(f.get_as_text()) == OK and json.data is Dictionary:
			memories = json.data.get("memories", [])

func _setup_water_shaders() -> void:
	var shader_code := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec3 deep_color : source_color = vec3(0.45, 0.78, 0.96);
uniform vec3 foam_color : source_color = vec3(0.98, 0.96, 1.0);
uniform float flow_speed = 1.6;
void vertex() {
	VERTEX.y += sin(VERTEX.x * 2.0 + TIME * 2.2) * 0.04;
}
void fragment() {
	float r = sin(UV.x * 28.0 + TIME * flow_speed) * cos(UV.y * 28.0 - TIME * flow_speed * 0.8);
	float glint = smoothstep(0.55, 0.98, r * 0.5 + 0.5);
	ALBEDO = mix(deep_color, foam_color, glint * 0.45);
	ROUGHNESS = 0.16;
	ALPHA = 0.86;
}
"""
	var sh := Shader.new()
	sh.code = shader_code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	water_pool.material_override = mat

	var wf_mat := ShaderMaterial.new()
	wf_mat.shader = sh
	wf_mat.set_shader_parameter("flow_speed", 4.5)
	waterfall_mesh.material_override = wf_mat

func _process(delta: float) -> void:
	if pedestal_gem:
		pedestal_gem.rotate_y(delta * 1.4)
		pedestal_gem.position.y = 1.35 + sin(Time.get_ticks_msec() * 0.003) * 0.12

	var dist := player.global_position.distance_to(pedestal.global_position)
	is_near_pedestal = dist < 2.6 and not memory_panel.visible
	interact_prompt.visible = is_near_pedestal
	touch_interact_btn.visible = is_near_pedestal

	var fps := Engine.get_frames_per_second()
	var ram_mb := OS.get_static_memory_usage() / (1024.0 * 1024.0)
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	metrics_label.text = "Godot 4.5 (WebGL2) · %d FPS · RAM: %.1f MB · Draws: %d · Carga: %d ms · %s" % [
		fps, ram_mb, draws, load_time_ms, player.current_state
	]

func _on_interact() -> void:
	if not is_near_pedestal:
		return
	player.trigger_interact()
	player.set_zoom_cinematic(true)
	milo.trigger_celebrate()

	if memories.size() > 0:
		var mem: Dictionary = memories[0]
		memory_title.text = str(mem.get("title", "Recuerdo de Meli"))
		memory_caption.text = str(mem.get("caption", "Fotografía real de smeli"))
		var fname: String = str(mem.get("filename", ""))
		var img_path := "res://assets/smeli/" + fname
		if ResourceLoader.exists(img_path):
			memory_tex_rect.texture = load(img_path)
	memory_panel.visible = true

func _on_close_memory() -> void:
	memory_panel.visible = false
	player.set_zoom_cinematic(false)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		var rect := touch_pad.get_global_rect()
		if ev.pressed and rect.has_point(ev.position) and joy_touch_idx == -1:
			joy_touch_idx = ev.index
			_update_joystick(ev.position)
		elif not ev.pressed and ev.index == joy_touch_idx:
			joy_touch_idx = -1
			player.virtual_move = Vector2.ZERO
			touch_knob.position = (touch_pad.size - touch_knob.size) * 0.5
	elif event is InputEventScreenDrag:
		var evd := event as InputEventScreenDrag
		if evd.index == joy_touch_idx:
			_update_joystick(evd.position)

func _update_joystick(pos: Vector2) -> void:
	var rect := touch_pad.get_global_rect()
	var center := rect.position + rect.size * 0.5
	var max_r := rect.size.x * 0.42
	var delta := pos - center
	if delta.length() > max_r:
		delta = delta.normalized() * max_r
	touch_knob.position = (touch_pad.size - touch_knob.size) * 0.5 + delta
	player.virtual_move = delta / max_r
