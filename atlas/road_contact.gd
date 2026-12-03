extends RefCounted

const BUCKET := 16.
var cells := {}

func add_quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> void:
	var patch := PackedVector3Array([a,b,c,d])
	var lo := a.min(b).min(c).min(d)
	var hi := a.max(b).max(c).max(d)
	var lo_key := _key(Vector2(lo.x,lo.z))
	var hi_key := _key(Vector2(hi.x,hi.z))
	for z in range(lo_key.y,hi_key.y+1):
		for x in range(lo_key.x,hi_key.x+1):
			var key := Vector2i(x,z)
			if not cells.has(key): cells[key] = []
			cells[key].append(patch)

func height_at(p:Vector2) -> float:
	var height := -INF
	for patch:PackedVector3Array in cells.get(_key(p),[]):
		height = maxf(height,_triangle_height(p,patch[0],patch[1],patch[2]))
		height = maxf(height,_triangle_height(p,patch[0],patch[2],patch[3]))
	return height

static func _key(p:Vector2) -> Vector2i:
	return Vector2i((p/BUCKET).floor())

static func _triangle_height(p:Vector2,a:Vector3,b:Vector3,c:Vector3) -> float:
	var offset := p-Vector2(a.x,a.z)
	var u := Vector2(b.x-a.x,b.z-a.z)
	var v := Vector2(c.x-a.x,c.z-a.z)
	var area := u.cross(v)
	if absf(area)<.000001: return -INF
	var s := offset.cross(v)/area
	var t := u.cross(offset)/area
	if s<-.00001 or t<-.00001 or s+t>1.00001: return -INF
	return a.y+(b.y-a.y)*s+(c.y-a.y)*t
