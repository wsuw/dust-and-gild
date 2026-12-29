class_name WorkbenchController
extends Node3D

const Catalog = preload("res://scripts/core/furniture_catalog.gd")
const PieceScript = preload("res://scripts/workbench/furniture_piece.gd")

signal tool_changed(tool_id: String)
signal pry_progress_changed(progress: float, visible: bool, hint_text: String)
signal floating_callout(text: String, screen_pos: Vector2, color: Color)
signal hover_hint_changed(text: String)

@export var game_state_path: NodePath = NodePath("../GameState")
@export var sfx_path: NodePath = NodePath("../SfxSynth")

@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var camera_pivot: Node3D = $CameraPivot
@onready var turntable: Node3D = $Turntable
@onready var piece_mount: Node3D = $Turntable/PieceMount
@onready var work_lamp: SpotLight3D = $Lights/WorkLamp
@onready var auction_spot: SpotLight3D = $Lights/AuctionSpot
@onready var rim_light: DirectionalLight3D = $Lights/RimLight

var game_state: Node = null
var sfx: Node = null
var active_piece: FurniturePiece = null

var _turntable_yaw := 0.25
var _target_yaw := 0.25
var _cam_pitch := -0.26
var _target_pitch := -0.26
var _cam_dist := 1.76
var _target_dist := 1.76
var _base_cam_pos := Vector3.ZERO
var _shake_trauma := 0.0
var _auction_mode := false
var _ui_blocking := false

var _dragging_orbit := false
var _left_mouse_held := false
var _hardware_click_pending := false
var _pry_holding := false
var _pry_target_part := ""
var _pry_elapsed := 0.0
var _sync_accum := 0.0

var _cursor_ring: MeshInstance3D = null
var _held_tool_root: Node3D = null
var _held_tool_meshes: Dictionary = {}
var _relic_tray_mount: Node3D = null
var _sawdust_fx: GPUParticles3D = null
var _mist_fx: GPUParticles3D = null
var _sparkle_fx: GPUParticles3D = null
var _dust_motes_fx: GPUParticles3D = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	game_state = get_node_or_null(game_state_path)
	sfx = get_node_or_null(sfx_path)
	_setup_workshop_visuals()
	_build_workshop_props()
	_setup_held_tools()
	_setup_particles()
	_setup_cursor_ring()

	if game_state != null:
		game_state.profile_changed.connect(_on_profile_changed)
		game_state.job_started.connect(_on_job_started)
		game_state.auction_started.connect(_on_auction_started)
		game_state.auction_finished.connect(_on_auction_finished)
		_refresh_relic_tray(game_state.profile.get("kept_relics", []))


func set_before_preview(enabled: bool) -> void:
	if active_piece != null:
		active_piece.set_before_preview(enabled)


func _on_profile_changed(profile: Dictionary) -> void:
	_refresh_relic_tray(profile.get("kept_relics", []))


func set_ui_blocking(blocked: bool) -> void:
	_ui_blocking = blocked
	if blocked:
		_left_mouse_held = false
		_hardware_click_pending = false
		_stop_continuous_tools()


func add_camera_shake(amount: float) -> void:
	_shake_trauma = clampf(_shake_trauma + amount, 0.0, 1.0)


func set_active_tool(tool_id: String) -> void:
	if game_state != null:
		game_state.selected_tool = tool_id
	_hardware_click_pending = false
	_stop_continuous_tools()
	if active_piece != null:
		active_piece.set_active_tool(tool_id)
	for k in _held_tool_meshes.keys():
		(_held_tool_meshes[k] as Node3D).visible = (String(k) == tool_id)
	tool_changed.emit(tool_id)
	if sfx != null:
		sfx.play_sfx("ui_click", 0.04, -6.0)


func set_active_paint(paint_id: String) -> void:
	var pdef := Catalog.get_paint(paint_id)
	if game_state != null:
		var spray_lvl := int(game_state.profile["tools"].get("sprayer", 1))
		if spray_lvl < int(pdef.get("min_sprayer_level", 1)):
			game_state.toast_message.emit("需将喷漆枪升至 Lv.%d 才可使用【%s】" % [int(pdef["min_sprayer_level"]), String(pdef["name"])])
			return
		var changed_paint := String(game_state.selected_paint_id) != paint_id
		game_state.selected_paint_id = paint_id
		if active_piece != null and active_piece.surface != null:
			if changed_paint and active_piece.surface.get_painted_ratio() > 0.01:
				active_piece.surface.clear_paint_channel()
			game_state.update_surface_progress(
				active_piece.surface.get_sanded_ratio(),
				active_piece.surface.get_painted_ratio(),
				paint_id
			)
	if active_piece != null:
		active_piece.set_paint_finish(pdef)
	if _mist_fx != null and _mist_fx.draw_pass_1 != null:
		var mat := _mist_fx.draw_pass_1.surface_get_material(0)
		if mat is StandardMaterial3D:
			var col: Color = pdef["color"]
			(mat as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.55)
	if sfx != null:
		sfx.play_sfx("ui_click", 0.05, -6.0)


