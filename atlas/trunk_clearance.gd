extends RefCounted
## Horizontal trunk sections in district space. Only nearby buckets are read.
const CELL:=8.
var grid:={}
func add(point:Vector3,radius:float):
	var pad:=Vector2.ONE*(radius+6.)
	var p:=Vector2(point.x,point.z)
	var lo:=Vector2i(((p-pad)/CELL).floor())
	var hi:=Vector2i(((p+pad)/CELL).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var key:=Vector2i(x,z)
			if not grid.has(key):grid[key]=[]
			grid[key].append(Vector3(p.x,radius,p.y))

func around(p:Vector3) -> Array:
	return grid.get(Vector2i(floori(p.x/CELL),floori(p.z/CELL)),[])

func detour(p:Vector3,goal:Vector3,space:float) -> Vector3:
	var ray:=goal-p
	ray.y=0.
	var span:=minf(5.,ray.length())
	if span<.05:return goal
	ray=ray.normalized()
	var side:=ray.cross(Vector3.UP)
	var closest:=INF
	var target:=goal
	for trunk:Vector3 in around(p):
		var to:=Vector3(trunk.x-p.x,0.,trunk.z-p.z)
		var depth:=to.dot(ray)
		var offset:=to.dot(side)
		var width:=trunk.y+space
		if depth<=0. or depth>=closest or depth>span+width or absf(offset)>=width:continue
		if depth>span and goal.distance_to(p+to)>=width:continue
		closest=depth
		var s:float=-1. if offset>0. else 1.
		# Aim just beyond the tangent. Close to the bark slide sideways
		# instead of stepping backwards or stopping at the trunk centre.
		target=p+ray*maxf(.12,depth-width*.42)+side*(offset+s*(width+.12))
	return target

func slide(p:Vector3,step:Vector3,space:float) -> Vector3:
	var v:=step-p
	for trunk:Vector3 in around(p):
		var normal:=Vector3(p.x-trunk.x,0.,p.z-trunk.z)
		var distance:=normal.length()
		if distance>trunk.y+space+v.length():continue
		normal=normal.normalized()
		var allowed:=maxf(0.,distance-trunk.y-space)
		if v.dot(normal)<-allowed:v+=normal*(-allowed-v.dot(normal))
	return p+v
