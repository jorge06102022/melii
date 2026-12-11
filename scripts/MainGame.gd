extends Node3D

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var dir_light: DirectionalLight3D = $DirectionalLight3D
@onready var world_container: Node3D = $WorldContainer
@onready var player: CharacterBody3D = $MeliPlayer
@onready var milo: CharacterBody3D = $MiloCompanion
@onready var companion: CompanionController = $CompanionActor

@onready var title_overlay: PanelContainer = $HUD/TitleOverlay
@onready var kirby_btn: Button = $HUD/TitleOverlay/VBox/CompanionRow/KirbyBtn
@onready var hk_btn: Button = $HUD/TitleOverlay/VBox/CompanionRow/HKBtn
@onready var start_btn: Button = $HUD/TitleOverlay/VBox/StartBtn

@onready var top_bar: PanelContainer = $HUD/TopBar
@onready var world_title_lbl: Label = $HUD/TopBar/HBox/WorldTitle
@onready var progress_bar: ProgressBar = $HUD/TopBar/HBox/ProgressBox/StarlightBar
@onready var progress_lbl: Label = $HUD/TopBar/HBox/ProgressBox/ProgressText
@onready var metrics_lbl: Label = $HUD/TopBar/HBox/MetricsLabel

@onready var world_btn_1: Button = $HUD/WorldSwitch/W1Btn
@onready var world_btn_2: Button = $HUD/WorldSwitch/W2Btn
@onready var world_btn_3: Button = $HUD/WorldSwitch/W3Btn
@onready var album_btn: Button = $HUD/WorldSwitch/AlbumBtn
@onready var quality_btn: Button = $HUD/WorldSwitch/QualityBtn

@onready var interact_prompt: Button = $HUD/InteractPrompt
@onready var memory_panel: PanelContainer = $HUD/MemoryPanel
@onready var memory_title: Label = $HUD/MemoryPanel/VBox/Title
@onready var memory_caption: Label = $HUD/MemoryPanel/VBox/Caption
@onready var memory_note_edit: TextEdit = $HUD/MemoryPanel/VBox/NoteEdit
@onready var memory_tex_rect: TextureRect = $HUD/MemoryPanel/VBox/PhotoRect
@onready var close_mem_btn: Button = $HUD/MemoryPanel/VBox/CloseBtn

@onready var album_panel: PanelContainer = $HUD/AlbumPanel
@onready var album_grid: GridContainer = $HUD/AlbumPanel/VBox/Scroll/Grid
@onready var close_album_btn: Button = $HUD/AlbumPanel/VBox/CloseAlbumBtn

@onready var touch_pad: Control = $HUD/TouchJoystick
@onready var touch_knob: ColorRect = $HUD/TouchJoystick/Knob
@onready var touch_jump_btn: Button = $HUD/TouchJumpBtn
@onready var touch_interact_btn: Button = $HUD/TouchInteractBtn

const SAVE_PATH := "user://meli_save.json"

var memories: Array = []
var discovered_ids: Array = []
var memory_notes: Dictionary = {}
var chosen_companion: String = "kirby"
var current_world: int = 1
var quality_idx: int = 3 # 0=Rendimiento, 1=Medio, 2=Alto, 3=Ultra
var is_forward_plus: bool = false
var renderer_tag: String = "WebGL2"
var load_time_ms: int = 0

var interactables: Array = []
var nearby_item: Dictionary = {}
var active_memory_id: String = ""
var joy_touch_idx: int = -1
var ambient_motes: MultiMeshInstance3D
var mem_ui: MemoryExperienceUI
var mobile_ui: MobileControlsUI
var control_settings: Dictionary = {}
var base_light_energy: float = 0.85
var preview_open_mem_id: String = ""
var preview_open_album: bool = false
var demo_30s_dir: String = ""
var loco_test_dir: String = ""
var audit_cards_dir: String = ""

