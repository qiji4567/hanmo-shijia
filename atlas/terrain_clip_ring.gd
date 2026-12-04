extends MeshInstance3D

const RECENTER_STEPS := 8
const HALF := 12
const SIDE := HALF * 2 + 1
static var topologies := {}

var spacing := 0.
var focus := Vector2.ZERO
var corner := Vector2.ZERO
var hole := Rect2i()
var normals := PackedVector3Array()
var points := PackedVector3Array()
var levels := PackedVector2Array()
var sampled_heights := PackedFloat32Array()
var sampled_uv := PackedVector2Array()
var sampled_cover := PackedColorArray()

func rebuild(land, step:float, center:Vector2, inner:Rect2i) -> void:
	if step == spacing and center == focus and inner == hole:
		return
	# A finer ring can recenter inside this ring while our world-space grid
	# stays still. In that case only the hole's triangle indices change.
	if step != spacing or center != focus:
		sample_grid(land, step, center)
	hole = inner
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = sampled_uv
	arrays[Mesh.ARRAY_TEX_UV2] = levels
	arrays[Mesh.ARRAY_COLOR] = sampled_cover
	arrays[Mesh.ARRAY_INDEX] = indices(inner)
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = surface
	var bounds := surface.get_aabb()
	# The shader bends these vertices below their CPU-side bounding box.
	var extent := (HALF + RECENTER_STEPS * .5) * spacing
	var drop := 2. * extent * extent / 12742017.6
	bounds.position.y -= drop + 1.
	bounds.size.y += drop + 2.
	custom_aabb = bounds

func sample_grid(land, step:float, center:Vector2) -> void:
	var new_corner := center - Vector2.ONE * (HALF * step)
	var shift := Vector2i(((new_corner - corner) / step).round())
	var overlaps := step == spacing and absi(shift.x) < SIDE and absi(shift.y) < SIDE
	var old_heights := sampled_heights
	var old_uv := sampled_uv
	var old_cover := sampled_cover
	sampled_heights = PackedFloat32Array()
	sampled_uv = PackedVector2Array()
	sampled_cover = PackedColorArray()
	sampled_heights.resize(SIDE * SIDE)
	sampled_uv.resize(SIDE * SIDE)
	sampled_cover.resize(SIDE * SIDE)
	spacing = step
	focus = center
	corner = new_corner
	points.resize(SIDE * SIDE)
	normals.resize(points.size())
	levels.resize(points.size())
	for z in SIDE:
		var old_z := z + shift.y
		var reuse_row := overlaps and old_z >= 0 and old_z < SIDE
		for x in SIDE:
			var index := z * SIDE + x
			var p := corner + Vector2(x, z) * spacing
			var old_x := x + shift.x
			if reuse_row and old_x >= 0 and old_x < SIDE:
				var previous := old_z * SIDE + old_x
				sampled_heights[index] = old_heights[previous]
				sampled_uv[index] = old_uv[previous]
				sampled_cover[index] = old_cover[previous]
			else:
				var sample:Vector2 = land.to_map(p)
				var world:Vector2 = land.terrain_coordinates(p,sample)
				var base:float = land.base_height(sample)
				var noise_value:float = land.noise.get_noise_2d(world.x, world.y)
				var waters:Color = land.hydro_at(sample, base)
				var cover:Color = land.cover_at(sample, base, noise_value, waters)
				sampled_heights[index] = land.surface_height(p, sample, base, waters, noise_value, cover.g, world)
				sampled_uv[index] = (sample + Vector2(84., 48.)) / Vector2(168., 96.)
				sampled_cover[index] = cover
			points[index] = Vector3(p.x,sampled_heights[index],p.y)
	for z in SIDE:
		for x in SIDE:
			var index := z * SIDE + x
			var stride := 0
			if x % 2 == 1:
				stride = 1 - SIDE if z % 2 == 1 else 1
			elif z % 2 == 1:
				stride = SIDE
			var delta := 0.
			if stride != 0:
				var parent_height := (sampled_heights[index + stride] + sampled_heights[index - stride]) * .5
				delta = sampled_heights[index] - parent_height
				if x == 0 or x == SIDE - 1 or z == 0 or z == SIDE - 1:
					points[index].y = parent_height
					delta = 0.
			levels[index] = Vector2(delta, spacing)
	for z in SIDE:
		for x in SIDE:
			var index := z * SIDE + x
			var left := points[z * SIDE + maxi(0,x-1)]
			var right := points[z * SIDE + mini(SIDE-1,x+1)]
			var top := points[maxi(0,z-1) * SIDE + x]
			var bottom := points[mini(SIDE-1,z+1) * SIDE + x]
			normals[index] = (bottom-top).cross(right-left).normalized()

func contains(point:Vector2) -> bool:
	var cell := (point - corner) / spacing
	return cell.x >= 0. and cell.y >= 0. and cell.x <= SIDE - 1 and cell.y <= SIDE - 1 and not hole.has_point(Vector2i(cell.floor()))

func height_at(point:Vector2, morph:float) -> float:
	var cell := (point - corner) / spacing
	var x := mini(floori(cell.x), SIDE - 2)
	var z := mini(floori(cell.y), SIDE - 2)
	var uv := cell - Vector2(x, z)
	var index := z * SIDE + x
	var right := points[index + 1].y - morph * levels[index + 1].x
	var bottom := points[index + SIDE].y - morph * levels[index + SIDE].x
	if uv.x + uv.y <= 1.:
		var top := points[index].y - morph * levels[index].x
		return top + uv.x * (right - top) + uv.y * (bottom - top)
	var diagonal := points[index + SIDE + 1].y - morph * levels[index + SIDE + 1].x
	return diagonal + (1. - uv.x) * (bottom - diagonal) + (1. - uv.y) * (right - diagonal)

static func indices(inner:Rect2i) -> PackedInt32Array:
	if not topologies.has(inner):
		var triangles := PackedInt32Array()
		for z in SIDE - 1:
			for x in SIDE - 1:
				if inner.has_point(Vector2i(x, z)):
					continue
				var index := z * SIDE + x
				triangles.append_array(PackedInt32Array([index, index + 1, index + SIDE, index + 1, index + SIDE + 1, index + SIDE]))
		topologies[inner] = triangles
	return topologies[inner]
