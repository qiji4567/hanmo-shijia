extends RefCounted
## Cache the existing road and paving box transforms, including overlaps
## at junctions. Sizing a route must not depend on how many soles use it.
const CELL=24.
var bins:Dictionary={}
var count:=-1
var inverse:Array[Transform3D]=[]

func build(slabs:Array[Transform3D]):
	count=slabs.size()
	inverse.clear()
	bins.clear()
	for i in count:
		var f=slabs[i]
		inverse.append(f.affine_inverse())
		var extent=(f.basis.x.abs()+f.basis.z.abs()+f.basis.y.abs())*.5+Vector3.ONE*.001
		var a=f.origin-extent
		var b=f.origin+extent
		for z in range(floori(a.z/CELL),floori(b.z/CELL)+1):
			for x in range(floori(a.x/CELL),floori(b.x/CELL)+1):
				var key=Vector2i(x,z)
				if not bins.has(key):bins[key]=[]
				bins[key].append(i)

func height(slabs:Array[Transform3D],x:float,z:float,bed:float)->float:
	if count!=slabs.size():build(slabs)
	var key=Vector2i(floori(x/CELL),floori(z/CELL))
	if not bins.has(key):return bed
	var p=Vector3(x,.0,z)
	for i in bins[key]:
		var local=inverse[i]*p
		if absf(local.x)<=.5 and absf(local.z)<=.5:
			bed=maxf(bed,(slabs[i]*Vector3(local.x,.5,local.z)).y)
	return bed