func close_piece_compartment(hide_loot: bool = true) -> void:
	if active_piece != null:
		active_piece.close_pried_compartment(hide_loot)


func set_auction_mode(enabled: bool) -> void:
	_auction_mode = enabled
	_stop_continuous_tools()
	if enabled and active_piece != null:
		active_piece.close_pried_compartment(true)
	if _cursor_ring != null:
		_cursor_ring.visible = false
	var tw := create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	if enabled:
		tw.tween_property(work_lamp, "light_energy", 0.75, 0.55)
		tw.parallel().tween_property(auction_spot, "light_energy", 5.2, 0.55)
		tw.parallel().tween_property(rim_light, "light_energy", 0.85, 0.55)
		_target_pitch = -0.18
		_target_dist = 1.92
	else:
		tw.tween_property(work_lamp, "light_energy", 3.3, 0.45)
		tw.parallel().tween_property(auction_spot, "light_energy", 0.0, 0.45)
		tw.parallel().tween_property(rim_light, "light_energy", 0.65, 0.45)
		_target_pitch = -0.26
		_target_dist = 1.76


func _unhandled_input(event: InputEvent) -> void:
	if _ui_blocking:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				set_active_tool("prybar")
			KEY_2:
				set_active_tool("sander")
			KEY_3:
				set_active_tool("sprayer")
			KEY_4:
				set_active_tool("hardware")

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_orbit = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_target_dist = clampf(_target_dist - 0.12, 1.02, 2.15)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_target_dist = clampf(_target_dist + 0.12, 1.02, 2.15)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_left_mouse_held = event.pressed
			if event.pressed and game_state != null and String(game_state.selected_tool) == "hardware":
				_hardware_click_pending = true
			if not event.pressed:
				_stop_continuous_tools()

	if event is InputEventMouseMotion and _dragging_orbit:
		_target_yaw += event.relative.x * 0.0085
		_target_pitch = clampf(_target_pitch - event.relative.y * 0.0055, -0.75, 0.42)


func _process(delta: float) -> void:
	# Keyboard turntable spin (A / D or Q / E)
	if not _ui_blocking and not _auction_mode:
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_Q):
			_target_yaw -= delta * 1.9
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_E):
			_target_yaw += delta * 1.9

	if _auction_mode:
		_target_yaw += delta * 0.48

	_turntable_yaw = lerpf(_turntable_yaw, _target_yaw, minf(1.0, delta * 10.0))
	_cam_pitch = lerpf(_cam_pitch, _target_pitch, minf(1.0, delta * 10.0))
	_cam_dist = lerpf(_cam_dist, _target_dist, minf(1.0, delta * 10.0))

	turntable.rotation.y = _turntable_yaw
	camera_pivot.rotation.x = _cam_pitch
	_base_cam_pos = Vector3(0.0, 0.0, _cam_dist)

	# Trauma camera shake
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.4)
		var mag := _shake_trauma * _shake_trauma * 0.032
		camera.position = _base_cam_pos + Vector3(
			_rng.randf_range(-mag, mag),
			_rng.randf_range(-mag, mag),
			0.0
		)
	else:
		camera.position = _base_cam_pos

	if _ui_blocking or _auction_mode or active_piece == null or game_state == null:
		if _cursor_ring != null:
			_cursor_ring.visible = false
		if _held_tool_root != null:
			_held_tool_root.visible = false
		return

	_handle_tool_raycast(delta)


