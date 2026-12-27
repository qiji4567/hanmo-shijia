extends Node3D
## Physical fields belonging to the regional household register. Plot zero
## keeps the original depot-side location and its journal identifiers.
const Scenery = preload("res://atlas/disaster_scenery.gd")
const Crop = preload("res://atlas/field_crop.gd")
const Field = preload("res://atlas/field_observations.gd")
var book
var place: String
var plots: Array[Dictionary] = []
var workers: Array[Dictionary] = []
var dependents: Array[Dictionary] = []
var updated_hour := -1
var afternoon := false
var updated_season := -1
var displayed := 0

static func center_of(i: int) -> Vector2:
	return Scenery.MILLET_PLOT + Vector2(-28.*(i%5),22.*floori(i/5.))

# Nearest registered plot in the five-column array. The margins between
# plots exceed the reach of the bank, so a single lookup suffices.
static func at_point(p:Vector2,count:int)->int:
	var delta=p-Scenery.MILLET_PLOT
	var column=roundi(-delta.x/28.)
	var row=roundi(delta.y/22.)
	if column<0 or column>=5 or row<0 or row*5+column>=count:return -1
	return row*5+column

static func lift(p:Vector2,count:int)->float:
	var plot=at_point(p,count)
	return Scenery.bank_lift(p,center_of(plot)) if plot>=0 else 0.

static func near_bank(p:Vector2,count:int)->bool:
	var plot=at_point(p,count)
	if plot<0:return false
	var q=(p-center_of(plot)).abs()
	return absf(minf(10.-q.x,8.5-q.y))<1.32

func build(d, registry, font: Font) -> void:
	book = registry
	place = d.town_name
	d.households.street_evening.plot_count=maxi(1,book.plot_count(place))
	for h in book.house_count(place):
		var home: Dictionary = book.house_info(place,h)
		for person: Dictionary in home.members:
			if person.role in ["孩童","长者"]:
				dependents.append({"id":person.id,"name":person.name,"role":person.role,"age":person.age,"home":home.name,"house":h})
	var known := {}
	for i in book.plot_count(place):
		var f: Dictionary = book.plot_view(place,i)
		if not known.has(f.worker_id):
			known[f.worker_id] = true
			workers.append({"id":f.worker_id,"name":f.worker_name,"home":f.household_name,"house":f.household_index,"plot":i})
		var center := center_of(i)
		var material: ShaderMaterial = d.grain_material if i == 0 else d.grain_material.duplicate()
		var grain: MultiMeshInstance3D = d.grain_rows
		var inventory = d.field_inventory
		var points: PackedVector3Array = d.field_points
		if i > 0:
			add_child(Scenery.field_soil(d.land,material,center))
			grain = Scenery.millet_field(d.land,material,center)
			add_child(grain)
			points = PackedVector3Array()
			for j in grain.multimesh.instance_count:
				points.append(grain.multimesh.get_instance_transform(j).origin)
			inventory = Field.new()
		var sign := Label3D.new()
		sign.font = font
		sign.font_size = 28
		sign.pixel_size = .015
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.visibility_range_end = 55.
		sign.position = Scenery.ground_point(d.land,center+Vector2(0.,9.5),1.2)
		sign.text = f.plot_name
		add_child(sign)
		plots.append({"material":material,"grain":grain,"points":points,"inventory":inventory,"state":{}})
		_update_plot(i,f)

func _update_plot(index: int, f: Dictionary) -> void:
	var entry := plots[index]
	var state := Crop.state(f)
	if state == entry.state: return
	entry.state = state
	Crop.set_material(entry.material,state)
	entry.material.set_shader_parameter("ditch_water",state.channel)
	entry.grain.multimesh.mesh = Scenery.Farm.cereal_mesh(state.crop=="稻")
	entry.grain.visible = state.stage!="fallow"
	Crop.register(entry.inventory,entry.points,state)

func refresh(d, absolute_hour: float, season: int, force := false) -> void:
	if book == null: return
	var now := floori(absolute_hour)
	var local_hour := preload("res://atlas/map_geography.gd").local_hour(absolute_hour,book.sites[place].longitude)
	var next_shift := local_hour>=13.
	if not force and updated_hour==now and updated_season==season and afternoon==next_shift: return
	updated_hour = now
	afternoon = next_shift
	updated_season = season
	for i in plots.size(): _update_plot(i,book.plot_view(place,i))
	d.set_farm(book.plot_view(place,0))
	for r: Dictionary in d.households.street_evening.routines:
		if not r.has("worker_id"): continue
		var next: int = book.worker_plot(place,r.worker_id,absolute_hour)
		r.field_off = next < 0
		if next < 0: continue
		if next != r.get("assigned_plot",-1):
			var center := center_of(next)
			var z: float = center.y + r.field_lane
			r.row[1] = Vector3(center.x-8.,0,z)
			r.row[2] = Vector3(center.x+8.,0,z)
			if r.stage in ["duty","outward","field_wait","meal"]:
				d.households.street_evening._travel(r,r.row[1],"outward")
			r.assigned_plot = next
		r.field_state = plots[next].state
		# The worker lays out the implement for the afternoon strip before
		# sitting. This is a visual choice only, never a shift reassignment.
		var afternoon_plot:int=book.worker_plot(place,r.worker_id,absolute_hour+maxf(0.,13.1-local_hour))
		r.after_lunch_sickle=afternoon_plot>=0 and plots[afternoon_plot].state.stage=="ripe"
		r.row[0].set_meta("household_plot",next)

func select_plot(d, index: int) -> void:
	displayed = clampi(index,0,plots.size()-1)
	d.target = Scenery.ground_point(d.land,center_of(displayed),.4)
	d.refresh_camera()

func nearby(focus: Vector3, prefix: String, season: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in range(1,plots.size()):
		if center_of(i).distance_squared_to(Vector2(focus.x,focus.z)) > 60.*60.: continue
		var entry := plots[i]
		var f: Dictionary = book.plot_view(place,i)
		var records: Array = entry.inventory.nearby_plants(focus,Vector3.ZERO,prefix+"/field/p%d" % i,place+" · "+f.plot_name,season)
		for record in records:
			Crop.annotate(record,entry.state)
			record.plot_index = i
			result.append(record)
	return result
