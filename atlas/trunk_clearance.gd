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

# A wolf must fit at the end of its approach, with the chest and muzzle
# clear along the line to the chosen bite. All points are on the hoof plane.
func table_clear(point:Vector3,stance:Vector3) -> bool:
	var ray:=stance-point
	for tree:Vector3 in around(point):
		var trunk:=Vector3(tree.x,0.,tree.z)
		if stance.distance_to(trunk)<tree.y+.62:return false
		var along:=clampf((trunk-point).dot(ray)/ray.length_squared(),0.,1.54)
		if trunk.distance_to(point+ray*along)<tree.y+lerpf(.135,.31,minf(1.,along)):return false
	return true

# Sample each 10 m section at its midpoint. The grid includes six
# extra metres around each trunk, so even grazing rays at cell edges
# see the same cylinder. A narrow trunk must obscure the whole target.
func screened(eye:Vector3,target:Vector3,half_width:float)->bool:
	if grid.is_empty():return false
	var ray:=target-eye
	ray.y=0.
	var distance:=ray.length()
	if distance<.01:return false
	ray/=distance
	var sections:=ceili(distance/10.)
	for section in sections:
		var probe:=eye+ray*(distance*(section+.5)/sections)
		for tree:Vector3 in around(probe):
			var dx:=tree.x-eye.x
			var dz:=tree.z-eye.z
			var along:=dx*ray.x+dz*ray.z
			if along<=0. or along>=distance:continue
			var extent:=half_width*along/distance
			if absf(dx*ray.z-dz*ray.x)+extent<tree.y:return true
	return false
