class_name MobileControlsUI
extends CanvasLayer

signal jump_pressed
signal interact_pressed
signal special_pressed
signal run_toggled(active: bool)
signal joystick_moved(vec: Vector2)
signal camera_dragged(dx: float, dy: float)
signal settings_changed(cfg: Dictionary)

# Circular Custom-Drawn Virtual Joystick
class VirtualJoystick extends Control:
	signal moved(vec: Vector2)
	var finger_idx: int = -1
	var knob_offset: Vector2 = Vector2.ZERO
	var sensitivity: float = 1.0
	var deadzone: float = 0.10
	var active_touch: bool = false
	var touch_scale: float = 1.0

	func _init() -> void:
		custom_minimum_size = Vector2(168, 168)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _process(delta: float) -> void:
		var target_sc := 1.06 if active_touch else 1.0
		touch_scale = lerpf(touch_scale, target_sc, minf(1.0, delta * 14.0))
		if finger_idx == -1 and knob_offset.length() > 0.5:
			knob_offset = knob_offset.lerp(Vector2.ZERO, minf(1.0, delta * 18.0))
		if active_touch or knob_offset.length() > 0.5 or absf(touch_scale - 1.0) > 0.005:
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.43 * touch_scale
		# Outer shadow & depth ring
		draw_circle(c + Vector2(0, 3), r, Color(0.10, 0.06, 0.18, 0.22))
		draw_circle(c, r, Color(1.0, 0.957, 0.910, 0.30 if not active_touch else 0.46))
		draw_arc(c, r, 0.0, TAU, 56, Color(0.91, 0.686, 0.78, 0.90), 3.2, true)
		draw_arc(c, r * 0.65, 0.0, TAU, 40, Color(0.86, 0.84, 0.96, 0.48), 1.6, true)
		# Discrete directional glow & tip indicator
		if knob_offset.length() > 4.0:
			var d_dir := knob_offset.normalized()
			draw_line(c, c + knob_offset, Color(0.91, 0.749, 0.475, 0.72), 4.5, true)
			draw_circle(c + d_dir * (r * 0.86), 4.5, Color(0.91, 0.749, 0.475, 0.95))
		# Elevated 3D central knob
		var kp := c + knob_offset
		draw_circle(kp + Vector2(0, 4), r * 0.38, Color(0.14, 0.08, 0.22, 0.30))
		draw_circle(kp, r * 0.38, Color(0.957, 0.788, 0.851, 0.96))
		draw_arc(kp, r * 0.38, 0.0, TAU, 36, Color(0.91, 0.749, 0.475, 0.98), 2.6, true)
		draw_circle(kp - Vector2(4, 5), r * 0.13, Color(1.0, 0.98, 0.98, 0.65))

	func handle_touch(ev: InputEventScreenTouch) -> bool:
		var rect := get_global_rect().grow(22.0)
		if ev.pressed and rect.has_point(ev.position) and finger_idx == -1:
			finger_idx = ev.index
			active_touch = true
			_update_pos(ev.position)
			return true
		elif not ev.pressed and ev.index == finger_idx:
			finger_idx = -1
			active_touch = false
			moved.emit(Vector2.ZERO)
			queue_redraw()
			return true
		return false

	func handle_drag(ev: InputEventScreenDrag) -> bool:
		if ev.index == finger_idx:
			_update_pos(ev.position)
			return true
		return false

	func _update_pos(pos: Vector2) -> void:
		var rect := get_global_rect()
		var center := rect.position + rect.size * 0.5
		var max_r := minf(rect.size.x, rect.size.y) * 0.40
		var d := pos - center
		if d.length() > max_r:
			d = d.normalized() * max_r
		knob_offset = d
		var raw := d / maxf(1.0, max_r)
		var mag := raw.length()
		if mag < deadzone:
			moved.emit(Vector2.ZERO)
		else:
			var scaled := clampf(((mag - deadzone) / (1.0 - deadzone)) * sensitivity, 0.0, 1.0)
			moved.emit(raw.normalized() * scaled)
		queue_redraw()

