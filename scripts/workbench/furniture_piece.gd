class_name FurniturePiece
extends Node3D

const Catalog = preload("res://scripts/core/furniture_catalog.gd")
const SurfaceScript = preload("res://scripts/workbench/restoration_surface.gd")
const RestorationShader = preload("res://shaders/restoration.gdshader")

signal pry_opened(part_name: String)
signal hardware_installed(part_name: String)
signal coverage_snapped(kind: String)

var piece_id: String = ""
var piece_def: Dictionary = {}
var surface: RestorationSurface = null

var _model_root: Node3D = null
var _part_nodes: Dictionary = {} # part_name -> MeshInstance3D
var _wood_materials: Array[ShaderMaterial] = []
var _pry_material: ShaderMaterial = null
var _pry_done := false
var _pry_orig_pos: Vector3 = Vector3.ZERO
var _pry_comp_orig_pos: Vector3 = Vector3.ZERO
var _pry_is_open := false
var _hardware_done: Dictionary = {}
var _loot_node: Node3D = null
var _loot_base_y := 0.0
var _loot_light: OmniLight3D = null
var _flash_timer := 0.0
var _pulse_time := 0.0
var _active_tool := "prybar"
var _has_hidden_loot := true


func _process(delta: float) -> void:
	_pulse_time += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta * 1.8)
		for mat in _wood_materials:
			mat.set_shader_parameter("flash_intensity", _flash_timer)

	# Subtle interactive tool pulse on pryable drawer/back panel
	if _pry_material != null:
		var pulse := 0.0
		if _active_tool == "prybar" and not _pry_done:
			pulse = 0.45 + 0.45 * sin(_pulse_time * 4.2)
		_pry_material.set_shader_parameter("highlight_pulse", pulse)

	# Subtle highlight on uninstalled hardware parts when hardware kit active
	var hw_parts: Array = piece_def.get("hardware_parts", [])
	for hname in hw_parts:
		if _hardware_done.has(hname):
			continue
		var mesh_node: MeshInstance3D = _part_nodes.get(hname)
		if mesh_node != null and mesh_node.material_override is StandardMaterial3D:
			var sm: StandardMaterial3D = mesh_node.material_override
			if _active_tool == "hardware":
				var p := 0.35 + 0.35 * sin(_pulse_time * 5.0)
				sm.emission_enabled = true
				sm.emission = Color(0.35, 0.85, 1.0)
				sm.emission_energy_multiplier = p * 1.2
			else:
				sm.emission_enabled = false

	# Gentle vertical bob for revealed hidden treasure (avoids off-origin pivot clipping!)
	if _loot_node != null and _loot_node.visible and _pry_done:
		_loot_node.position.y = _loot_base_y + sin(_pulse_time * 3.2) * 0.014


func set_active_tool(tool_id: String) -> void:
	_active_tool = tool_id


