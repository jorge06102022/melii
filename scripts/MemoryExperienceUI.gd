class_name MemoryExperienceUI
extends CanvasLayer

signal memory_saved(mem_id: String, note: String)
signal memory_closed(mem_id: String, note: String)

var _dim_bg: ColorRect
var _sparkle_layer: Control
var _sparkles: Array = []

var _reveal_center: CenterContainer
var _reveal_panel: PanelContainer
var _world_badge: Label
var _title_lbl: Label
var _photo_frame: PanelContainer
var _photo_rect: TextureRect
var _dedication_lbl: Label
var _caption_lbl: Label
var _note_box: VBoxContainer
var _note_edit: TextEdit
var _save_btn: Button
var _focus_btn: Button
var _close_btn: Button

var _album_panel: PanelContainer
var _album_title: Label
var _album_sub: Label
var _album_grid: GridContainer
var _filter_btns: Array[Button] = []

var _active_mem: Dictionary = {}
var _from_album: bool = false
var _pure_focus: bool = false
var _cached_memories: Array = []
var _cached_discovered: Array = []
var _cached_notes: Dictionary = {}
var _active_filter: int = 0

func _ready() -> void:
	layer = 20
	visible = true
	_build_ui()

func _build_ui() -> void:
	# Soft cinematic dim backdrop
	_dim_bg = ColorRect.new()
	_dim_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_bg.color = Color(0.05, 0.04, 0.10, 0.0)
	_dim_bg.visible = false
	add_child(_dim_bg)

	# Floating starlight sparkles
	_sparkle_layer = Control.new()
	_sparkle_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sparkle_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sparkle_layer.visible = false
	add_child(_sparkle_layer)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in range(26):
		var sp := Label.new()
		sp.text = "✦" if i % 2 == 0 else "✨"
		sp.add_theme_font_size_override("font_size", rng.randi_range(12, 22))
		sp.modulate = Color(1.0, 0.90, 0.72, 0.0)
		sp.position = Vector2(rng.randf_range(40, 1220), rng.randf_range(30, 680))
		_sparkle_layer.add_child(sp)
		_sparkles.append({"node": sp, "phase": rng.randf_range(0.0, TAU), "speed": rng.randf_range(1.2, 2.5)})

	# Centered Luxury Memory Reveal
	_reveal_center = CenterContainer.new()
	_reveal_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reveal_center.visible = false
	add_child(_reveal_center)

	_reveal_panel = PanelContainer.new()
	_reveal_panel.custom_minimum_size = Vector2(340, 560)
	_reveal_center.add_child(_reveal_panel)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(340, 560)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_reveal_panel.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox)

	_world_badge = Label.new()
	_world_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_world_badge.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_world_badge)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 21)
	vbox.add_child(_title_lbl)

	# Matte Photo Frame (preserves exact aspect ratio, zero cropping)
	_photo_frame = PanelContainer.new()
	_photo_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(_photo_frame)

	_photo_rect = TextureRect.new()
	_photo_rect.custom_minimum_size = Vector2(310, 250)
	_photo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo_frame.add_child(_photo_rect)

	_dedication_lbl = Label.new()
	_dedication_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dedication_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dedication_lbl.custom_minimum_size = Vector2(300, 0)
	_dedication_lbl.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_dedication_lbl)

	_caption_lbl = Label.new()
	_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption_lbl.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_caption_lbl)

	_note_box = VBoxContainer.new()
	_note_box.add_theme_constant_override("separation", 4)
	var note_lbl := Label.new()
	note_lbl.text = "Tu nota personal (se guarda en tu diario):"
	note_lbl.add_theme_font_size_override("font_size", 12)
	_note_box.add_child(note_lbl)

	_note_edit = TextEdit.new()
	_note_edit.custom_minimum_size = Vector2(0, 38)
	_note_edit.placeholder_text = "Escribe aquí lo que sentiste al ver este recuerdo..."
	_note_box.add_child(_note_edit)
	vbox.add_child(_note_box)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	_save_btn = Button.new()
	_save_btn.text = "✦ Guardar en mi álbum"
	_save_btn.pressed.connect(_on_save_pressed)
	btn_row.add_child(_save_btn)

	_focus_btn = Button.new()
	_focus_btn.text = "Volver al recuerdo"
	_focus_btn.pressed.connect(_on_toggle_focus)
	btn_row.add_child(_focus_btn)

	_close_btn = Button.new()
	_close_btn.text = "Continuar mi aventura"
	_close_btn.pressed.connect(_on_close_pressed)
	btn_row.add_child(_close_btn)

	# Permanent Luxury Album Panel
	_album_panel = PanelContainer.new()
	_album_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_album_panel.offset_left = 28
	_album_panel.offset_top = 24
	_album_panel.offset_right = -28
	_album_panel.offset_bottom = -24
	_album_panel.visible = false
	_apply_panel_style(_album_panel, Color(0.99, 0.96, 0.92, 0.97), Color(0.91, 0.75, 0.47), 20)
	add_child(_album_panel)

	var avbox := VBoxContainer.new()
	avbox.add_theme_constant_override("separation", 10)
	_album_panel.add_child(avbox)

	var top_h := HBoxContainer.new()
	avbox.add_child(top_h)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(title_box)

	_album_title = Label.new()
	_album_title.text = "✨ Álbum de Recuerdos para Meli ❤️"
	_album_title.add_theme_font_size_override("font_size", 22)
	_album_title.add_theme_color_override("font_color", Color(0.28, 0.22, 0.36))
	title_box.add_child(_album_title)

	_album_sub = Label.new()
	_album_sub.add_theme_font_size_override("font_size", 13)
	_album_sub.add_theme_color_override("font_color", Color(0.46, 0.36, 0.48))
	title_box.add_child(_album_sub)

	var aclose := Button.new()
	aclose.text = "Cerrar álbum"
	aclose.pressed.connect(func(): _album_panel.visible = false; _dim_bg.visible = false)
	top_h.add_child(aclose)

	var fbar := HBoxContainer.new()
	fbar.add_theme_constant_override("separation", 8)
	avbox.add_child(fbar)
	var filters: Array[Array] = [[0, "Todos (17)"], [1, "1. Cielo de Algodón"], [2, "2. Noche Estrellada"], [3, "3. Amanecer Dorado"]]
	for f in filters:
		var fb := Button.new()
		fb.text = str(f[1])
		var fid: int = f[0]
		fb.pressed.connect(func(): _active_filter = fid; _populate_album_grid())
		fbar.add_child(fb)
		_filter_btns.append(fb)

	var ascroll := ScrollContainer.new()
	ascroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	avbox.add_child(ascroll)

	_album_grid = GridContainer.new()
	_album_grid.columns = 3
	_album_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_album_grid.add_theme_constant_override("h_separation", 14)
	_album_grid.add_theme_constant_override("v_separation", 14)
	ascroll.add_child(_album_grid)