func _handle_tool_raycast(delta: float) -> void:
	var mouse_pos := get_viewport().get_mouse_position()
	var ray_origin := camera.project_ray_origin(mouse_pos)
	var ray_dir := camera.project_ray_normal(mouse_pos)
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 8.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)

	var tool_id := String(game_state.selected_tool)
	if hit.is_empty():
		_cursor_ring.visible = false
		if _held_tool_root != null:
			_held_tool_root.visible = false
		hover_hint_changed.emit("")
		_stop_continuous_tools()
		return

	var collider: Object = hit["collider"]
	var hit_pos: Vector3 = hit["position"]
	var hit_nrm: Vector3 = hit["normal"]
	var is_piece_hit := collider is StaticBody3D and collider.has_meta("part_name")
	if not is_piece_hit:
		_cursor_ring.visible = false
		if _held_tool_root != null:
			_held_tool_root.visible = false
		hover_hint_changed.emit("")
		_stop_continuous_tools()
		return

	var part_name := String(collider.get_meta("part_name"))
	var is_pryable := bool(collider.get_meta("is_pryable", false))
	var is_hardware := bool(collider.get_meta("is_hardware", false))
	_update_held_tool(hit_pos, hit_nrm, tool_id, _left_mouse_held)

	# Show contextual hover guidance
	if tool_id == "prybar":
		_cursor_ring.visible = false
		if is_pryable and not bool(game_state.active_job.get("pry_done", false)):
			hover_hint_changed.emit("按住左键蓄力撬开【%s】— %s" % [part_name, String(active_piece.piece_def.get("pry_hint", ""))])
		else:
			hover_hint_changed.emit("对准闪光暗格部件（%s）按住左键撬开 · 右键可旋转查看背面/底部" % String(active_piece.piece_def.get("pry_hint", "")))
	elif tool_id == "hardware":
		_cursor_ring.visible = false
		if is_hardware:
			hover_hint_changed.emit("点击左键安装崭新抛光配件【%s】" % part_name)
		else:
			hover_hint_changed.emit("点击青色高亮的锈蚀拉手或断裂桌腿进行换新")
	else:
		# Sander or Sprayer 3D brush cursor ring
		var stats := Catalog.get_tool_stats(tool_id, int(game_state.profile["tools"].get(tool_id, 1)))
		var radius := float(stats.get("radius", 0.12))
		_update_cursor_ring(hit_pos, hit_nrm, radius, tool_id)
		if tool_id == "sander":
			hover_hint_changed.emit("按住左键拖曳打磨旧漆与灰尘（达到 88% 自动完工闪光）")
		else:
			hover_hint_changed.emit("按住左键喷涂【%s】（需先打磨露出原木，88%% 自动补满）" % String(Catalog.get_paint(game_state.selected_paint_id)["name"]))

	var click_hw := _hardware_click_pending
	_hardware_click_pending = false
	var left_down := _left_mouse_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if not left_down and not click_hw:
		_stop_continuous_tools()
		return

	# Execute active tool
	if tool_id == "prybar":
		if is_pryable and not bool(game_state.active_job.get("pry_done", false)):
			var pstats := Catalog.get_tool_stats("prybar", int(game_state.profile["tools"]["prybar"]))
			var need_sec := float(pstats.get("charge_sec", 0.9))
			if not _pry_holding or _pry_target_part != part_name:
				_pry_holding = true
				_pry_target_part = part_name
				_pry_elapsed = 0.0
			_pry_elapsed += delta
			var ratio := clampf(_pry_elapsed / maxf(0.15, need_sec), 0.0, 1.0)
			pry_progress_changed.emit(ratio, true, "正在撬动暗格...")
			add_camera_shake(delta * 0.65)
			if sfx != null:
				sfx.set_loop_active("pry_creak", true, 0.5 + ratio * 0.7)
			if ratio >= 1.0:
				_pry_holding = false
				pry_progress_changed.emit(0.0, false, "")
				if sfx != null:
					sfx.set_loop_active("pry_creak", false)
					sfx.play_sfx("pry_snap", 0.05, -2.0)
				add_camera_shake(0.55)
				active_piece.complete_pry(part_name)
				var loot: Dictionary = game_state.record_pry_opened(part_name)
				_emit_sparkle(hit_pos)
				if not loot.is_empty():
					if sfx != null:
						sfx.play_sfx("loot_chime", 0.02, -1.5)
					floating_callout.emit(
						"★ 暗格宝藏：%s (+$%d)!" % [String(loot["name"]), int(loot["value"])],
						mouse_pos,
						Color(1.0, 0.84, 0.25)
					)
				else:
					floating_callout.emit("撬开暗格！夹层里空空如也", mouse_pos, Color(0.85, 0.82, 0.76))
		else:
			_stop_continuous_tools()

	elif tool_id == "sander" or tool_id == "sprayer":
		var ch := 0 if tool_id == "sander" else 1
		var tstats := Catalog.get_tool_stats(tool_id, int(game_state.profile["tools"][tool_id]))
		var passives := Catalog.get_relic_passives(game_state.profile.get("kept_relics", []))
		var speed_mult := 1.0 + float(passives.get("work_speed", 0.0))
		var radius := float(tstats.get("radius", 0.12))
		var strength := float(tstats.get("strength", 1.0)) * speed_mult * delta * 5.2
		var brush_res := active_piece.apply_brush_world(hit_pos, radius, ch, strength, collider)

		if tool_id == "sander":
			if sfx != null:
				sfx.set_loop_active("sand_loop", true, 0.85)
				sfx.set_loop_active("spray_loop", false)
			_sawdust_fx.global_position = hit_pos + hit_nrm * 0.02
			_sawdust_fx.emitting = true
			_mist_fx.emitting = false
		else:
			if sfx != null:
				sfx.set_loop_active("spray_loop", true, 0.85)
				sfx.set_loop_active("sand_loop", false)
			_mist_fx.global_position = hit_pos + hit_nrm * 0.03
			_mist_fx.emitting = true
			_sawdust_fx.emitting = false

		_sync_accum += delta
		if _sync_accum >= 0.08 or bool(brush_res.get("just_snapped_sand", false)) or bool(brush_res.get("just_snapped_paint", false)):
			_sync_accum = 0.0
			game_state.update_surface_progress(
				float(brush_res.get("sanded_ratio", 0.0)),
				float(brush_res.get("painted_ratio", 0.0)),
				String(game_state.selected_paint_id)
			)
		if bool(brush_res.get("just_snapped_sand", false)):
			_emit_sparkle(hit_pos)
			if sfx != null:
				sfx.play_sfx("stage_complete", 0.02, -2.0)
			floating_callout.emit("✦ 打磨 100% 焕新原木！", mouse_pos, Color(0.95, 0.82, 0.45))
		if bool(brush_res.get("just_snapped_paint", false)):
			_emit_sparkle(hit_pos)
			if sfx != null:
				sfx.play_sfx("stage_complete", 0.04, -1.5)
			floating_callout.emit("✦ 烤漆抛光 100% 完工！", mouse_pos, Color(0.45, 0.96, 0.72))

	elif tool_id == "hardware":
		if click_hw and is_hardware:
			var installed := active_piece.install_hardware(part_name)
			if installed:
				game_state.record_hardware_installed(part_name)
				_emit_sparkle(hit_pos)
				add_camera_shake(0.22)
				if sfx != null:
					sfx.play_sfx("hardware_click", 0.05, -2.5)
				floating_callout.emit("◆ 换装新配件！", mouse_pos, Color(0.45, 0.88, 1.0))