# Physical 3D placements for all 17 unique memories across the 3 worlds
const MEMORY_PLACEMENTS := {
	# World 1 — Cielo de Algodón (6)
	"mem-01": {"w": 1, "pos": Vector3(0.0, 0.14, -5.5)},      # Plaza del Pueblo
	"mem-02": {"w": 1, "pos": Vector3(-13.5, 0.1, -3.5)},     # Casa 1 Pueblo
	"mem-03": {"w": 1, "pos": Vector3(-8.0, 1.4, 28.0)},      # Pradera de las Flores
	"mem-04": {"w": 1, "pos": Vector3(26.0, 0.2, -11.5)},     # Cascada del Corazón
	"mem-05": {"w": 1, "pos": Vector3(-34.0, 4.4, -4.0)},     # Mirador de las Nubes
	"mem-06": {"w": 1, "pos": Vector3(-28.0, 1.2, 22.0)},     # Bosque de los Recuerdos
	# World 2 — Noche Estrellada Suave (6)
	"mem-07": {"w": 2, "pos": Vector3(-6.0, 0.1, 16.0)},      # Orilla Lago Lunar
	"mem-08": {"w": 2, "pos": Vector3(22.0, 0.6, -20.0)},     # Interior Biblioteca de la Esperanza
	"mem-09": {"w": 2, "pos": Vector3(0.0, 1.1, 0.0)},        # Puente de la Luna
	"mem-10": {"w": 2, "pos": Vector3(-22.0, 0.2, 16.0)},     # Bosque Nocturno
	"mem-11": {"w": 2, "pos": Vector3(12.0, 0.2, 24.0)},      # Jardín de las Estrellas
	"mem-12": {"w": 2, "pos": Vector3(0.0, 0.9, -32.0)},      # Santuario de la Esperanza
	# World 3 — Amanecer Dorado (5)
	"mem-13": {"w": 3, "pos": Vector3(18.0, 0.1, 14.0)},      # Aldea Dorada
	"mem-14": {"w": 3, "pos": Vector3(0.0, 0.1, 21.0)},       # Jardín de los Deseos (Árbol)
	"mem-15": {"w": 3, "pos": Vector3(0.0, 1.0, 0.0)},        # Puente de los Sueños
	"mem-16": {"w": 3, "pos": Vector3(-5.5, 0.85, -25.0)},    # Patio del Castillo
	"mem-17": {"w": 3, "pos": Vector3(0.0, 0.95, -42.0)},     # Gran Salón del Castillo
}

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	_load_memories()
	_load_save()

	kirby_btn.pressed.connect(func(): _select_companion("kirby"))
	hk_btn.pressed.connect(func(): _select_companion("hellokitty"))
	start_btn.pressed.connect(_on_start_pressed)

	world_btn_1.pressed.connect(func(): load_world(1))
	world_btn_2.pressed.connect(func(): load_world(2))
	world_btn_3.pressed.connect(func(): load_world(3))
	album_btn.pressed.connect(_open_album)
	quality_btn.pressed.connect(_cycle_quality)

	player.interact_requested.connect(_on_interact)
	interact_prompt.pressed.connect(_on_interact)
	touch_interact_btn.pressed.connect(_on_interact)
	touch_jump_btn.pressed.connect(func(): player.trigger_jump())
	close_mem_btn.pressed.connect(_on_close_memory)
	close_album_btn.pressed.connect(func(): album_panel.visible = false)

	memory_panel.visible = false
	album_panel.visible = false
	interact_prompt.visible = false
	touch_interact_btn.visible = false
	touch_pad.visible = false
	touch_jump_btn.visible = false

	mobile_ui = MobileControlsUI.new()
	add_child(mobile_ui)
	mobile_ui.jump_pressed.connect(func(): player.trigger_jump())
	mobile_ui.interact_pressed.connect(_on_interact)
	mobile_ui.special_pressed.connect(func():
		player.trigger_hug()
		milo.trigger_celebrate()
		companion.trigger_celebrate()
	)
	mobile_ui.run_toggled.connect(func(on: bool): player.virtual_run = on)
	mobile_ui.joystick_moved.connect(func(v: Vector2): player.virtual_move = v)
	mobile_ui.camera_dragged.connect(func(dx: float, dy: float): player.rotate_camera(dx, dy))
	mobile_ui.settings_changed.connect(func(cfg_d: Dictionary):
		control_settings = cfg_d.duplicate()
		player.camera_sens = float(cfg_d.get("cam_sens", 1.0))
		player.invert_camera_y = bool(cfg_d.get("invert_y", false))
		_save_progress()
	)
	if not control_settings.is_empty():
		mobile_ui.apply_saved_settings(control_settings)
		player.camera_sens = float(control_settings.get("cam_sens", 1.0))
		player.invert_camera_y = bool(control_settings.get("invert_y", false))

	mem_ui = MemoryExperienceUI.new()
	add_child(mem_ui)
	mem_ui.memory_saved.connect(_on_ui_memory_saved)
	mem_ui.memory_closed.connect(_on_ui_memory_closed)

	companion.target_node = player

	is_forward_plus = RenderingServer.get_current_rendering_method() == "forward_plus"
	renderer_tag = "Forward+" if is_forward_plus else "WebGL2"
	quality_idx = 3 if is_forward_plus else 2

	# Check URL query ?world=1|2|3&companion=kirby|hellokitty in Web export
	var auto_preview := _check_web_query_params()
	_apply_quality_settings()
	_apply_companion_model()
	load_world(current_world)
	_update_progress_ui()

	if auto_preview:
		title_overlay.visible = false
		if preview_open_mem_id != "":
			for m in memories:
				if str(m.get("id", "")) == preview_open_mem_id:
					_present_memory(m)
					break
		elif preview_open_album:
			_open_album()

	load_time_ms = Time.get_ticks_msec() - t0

