class_name RestorationSurface
extends RefCounted

const SNAP_THRESHOLD := 0.88

var _aabb: AABB = AABB(Vector3(-0.5, 0.0, -0.5), Vector3.ONE)
var _res: int = 32
var _slices: Array[Image] = []
var _tex3d: ImageTexture3D = null
var _gpu_dirty := false

var _sample_points: PackedVector3Array = PackedVector3Array()
var _sample_sand: PackedFloat32Array = PackedFloat32Array()
var _sample_paint: PackedFloat32Array = PackedFloat32Array()
var _sand_snapped := false
var _paint_snapped := false


func setup(aabb: AABB, sample_points: PackedVector3Array, resolution: int = 32) -> void:
	_aabb = aabb.grow(0.02)
	if _aabb.size.x < 0.01:
		_aabb.size.x = 0.1
	if _aabb.size.y < 0.01:
		_aabb.size.y = 0.1
	if _aabb.size.z < 0.01:
		_aabb.size.z = 0.1

	_res = clampi(resolution, 8, 48)
	_slices.clear()
	for _z in range(_res):
		var img := Image.create(_res, _res, false, Image.FORMAT_RG8)
		img.fill(Color(0.0, 0.0, 0.0, 1.0))
		_slices.append(img)

	_tex3d = null
	_gpu_dirty = true
	_sample_points = sample_points
	_sample_sand = PackedFloat32Array()
	_sample_sand.resize(sample_points.size())
	_sample_sand.fill(0.0)
	_sample_paint = PackedFloat32Array()
	_sample_paint.resize(sample_points.size())
	_sample_paint.fill(0.0)
	_sand_snapped = false
	_paint_snapped = false


func get_aabb() -> AABB:
	return _aabb


func get_mask_texture() -> ImageTexture3D:
	if _tex3d == null and not _slices.is_empty():
		_tex3d = ImageTexture3D.new()
		_tex3d.create(Image.FORMAT_RG8, _res, _res, _res, false, _slices)
		_gpu_dirty = false
	elif _gpu_dirty and _tex3d != null:
		_tex3d.update(_slices)
		_gpu_dirty = false
	return _tex3d


func get_sanded_ratio() -> float:
	if _sand_snapped:
		return 1.0
	if _sample_sand.is_empty():
		return 0.0
	var sum := 0.0
	for v in _sample_sand:
		sum += v
	return clampf(sum / float(_sample_sand.size()), 0.0, 1.0)


func get_painted_ratio() -> float:
	if _paint_snapped:
		return 1.0
	if _sample_paint.is_empty():
		return 0.0
	var sum := 0.0
	for v in _sample_paint:
		sum += v
	return clampf(sum / float(_sample_paint.size()), 0.0, 1.0)