func _stop_continuous_tools() -> void:
	_pry_holding = false
	_pry_elapsed = 0.0
	pry_progress_changed.emit(0.0, false, "")
	if _sawdust_fx != null:
		_sawdust_fx.emitting = false
	if _mist_fx != null:
		_mist_fx.emitting = false
	if sfx != null:
		sfx.set_loop_active("sand_loop", false)
		sfx.set_loop_active("spray_loop", false)
		sfx.set_loop_active("pry_creak", false)


func _on_job_started(job: Dictionary) -> void:
	set_auction_mode(false)
	for c in piece_mount.get_children():
		c.queue_free()
	active_piece = PieceScript.new()
	active_piece.name = "ActiveFurniturePiece"
	piece_mount.add_child(active_piece)
	active_piece.load_from_catalog(String(job["piece_id"]), bool(job.get("has_hidden_loot", true)))
	active_piece.set_active_tool(String(game_state.selected_tool))
	active_piece.set_paint_finish(Catalog.get_paint(String(game_state.selected_paint_id)))

	# Heavy satisfying drop onto the workbench turntable!
	active_piece.position = Vector3(0.0, 0.45, 0.0)
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)
	tw.tween_property(active_piece, "position", Vector3.ZERO, 0.52)
	add_camera_shake(0.32)
	if sfx != null:
		sfx.play_sfx("wood_thud", 0.06, -2.0)


func _on_auction_started(_session: Dictionary) -> void:
	set_auction_mode(true)
	if sfx != null:
		sfx.play_sfx("bid_paddle", 0.03, -2.5)


func _on_auction_finished(_receipt: Dictionary) -> void:
	add_camera_shake(0.45)
	if sfx != null:
		sfx.play_sfx("gavel_slam", 0.03, -1.0)
		sfx.play_sfx("coin_burst", 0.04, -3.0)