func _check_web_query_params() -> bool:
	if OS.has_feature("web"):
		var w_str = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('world') || ''")
		var c_str = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('companion') || ''")
		var q_str = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('quality') || ''")
		if q_str in ["0", "1", "2", "3"]:
			quality_idx = int(q_str)
		if c_str in ["kirby", "hellokitty"]:
			chosen_companion = c_str
		if w_str in ["1", "2", "3"]:
			current_world = int(w_str)
			return true
	else:
		var args := OS.get_cmdline_user_args()
		var auto := false
		var shot_path := ""
		for a in args:
			if a.begins_with("--world="):
				var wv := a.substr(8)
				if wv in ["1", "2", "3"]:
					current_world = int(wv)
					auto = true
			elif a.begins_with("--companion="):
				var cv := a.substr(12)
				if cv in ["kirby", "hellokitty"]:
					chosen_companion = cv
			elif a.begins_with("--quality="):
				var qv := a.substr(10)
				if qv in ["0", "1", "2", "3"]:
					quality_idx = int(qv)
			elif a.begins_with("--open-memory="):
				preview_open_mem_id = a.substr(14)
				auto = true
			elif a == "--open-album":
				preview_open_album = true
				auto = true
			elif a.begins_with("--demo-30s="):
				demo_30s_dir = a.substr(11)
				auto = true
			elif a.begins_with("--locomotion-test="):
				loco_test_dir = a.substr(18)
				auto = true
			elif a.begins_with("--audit-cards="):
				audit_cards_dir = a.substr(14)
				auto = true
			elif a.begins_with("--shot="):
				shot_path = a.substr(7)
				auto = true
		if audit_cards_dir != "":
			_run_cards_audit(audit_cards_dir)
		elif loco_test_dir != "":
			_run_locomotion_test(loco_test_dir)
		elif demo_30s_dir != "":
			_run_demo_30s(demo_30s_dir)
		elif shot_path != "":
			_schedule_desktop_shot(shot_path)
		return auto
	return false

func _schedule_desktop_shot(shot_path: String) -> void:
	await get_tree().create_timer(2.5).timeout
	var fps := Engine.get_frames_per_second()
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var vram := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	var mem := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	print("BENCHMARK|world=%d|quality=%d|renderer=%s|fps=%d|draws=%d|vram_mb=%.1f|mem_mb=%.1f|load_ms=%d" % [
		current_world, quality_idx, renderer_tag, fps, draws, vram, mem, load_time_ms
	])
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(shot_path)
	get_tree().quit()

func _select_companion(comp: String) -> void:
	chosen_companion = comp
	_apply_companion_model()
	_save_progress()

func _apply_companion_model() -> void:
	var path := "res://assets/models/hellokitty.glb" if chosen_companion == "hellokitty" else "res://assets/models/kirby.glb"
	var scene: PackedScene = load(path)
	if scene:
		companion.setup_model(scene)

func _on_start_pressed() -> void:
	title_overlay.visible = false
	_save_progress()

