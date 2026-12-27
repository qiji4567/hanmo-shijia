extends SceneTree
const Farm=preload("res://life/millet_farm.gd")
static func autumn(world)->int:
	world.setup(190,10)
	var state=world.state
	var result=world.act("he_zhao","daily_sow")
	assert(result.is_empty())
	for day in range(1,91):
		state.hour=day*24+5
		state.temperature=28.
		state.season=1 if day<90 else 2
		state.soil_water=.6
		Farm.dawn(state)
	state.hour=90*24+10
	var ripe=world.farm_view().ripe
	result=world.act("he_zhao","daily_harvest")
	print("Village crop ",ripe," left ",world.farm_view().ripe," work ",state.economy.farm.last_work)
	assert(result.is_empty() and ripe>80 and world.farm_view().ripe==ripe-80)
	return ripe-80

func _initialize():call_deferred("run")
func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	var left=autumn(atlas.village_world)
	atlas.visit(24)
	var d=atlas.district
	d.select_view(1)
	d.street()
	var f=d.households
	var worker=f.residents.he_zhao
	print("Worker ",worker.position," ",worker.get_meta("activity")," ",worker.worn)
	d.camera.global_position=worker.position+Vector3(1.2,1.7,1.3)
	d.camera.look_at(worker.position+Vector3.UP)
	for i in 95:
		f.animate(i/24.)
		assert(worker.high_detail and worker.near_body.activity=="reap")
		var body=worker.near_body
		var tool=worker.field_tools
		assert(tool.get_node("Sickle").is_visible_in_tree() and body.haft_active)
		assert(body.sickle_grip().distance_to(tool.global_position)<.001)
		for cuff in body.sleeves:
			for layer in cuff.materials:
				var a=layer.get_shader_parameter("haft_start")
				var b=layer.get_shader_parameter("haft_end")
				assert(a.w>.02 and a.w<.034)
				assert(body.to_global(Vector3(a.x,a.y,a.z)).distance_to(tool.to_global(Vector3.BACK*.078))<.001)
				assert(body.to_global(b).distance_to(tool.to_global(Vector3.FORWARD*.322))<.001)
	assert(atlas.village_world.farm_view().ripe==left)
	worker.near_body.activity=""
	worker.near_body.pose(4.2,0.,0.,0.)
	assert(not worker.near_body.haft_active)
	print("PASS village reap, sleeve constraints, release and single ledger event")
	quit()