func _setup_workshop_visuals() -> void:
	# Apply real KOICAD seamless oak & brass textures to workbench & turntable
	var plank_alb := _load_tex("res://assets/textures/oak_plank_floor/albedo.png")
	var plank_rgh := _load_tex("res://assets/textures/oak_plank_floor/roughness.png")
	var brass_alb := _load_tex("res://assets/textures/brushed_brass/albedo.png")

	var desk: MeshInstance3D = get_node_or_null("Workshop/WorkbenchTop")
	if desk != null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.72, 0.56, 0.42)
		if plank_alb != null:
			m.albedo_texture = plank_alb
			m.uv1_scale = Vector3(3.0, 2.0, 1.0)
		if plank_rgh != null:
			m.roughness_texture = plank_rgh
		m.roughness = 0.72
		desk.material_override = m

	var rim: MeshInstance3D = get_node_or_null("Turntable/BrassRim")
	if rim != null:
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(0.86, 0.70, 0.36)
		if brass_alb != null:
			bm.albedo_texture = brass_alb
		bm.metallic = 0.88
		bm.roughness = 0.28
		rim.material_override = bm


func _build_workshop_props() -> void:
	var props := Node3D.new()
	props.name = "WorkshopProps"
	add_child(props)

	var walnut_alb := _load_tex("res://assets/textures/walnut_american/albedo.png")
	var brass_alb := _load_tex("res://assets/textures/brushed_brass/albedo.png")

	# 1. Back wooden shelf with warm decorative antique jars & books
	var shelf := MeshInstance3D.new()
	var smesh := BoxMesh.new()
	smesh.size = Vector3(2.2, 0.045, 0.24)
	shelf.mesh = smesh
	shelf.position = Vector3(0.0, 1.08, -0.96)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.45, 0.30, 0.18)
	if walnut_alb != null:
		smat.albedo_texture = walnut_alb
	smat.roughness = 0.70
	shelf.material_override = smat
	props.add_child(shelf)

	var shelf_colors := [Color(0.52, 0.18, 0.16), Color(0.16, 0.36, 0.28), Color(0.68, 0.52, 0.22), Color(0.24, 0.26, 0.38)]
	for i in range(4):
		var book := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(0.06, 0.22 + (i % 2) * 0.04, 0.16)
		book.mesh = bmesh
		book.position = Vector3(-0.78 + i * 0.075, 1.21, -0.95)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = shelf_colors[i]
		bmat.roughness = 0.78
		book.material_override = bmat
		props.add_child(book)

	# Warm subtle shelf accent light so workshop backdrop has cozy handcrafted depth
	var shelf_light := OmniLight3D.new()
	shelf_light.position = Vector3(0.0, 1.35, -0.65)
	shelf_light.light_color = Color(1.0, 0.78, 0.52)
	shelf_light.light_energy = 1.15
	shelf_light.omni_range = 2.8
	props.add_child(shelf_light)

	# 2. Left desk paint cans (matching our 4 finishes!)
	var paints := Catalog.get_paints()
	for i in range(paints.size()):
		var p: Dictionary = paints[i]
		var can := MeshInstance3D.new()
		var cmesh := CylinderMesh.new()
		cmesh.top_radius = 0.052
		cmesh.bottom_radius = 0.052
		cmesh.height = 0.125
		can.mesh = cmesh
		can.position = Vector3(-0.88 + (i % 2) * 0.13, 0.018, -0.14 + int(i / 2) * 0.15)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = p["color"]
		cmat.metallic = 0.35 + float(p["metallic"]) * 0.45
		cmat.roughness = 0.32
		can.material_override = cmat
		props.add_child(can)

		var lid := MeshInstance3D.new()
		var lmesh := CylinderMesh.new()
		lmesh.top_radius = 0.054
		lmesh.bottom_radius = 0.054
		lmesh.height = 0.016
		lid.mesh = lmesh
		lid.position = can.position + Vector3(0.0, 0.07, 0.0)
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(0.80, 0.80, 0.82)
		lmat.metallic = 0.85
		lmat.roughness = 0.25
		lid.material_override = lmat
		props.add_child(lid)

	# 3. Right desk burgundy velvet & brass Relic Display Tray
	var tray_base := MeshInstance3D.new()
	var tmesh := BoxMesh.new()
	tmesh.size = Vector3(0.36, 0.024, 0.46)
	tray_base.mesh = tmesh
	tray_base.position = Vector3(0.86, -0.032, 0.02)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.82, 0.66, 0.32)
	if brass_alb != null:
		tmat.albedo_texture = brass_alb
	tmat.metallic = 0.85
	tmat.roughness = 0.28
	tray_base.material_override = tmat
	props.add_child(tray_base)

	var velvet := MeshInstance3D.new()
	var vmesh := BoxMesh.new()
	vmesh.size = Vector3(0.32, 0.012, 0.42)
	velvet.mesh = vmesh
	velvet.position = Vector3(0.86, -0.016, 0.02)
	var vmat := StandardMaterial3D.new()
	vmat.albedo_color = Color(0.34, 0.08, 0.11)
	vmat.roughness = 0.94
	velvet.material_override = vmat
	props.add_child(velvet)

	_relic_tray_mount = Node3D.new()
	_relic_tray_mount.name = "RelicTrayMount"
	_relic_tray_mount.position = Vector3(0.86, -0.008, 0.02)
	props.add_child(_relic_tray_mount)