func _process(_delta: float) -> void:
	if not _sparkle_layer.visible:
		return
	var t := Time.get_ticks_msec() * 0.001
	for item in _sparkles:
		var sp: Label = item["node"]
		var a := 0.25 + 0.65 * (0.5 + 0.5 * sin(t * item["speed"] + item["phase"]))
		sp.modulate.a = a

func _apply_panel_style(panel: PanelContainer, bg: Color, border: Color, pad: int = 18) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.shadow_color = Color(0.06, 0.04, 0.14, 0.45)
	sb.shadow_size = 18
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad - 2
	sb.content_margin_bottom = pad - 2
	panel.add_theme_stylebox_override("panel", sb)

func _apply_world_theme(world_id: int) -> void:
	var vp_size := get_viewport().get_visible_rect().size
	var is_mobile := vp_size.x < 680.0
	var card_w := clampf(vp_size.x - 32.0, 320.0, 620.0)
	var panel_h := clampf(vp_size.y - 64.0, 420.0, 610.0)
	var photo_h := 185.0 if is_mobile else 235.0
	_reveal_panel.custom_minimum_size = Vector2(card_w, panel_h)
	_reveal_panel.get_child(0).custom_minimum_size = Vector2(card_w - 44.0, panel_h - 32.0)
	_photo_rect.custom_minimum_size = Vector2(card_w - 88.0, photo_h)
	_dedication_lbl.custom_minimum_size = Vector2(card_w - 64.0, 0.0)

	if world_id == 1:
		_apply_panel_style(_reveal_panel, Color(1.0, 0.965, 0.935, 0.98), Color(0.91, 0.68, 0.78), 22)
		_apply_panel_style(_photo_frame, Color(1.0, 0.99, 0.98, 1.0), Color(0.91, 0.75, 0.47), 10)
		_world_badge.text = "✿  Cielo de Algodón · Recuerdo guardado  ✿"
		_world_badge.add_theme_color_override("font_color", Color(0.76, 0.42, 0.56))
		_title_lbl.add_theme_color_override("font_color", Color(0.32, 0.22, 0.30))
		_dedication_lbl.add_theme_color_override("font_color", Color(0.28, 0.20, 0.26))
		_caption_lbl.add_theme_color_override("font_color", Color(0.54, 0.42, 0.48))
	elif world_id == 2:
		_apply_panel_style(_reveal_panel, Color(0.14, 0.16, 0.30, 0.97), Color(0.75, 0.69, 0.94), 22)
		_apply_panel_style(_photo_frame, Color(0.95, 0.93, 1.0, 1.0), Color(0.86, 0.76, 0.98), 10)
		_world_badge.text = "☽  Noche Estrellada Suave · Luz en la calma  ✦"
		_world_badge.add_theme_color_override("font_color", Color(0.86, 0.84, 0.98))
		_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
		_dedication_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.99))
		_caption_lbl.add_theme_color_override("font_color", Color(0.74, 0.72, 0.88))
	else:
		_apply_panel_style(_reveal_panel, Color(1.0, 0.97, 0.91, 0.98), Color(0.91, 0.75, 0.47), 22)
		_apply_panel_style(_photo_frame, Color(1.0, 0.99, 0.96, 1.0), Color(0.94, 0.77, 0.65), 10)
		_world_badge.text = "☀  Amanecer Dorado · Un regalo para tu futuro  ✨"
		_world_badge.add_theme_color_override("font_color", Color(0.74, 0.50, 0.24))
		_title_lbl.add_theme_color_override("font_color", Color(0.32, 0.22, 0.16))
		_dedication_lbl.add_theme_color_override("font_color", Color(0.28, 0.20, 0.14))
		_caption_lbl.add_theme_color_override("font_color", Color(0.54, 0.42, 0.32))