func _apply_quality_settings() -> void:
	var labels: Array[String] = ["Calidad: Rendimiento", "Calidad: Medio", "Calidad: Alto", "Calidad: Ultra"]
	quality_btn.text = labels[quality_idx]
	dir_light.shadow_enabled = quality_idx > 0
	var shadow_sizes: Array[int] = [1024, 2048, 4096, 4096]
	RenderingServer.directional_shadow_atlas_set_size(shadow_sizes[quality_idx], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(quality_idx)
	var vp := get_viewport()
	if vp:
		var msaa_modes: Array[int] = [
			Viewport.MSAA_DISABLED,
			Viewport.MSAA_2X,
			Viewport.MSAA_4X,
			Viewport.MSAA_4X,
		]
		vp.msaa_3d = msaa_modes[quality_idx]
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality_idx >= 2 else Viewport.SCREEN_SPACE_AA_DISABLED

func _cycle_quality() -> void:
	quality_idx = (quality_idx + 1) % 4
	_apply_quality_settings()
	load_world(current_world)

func load_world(world_id: int) -> void:
	current_world = world_id
	for c in world_container.get_children():
		c.queue_free()
	interactables.clear()

	# 1. Sky & Lighting
	world_env.environment = WorldEffects.create_sky_environment(world_id, quality_idx, is_forward_plus)
	if world_id == 1:
		world_title_lbl.text = "Mundo 1 · Cielo de Algodón"
		dir_light.light_color = Color(1.0, 0.95, 0.90)
		dir_light.light_energy = 0.78
		base_light_energy = 0.78
		dir_light.rotation_degrees = Vector3(-42, 32, 0)
	elif world_id == 2:
		world_title_lbl.text = "Mundo 2 · Noche Estrellada Suave"
		dir_light.light_color = Color(0.80, 0.78, 0.98)
		dir_light.light_energy = 0.62
		base_light_energy = 0.62
		dir_light.rotation_degrees = Vector3(-38, -20, 0)
	else:
		world_title_lbl.text = "Mundo 3 · Amanecer Dorado y Castillo"
		dir_light.light_color = Color(1.0, 0.85, 0.64)
		dir_light.light_energy = 0.88
		base_light_energy = 0.88
		dir_light.rotation_degrees = Vector3(-24, 12, 0)

	# 2. Load Sculpted World GLB from Worlds/
	var glb_paths := {
		1: "res://Worlds/World1_CieloAlgodon/world1.glb",
		2: "res://Worlds/World2_NocheEstrellada/world2.glb",
		3: "res://Worlds/World3_AmanecerDorado/world3.glb",
	}
	var world_scene: PackedScene = load(glb_paths[world_id])
	if world_scene:
		var w_inst := world_scene.instantiate()
		world_container.add_child(w_inst)
		_apply_terrain_shader(w_inst, world_id)

	# 3. Animated Water, Instanced Multi-Petal Flowers & Living Particles
	var flower_counts: Array[int] = [160, 380, 720, 1200]
	var mote_counts: Array[int] = [40, 90, 160, 260]
	var flower_count: int = flower_counts[quality_idx]
	var mote_count: int = mote_counts[quality_idx]

	if world_id == 1:
		var lake := MeshInstance3D.new()
		var lm := PlaneMesh.new()
		lm.size = Vector2(22.0, 22.0)
		lm.subdivide_width = 18
		lm.subdivide_depth = 18
		lake.mesh = lm
		lake.position = Vector3(26.0, -0.55, -22.0)
		lake.material_override = TerrainShaders.create_water_material(
			Color(0.28, 0.66, 0.88), Color(0.56, 0.86, 0.96), Color(1, 0.99, 1), 1.4
		)
		world_container.add_child(lake)

		var wf := MeshInstance3D.new()
		var wfm := PlaneMesh.new()
		wfm.size = Vector2(3.6, 7.5)
		wf.mesh = wfm
		wf.position = Vector3(30.5, 2.5, -30.0)
		wf.rotation_degrees = Vector3(68, -22, 0)
		wf.material_override = TerrainShaders.create_water_material(
			Color(0.45, 0.82, 0.98), Color(0.75, 0.94, 1.0), Color(1, 1, 1), 4.5
		)
		world_container.add_child(wf)

		WorldEffects.populate_instanced_flowers(
			world_container, flower_count, 32.0, Vector3.ZERO,
			[Color(0.96, 0.62, 0.78), Color(1.0, 0.92, 0.68), Color(1.0, 0.98, 0.96), Color(0.84, 0.76, 0.98)], false
		)
		ambient_motes = WorldEffects.populate_ambient_motes(world_container, mote_count, 28.0, Color(1.0, 0.92, 0.75))
		_place_player_at(Vector3(0, 0.6, 13.5))

	elif world_id == 2:
		var lake := MeshInstance3D.new()
		var lm := PlaneMesh.new()
		lm.size = Vector2(68.0, 32.0)
		lm.subdivide_width = 28
		lm.subdivide_depth = 16
		lake.mesh = lm
		lake.position = Vector3(0.0, -0.45, 0.0)
		lake.material_override = TerrainShaders.create_water_material(
			Color(0.10, 0.14, 0.30), Color(0.24, 0.28, 0.56), Color(0.88, 0.84, 1.0), 1.1
		)
		world_container.add_child(lake)

		WorldEffects.populate_instanced_flowers(
			world_container, flower_count, 26.0, Vector3(0, 0, 22.0),
			[Color(0.75, 0.70, 1.0), Color(0.92, 0.82, 1.0)], true
		)
		ambient_motes = WorldEffects.populate_ambient_motes(world_container, mote_count, 30.0, Color(0.95, 0.82, 0.45))
		_place_player_at(Vector3(0, 0.6, 19.5))

	else:
		var river := MeshInstance3D.new()
		var rm := PlaneMesh.new()
		rm.size = Vector2(90.0, 16.0)
		rm.subdivide_width = 28
		rm.subdivide_depth = 12
		river.mesh = rm
		river.position = Vector3(0.0, -0.42, 0.0)
		river.material_override = TerrainShaders.create_water_material(
			Color(0.64, 0.52, 0.34), Color(0.86, 0.68, 0.38), Color(1.0, 0.95, 0.82), 1.8
		)
		world_container.add_child(river)

		WorldEffects.populate_instanced_flowers(
			world_container, flower_count, 28.0, Vector3(0, 0, 16.0),
			[Color(0.96, 0.76, 0.56), Color(0.98, 0.86, 0.52), Color(1.0, 0.96, 0.90)], false
		)
		ambient_motes = WorldEffects.populate_ambient_motes(world_container, mote_count, 32.0, Color(1.0, 0.86, 0.50))
		_place_player_at(Vector3(0, 0.6, 15.5))

	# 4. Spawn Memory Pedestals for this World
	_spawn_world_memories(world_id)
	_save_progress()

func _apply_terrain_shader(root: Node, world_id: int) -> void:
	var t_mat: ShaderMaterial
	if world_id == 1:
		t_mat = TerrainShaders.create_terrain_shader_material(
			Color(0.46, 0.74, 0.42), Color(0.32, 0.58, 0.32),
			Color(0.78, 0.68, 0.58), Color(0.56, 0.50, 0.54)
		)
	elif world_id == 2:
		t_mat = TerrainShaders.create_terrain_shader_material(
			Color(0.16, 0.22, 0.40), Color(0.10, 0.14, 0.28),
			Color(0.28, 0.30, 0.48), Color(0.26, 0.28, 0.44)
		)
	else:
		t_mat = TerrainShaders.create_terrain_shader_material(
			Color(0.62, 0.74, 0.36), Color(0.46, 0.58, 0.28),
			Color(0.84, 0.74, 0.56), Color(0.62, 0.52, 0.46)
		)
	_walk_apply_terrain(root, t_mat)

func _walk_apply_terrain(node: Node, mat: ShaderMaterial) -> void:
	if node is MeshInstance3D and ("Terrain" in node.name or "Valley" in node.name):
		node.material_override = mat
	for c in node.get_children():
		_walk_apply_terrain(c, mat)

func _place_player_at(pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	milo.global_position = pos + Vector3(2.0, 0.0, -1.2)
	companion.global_position = pos + Vector3(-1.8, 0.0, 0.5)

func _spawn_world_memories(world_id: int) -> void:
	var idx := 0
	for mem in memories:
		var mid: String = str(mem.get("id", ""))
		if not MEMORY_PLACEMENTS.has(mid):
			continue
		var pl: Dictionary = MEMORY_PLACEMENTS[mid]
		if int(pl["w"]) != world_id:
			continue

		var pos: Vector3 = pl["pos"]
		var is_lit := discovered_ids.has(mid)
		idx += 1

		var root := Node3D.new()
		root.position = pos

		# Varied natural resting heights (garden stand or gentle low hover above ground)
		# Card total height = 0.56m (half_h = 0.28m)
		var mode := idx % 2
		var card_base_y := 0.64 # bottom at 0.36m above ground even at lowest float
		if mode == 1:
			# Discrete small wooden/stone garden stand (base at y=0, top at y=0.52)
			var stand := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.20
			sm.bottom_radius = 0.26
			sm.height = 0.52
			sm.radial_segments = 12
			stand.mesh = sm
			stand.position.y = 0.26
			var st_mat := StandardMaterial3D.new()
			st_mat.albedo_color = Color(0.58, 0.45, 0.36) if world_id != 2 else Color(0.32, 0.34, 0.50)
			st_mat.roughness = 0.85
			stand.material_override = st_mat
			root.add_child(stand)
			card_base_y = 0.88 # bottom at 0.60m (0.08m above stand top)

		# Enchanted Postcard ("Tarjeta de Recuerdo")
		var card := Node3D.new()
		card.position.y = card_base_y
		var base_yaw := float(idx) * 0.65
		card.rotation.y = base_yaw
		card.rotation.x = -0.08 # Slight elegant upward tilt for readability
		root.add_child(card)

		# Cream / pastel-rose vertical card body
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.40, 0.54, 0.030)
		body.mesh = bm
		var body_mat := StandardMaterial3D.new()
		body_mat.albedo_color = Color(1.0, 0.96, 0.92) if world_id != 2 else Color(0.90, 0.87, 0.99)
		body_mat.roughness = 0.52
		body_mat.emission_enabled = true
		body_mat.emission = Color(0.98, 0.88, 0.78)
		body_mat.emission_energy_multiplier = 0.24
		body.material_override = body_mat
		card.add_child(body)

		# Golden decorative outer frame
		var border := MeshInstance3D.new()
		var frm := BoxMesh.new()
		frm.size = Vector3(0.44, 0.58, 0.020)
		border.mesh = frm
		var b_mat := StandardMaterial3D.new()
		b_mat.albedo_color = Color(0.91, 0.75, 0.47)
		b_mat.metallic = 0.55
		b_mat.roughness = 0.35
		border.material_override = b_mat
		card.add_child(border)

		# Discrete photo/memory inset icon on front & back
		var inset := MeshInstance3D.new()
		var im := BoxMesh.new()
		im.size = Vector3(0.30, 0.26, 0.036)
		inset.mesh = im
		inset.position.y = 0.05
		var in_mat := StandardMaterial3D.new()
		in_mat.albedo_color = Color(0.95, 0.70, 0.80) if world_id == 1 else (Color(0.62, 0.58, 0.90) if world_id == 2 else Color(0.95, 0.78, 0.52))
		in_mat.emission_enabled = true
		in_mat.emission = in_mat.albedo_color
		in_mat.emission_energy_multiplier = 0.30
		inset.material_override = in_mat
		card.add_child(inset)

		# Tiny golden star seal on top of the card
		var seal := MeshInstance3D.new()
		var slm := SphereMesh.new()
		slm.radius = 0.052
		slm.height = 0.104
		slm.radial_segments = 6
		seal.mesh = slm
		seal.position.y = 0.29
		var s_mat := StandardMaterial3D.new()
		s_mat.albedo_color = Color(0.98, 0.84, 0.46)
		s_mat.emission_enabled = true
		s_mat.emission = s_mat.albedo_color
		s_mat.emission_energy_multiplier = 0.50 if is_lit else 0.24
		seal.material_override = s_mat
		card.add_child(seal)

		world_container.add_child(root)
		interactables.append({
			"id": mid,
			"title": str(mem.get("title", "Recuerdo")),
			"root": root,
			"pos": pos,
			"card": card,
			"card_base_y": card_base_y,
			"base_yaw": base_yaw,
			"phase": float(idx) * 1.1,
			"body_mat": body_mat,
			"seal_mat": s_mat,
			"mem": mem,
		})
	call_deferred("_snap_cards_to_ground")

func _snap_cards_to_ground() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [player.get_rid(), milo.get_rid(), companion.get_rid()]
	for item in interactables:
		var root: Node3D = item["root"]
		if not is_instance_valid(root):
			continue
		var p := root.global_position
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 28.0, p.z), Vector3(p.x, -12.0, p.z))
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var gy: float = hit["position"].y
			root.global_position.y = gy
			item["pos"] = root.global_position
			print("CARD_SNAP|id=%s|w=%d|x=%.1f|z=%.1f|ground_y=%.2f|card_center_y=%.2f" % [
				str(item["id"]), current_world, p.x, p.z, gy, gy + float(item["card_base_y"])
			])