func _refresh_relic_tray(kept_relics: Array) -> void:
	if _relic_tray_mount == null:
		return
	for c in _relic_tray_mount.get_children():
		c.queue_free()
	var count := mini(kept_relics.size(), 6)
	for i in range(count):
		var col_i := i % 2
		var row_i := int(i / 2)
		var pos := Vector3(-0.075 + col_i * 0.15, 0.032, -0.13 + row_i * 0.13)
		var rel := MeshInstance3D.new()
		if i % 3 == 0:
			var m := CylinderMesh.new()
			m.top_radius = 0.032
			m.bottom_radius = 0.032
			m.height = 0.022
			rel.mesh = m
		elif i % 3 == 1:
			var m := BoxMesh.new()
			m.size = Vector3(0.075, 0.028, 0.042)
			rel.mesh = m
		else:
			var m := SphereMesh.new()
			m.radius = 0.03
			m.height = 0.06
			rel.mesh = m
		rel.position = pos
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(1.0, 0.82, 0.28)
		gmat.metallic = 0.95
		gmat.roughness = 0.16
		gmat.emission_enabled = true
		gmat.emission = Color(1.0, 0.72, 0.20)
		gmat.emission_energy_multiplier = 0.65
		rel.material_override = gmat
		_relic_tray_mount.add_child(rel)


func _setup_held_tools() -> void:
	_held_tool_root = Node3D.new()
	_held_tool_root.name = "HeldToolRig"
	_held_tool_root.visible = false
	add_child(_held_tool_root)

	# 1. Prybar (forged dark iron bar + curved claw tip)
	var pry := Node3D.new()
	var shaft := MeshInstance3D.new()
	var sh_m := BoxMesh.new()
	sh_m.size = Vector3(0.018, 0.012, 0.26)
	shaft.mesh = sh_m
	shaft.position = Vector3(0.0, 0.0, 0.14)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.28, 0.30, 0.34)
	steel.metallic = 0.88
	steel.roughness = 0.35
	shaft.material_override = steel
	pry.add_child(shaft)
	var grip := MeshInstance3D.new()
	var gr_m := BoxMesh.new()
	gr_m.size = Vector3(0.024, 0.018, 0.09)
	grip.mesh = gr_m
	grip.position = Vector3(0.0, 0.0, 0.24)
	var red_rubber := StandardMaterial3D.new()
	red_rubber.albedo_color = Color(0.68, 0.18, 0.14)
	red_rubber.roughness = 0.75
	grip.material_override = red_rubber
	pry.add_child(grip)
	_held_tool_root.add_child(pry)
	_held_tool_meshes["prybar"] = pry

	# 2. Orbital Sander (amber body + dark sanding disc pad)
	var sand := Node3D.new()
	var pad := MeshInstance3D.new()
	var pad_m := CylinderMesh.new()
	pad_m.top_radius = 0.055
	pad_m.bottom_radius = 0.055
	pad_m.height = 0.022
	pad.mesh = pad_m
	pad.rotation_degrees = Vector3(90, 0, 0)
	pad.position = Vector3(0, 0, 0.025)
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.18, 0.16, 0.14)
	pad_mat.roughness = 0.92
	pad.material_override = pad_mat
	sand.add_child(pad)
	var body := MeshInstance3D.new()
	var body_m := CylinderMesh.new()
	body_m.top_radius = 0.042
	body_m.bottom_radius = 0.048
	body_m.height = 0.075
	body.mesh = body_m
	body.rotation_degrees = Vector3(90, 0, 0)
	body.position = Vector3(0, 0.01, 0.075)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.88, 0.62, 0.16)
	body_mat.roughness = 0.42
	body.material_override = body_mat
	sand.add_child(body)
	sand.visible = false
	_held_tool_root.add_child(sand)
	_held_tool_meshes["sander"] = sand

	# 3. Brass Airbrush Sprayer
	var spray := Node3D.new()
	var nozzle := MeshInstance3D.new()
	var nz_m := CylinderMesh.new()
	nz_m.top_radius = 0.010
	nz_m.bottom_radius = 0.020
	nz_m.height = 0.14
	nozzle.mesh = nz_m
	nozzle.rotation_degrees = Vector3(90, 0, 0)
	nozzle.position = Vector3(0, 0, 0.12)
	var brass_m := StandardMaterial3D.new()
	brass_m.albedo_color = Color(0.88, 0.72, 0.34)
	brass_m.metallic = 0.92
	brass_m.roughness = 0.22
	nozzle.material_override = brass_m
	spray.add_child(nozzle)
	var cup := MeshInstance3D.new()
	var cup_m := CylinderMesh.new()
	cup_m.top_radius = 0.028
	cup_m.bottom_radius = 0.024
	cup_m.height = 0.06
	cup.mesh = cup_m
	cup.position = Vector3(0, 0.045, 0.14)
	cup.material_override = brass_m
	spray.add_child(cup)
	spray.visible = false
	_held_tool_root.add_child(spray)
	_held_tool_meshes["sprayer"] = spray

	# 4. Brass Screwdriver / Fitting Tool
	var hw := Node3D.new()
	var bit := MeshInstance3D.new()
	var bit_m := CylinderMesh.new()
	bit_m.top_radius = 0.008
	bit_m.bottom_radius = 0.008
	bit_m.height = 0.16
	bit.mesh = bit_m
	bit.rotation_degrees = Vector3(90, 0, 0)
	bit.position = Vector3(0, 0, 0.09)
	bit.material_override = steel
	hw.add_child(bit)
	var handle := MeshInstance3D.new()
	var h_m := CylinderMesh.new()
	h_m.top_radius = 0.020
	h_m.bottom_radius = 0.018
	h_m.height = 0.10
	handle.mesh = h_m
	handle.rotation_degrees = Vector3(90, 0, 0)
	handle.position = Vector3(0, 0, 0.21)
	handle.material_override = brass_m
	hw.add_child(handle)
	hw.visible = false
	_held_tool_root.add_child(hw)
	_held_tool_meshes["hardware"] = hw