var _controls_root: Control
var _joystick: VirtualJoystick
var _action_cluster: Control
var _jump_btn: Button
var _interact_btn: Button
var _run_btn: Button
var _special_btn: Button
var _settings_btn: Button
var _fullscreen_btn: Button

var _portrait_overlay: PanelContainer
var _settings_panel: PanelContainer

var _cam_finger: int = -1
var _run_active: bool = false

var cfg: Dictionary = {
	"joy_sens": 1.0,
	"btn_scale": 1.0,
	"opacity": 0.92,
	"cam_sens": 1.0,
	"invert_y": false,
	"run_hold": false,
	"margin_mode": 1, # 0=Compacto, 1=Estándar, 2=Amplio
}

func _ready() -> void:
	layer = 15
	_build_ui()
	_check_orientation()

func _build_ui() -> void:
	_controls_root = Control.new()
	_controls_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_controls_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_controls_root)

	# Bottom-Left Professional Circular Joystick
	_joystick = VirtualJoystick.new()
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.moved.connect(func(v: Vector2): joystick_moved.emit(v))
	_controls_root.add_child(_joystick)

	# Bottom-Right Action Cluster (Jump, Interact, Run, Special/Hug)
	_action_cluster = Control.new()
	_action_cluster.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_action_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_root.add_child(_action_cluster)

	_jump_btn = _make_circle_btn("Saltar\n▲", 82, Color(0.957, 0.788, 0.851, 0.94), Color(0.91, 0.749, 0.475))
	_jump_btn.pressed.connect(func(): jump_pressed.emit())
	_action_cluster.add_child(_jump_btn)

	_interact_btn = _make_circle_btn("Descubrir\n✨", 74, Color(0.91, 0.749, 0.475, 0.96), Color(1.0, 0.957, 0.910))
	_interact_btn.pressed.connect(func(): interact_pressed.emit())
	_interact_btn.visible = false
	_action_cluster.add_child(_interact_btn)

	_run_btn = _make_circle_btn("Correr\n⚡", 60, Color(0.863, 0.839, 0.957, 0.90), Color(0.91, 0.686, 0.78))
	_run_btn.button_down.connect(_on_run_down)
	_run_btn.button_up.connect(_on_run_up)
	_action_cluster.add_child(_run_btn)

	_special_btn = _make_circle_btn("Abrazo\n♥", 58, Color(0.91, 0.686, 0.78, 0.90), Color(1.0, 0.957, 0.910))
	_special_btn.pressed.connect(func(): special_pressed.emit())
	_special_btn.visible = false
	_action_cluster.add_child(_special_btn)

	# Top-Right Pause / Settings & Fullscreen Buttons
	var top_r := HBoxContainer.new()
	top_r.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_r.offset_left = -196
	top_r.offset_top = 62
	top_r.offset_right = -14
	top_r.offset_bottom = 98
	top_r.alignment = BoxContainer.ALIGNMENT_END
	top_r.add_theme_constant_override("separation", 8)
	_controls_root.add_child(top_r)

	_fullscreen_btn = Button.new()
	_fullscreen_btn.text = "⛶"
	_fullscreen_btn.tooltip_text = "Pantalla completa"
	_fullscreen_btn.pressed.connect(_request_landscape_fullscreen)
	top_r.add_child(_fullscreen_btn)

	_settings_btn = Button.new()
	_settings_btn.text = "⚙ Controles"
	_settings_btn.pressed.connect(func(): _settings_panel.visible = not _settings_panel.visible)
	top_r.add_child(_settings_btn)

	_build_settings_panel()
	_build_portrait_guard()
	_apply_layout()

func _make_circle_btn(txt: String, diameter: int, bg: Color, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.size = Vector2(diameter, diameter)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color(0.22, 0.16, 0.28))

	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(diameter)
	sb.shadow_color = Color(0.08, 0.05, 0.16, 0.32)
	sb.shadow_size = 8

	var sb_p := sb.duplicate() as StyleBoxFlat
	sb_p.bg_color = bg.lightened(0.12)
	sb_p.border_width_left = 4
	sb_p.border_width_top = 4
	sb_p.border_width_right = 4
	sb_p.border_width_bottom = 4

	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb_p)
	b.pivot_offset = Vector2(diameter * 0.5, diameter * 0.5)
	b.button_down.connect(func():
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.88, 0.88), 0.06)
	)
	b.button_up.connect(func():
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(1.0, 1.0), 0.10)
	)
	return b