func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var best: Dictionary = {}
	var best_dist := 3.0

	var cam := get_viewport().get_camera_3d()
	for item in interactables:
		var card: Node3D = item["card"]
		var d := player.global_position.distance_to(item["pos"])
		if is_instance_valid(card):
			# Gentle postcard float above safe base height + camera-facing vertical yaw
			var lift := 0.07 if d < 3.2 else 0.0
			card.position.y = float(item["card_base_y"]) + lift + sin(t * 1.7 + float(item["phase"])) * 0.045
			if cam:
				var to_cam := cam.global_position - card.global_position
				var face_yaw := atan2(to_cam.x, to_cam.z)
				card.rotation.y = face_yaw + sin(t * 1.0 + float(item["phase"])) * 0.08
			else:
				card.rotation.y = float(item["base_yaw"]) + sin(t * 1.0 + float(item["phase"])) * 0.08
			# Distance-reactive discrete glow
			var bmat: StandardMaterial3D = item["body_mat"]
			var smat: StandardMaterial3D = item["seal_mat"]
			if d > 11.0:
				bmat.emission_energy_multiplier = 0.15
				smat.emission_energy_multiplier = 0.20
			elif d > 4.5:
				bmat.emission_energy_multiplier = 0.35
				smat.emission_energy_multiplier = 0.55
			else:
				bmat.emission_energy_multiplier = 0.68
				smat.emission_energy_multiplier = 1.15
		if d < best_dist:
			best_dist = d
			best = item

	nearby_item = best
	var show_p := not best.is_empty() and not memory_panel.visible and not title_overlay.visible
	interact_prompt.visible = show_p
	player.near_interactable = show_p
	if show_p:
		interact_prompt.text = "[E] Descubrir recuerdo ✨"
	if mobile_ui:
		mobile_ui.set_interact_available(show_p, str(best.get("title", "")))
		var near_comp := player.global_position.distance_to(companion.global_position) < 3.6 or player.global_position.distance_to(milo.global_position) < 3.6
		mobile_ui.set_special_available(near_comp)

	var fps := Engine.get_frames_per_second()
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var mem_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	metrics_lbl.text = "%d FPS · Draws: %d · %.0f MB · %s · %s" % [
		fps, draws, mem_mb, renderer_tag, player.current_state
	]