func _update_held_tool(hit_pos: Vector3, hit_nrm: Vector3, tool_id: String, active: bool) -> void:
	if _held_tool_root == null:
		return
	_held_tool_root.visible = true
	for k in _held_tool_meshes.keys():
		(_held_tool_meshes[k] as Node3D).visible = (String(k) == tool_id)
	var jitter := Vector3.ZERO
	if active and (tool_id == "sander" or tool_id == "prybar"):
		jitter = Vector3(_rng.randf_range(-0.006, 0.006), _rng.randf_range(-0.006, 0.006), 0.0)
	var offset_dist := 0.02 if tool_id == "sander" else 0.04
	_held_tool_root.global_position = hit_pos + hit_nrm * offset_dist + jitter
	var look_target := hit_pos - hit_nrm * 0.5
	var up := Vector3.UP if absf(hit_nrm.dot(Vector3.UP)) < 0.92 else Vector3.FORWARD
	_held_tool_root.look_at(look_target, up)


func _setup_particles() -> void:
	# 1. Warm Wood Sawdust particles
	_sawdust_fx = GPUParticles3D.new()
	_sawdust_fx.name = "SawdustFX"
	_sawdust_fx.emitting = false
	_sawdust_fx.amount = 42
	_sawdust_fx.lifetime = 0.48
	var sp := ParticleProcessMaterial.new()
	sp.direction = Vector3(0.0, 0.6, 0.4)
	sp.spread = 65.0
	sp.initial_velocity_min = 0.5
	sp.initial_velocity_max = 1.4
	sp.gravity = Vector3(0.0, -3.5, 0.0)
	sp.scale_min = 0.008
	sp.scale_max = 0.022
	_sawdust_fx.process_material = sp
	var smesh := BoxMesh.new()
	smesh.size = Vector3.ONE
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.84, 0.66, 0.42)
	smat.roughness = 0.9
	smesh.surface_set_material(0, smat)
	_sawdust_fx.draw_pass_1 = smesh
	add_child(_sawdust_fx)

	# 2. Paint Mist particles
	_mist_fx = GPUParticles3D.new()
	_mist_fx.name = "PaintMistFX"
	_mist_fx.emitting = false
	_mist_fx.amount = 54
	_mist_fx.lifetime = 0.35
	var mp := ParticleProcessMaterial.new()
	mp.direction = Vector3(0.0, 0.2, 0.3)
	mp.spread = 80.0
	mp.initial_velocity_min = 0.25
	mp.initial_velocity_max = 0.75
	mp.gravity = Vector3(0.0, -0.4, 0.0)
	mp.scale_min = 0.015
	mp.scale_max = 0.036
	_mist_fx.process_material = mp
	var mmesh := SphereMesh.new()
	mmesh.radius = 0.5
	mmesh.height = 1.0
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.36, 0.21, 0.12)
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.albedo_color.a = 0.55
	mmesh.surface_set_material(0, mmat)
	_mist_fx.draw_pass_1 = mmesh
	add_child(_mist_fx)

	# 3. Golden Sparkle burst
	_sparkle_fx = GPUParticles3D.new()
	_sparkle_fx.name = "SparkleFX"
	_sparkle_fx.emitting = false
	_sparkle_fx.one_shot = true
	_sparkle_fx.explosiveness = 0.92
	_sparkle_fx.amount = 36
	_sparkle_fx.lifetime = 0.75
	var gp := ParticleProcessMaterial.new()
	gp.direction = Vector3(0.0, 1.0, 0.0)
	gp.spread = 110.0
	gp.initial_velocity_min = 0.8
	gp.initial_velocity_max = 2.0
	gp.gravity = Vector3(0.0, -1.8, 0.0)
	gp.scale_min = 0.012
	gp.scale_max = 0.028
	_sparkle_fx.process_material = gp
	var gmesh := BoxMesh.new()
	gmesh.size = Vector3.ONE
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.88, 0.40)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.80, 0.22)
	gmat.emission_energy_multiplier = 2.8
	gmesh.surface_set_material(0, gmat)
	_sparkle_fx.draw_pass_1 = gmesh
	add_child(_sparkle_fx)

	# 4. Warm Floating Dust Motes inside overhead lamp beam
	_dust_motes_fx = GPUParticles3D.new()
	_dust_motes_fx.name = "WarmDustMotesFX"
	_dust_motes_fx.emitting = true
	_dust_motes_fx.amount = 28
	_dust_motes_fx.lifetime = 5.5
	_dust_motes_fx.position = Vector3(0.0, 0.95, 0.0)
	var dp := ParticleProcessMaterial.new()
	dp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dp.emission_box_extents = Vector3(0.75, 0.55, 0.55)
	dp.direction = Vector3(0.0, 1.0, 0.0)
	dp.spread = 180.0
	dp.initial_velocity_min = 0.015
	dp.initial_velocity_max = 0.045
	dp.gravity = Vector3(0.0, 0.008, 0.0)
	dp.scale_min = 0.004
	dp.scale_max = 0.009
	_dust_motes_fx.process_material = dp
	var dmesh := SphereMesh.new()
	dmesh.radius = 0.5
	dmesh.height = 1.0
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(1.0, 0.90, 0.65, 0.45)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.emission_enabled = true
	dmat.emission = Color(1.0, 0.86, 0.55)
	dmat.emission_energy_multiplier = 0.9
	dmesh.surface_set_material(0, dmat)
	_dust_motes_fx.draw_pass_1 = dmesh
	add_child(_dust_motes_fx)