func _build_settings_panel() -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	_settings_panel.custom_minimum_size = Vector2(400, 340)
	_settings_panel.offset_left = -200
	_settings_panel.offset_top = -170
	_settings_panel.offset_right = 200
	_settings_panel.offset_bottom = 170
	_settings_panel.visible = false

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.96, 0.92, 0.97)
	sb.border_color = Color(0.91, 0.75, 0.47)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	_settings_panel.add_theme_stylebox_override("panel", sb)
	add_child(_settings_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "⚙ Ajustes de Controles y Cámara"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Color(0.26, 0.18, 0.30))
	vb.add_child(hdr)

	_add_slider(vb, "Sensibilidad Joystick", 0.5, 2.0, float(cfg["joy_sens"]), func(v):
		cfg["joy_sens"] = v; _apply_layout(); settings_changed.emit(cfg))
	_add_slider(vb, "Tamaño de Botones", 0.75, 1.35, float(cfg["btn_scale"]), func(v):
		cfg["btn_scale"] = v; _apply_layout(); settings_changed.emit(cfg))
	_add_slider(vb, "Opacidad Controles", 0.35, 1.0, float(cfg["opacity"]), func(v):
		cfg["opacity"] = v; _apply_layout(); settings_changed.emit(cfg))
	_add_slider(vb, "Sensibilidad Cámara", 0.5, 2.0, float(cfg["cam_sens"]), func(v):
		cfg["cam_sens"] = v; settings_changed.emit(cfg))

	var inv := CheckBox.new()
	inv.text = "Invertir cámara vertical"
	inv.button_pressed = bool(cfg["invert_y"])
	inv.add_theme_color_override("font_color", Color(0.26, 0.18, 0.30))
	inv.toggled.connect(func(on: bool): cfg["invert_y"] = on; settings_changed.emit(cfg))
	vb.add_child(inv)

	var run_cb := CheckBox.new()
	run_cb.text = "Correr: mantener pulsado (si no, alternar)"
	run_cb.button_pressed = bool(cfg["run_hold"])
	run_cb.add_theme_color_override("font_color", Color(0.26, 0.18, 0.30))
	run_cb.toggled.connect(func(on: bool): cfg["run_hold"] = on; settings_changed.emit(cfg))
	vb.add_child(run_cb)

	var pos_btn := Button.new()
	var pos_labels: Array[String] = ["Posición: Compacto", "Posición: Estándar", "Posición: Amplio"]
	pos_btn.text = pos_labels[int(cfg["margin_mode"])]
	pos_btn.pressed.connect(func():
		cfg["margin_mode"] = (int(cfg["margin_mode"]) + 1) % 3
		pos_btn.text = pos_labels[int(cfg["margin_mode"])]
		_apply_layout()
		settings_changed.emit(cfg)
	)
	vb.add_child(pos_btn)

	var close_b := Button.new()
	close_b.text = "Guardar y continuar"
	close_b.pressed.connect(func(): _settings_panel.visible = false)
	vb.add_child(close_b)

func _add_slider(parent: VBoxContainer, label_txt: String, min_v: float, max_v: float, init_v: float, cb: Callable) -> void:
	var hb := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(165, 0)
	lbl.add_theme_color_override("font_color", Color(0.28, 0.20, 0.32))
	hb.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = 0.05
	sl.value = init_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(cb)
	hb.add_child(sl)
	parent.add_child(hb)

func _build_portrait_guard() -> void:
	_portrait_overlay = PanelContainer.new()
	_portrait_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait_overlay.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.15, 0.28, 0.96)
	_portrait_overlay.add_theme_stylebox_override("panel", sb)
	add_child(_portrait_overlay)

	var cc := CenterContainer.new()
	_portrait_overlay.add_child(cc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	cc.add_child(vb)

	var title := Label.new()
	title.text = "✨ Gira tu dispositivo para comenzar la aventura ✨"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(300, 0)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.957, 0.910))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Un Cielo Lleno de Estrellas para Meli se juega en formato horizontal para disfrutar el joystick, los botones y la cámara."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(300, 0)
	sub.add_theme_color_override("font_color", Color(0.86, 0.84, 0.96))
	vb.add_child(sub)

	var fs := Button.new()
	fs.text = "Activar pantalla completa horizontal ⛶"
	fs.pressed.connect(_request_landscape_fullscreen)
	vb.add_child(fs)