func _on_interact() -> void:
	if nearby_item.is_empty():
		return
	_present_memory(nearby_item["mem"])

func _present_memory(mem: Dictionary) -> void:
	player.trigger_interact()
	player.set_zoom_cinematic(true)
	milo.trigger_celebrate()
	companion.trigger_celebrate()

	var ltw := create_tween()
	ltw.tween_property(dir_light, "light_energy", base_light_energy * 0.55, 0.45)

	active_memory_id = str(mem.get("id", ""))
	if not discovered_ids.has(active_memory_id):
		discovered_ids.append(active_memory_id)
		_update_progress_ui()
		_save_progress()

	var is_saved := discovered_ids.has(active_memory_id)
	var note := str(memory_notes.get(active_memory_id, ""))
	mem_ui.open_memory(mem, current_world, is_saved, note, false)

func _on_ui_memory_saved(mem_id: String, note: String) -> void:
	if not discovered_ids.has(mem_id):
		discovered_ids.append(mem_id)
	memory_notes[mem_id] = note
	_update_progress_ui()
	_save_progress()

func _on_ui_memory_closed(mem_id: String, note: String) -> void:
	if mem_id != "":
		memory_notes[mem_id] = note
		_save_progress()
	var ltw := create_tween()
	ltw.tween_property(dir_light, "light_energy", base_light_energy, 0.4)
	player.set_zoom_cinematic(false)

