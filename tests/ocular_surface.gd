extends SceneTree
const Eyes=preload("res://atlas/resident_eyes.gd")
const Pair=preload("res://atlas/ocular_surface.gd")
const Head=preload("res://atlas/resident_head.gd")
const Wardrobe=preload("res://atlas/wardrobe.gd")
func _initialize():run.call_deferred()
func run():
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	var profiles=0
	var tracked=0
	var layers=0
	var blink=0
	var tol=.0
	var near=0.
	var far=0.
	var opening=0.
	var facing=0
	for age in [3,8,14,19,32,51,72,85]:
		for variant in 2:
			var head=Node3D.new()
			var actor=Node3D.new()
			root.add_child(actor)
			actor.add_child(head)
			var person={"name":"李安","age":age,"variant":variant,"tone":2,"hair":profiles%4,"voice":profiles%8}
			Head.build(head,person,Color("#bc8665"),null)
			var face=head.get_node("Face")
			view.position=face.global_position+Vector3.FORWARD*8.
			Eyes.present(face,.0)
			assert(not face.has_meta("eyelids"))
			view.position=face.global_position+Vector3.FORWARD*2.
			Eyes.present(face,.5)
			var pair=face.get_meta("eyelids")
			assert(pair.visible and Wardrobe.motion_value(face,&"inset_eyes")==1.)
			var a=pair.mesh.surface_get_arrays(0)
			var custom=a[Mesh.ARRAY_CUSTOM0]
			var count=a[Mesh.ARRAY_VERTEX].size()
			assert(count==(Pair.COLUMNS+1)*58 and custom.size()==4*count)
			for j in count:
				var v=a[Mesh.ARRAY_VERTEX][j]
				var u=a[Mesh.ARRAY_TEX_UV][j]
				var fit=Vector4(custom[4*j],custom[4*j+1],custom[4*j+2],custom[4*j+3])
				assert(absf(fit.x-pair.level)<.002 and v.is_finite())
				assert(fit.y<-.036 and fit.y>-.125 and fit.z<-.036 and fit.w<-.036)
				assert(absf(absf(v.x)-Pair.CENTER-u.x*Pair.HALF)<.00001)
				assert(a[Mesh.ARRAY_NORMAL][j].z<.0)
				layers+=1
			var indices=a[Mesh.ARRAY_INDEX]
			var points=a[Mesh.ARRAY_VERTEX]
			for j in range(0,indices.size(),3):
				var p=points[indices[j]]
				var normal=(points[indices[j+2]]-p).cross(points[indices[j+1]]-p)
				assert(normal.z<0.)
				facing+=1
			head.rotation=Vector3(-.36,.34,.07)
			head.scale=Vector3(.93,1.07,.98)
			for k in 3:
				var offset=[Vector3(.0,pair.level,-.484),Vector3(.0,pair.level,-2.21),Vector3(.12,-.12,-.6)][k]
				var q=face.to_global(offset)
				Eyes.present(face,1.+k,.0,.0,q)
				if k<2:
					assert(pair.iris.x>.0 and pair.iris.z<.0 and absf(pair.iris.y)<.00001)
					if k==0:near=pair.iris.x-pair.iris.z
					if k==1:far=pair.iris.x-pair.iris.z
				else:
					assert(pair.iris.y<.0 and pair.iris.x>.0)
				for i in 2:
					var ray=(offset-Vector3((i*2.-1.)*Pair.CENTER,pair.level,-.069)).normalized()
					var expected=Vector2(ray.x,ray.y)*Pair.CORNEA
					tol=maxf(tol,expected.distance_to(Vector2(pair.iris[i*2],pair.iris[i*2+1])))
				tracked+=1
			for k in 240:
				var time=4.+k/24.
				Eyes.present(face,time,.14,.2)
				var closed=Eyes.closure(time,pair.seed)
				assert(is_equal_approx(pair.eyelid,closed))
				assert(absf(pair.eyelid-Wardrobe.motion_value(face,&"lid_drop"))<.0001)
				if closed>.96:blink+=1
				opening=maxf(opening,absf(pair.iris.x))
			view.position=face.global_position+Vector3.FORWARD*5.2
			Eyes.present(face,15.)
			assert(pair.visible)
			view.position=face.global_position+Vector3.FORWARD*6.
			Eyes.present(face,16.)
			assert(not pair.visible and Wardrobe.motion_value(face,&"inset_eyes")==.0)
			view.position=face.global_position+Vector3.FORWARD*3.4
			Eyes.present(face,17.)
			assert(pair.visible and face.get_meta("eyelids")==pair)
			Eyes.release(face)
			assert(not pair.visible)
			actor.free()
			profiles+=1
	print("Portraits ",profiles," fitted vertices ",layers," targets ",tracked," near convergence ",near," far ",far," travel ",opening," error ",tol," closed samples ",blink)
	print("Outside-facing cornea and lid triangles ",facing)
	assert(near>4.*far and tol<.0002 and blink>=16)
	print("PASS age-specific eyelids, independent fixation, near convergence, synchronized closure and distance re-entry")
	quit()