func apply_brush(local_pos: Vector3, radius: float, channel: int, strength: float = 0.65) -> Dictionary:
	var changed := false
	var just_snapped_sand := false
	var just_snapped_paint := false
	if _slices.is_empty() or radius <= 0.001:
		return {
			"changed": false,
			"sanded_ratio": get_sanded_ratio(),
			"painted_ratio": get_painted_ratio(),
			"just_snapped_sand": false,
			"just_snapped_paint": false,
		}

	var size := _aabb.size
	var origin := _aabb.position
	var uvw_center := Vector3(
		(local_pos.x - origin.x) / size.x,
		(local_pos.y - origin.y) / size.y,
		(local_pos.z - origin.z) / size.z
	)
	var rx := int(ceil((radius / size.x) * float(_res))) + 1
	var ry := int(ceil((radius / size.y) * float(_res))) + 1
	var rz := int(ceil((radius / size.z) * float(_res))) + 1
	var cx := int(round(uvw_center.x * float(_res - 1)))
	var cy := int(round(uvw_center.y * float(_res - 1)))
	var cz := int(round(uvw_center.z * float(_res - 1)))

	var x0 := maxi(0, cx - rx)
	var x1 := mini(_res - 1, cx + rx)
	var y0 := maxi(0, cy - ry)
	var y1 := mini(_res - 1, cy + ry)
	var z0 := maxi(0, cz - rz)
	var z1 := mini(_res - 1, cz + rz)

	var inv_res := 1.0 / float(maxi(1, _res - 1))
	for z in range(z0, z1 + 1):
		var wz := origin.z + float(z) * inv_res * size.z
		var dz := wz - local_pos.z
		var img := _slices[z]
		for y in range(y0, y1 + 1):
			var wy := origin.y + float(y) * inv_res * size.y
			var dy := wy - local_pos.y
			for x in range(x0, x1 + 1):
				var wx := origin.x + float(x) * inv_res * size.x
				var dx := wx - local_pos.x
				var dist := sqrt(dx * dx + dy * dy + dz * dz)
				if dist > radius:
					continue
				var falloff := 1.0 - (dist / radius)
				var delta_v := clampf(falloff * strength * 1.35, 0.0, 1.0)
				var c := img.get_pixel(x, y)
				if channel == 0:
					var next_r := clampf(c.r + delta_v, 0.0, 1.0)
					if next_r > c.r + 0.004:
						c.r = next_r
						img.set_pixel(x, y, c)
						changed = true
				else:
					# Paint only adheres once the surface voxel has been sanded
					if c.r >= 0.45:
						var next_g := clampf(c.g + delta_v, 0.0, 1.0)
						if next_g > c.g + 0.004:
							c.g = next_g
							img.set_pixel(x, y, c)
							changed = true

	# Update exact surface coverage samples
	var r_sq := radius * radius
	for i in range(_sample_points.size()):
		var d_sq := _sample_points[i].distance_squared_to(local_pos)
		if d_sq > r_sq:
			continue
		var falloff := 1.0 - sqrt(d_sq) / radius
		var delta_s := clampf(falloff * strength * 1.6, 0.0, 1.0)
		if channel == 0:
			var ns := clampf(_sample_sand[i] + delta_s, 0.0, 1.0)
			if ns > _sample_sand[i]:
				_sample_sand[i] = ns
				changed = true
		else:
			if _sample_sand[i] >= 0.45 or _sand_snapped:
				var np := clampf(_sample_paint[i] + delta_s, 0.0, 1.0)
				if np > _sample_paint[i]:
					_sample_paint[i] = np
					changed = true

	# Auto-snap channel to 100% once >= 88% (idempotent)
	if channel == 0 and not _sand_snapped and get_sanded_ratio() >= SNAP_THRESHOLD:
		_sand_snapped = true
		just_snapped_sand = true
		_sample_sand.fill(1.0)
		_fill_channel(0, 1.0)
		changed = true

	if channel == 1 and not _paint_snapped and get_painted_ratio() >= SNAP_THRESHOLD:
		_paint_snapped = true
		just_snapped_paint = true
		_sample_paint.fill(1.0)
		_fill_channel(1, 1.0)
		changed = true

	if changed:
		_gpu_dirty = true
		if _tex3d != null:
			_tex3d.update(_slices)
			_gpu_dirty = false

	return {
		"changed": changed,
		"sanded_ratio": get_sanded_ratio(),
		"painted_ratio": get_painted_ratio(),
		"just_snapped_sand": just_snapped_sand,
		"just_snapped_paint": just_snapped_paint,
	}


func clear_paint_channel() -> void:
	_paint_snapped = false
	_sample_paint.fill(0.0)
	_fill_channel(1, 0.0)
	_gpu_dirty = true
	if _tex3d != null:
		_tex3d.update(_slices)
		_gpu_dirty = false


func _fill_channel(channel: int, value: float) -> void:
	for img in _slices:
		for y in range(_res):
			for x in range(_res):
				var c := img.get_pixel(x, y)
				if channel == 0:
					c.r = value
				else:
					c.g = value
				img.set_pixel(x, y, c)