func _request_landscape_fullscreen() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""
			try {
				if (document.documentElement.requestFullscreen) {
					document.documentElement.requestFullscreen().catch(function(){});
				}
				if (screen.orientation && screen.orientation.lock) {
					screen.orientation.lock('landscape').catch(function(){});
				}
			} catch(e) {}
		""")
	else:
		var m := DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_WINDOWED if m == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN
		)

func _process(_delta: float) -> void:
	_check_orientation()

func _check_orientation() -> void:
	var sz := get_viewport().get_visible_rect().size
	var is_portrait := sz.y > sz.x + 20.0
	if _portrait_overlay:
		_portrait_overlay.visible = is_portrait
	if _controls_root:
		_controls_root.visible = not is_portrait

func apply_saved_settings(saved: Dictionary) -> void:
	for k in saved.keys():
		if cfg.has(k):
			cfg[k] = saved[k]
	_apply_layout()

func _apply_layout() -> void:
	var margins: Array[float] = [14.0, 26.0, 42.0]
	var m: float = margins[clampi(int(cfg["margin_mode"]), 0, 2)]
	var sc := clampf(float(cfg["btn_scale"]), 0.75, 1.35)

	_joystick.sensitivity = float(cfg["joy_sens"])
	_joystick.scale = Vector2(sc, sc)
	_joystick.offset_left = m
	_joystick.offset_right = m + 156.0
	_joystick.offset_top = -m - 156.0
	_joystick.offset_bottom = -m

	_action_cluster.scale = Vector2(sc, sc)
	_action_cluster.offset_left = -m - 220.0
	_action_cluster.offset_right = -m
	_action_cluster.offset_top = -m - 190.0
	_action_cluster.offset_bottom = -m

	_jump_btn.position = Vector2(132, 104)
	_interact_btn.position = Vector2(46, 98)
	_run_btn.position = Vector2(142, 32)
	_special_btn.position = Vector2(68, 22)

	_joystick.modulate.a = float(cfg["opacity"])
	_action_cluster.modulate.a = float(cfg["opacity"])

func set_interact_available(avail: bool, _label_txt: String = "") -> void:
	_interact_btn.visible = avail

func set_special_available(avail: bool) -> void:
	_special_btn.visible = avail

func _on_run_down() -> void:
	if bool(cfg.get("run_hold", false)):
		_run_active = true
		_run_btn.text = "Correr\n🔥"
		run_toggled.emit(true)
	else:
		_run_active = not _run_active
		_run_btn.text = "Correr\n🔥" if _run_active else "Correr\n⚡"
		run_toggled.emit(_run_active)

func _on_run_up() -> void:
	if bool(cfg.get("run_hold", false)):
		_run_active = false
		_run_btn.text = "Correr\n⚡"
		run_toggled.emit(false)

func _input(event: InputEvent) -> void:
	if _portrait_overlay.visible or _settings_panel.visible:
		return
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if _joystick.handle_touch(ev):
			return
		# Separate camera drag zone: upper/center right half, avoiding action buttons
		var ac_rect := _action_cluster.get_global_rect().grow(12.0)
		if ev.pressed and not ac_rect.has_point(ev.position) and ev.position.x > get_viewport().get_visible_rect().size.x * 0.35 and _cam_finger == -1:
			_cam_finger = ev.index
		elif not ev.pressed and ev.index == _cam_finger:
			_cam_finger = -1
	elif event is InputEventScreenDrag:
		var evd := event as InputEventScreenDrag
		if _joystick.handle_drag(evd):
			return
		if evd.index == _cam_finger:
			camera_dragged.emit(-evd.relative.x * 0.0055, -evd.relative.y * 0.0045)