func _on_close_memory() -> void:
	_on_ui_memory_closed(active_memory_id, memory_note_edit.text)
	memory_panel.visible = false

func _open_album() -> void:
	mem_ui.open_album(memories, discovered_ids, memory_notes)

func _update_progress_ui() -> void:
	var total := memories.size()
	var count := discovered_ids.size()
	progress_bar.max_value = max(1, total)
	progress_bar.value = count
	progress_lbl.text = "Luz de las estrellas: %d / %d" % [count, total]

func _load_memories() -> void:
	if FileAccess.file_exists("res://data/memories.json"):
		var f := FileAccess.open("res://data/memories.json", FileAccess.READ)
		var json := JSON.new()
		if json.parse(f.get_as_text()) == OK and json.data is Dictionary:
			memories = json.data.get("memories", [])

func _save_progress() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"companion": chosen_companion,
			"world": current_world,
			"discovered": discovered_ids,
			"notes": memory_notes,
			"controls": control_settings,
		}))

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var json := JSON.new()
	if json.parse(f.get_as_text()) == OK and json.data is Dictionary:
		chosen_companion = str(json.data.get("companion", "kirby"))
		current_world = int(json.data.get("world", 1))
		discovered_ids = json.data.get("discovered", [])
		memory_notes = json.data.get("notes", {})
		control_settings = json.data.get("controls", {})

func _run_cards_audit(out_dir: String) -> void:
	player.is_demo_controlled = true
	var save_shot := func(fname: String):
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png(out_dir + "/" + fname)

	# World 1: audit all 6 cards + capture the 6 mandatory views around mem-01 (0, y, -5.5)
	await get_tree().create_timer(0.8).timeout
	# 1. Far view (from spawn z=13.5 looking at mem-01 at z=-5.5)
	save_shot.call("card_1_far.png")
	# 2. Meli's height / medium distance
	_place_player_at(Vector3(0.0, 0.5, 1.5))
	await get_tree().create_timer(0.6).timeout
	save_shot.call("card_2_meli_height.png")
	# 3. Front close-up
	_place_player_at(Vector3(0.0, 0.5, -2.5))
	await get_tree().create_timer(0.6).timeout
	save_shot.call("card_3_front.png")
	# 4. Side view
	player.camera_yaw = PI * 0.45
	await get_tree().create_timer(0.6).timeout
	save_shot.call("card_4_side.png")
	# 5. Floating animation cycle (0.8s later)
	player.camera_yaw = 0.0
	await get_tree().create_timer(0.8).timeout
	save_shot.call("card_5_float.png")
	# 6. Meli approaching to interact (< 2.5m)
	_place_player_at(Vector3(0.0, 0.5, -3.6))
	await get_tree().create_timer(0.6).timeout
	save_shot.call("card_6_interact.png")

	# Audit World 2 & World 3 cards via raycast snap
	load_world(2)
	await get_tree().create_timer(0.8).timeout
	save_shot.call("card_w2_check.png")
	load_world(3)
	await get_tree().create_timer(0.8).timeout
	save_shot.call("card_w3_check.png")
	get_tree().quit()