func load_from_catalog(p_id: String, has_hidden_loot: bool) -> void:
	piece_id = p_id
	piece_def = Catalog.get_piece(piece_id)
	_has_hidden_loot = has_hidden_loot
	_pry_done = false
	_pry_is_open = false
	_hardware_done.clear()
	_part_nodes.clear()
	_wood_materials.clear()
	_pry_material = null
	_loot_node = null
	_loot_light = null

	for c in get_children():
		c.queue_free()

	var scene_res: PackedScene = ResourceLoader.load(String(piece_def["model_path"]))
	if scene_res == null:
		push_error("Failed to load KOICAD GLB: %s" % String(piece_def["model_path"]))
		return

	_model_root = scene_res.instantiate() as Node3D
	_model_root.name = "ModelRoot"
	add_child(_model_root)

	# Collect all MeshInstance3D nodes by their exact KOICAD snake_case name
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(_model_root, meshes)

	# Normalize piece so its bottom sits cleanly at y = 0 and centered in XZ
	var raw_aabb := _compute_combined_aabb(meshes)
	var center_x := raw_aabb.position.x + raw_aabb.size.x * 0.5
	var center_z := raw_aabb.position.z + raw_aabb.size.z * 0.5
	var target_h := 0.82
	var scale_f := 1.0
	if raw_aabb.size.y > 0.05:
		scale_f = clampf(target_h / raw_aabb.size.y, 0.85, 1.35)
	_model_root.scale = Vector3.ONE * scale_f
	_model_root.position = Vector3(-center_x * scale_f, -raw_aabb.position.y * scale_f, -center_z * scale_f)

	# Load real KOICAD seamless PBR textures
	var oak_alb := _load_tex("res://assets/textures/oak_natural/albedo.png")
	var oak_rgh := _load_tex("res://assets/textures/oak_natural/roughness.png")
	var wal_alb := _load_tex("res://assets/textures/walnut_american/albedo.png")
	var wal_rgh := _load_tex("res://assets/textures/walnut_american/roughness.png")

	var pry_part := String(piece_def.get("pry_part", ""))
	var loot_part := String(piece_def.get("loot_part", ""))
	var hw_parts: Array = piece_def.get("hardware_parts", [])

	# Recompute normalized piece-space AABB and collect wood meshes for area-weighted surface sampling
	var norm_aabb := AABB()
	var first_aabb := true
	var wood_meshes_for_sample: Array[Dictionary] = []

	for m in meshes:
		var pname := _resolve_part_name(m)
		_part_nodes[pname] = m
		var part_to_piece: Transform3D = _get_relative_transform(m, self)
		if pname == loot_part:
			_loot_node = m
			m.visible = false
			continue

		var local_box := m.get_aabb()
		var corners := _aabb_corners(local_box)
		for pt in corners:
			var pp: Vector3 = part_to_piece * pt
			if first_aabb:
				norm_aabb = AABB(pp, Vector3.ZERO)
				first_aabb = false
			else:
				norm_aabb = norm_aabb.expand(pp)

		if not hw_parts.has(pname):
			wood_meshes_for_sample.append({"mesh": m.mesh, "xf": part_to_piece})

	var sample_pts := _build_area_weighted_samples(wood_meshes_for_sample, 360)

	# Initialize 3D object-space restoration mask
	surface = SurfaceScript.new()
	surface.setup(norm_aabb, sample_pts, 32)
	var mask_tex := surface.get_mask_texture()
	var paint_def := Catalog.get_paint("walnut_oil")

	# Bind shaders, rusty hardware materials, and static trimesh colliders
	for m in meshes:
		var pname := _resolve_part_name(m)
		if pname == loot_part:
			_style_loot_mesh(m)
			continue

		var part_to_piece: Transform3D = _get_relative_transform(m, self)
		var is_hw := hw_parts.has(pname)
		var is_pry := (pname == pry_part)
		var is_brass_decor := (pname == "brass_horn")

		if is_hw or is_brass_decor:
			var rusty := StandardMaterial3D.new()
			if is_brass_decor:
				rusty.albedo_color = Color(0.84, 0.66, 0.30)
				rusty.metallic = 0.88
				rusty.roughness = 0.32
			elif String(piece_def.get("hardware_kind", "")) == "chair_leg":
				rusty.albedo_color = Color(0.24, 0.16, 0.11)
				rusty.roughness = 0.92
			else:
				rusty.albedo_color = Color(0.29, 0.21, 0.16)
				rusty.metallic = 0.45
				rusty.roughness = 0.85
			m.material_override = rusty
		else:
			var mat := ShaderMaterial.new()
			mat.shader = RestorationShader
			mat.set_shader_parameter("mask_tex", mask_tex)
			var use_walnut := pname.contains("leg") or pname.contains("foot") or pname.contains("shell")
			if use_walnut and wal_alb != null:
				mat.set_shader_parameter("wood_albedo_tex", wal_alb)
				mat.set_shader_parameter("wood_roughness_tex", wal_rgh if wal_rgh != null else wal_alb)
			elif oak_alb != null:
				mat.set_shader_parameter("wood_albedo_tex", oak_alb)
				mat.set_shader_parameter("wood_roughness_tex", oak_rgh if oak_rgh != null else oak_alb)
			mat.set_shader_parameter("part_to_piece", part_to_piece)
			mat.set_shader_parameter("aabb_min", surface.get_aabb().position)
			mat.set_shader_parameter("aabb_size", surface.get_aabb().size)
			mat.set_shader_parameter("paint_color", paint_def["color"])
			mat.set_shader_parameter("paint_roughness", float(paint_def["roughness"]))
			mat.set_shader_parameter("paint_metallic", float(paint_def["metallic"]))
			m.material_override = mat
			_wood_materials.append(mat)
			if is_pry:
				_pry_material = mat

		# Build exact trimesh collider for mouse raycasting + store initial transform for moved-part painting
		m.create_trimesh_collision()
		for child in m.get_children():
			if child is StaticBody3D:
				child.set_meta("part_name", pname)
				child.set_meta("is_pryable", is_pry)
				child.set_meta("is_hardware", is_hw)
				child.set_meta("mesh_node", m)
				child.set_meta("initial_part_to_piece", part_to_piece)