func open_memory(mem: Dictionary, world_id: int, is_saved: bool, note_text: String, from_album: bool = false) -> void:
	_active_mem = mem
	_from_album = from_album
	_pure_focus = false
	var w_id: int = int(mem.get("world", mem.get("chapter", world_id)))
	_apply_world_theme(w_id)

	_title_lbl.text = str(mem.get("title", "Recuerdo"))
	_dedication_lbl.text = "«%s»" % str(mem.get("dedication", mem.get("caption", "")))
	var loc := str(mem.get("worldLocation", ""))
	_caption_lbl.text = ("%s · %s" % [loc, str(mem.get("caption", ""))]) if loc != "" else str(mem.get("caption", ""))
	_note_edit.text = note_text
	_note_box.visible = true

	var fname := str(mem.get("filename", ""))
	var img_path := "res://assets/smeli/" + fname
	if ResourceLoader.exists(img_path):
		_photo_rect.texture = load(img_path)

	_save_btn.text = "✦ Guardado en tu álbum ♥" if is_saved else "✦ Guardar en mi álbum"
	_focus_btn.text = "Volver al recuerdo"
	_close_btn.text = "Volver al álbum" if from_album else "Continuar mi aventura"

	_dim_bg.visible = true
	_sparkle_layer.visible = true
	_reveal_center.visible = true
	_reveal_panel.modulate.a = 0.0
	_reveal_panel.scale = Vector2(0.92, 0.92)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim_bg, "color:a", 0.62, 0.45)
	tw.tween_property(_reveal_panel, "modulate:a", 1.0, 0.45)
	tw.tween_property(_reveal_panel, "scale", Vector2(1.0, 1.0), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_save_pressed() -> void:
	var mid := str(_active_mem.get("id", ""))
	if mid == "":
		return
	_save_btn.text = "✦ Guardado en tu álbum ♥"
	memory_saved.emit(mid, _note_edit.text)

func _on_toggle_focus() -> void:
	_pure_focus = not _pure_focus
	_note_box.visible = not _pure_focus
	_caption_lbl.visible = not _pure_focus
	_focus_btn.text = "Mostrar nota" if _pure_focus else "Volver al recuerdo"

func _on_close_pressed() -> void:
	var mid := str(_active_mem.get("id", ""))
	_reveal_center.visible = false
	_sparkle_layer.visible = false
	if not _from_album:
		_dim_bg.visible = false
	memory_closed.emit(mid, _note_edit.text)

func open_album(memories: Array, discovered_ids: Array, memory_notes: Dictionary) -> void:
	_cached_memories = memories
	_cached_discovered = discovered_ids
	_cached_notes = memory_notes
	_album_sub.text = "%d de %d recuerdos guardados con cariño · Toca cualquier fotografía para leer su dedicatoria" % [
		discovered_ids.size(), memories.size()
	]
	var vp_w := get_viewport().get_visible_rect().size.x
	_album_grid.columns = 1 if vp_w < 540.0 else (2 if vp_w < 900.0 else 3)
	_populate_album_grid()
	_dim_bg.color.a = 0.55
	_dim_bg.visible = true
	_album_panel.visible = true

func _populate_album_grid() -> void:
	for c in _album_grid.get_children():
		c.queue_free()
	for mem in _cached_memories:
		var ch := int(mem.get("chapter", 1))
		if _active_filter != 0 and ch != _active_filter:
			continue
		var mid := str(mem.get("id", ""))
		var is_saved := _cached_discovered.has(mid)

		var card := PanelContainer.new()
		var bg := Color(1.0, 0.98, 0.96, 1.0) if is_saved else Color(0.95, 0.93, 0.96, 0.95)
		var brd := Color(0.91, 0.75, 0.47) if is_saved else Color(0.76, 0.72, 0.84)
		_apply_panel_style(card, bg, brd, 10)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)

		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(220, 165)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var p := "res://assets/smeli/" + str(mem.get("filename", ""))
		if ResourceLoader.exists(p):
			tr.texture = load(p)
		cv.add_child(tr)

		var tlbl := Label.new()
		tlbl.text = str(mem.get("title", "Recuerdo"))
		tlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tlbl.add_theme_font_size_override("font_size", 14)
		tlbl.add_theme_color_override("font_color", Color(0.24, 0.18, 0.28))
		cv.add_child(tlbl)

		var slbl := Label.new()
		slbl.text = ("✦ Guardado ♥ · %s" if is_saved else "✧ Por descubrir · %s") % str(mem.get("chapterName", ""))
		slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slbl.add_theme_font_size_override("font_size", 11)
		slbl.add_theme_color_override("font_color", Color(0.68, 0.42, 0.54) if is_saved else Color(0.48, 0.44, 0.58))
		cv.add_child(slbl)

		var open_b := Button.new()
		open_b.text = "Abrir recuerdo ✨"
		var m_copy: Dictionary = mem
		open_b.pressed.connect(func():
			var note := str(_cached_notes.get(mid, ""))
			open_memory(m_copy, ch, _cached_discovered.has(mid), note, true)
		)
		cv.add_child(open_b)
		_album_grid.add_child(card)
