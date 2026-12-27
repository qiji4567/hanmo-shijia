extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for species in 4:
		var actor:=Node3D.new()
		root.add_child(actor)
		var rig:=Rig.new()
		actor.add_child(rig)
		rig.build(species==3,false,.34,false,species%3)
		for young in [false,true]:
			rig.set_appearance(false,young)
			var data:=rig.animal.mesh.surface_get_arrays(0)
			var zones:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
			var colors:PackedColorArray=data[Mesh.ARRAY_COLOR]
			var bones:PackedInt32Array=data[Mesh.ARRAY_BONES]
			var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
			var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var triangles:PackedInt32Array=data[Mesh.ARRAY_INDEX]
			var wings:=Vector2i.ZERO
			var pits:=Vector2i.ZERO
			for j in zones.size():
				if zones[j].y!=3.:continue
				assert(bones[j*4]==Rig.HEAD and normals[j].is_normalized())
				var side:=int(zones[j].x>0.)
				if colors[j].a>.5:wings[side]+=1
				if colors[j].r<.05 and absf(zones[j].x)>.02:
					pits[side]+=1
					# The furred end of the muzzle must not emerge through
					# either recess, including on a shortened juvenile head.
					var ray:=Vector3(1.,0.,signf(zones[j].x)).normalized()
					for k in range(0,triangles.size(),3):
						var a:=triangles[k]
						if zones[a].y!=2. or vertices[a].x<vertices[j].x-.09:continue
						var hit=Geometry3D.ray_intersects_triangle(vertices[j],ray,
							vertices[a],vertices[triangles[k+1]],vertices[triangles[k+2]])
						assert(hit==null)
			assert(wings.x==wings.y and wings.x>8 and pits.x==pits.y and pits.x>2)
			var maximum:=0.
			for i in 80:
				rig.pose(i/24.,1./24.,0.,0.,0.,0.,false,Callable(),1.)
				var ribs:float=(rig.get_bone_pose_scale(Rig.RIBS).z-1.)/.028
				var flare:float=rig.coat.get_shader_parameter("nasal_flare")
				assert(absf(flare-maxf(0.,ribs)*.00145)<.000001)
				maximum=maxf(maximum,flare)
			assert(maximum>.0026 and maximum<.0028)
			rig.pose(.3,1./24.,0.,0.,0.,0.,true,Callable(),1.)
			assert(rig.coat.get_shader_parameter("nasal_flare")==0.)
			print(species," young ",young," rim ",wings," recess ",pits," peak ",maximum)
		actor.free()
	print("PASS paired nostril openings, head skin, synchronized ribs and stopped breath in all eight forms")
	quit()