func set_paint_finish(paint_def: Dictionary) -> void:
	for mat in _wood_materials:
		mat.set_shader_parameter("paint_color", paint_def["color"])
		mat.set_shader_parameter("paint_roughness", float(paint_def["roughness"]))
		mat.set_shader_parameter("paint_metallic", float(paint_def["metallic"]))


func apply_brush_world(
	world_pos: Vector3,
	radius: float,
	channel: int,
	strength: float,
	hit_collider: Object = null
) -> Dictionary:
	if surface == null:
		return {"changed": false}
	var local_pos: Vector3 = to_local(world_pos) if is_inside_tree() else world_pos
	if hit_collider != null and hit_collider.has_meta("mesh_node") and hit_collider.has_meta("initial_part_to_piece"):
		var m_node := hit_collider.get_meta("mesh_node") as Node3D
		var init_xf: Transform3D = hit_collider.get_meta("initial_part_to_piece")
		if m_node != null:
			var mesh_local: Vector3 = m_node.to_local(world_pos) if m_node.is_inside_tree() else (_get_relative_transform(m_node, self).affine_inverse() * world_pos)
			local_pos = init_xf * mesh_local
	var res := surface.apply_brush(local_pos, radius, channel, strength)
	if bool(res.get("just_snapped_sand", false)):
		trigger_completion_flash()
		coverage_snapped.emit("sand")
	if bool(res.get("just_snapped_paint", false)):
		trigger_completion_flash()
		coverage_snapped.emit("paint")
	return res


func set_before_preview(enabled: bool) -> void:
	var val := 1.0 if enabled else 0.0
	for mat in _wood_materials:
		mat.set_shader_parameter("before_preview", val)


func trigger_completion_flash() -> void:
	_flash_timer = 1.6


