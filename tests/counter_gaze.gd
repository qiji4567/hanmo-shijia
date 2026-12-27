extends SceneTree
const Market=preload("res://atlas/market_stories.gd")
func _initialize():call_deferred("run")

func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.visit(0)
	var d=atlas.district
	d.select_view(1)
	d.street()
	var route=d.households.street_evening.routines[1]
	var seller=d.merchant
	assert(seller==route.row[0])
	var jaw=0.
	var nod=0.
	var quiet=0
	var offer=0
	var low=0.
	var high=0.
	var track=0
	var angle=0.
	for k in 220:
		var offset=Vector3(-1.1+2.2*smoothstep(.0,1.,k/128.),0.,1.87)
		if k>173:offset=Vector3(-.83,0.,-1.54)
		d.walker.position=seller.position+offset
		d.refresh_camera()
		atlas._process(1./24.)
		var model=route.visual.model
		if k<65:jaw=maxf(jaw,model.jaw)
		if k>120 and model.jaw<.02:quiet+=1
		nod=maxf(nod,model.customer.nod)
		if k>=174:continue
		if model.watching>.77:
			var head=model.global_transform*model.rig.get_bone_global_pose(model.rig.HEAD)
			var toward=head.origin.direction_to(d.camera.global_position)
			angle=maxf(angle,head.basis.z.angle_to(toward))
			track+=1
			low=minf(low,model.gaze.y)
			high=maxf(high,model.gaze.y)
		if model.trade_beat>1.14 and model.trade_beat<1.59:
			assert(model.watching<.11)
			assert(model.expression.y<-.003)
			offer+=1
		assert(absf(model.skin_layer.get_shader_parameter("jaw")-model.jaw)<.0001)
	var model=route.visual.model
	print("yaw ",low," .. ",high," visible ",track," max angle ",rad_to_deg(angle)," nod ",nod," offer ",offer," speech ",jaw," quiet ",quiet)
	assert(track>75 and low<-.15 and high>.15 and angle<.63)
	assert(nod>.95 and jaw>.28 and quiet>55 and offer>6)
	assert(model.customer.attention<.001 and model.customer.line.is_empty())
	assert(d.households.sample.lifts>0)
	for voice in Market.VOICES.values():
		model.customer.line=voice[1]
		model.customer.spoken=.078
		model.customer.update(model,.033)
		assert(model.customer.mouth>.06)
		model.customer.spoken=7.1
		model.customer.update(model,.033)
		assert(model.customer.mouth==0.)
	print("PASS customer focus, counter attention, withdrawal, 29 captions and sample pickup")
	quit()
