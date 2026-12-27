extends SceneTree
const Draft=preload("res://atlas/draft_rig.gd")

func nearest(a:Vector3,b:Vector3,c:Vector3)->Vector3:
	var plane:=Plane(a,b,c)
	var projected:=plane.project(Vector3.ZERO)
	var closest:=Vector3.INF
	for edge in [[a,b],[b,c],[c,a]]:
		var point:=Geometry3D.get_closest_point_to_segment(Vector3.ZERO,edge[0],edge[1])
		if point.length_squared()<closest.length_squared():closest=point
	if plane.normal.is_zero_approx():return closest
	var bary:=Geometry3D.get_triangle_barycentric_coords(projected,a,b,c)
	return projected if minf(bary.x,minf(bary.y,bary.z))>=0. else closest

func check_surface(rig:Skeleton3D,tag:float,center:Vector3,radii:Vector3,slope:=0.):
	var data:Array=rig.animal.mesh.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var tags:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var bones:PackedInt32Array=data[Mesh.ARRAY_BONES]
	var seams:=0
	var clearance:=INF
	for i in tags.size():
		if tags[i].y!=tag or tags[i-1].y==tag:continue
		var side:=signf(points[i].z)
		var eye:=Vector3(center.x,center.y,center.z*side)
		for step in 9:
			var unit:=PackedVector3Array()
			for j in 250:
				var shift:=uv[i+j]*(step/8.)
				var pos:=points[i+j]+Vector3(0.,shift.x,shift.y)-eye
				pos.z+=side*slope*pos.x
				unit.append(pos/radii)
				if j%125<5 or j%5==0:continue
				var one:=nearest(unit[j-6],unit[j-1],unit[j])
				var two:=nearest(unit[j-6],unit[j],unit[j-5])
				clearance=minf(clearance,minf(one.length(),two.length()))
		for j in 19:
			var lash:=i+250+j*3
			var lid:=i+(j+3)*5
			assert((points[lash]+points[lash+1]).is_equal_approx(2.*points[lid]))
			assert(uv[lash]==uv[lid] and uv[lash+1]==uv[lid])
			assert(uv[lash+2].x<uv[lid].x)
		for j in 25:
			var top:=i+j*5
			var bottom:=top+125
			assert(bones[4*top]==rig.HEAD and bones[4*bottom]==rig.HEAD)
			assert(uv[top+4]==Vector2.ZERO and uv[bottom+4]==Vector2.ZERO)
			var gap:=points[top]-points[bottom]
			if j==12:assert(gap.y>1.24*radii.y and absf(uv[top].x)>2.*uv[bottom].x)
			var travel:=uv[top]-uv[bottom]
			assert((gap+Vector3(0.,travel.x,travel.y)).length()<.00002)
			seams+=1
	print("minimum normalized radius ",clearance)
	assert(clearance>1. and seams==50)

func _initialize():run.call_deferred()
func run():
	for ass in [false,true]:
		var rig:=Draft.new()
		root.add_child(rig)
		rig.fit(ass,.2)
		var closed:=0
		var opening:=0
		var closing:=0
		var prev:=0.
		for step in 600:
			rig.pull(1./60.,0.,false,"饮水" if step<300 else "嚼草歇脚")
			var axes:=rig.get_bone_global_pose(rig.HEAD).basis
			assert(axes.y.is_equal_approx(rig.coat.get_shader_parameter("head_up")))
			assert(axes.z.is_equal_approx(rig.coat.get_shader_parameter("head_side")))
			var blink:float=rig.coat.get_shader_parameter("blink")
			if blink>=.999:closed+=1
			elif blink>0.:
				if prev>blink:opening+=1
				else:closing+=1
			prev=blink
		assert(closed>=5 and opening>closing and closing>6)
		check_surface(rig,3.,rig.points[rig.HEAD]+Vector3(.167,.012,.15 if ass else .141),Vector3(.041,.024,.021))
		rig.pull(0.,0.,false,"宿歇")
		assert(rig.coat.get_shader_parameter("blink")>=.899)
		print("donkey ",ass," shut frames ",closed," opening ",opening," closing ",closing)
		rig.free()
	print("PASS bilateral lid contact, brow attachment, grazing axes, blink timing and rest")
	quit()