func complete_pry(part_name: String) -> bool:
	if _pry_done or part_name != String(piece_def.get("pry_part", "")):
		return false
	_pry_done = true
	var target: MeshInstance3D = _part_nodes.get(part_name)
	var motion := String(piece_def.get("pry_motion", "slide_front"))
	_pry_is_open = true
	if target != null:
		_pry_orig_pos = target.position
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		if motion == "slide_front":
			tw.tween_property(target, "position", target.position + Vector3(0.0, 0.0, 0.20), 0.38)
			var attached_handle: MeshInstance3D = _part_nodes.get("handle_top")
			if part_name == "drawer_top" and attached_handle != null:
				_pry_comp_orig_pos = attached_handle.position
				tw.parallel().tween_property(attached_handle, "position", attached_handle.position + Vector3(0.0, 0.0, 0.20), 0.38)
		elif motion == "pop_down":
			tw.tween_property(target, "position", target.position + Vector3(0.0, -0.15, 0.14), 0.40)
		elif motion == "pop_back":
			tw.tween_property(target, "position", target.position + Vector3(0.0, -0.05, -0.24), 0.42)
		elif motion == "pop_up":
			tw.tween_property(target, "position", target.position + Vector3(0.0, 0.24, -0.10), 0.42)
			var comp_name := String(piece_def.get("pry_companion", ""))
			if comp_name != "":
				var comp_node: MeshInstance3D = _part_nodes.get(comp_name)
				if comp_node != null:
					_pry_comp_orig_pos = comp_node.position
					tw.parallel().tween_property(comp_node, "position", comp_node.position + Vector3(0.0, 0.24, -0.10), 0.42)

	# Reveal gleaming hidden treasure moving cleanly outward along opening direction!
	if _has_hidden_loot and _loot_node != null:
		_loot_node.visible = true
		var pop_offset := Vector3(0.0, 0.14, 0.10)
		if motion == "pop_back":
			pop_offset = Vector3(0.0, 0.04, -0.18)
		elif motion == "pop_down":
			pop_offset = Vector3(0.0, -0.08, 0.12)
		elif motion == "pop_up":
			pop_offset = Vector3(0.0, 0.14, 0.0)
		var dest := _loot_node.position + pop_offset
		_loot_base_y = dest.y
		var tw_loot := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw_loot.tween_property(_loot_node, "position", dest, 0.55)
		_loot_light = OmniLight3D.new()
		_loot_light.light_color = Color(1.0, 0.82, 0.30)
		_loot_light.light_energy = 2.6
		_loot_light.omni_range = 1.4
		var lbox := (_loot_node as MeshInstance3D).get_aabb()
		_loot_light.position = lbox.get_center()
		_loot_node.add_child(_loot_light)

	pry_opened.emit(part_name)
	return true


func close_pried_compartment(hide_loot: bool = true) -> void:
	if hide_loot and _loot_node != null:
		_loot_node.visible = false
	if not _pry_is_open:
		return
	_pry_is_open = false
	var part_name := String(piece_def.get("pry_part", ""))
	var target: MeshInstance3D = _part_nodes.get(part_name)
	if target != null:
		var tw := create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(target, "position", _pry_orig_pos, 0.32)
		if part_name == "drawer_top":
			var attached_handle: MeshInstance3D = _part_nodes.get("handle_top")
			if attached_handle != null:
				tw.parallel().tween_property(attached_handle, "position", _pry_comp_orig_pos, 0.32)
		var comp_name := String(piece_def.get("pry_companion", ""))
		if comp_name != "":
			var comp_node: MeshInstance3D = _part_nodes.get(comp_name)
			if comp_node != null:
				tw.parallel().tween_property(comp_node, "position", _pry_comp_orig_pos, 0.32)


func install_hardware(part_name: String) -> bool:
	var hw_parts: Array = piece_def.get("hardware_parts", [])
	if not hw_parts.has(part_name) or _hardware_done.has(part_name):
		return false
	_hardware_done[part_name] = true
	var target: MeshInstance3D = _part_nodes.get(part_name)
	if target != null:
		var brass_alb := _load_tex("res://assets/textures/brushed_brass/albedo.png")
		var oak_alb := _load_tex("res://assets/textures/oak_natural/albedo.png")
		var shiny := StandardMaterial3D.new()
		if String(piece_def.get("hardware_kind", "")) == "chair_leg":
			# Remove stale off-origin collider BEFORE swapping mesh & repositioning!
			for child in target.get_children():
				if child is StaticBody3D:
					child.queue_free()
			var old_box := target.get_aabb()
			var leg_top_y := old_box.end.y
			var cx := old_box.get_center().x
			var cz := old_box.get_center().z
			shiny.albedo_color = Color(0.55, 0.36, 0.21)
			if oak_alb != null:
				shiny.albedo_texture = oak_alb
			shiny.roughness = 0.26
			shiny.clearcoat_enabled = true
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.021
			cyl.bottom_radius = 0.014
			cyl.height = maxf(0.35, leg_top_y)
			target.mesh = cyl
			target.position = Vector3(cx, cyl.height * 0.5, cz)
			target.create_trimesh_collision()
			for child in target.get_children():
				if child is StaticBody3D and not child.is_queued_for_deletion():
					child.set_meta("part_name", part_name)
					child.set_meta("is_pryable", false)
					child.set_meta("is_hardware", true)
					child.set_meta("mesh_node", target)
		else:
			shiny.albedo_color = Color(0.95, 0.78, 0.36)
			if brass_alb != null:
				shiny.albedo_texture = brass_alb
			shiny.metallic = 0.94
			shiny.roughness = 0.16
		shiny.emission_enabled = true
		shiny.emission = Color(1.0, 0.85, 0.45)
		shiny.emission_energy_multiplier = 2.0
		target.material_override = shiny

		# Gleaming flash decay (no off-origin scale pull!)
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(shiny, "emission_energy_multiplier", 0.0, 0.55)

	hardware_installed.emit(part_name)
	return true


