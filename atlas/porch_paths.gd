extends RefCounted
## Local street routes use the same solid footprints as the walking camera.
## Nearby outlying farms get their own grid so empty countryside costs no cells.
const METRES := .8
var _buildings: Array = []
var _grids := {}

func setup(solid: Node, ground) -> void:
	_buildings.clear()
	_grids.clear()
	if solid == null: return
	for node in solid.get_children():
		if not node is CollisionShape3D or not node.shape is BoxShape3D: continue
		var at: Vector3 = node.position
		var half: Vector3 = node.shape.size * .5
		var floor_y: float = ground.height_at(at.x, at.z)
		if at.y-half.y > floor_y+1.8 or at.y+half.y < floor_y+.18: continue
		# Include the actor's shoulder clearance. Each cell touched by the box
		# is marked using the box's own orientation, including rotated houses.
		var frame: Transform3D = node.transform
		var extent: Vector3 = frame.basis.x.abs() * half.x + frame.basis.z.abs() * half.z
		var reach := Vector2(extent.x,extent.z)+Vector2.ONE
		var bounds := Rect2(Vector2(at.x,at.z)-reach,reach*2.)
		_buildings.append([bounds,frame.affine_inverse(),Vector2(half.x,half.z)+Vector2(.42,.42)])

func _area(start: Vector2i, end: Vector2i) -> Rect2i:
	var center := Rect2i(-92,-76,185,157)
	if center.has_point(start) and center.has_point(end): return center
	var low := start.min(end) - Vector2i(16,16)
	var high := start.max(end) + Vector2i(16,16)
	# Align outlying areas so neighbouring homes normally share the same graph.
	low = Vector2i(Vector2(low).snappedf(32.)) - Vector2i(16,16)
	high = Vector2i(Vector2(high).snappedf(32.)) + Vector2i(16,16)
	return Rect2i(low,high-low+Vector2i.ONE)

func _grid(area: Rect2i) -> AStarGrid2D:
	if _grids.has(area): return _grids[area]
	var grid := AStarGrid2D.new()
	grid.region = area
	grid.cell_size = Vector2.ONE * METRES
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for b: Array in _buildings:
		var box: Rect2 = b[0]
		var corner := Vector2i((box.position/METRES).floor())
		var end := Vector2i((box.end/METRES).ceil()) + Vector2i.ONE
		var rect := Rect2i(corner,end-corner).intersection(area)
		var inverse: Transform3D = b[1]
		var half: Vector2 = b[2]
		for z in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				var p: Vector3 = inverse * Vector3(x*METRES,0,z*METRES)
				if absf(p.x) <= half.x and absf(p.z) <= half.y:
					grid.set_point_solid(Vector2i(x,z))
	_grids[area] = grid
	return grid

func _walkable(grid: AStarGrid2D, cell: Vector2i) -> Vector2i:
	if not grid.is_point_solid(cell): return cell
	for r in range(1,6):
		var closest := cell
		var distance := INF
		for y in range(-r,r+1):
			for x in range(-r,r+1):
				if maxi(absi(x),absi(y)) != r: continue
				var p := cell+Vector2i(x,y)
				if grid.region.has_point(p) and not grid.is_point_solid(p) and x*x+y*y < distance:
					distance = x*x+y*y
					closest = p
		if closest != cell: return closest
	return cell

func path(start: Vector3, end: Vector3) -> PackedVector3Array:
	var a := Vector2i((Vector2(start.x,start.z)/METRES).round())
	var b := Vector2i((Vector2(end.x,end.z)/METRES).round())
	var grid := _grid(_area(a,b))
	var cells := grid.get_id_path(_walkable(grid,a),_walkable(grid,b))
	var points := PackedVector3Array()
	for i in cells.size():
		if i > 0 and i < cells.size()-1 and cells[i]-cells[i-1] == cells[i+1]-cells[i]: continue
		points.append(Vector3(cells[i].x*METRES,0,cells[i].y*METRES))
	if not cells.is_empty() and cells.back() == b:
		points.append(Vector3(end.x,0,end.z))
	return points

# A short link from the exact stopping point to the grid can make the
# first stride point backwards. Only bypass it if the direct line clears
# the same expanded building footprints used for the grid.
func clear_walk(a:Vector3,b:Vector3)->bool:
	for entry in _buildings:
		var local:Transform3D=entry[1]
		var half:Vector2=entry[2]
		var p=local*a
		var q=local*b
		p.y=0.
		q.y=0.
		var box=AABB(Vector3(-half.x,-1.,-half.y),Vector3(2.*half.x,2.,2.*half.y))
		if box.intersects_segment(p,q)!=null:return false
	return true

# Short approaches to occupied dining stands. Rebuild only the final
# few metres, at walking speed, and keep the original doorstep.
func around_stand(start:Vector3,seat:Vector3,at:Vector3)->PackedVector3Array:
	start.y=0.
	seat.y=0.
	at.y=0.
	var empty=PackedVector3Array()
	if minf(start.distance_to(at),seat.distance_to(at))<.79:return empty
	var direction=start.direction_to(seat)
	var cross=direction.cross(Vector3.UP)
	var side=-1. if (at-start).dot(cross)>0. else 1.
	var n=maxi(9,ceili(start.distance_to(seat)*6.))
	for scale in [0.,.18,.34,.53,.76,1.04]:
		for sign_x in [side,-side]:
			var points=PackedVector3Array()
			var prev=start
			for k in range(1,n+1):
				var q=float(k)/n
				var p=start.lerp(seat,q)+cross*sign_x*scale*sin(q*PI)
				if Geometry3D.get_closest_point_to_segment(at,prev,p).distance_to(at)<.785 or not clear_walk(prev,p):break
				points.append(p)
				prev=p
			if points.size()==n:return points
			if scale==0.:break
	return empty
