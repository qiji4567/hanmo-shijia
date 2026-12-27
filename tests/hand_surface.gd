extends SceneTree
const Layers=preload("res://tests/resident_layers.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
const Hand=preload("res://atlas/hand_surface.gd")
func _initialize():run.call_deferred()

var inspected=0
# Sort triangle boxes along X, skip adjacent faces and test each remaining
# pair in both directions. Millimetres keep the fingertip edges well scaled.
func check_folds(points:PackedVector3Array,indices:PackedInt32Array):
	var triangles=PackedVector3Array()
	var boxes:Array[AABB]=[]
	var order=[]
	for k in range(0,indices.size(),3):
		var a=points[indices[k]]*1000.
		var b=points[indices[k+1]]*1000.
		var c=points[indices[k+2]]*1000.
		var box=AABB(a,Vector3.ZERO).expand(b).expand(c)
		order.append(Vector2(box.position.x,boxes.size()))
		boxes.append(box)
		triangles.append(a)
		triangles.append(b)
		triangles.append(c)
	order.sort()
	var n=0
	for pos in order.size():
		var ia=int(order[pos].y)
		var bounds=boxes[ia]
		var a=triangles[ia*3]
		var b=triangles[ia*3+1]
		var c=triangles[ia*3+2]
		var last=bounds.end.x
		for k in range(pos+1,order.size()):
			if order[k].x>last:break
			var ib=int(order[k].y)
			if not bounds.intersects(boxes[ib]):continue
			var d=triangles[ib*3]
			var e=triangles[ib*3+1]
			var f=triangles[ib*3+2]
			if a==d or a==e or a==f or b==d or b==e or b==f or c==d or c==e or c==f:continue
			inspected+=1
			if cuts(a,b,c,d,e,f) or cuts(d,e,f,a,b,c):n+=1
	return n

static func cuts(a:Vector3,b:Vector3,c:Vector3,d:Vector3,e:Vector3,f:Vector3):
	var normal=(e-d).cross(f-d)
	var s=(a-d).dot(normal)
	var t=(b-d).dot(normal)
	var u=(c-d).dot(normal)
	if s*t<.0 and Geometry3D.segment_intersects_triangle(a,b,d,e,f)!=null:return true
	if t*u<.0 and Geometry3D.segment_intersects_triangle(b,c,d,e,f)!=null:return true
	return u*s<.0 and Geometry3D.segment_intersects_triangle(c,a,d,e,f)!=null

func run():
	var maximum=.0
	var thin=INF
	var samples=0
	for side in [-1,1]:
		var wrist=Node3D.new()
		wrist.add_child(MeshInstance3D.new())
		root.add_child(wrist)
		var rig=Fingers.fit(wrist,side)
		var a=rig.hand.mesh.surface_get_arrays(0)
		var base=a[Mesh.ARRAY_VERTEX]
		var indices=a[Mesh.ARRAY_INDEX]
		var vertices={}
		var remap=PackedInt32Array()
		var shared=0
		for i in base.size():
			if not vertices.has(base[i]):vertices[base[i]]=i
			remap.append(vertices[base[i]])
			var sum=0.
			var active=0
			for k in 4:
				var w=a[Mesh.ARRAY_WEIGHTS][4*i+k]
				assert(w>=.0 and w<=1.)
				sum+=w
				if w>.02:active+=1
			assert(absf(sum-1.)<.0001)
			if active==3:shared+=1
		var directed={}
		for i in range(0,indices.size(),3):
			for j in 3:
				var ia=remap[indices[i+j]]
				var ib=remap[indices[i+(j+1)%3]]
				assert(ia!=ib and not directed.has(Vector2i(ia,ib)))
				directed[Vector2i(ia,ib)]=true
		var boundary=0
		for edge in directed:
			if directed.has(Vector2i(edge.y,edge.x)):continue
			assert(base[edge.x].y>.0 and base[edge.y].y>.0)
			boundary+=1
		var count=(directed.size()+boundary)/2
		print("Hand ",side," geometry ",vertices.size()," edges ",count," faces ",indices.size()/3," wrist boundary ",boundary," three bone ",shared)
		assert(vertices.size()-count+indices.size()/3==1 and boundary==Hand.PALM and shared>=9)
		for pose in 27:
			if pose<=10:rig.close(pose*.1)
			elif pose==11:rig.hold_spoon()
			elif pose<16:rig.press_flat(.2*(pose-11),cos(pose))
			else:rig.pinch_linen((pose-16)*.1)
			var p=Layers.deform(rig.hand,Transform3D.IDENTITY)
			var intersections=check_folds(p,indices)
			if intersections:print("Unexpected crossing ",side," pose ",pose," pairs ",intersections)
			assert(intersections==0)
			for j in p.size():
				maximum=maxf(maximum,p[j].distance_to(p[remap[j]]))
				samples+=1
			for i in range(0,indices.size(),3):
				var o=p[indices[i]]
				var d=p[indices[i+1]]-o
				var e=p[indices[i+2]]-o
				thin=minf(thin,d.cross(e).length())
		wrist.free()
	print("Seam tests ",samples," peak ",maximum," minimum double area mm² ",thin*1e6)
	print("Non-adjacent triangle pairs examined ",inspected," across 27 poses on both sides")
	assert(maximum<.00001 and thin>1.e-10)
	print("PASS continuous hand from wrist to five fingertips, oriented edges and all grips")
	quit()