func _style_loot_mesh(m: MeshInstance3D) -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.82, 0.25)
	gold.metallic = 0.95
	gold.roughness = 0.14
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.72, 0.18)
	gold.emission_energy_multiplier = 0.85
	m.material_override = gold


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and node.mesh != null:
		out.append(node)
	for child in node.get_children():
		_collect_meshes(child, out)


func _resolve_part_name(m: MeshInstance3D) -> String:
	var n := String(m.name)
	if n.begins_with("Mesh") and m.get_parent() != null:
		return String(m.get_parent().name)
	return n


func _get_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _compute_combined_aabb(meshes: Array[MeshInstance3D]) -> AABB:
	var box := AABB()
	var first := true
	for m in meshes:
		var xf := _get_relative_transform(m, _model_root)
		for pt in _aabb_corners(m.get_aabb()):
			var wp: Vector3 = xf * pt
			if first:
				box = AABB(wp, Vector3.ZERO)
				first = false
			else:
				box = box.expand(wp)
	return box


func _aabb_corners(b: AABB) -> Array[Vector3]:
	var p := b.position
	var s := b.size
	return [
		p,
		p + Vector3(s.x, 0, 0),
		p + Vector3(0, s.y, 0),
		p + Vector3(0, 0, s.z),
		p + Vector3(s.x, s.y, 0),
		p + Vector3(s.x, 0, s.z),
		p + Vector3(0, s.y, s.z),
		p + s,
	]


func _build_area_weighted_samples(entries: Array[Dictionary], target_total: int) -> PackedVector3Array:
	var tris: Array[Dictionary] = []
	var total_area := 0.0
	for entry in entries:
		var mesh: Mesh = entry["mesh"]
		var xf: Transform3D = entry["xf"]
		if mesh == null:
			continue
		var faces := mesh.get_faces()
		var tri_count := faces.size() / 3
		for i in range(tri_count):
			var a: Vector3 = xf * faces[i * 3]
			var b: Vector3 = xf * faces[i * 3 + 1]
			var c: Vector3 = xf * faces[i * 3 + 2]
			var cross_v := (b - a).cross(c - a)
			var area := cross_v.length() * 0.5
			if area < 0.00005:
				continue
			var nrm := cross_v.normalized()
			var centroid := (a + b + c) / 3.0
			# Skip hidden bottom floor-contact faces that player cannot sand/spray
			if nrm.y < -0.85 and centroid.y < 0.06:
				continue
			total_area += area
			tris.append({"c": centroid, "a": area})

	var out := PackedVector3Array()
	if tris.is_empty() or total_area <= 0.00001:
		return out

	var step := total_area / float(maxi(1, target_total))
	var acc := 0.0
	var next_t := step * 0.5
	for t in tris:
		acc += float(t["a"])
		while acc >= next_t and out.size() < target_total:
			out.append(t["c"])
			next_t += step
	return out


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
