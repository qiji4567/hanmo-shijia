extends SceneTree
const Head=preload("res://atlas/resident_head.gd")
const Neck=preload("res://atlas/continuous_nape.gd")
const Eyes=preload("res://atlas/resident_eyes.gd")
const Layers=preload("res://tests/resident_layers.gd")
const ANGLES=[Vector3.ZERO,Vector3(-.36,.54,-.09),Vector3(-.25,-1.08,.12),
	Vector3(-.71,.15,.07),Vector3(.63,.47,.06),Vector3(.25,-.92,-.07),
	Vector3(-1.03,.0,.0),Vector3(1.04,-.36,.05),Vector3(-1.18,.37,.067),
	Vector3(-.89,-1.,.152),Vector3(-1.03,1.09,-.14),Vector3(.79,-1.09,.14)]
func _initialize():run.call_deferred()

func run():
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	var inspector=preload("res://tests/hand_surface.gd").new()
	var crossings=0
	var probe=0
	var max_root=.0
	var max_face=.0
	var seam=.0
	var min_area=INF
	var samples=0
	for age in [3,8,14,19,32,51,72,85]:
		for variant in 2:
			var actor=Node3D.new()
			root.add_child(actor)
			var head=Node3D.new()
			actor.add_child(head)
			var growth=clampf((age-1)/17.,.0,1.)
			head.position=Vector3(.0,1.523+.025*(1.-growth),.0)
			head.scale=Vector3(.91 if variant==0 else 1.07,1.,1.)
			if age<18:
				var stature=lerpf(.445,.64,(age-1)/4.) if age<=5 else lerpf(.64,1.,(age-5)/13.)
				var width=lerpf(.52,1.,growth)
				head.scale*=Vector3(lerpf(.7,1.,growth)/width,lerpf(.66,1.,growth)/stature,lerpf(.775,1.,growth)/width)
			var record={"name":"张衡","age":age,"variant":variant,"tone":1,"voice":2,"hair":samples%4}
			Head.build(head,record,Color("#bf9169"),null)
			var face=head.get_node("Face")
			var base=face.mesh
			var original=base.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var n=head.get_meta("nape")
			view.position=head.position+Vector3.FORWARD*2.
			n.follow(head)
			var rig=n.bridge
			assert(rig and rig.enabled and n.layers==0)
			assert(face.get_node(face.skeleton)==rig and face.skin.get_bind_count()==Neck.SEGMENTS+2)
			var a=face.mesh.surface_get_arrays(0)
			var rest=a[Mesh.ARRAY_VERTEX]
			var neck_indices=a[Mesh.ARRAY_INDEX].slice(0,(Neck.RIM+7)*6*Neck.SIDES)
			assert(original.size()==rest.size() and a[Mesh.ARRAY_INDEX]==base.surface_get_arrays(0)[Mesh.ARRAY_INDEX])
			Eyes.present(face,.0)
			assert(face.get_meta("eyelids").visible)
			for angle in ANGLES:
				head.rotation=angle
				n.follow(head)
				var p=Layers.deform(face,Transform3D.IDENTITY)
				var space=n.transform.affine_inverse()*head.transform
				var at=n.socket(head)
				assert((space*Neck.PIVOT).distance_to(at)<.00001)
				for i in Neck.STRIDE*3:
					var ideal=rest[i]+Vector3.UP*Neck.HEIGHT
					max_root=maxf(max_root,(space*p[i]).distance_to(ideal))
				for i in range(39*Neck.STRIDE,original.size()):
					max_face=maxf(max_face,p[i].distance_to(original[i]))
				for j in 33:
					var l=j*Neck.STRIDE
					seam=maxf(seam,p[l].distance_to(p[l+Neck.SIDES]))
				for j in range(0,neck_indices.size(),3):
					var u=p[neck_indices[j]]
					var v=p[neck_indices[j+1]]
					var w=p[neck_indices[j+2]]
					min_area=minf(min_area,(v-u).cross(w-u).length())
				if age==32 or OS.get_environment("NECK_ALL")=="1":
					var cuts=inspector.check_folds(p,neck_indices)
					if cuts>0:print("Age ",age," variant ",variant," angle ",angle," collisions ",cuts)
					crossings+=cuts
				samples+=1
				probe+=p.size()
			head.rotation=Vector3.ZERO
			n.follow(head)
			view.position=head.position+Vector3.FORWARD*8.
			n.follow(head)
			assert(n.bridge.enabled)
			view.position=head.position+Vector3.FORWARD*9.
			n.follow(head)
			assert(not rig.enabled and n.layers!=0 and face.mesh==base)
			view.position=head.position+Vector3.FORWARD*4.
			n.follow(head)
			assert(n.bridge==rig and rig.enabled and n.layers==0 and face.skin)
			actor.free()
	print("Poses ",samples," deformed vertices ",probe," collar drift ",max_root," facial shift ",max_face," back seam ",seam)
	print("Double area mm² ",min_area*1e6," checked pairs ",inspector.inspected," crossings ",crossings)
	inspector.free()
	assert(seam<.00001 and max_root<.00005 and max_face<.00001 and min_area>1e-10)
	assert(crossings==0)
	print("PASS continuous head, jaw and neck, fixed collar and unchanged eyes and lips through distance changes")
	quit()