func _emit_sparkle(pos: Vector3) -> void:
	if _sparkle_fx == null:
		return
	_sparkle_fx.global_position = pos
	_sparkle_fx.restart()
	_sparkle_fx.emitting = true


func _setup_cursor_ring() -> void:
	_cursor_ring = MeshInstance3D.new()
	_cursor_ring.name = "BrushCursorRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 12
	_cursor_ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.35, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cursor_ring.material_override = mat
	_cursor_ring.visible = false
	add_child(_cursor_ring)


func _update_cursor_ring(pos: Vector3, nrm: Vector3, radius: float, tool_id: String) -> void:
	_cursor_ring.visible = true
	_cursor_ring.global_position = pos + nrm * 0.012
	var up := nrm.normalized()
	var ref_vec := Vector3.UP if absf(up.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var tangent := ref_vec.cross(up).normalized()
	var bitangent := up.cross(tangent).normalized()
	_cursor_ring.global_basis = Basis(tangent, up, bitangent)
	_cursor_ring.scale = Vector3.ONE * radius
	var mat: StandardMaterial3D = _cursor_ring.material_override
	if tool_id == "sander":
		mat.albedo_color = Color(1.0, 0.82, 0.35, 0.88)
	else:
		var pc: Color = Catalog.get_paint(game_state.selected_paint_id)["color"]
		mat.albedo_color = Color(pc.r, pc.g, pc.b, 0.92)


func _load_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path) as Texture2D
		if loaded != null:
			return loaded
	if not FileAccess.file_exists(res_path):
		return null
	var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)