func _run_locomotion_test(out_dir: String) -> void:
	player.is_demo_controlled = true
	var log_step := func(stage: String, fname: String):
		var hs := Vector2(player.velocity.x, player.velocity.z).length()
		var ts = player.anim_tree.get("parameters/Locomotion/Scale/scale") if player.anim_tree else 1.0
		var bp = player.anim_tree.get("parameters/Locomotion/Blend/blend_position") if player.anim_tree else 0.0
		print("LOCO|stage=%s|horiz_speed=%.2f|time_scale=%.2f|blend=%.2f|state=%s" % [
			stage, hs, float(ts), float(bp), player.current_state
		])
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png(out_dir + "/" + fname)

	# 1. Idle
	await get_tree().create_timer(1.5).timeout
	log_step.call("1_idle", "loco_1_idle.png")

	# 2. Light joystick tilt -> slow walk
	player.virtual_run = false
	player.virtual_move = Vector2(0.0, -0.32)
	await get_tree().create_timer(1.6).timeout
	log_step.call("2_slow_walk", "loco_2_slow.png")

	# 3. Full walk
	player.virtual_move = Vector2(0.0, -0.80)
	await get_tree().create_timer(1.6).timeout
	log_step.call("3_walk", "loco_3_walk.png")

	# 4. Run
	player.virtual_run = true
	player.virtual_move = Vector2(0.0, -1.0)
	await get_tree().create_timer(1.6).timeout
	log_step.call("4_run", "loco_4_run.png")

	# 5. Direction change
	player.virtual_move = Vector2(0.75, -0.65).normalized()
	await get_tree().create_timer(1.4).timeout
	log_step.call("5_turn", "loco_5_turn.png")

	# 6. Gradual stop
	player.virtual_move = Vector2.ZERO
	player.virtual_run = false
	await get_tree().create_timer(1.2).timeout
	log_step.call("6_stop", "loco_6_stop.png")
	get_tree().quit()

func _run_demo_30s(out_dir: String) -> void:
	player.is_demo_controlled = true
	var save_frame := func(fname: String):
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png(out_dir + "/" + fname)

	# 1. Idle & Breathing (0 - 3.5s)
	await get_tree().create_timer(2.2).timeout
	save_frame.call("demo_1_idle.png")
	await get_tree().create_timer(1.3).timeout

	# 2. Walk (3.5 - 8.0s)
	player.virtual_run = false
	player.virtual_move = Vector2(0.0, -0.55)
	await get_tree().create_timer(2.0).timeout
	save_frame.call("demo_2_walk.png")
	await get_tree().create_timer(2.5).timeout

	# 3. Accelerate & Run (8.0 - 12.5s)
	player.virtual_run = true
	player.virtual_move = Vector2(0.25, -1.0)
	await get_tree().create_timer(2.0).timeout
	save_frame.call("demo_3_run.png")
	await get_tree().create_timer(2.5).timeout

	# 4. Stop naturally (12.5 - 15.0s)
	player.virtual_move = Vector2.ZERO
	player.virtual_run = false
	await get_tree().create_timer(2.5).timeout

	# 5. Turn to face camera/player (15.0 - 18.0s)
	player.virtual_move = Vector2(0.0, 0.35)
	await get_tree().create_timer(0.6).timeout
	player.virtual_move = Vector2.ZERO
	await get_tree().create_timer(2.4).timeout

	# 6. Jump & Land (18.0 - 22.0s)
	player.trigger_jump()
	await get_tree().create_timer(0.32).timeout
	save_frame.call("demo_4_jump.png")
	await get_tree().create_timer(3.68).timeout

	# 7. Observe a starlight memory with facial close-up (22.0 - 26.0s)
	player.set_zoom_cinematic(true)
	player.trigger_interact()
	await get_tree().create_timer(1.5).timeout
	save_frame.call("demo_5_face_star.png")
	await get_tree().create_timer(2.5).timeout

	# 8. Smile, Celebrate & Hug (26.0 - 30.0s)
	player.set_zoom_cinematic(false)
	player.trigger_celebrate()
	milo.trigger_celebrate()
	companion.trigger_celebrate()
	await get_tree().create_timer(0.8).timeout
	save_frame.call("demo_6_celebrate.png")
	await get_tree().create_timer(2.2).timeout
	get_tree().quit()

func _input(_event: InputEvent) -> void:
	pass

func _update_joystick(pos: Vector2) -> void:
	var rect := touch_pad.get_global_rect()
	var center := rect.position + rect.size * 0.5
	var max_r := rect.size.x * 0.42
	var delta := pos - center
	if delta.length() > max_r:
		delta = delta.normalized() * max_r
	touch_knob.position = (touch_pad.size - touch_knob.size) * 0.5 + delta
	player.virtual_move = delta / max_r
