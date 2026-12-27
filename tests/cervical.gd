extends SceneTree
const Walker=preload("res://atlas/walker_body.gd")
const Layers=preload("res://tests/resident_layers.gd")
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
const Neck=preload("res://atlas/resident_neck.gd")
func _initialize():run.call_deferred()
func flat(_x,_z):return 0.

func check_shape(neck,head):
	assert(neck.get_node(neck.skeleton)==neck.bones and neck.skin.get_bind_count()==3)
	var current=Layers.deform(neck,Transform3D.IDENTITY)
	var arrays=neck.mesh.surface_get_arrays(0)
	var base=arrays[Mesh.ARRAY_VERTEX]
	var weights=arrays[Mesh.ARRAY_WEIGHTS]
	var root=0.
	var tip=0.
	var mixed=0
	var placement=neck.global_transform.affine_inverse()*head.global_transform
	for j in base.size():
		if weights[j*4]>.999:root=maxf(root,current[j].distance_to(base[j]))
		elif weights[j*4+2]>.999:
			tip=maxf(tip,current[j].distance_to(placement.origin))
		else:mixed+=1
	assert(root<.0001 and tip<.096 and mixed>96)
	assert(absf(neck.bones.get_bone_global_pose(1).basis.determinant()-1.)<.001)
	return Vector3(root,tip,mixed)

func run():
	var walker=Walker.new()
	root.add_child(walker)
	walker.build()
	walker.bind_ground(flat)
	var neck=walker.figure.get_node("Neck")
	var head=walker.walker_head
	var tip=0.
	var drift=0.
	var displacement=0.
	for k in 110:
		walker.position.z-=.057
		walker.present(true,1./30.,.0)
		var rig=walker.skeleton
		var mark=rig.get_bone_global_pose(rig.find_bone("Head"))
		drift=maxf(drift,mark.origin.distance_to(head.position))
		assert(mark.basis.is_equal_approx(head.basis))
		head.rotation=Vector3(-.36*sin(k*.27),1.11*sin(k*.14),.16*cos(k*.31))
		neck.follow(head)
		var metrics=check_shape(neck,head)
		tip=maxf(tip,metrics.y)
		displacement=maxf(displacement,neck.bones.get_bone_pose_rotation(1).get_angle())
	print("Player head attachment drift ",drift," top ring radius ",tip," nape ",rad_to_deg(displacement))
	assert(drift<.0001 and displacement>.30)
	walker.free()
	var ground=Land.new()
	var folk=Folk.new()
	ground.build(190,100.)
	root.add_child(folk)
	folk.build("洛阳",ground)
	for row in folk.people:
		var a=row[0]
		var h=a.get_meta("head")
		var n=h.get_meta("nape")
		assert(n.name=="Neck" and not h.has_node("Neck") and n.mesh==Neck.shape())
		h.rotation=Vector3(-.24,.71,.11)
		n.follow(h)
		check_shape(n,h)
	print("Named actors ",folk.people.size())
	ground.free()
	folk.free()
	print("PASS fixed collar, blended cervical weights, skull and original named neck bones")
	quit()
