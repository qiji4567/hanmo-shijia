extends Node3D

const Party = preload("res://atlas/road_party.gd")
const VIEW_KM := 1.4
var parties := {}
var book
var land
var town: String
var manifest := {}
var last_hour := -INF
var last_revision := -1

func setup(road_book,ground,place:String) -> void:
	book = road_book
	land = ground
	town = place

func refresh(hour:float) -> void:
	if not book: return
	if hour==last_hour and last_revision==book.closure_revision: return
	last_hour = hour
	last_revision = book.closure_revision
	for dest:String in book.neighbors[town]:
		var rows: Array[Dictionary] = book.traffic_on(town,dest,hour)
		manifest[dest] = rows
		for crew in rows:
			var id: String = crew.id
			if crew.km > VIEW_KM:
				if parties.has(id):
					parties[id].hide()
					parties[id].queue_free()
					parties.erase(id)
				continue
			var actor: Party = parties.get(id)
			if not actor:
				actor = Party.new()
				add_child(actor)
				actor.build(crew.kind)
				parties[id] = actor
			actor.show()
			# The market lane meets the actual south gate and the shader's sinuous post road.
			var metres:float = crew.km*1000.
			var z := 6. + float(id.hash()%31) + metres
			var lane := (float(id.hash()%7)-3.)*.56
			var x := _road_x(z) + lane
			actor.position = Vector3(x,land.height_at(x,z)+.05,z)
			var facing := atan2(_road_x(z+.5)-_road_x(z-.5),1.)
			actor.rotation.y = facing if crew.forward else facing+PI
			actor.pose(metres if crew.forward else -metres,crew.moving,crew.cargo!="",crew.animal_activity)
			actor.set_cargo(crew.cargo,crew.units)
			actor.set_meta("who",crew.driver+" · "+crew.kind)
			var care: String = "，"+crew.animal_name+"在"+crew.animal_activity if crew.animal_id!="" else ""
			actor.set_meta("activity","%s往%s · %s" % [crew.origin,crew.destination,crew.activity]+care)

func _road_x(z:float) -> float:
	return (sin(z*.006)*22.+sin(z*.016)*3.)*smoothstep(60.,220.,absf(z))

func describe(dest:String) -> String:
	var descriptions := PackedStringArray()
	var through: Array[Dictionary] = []
	var moving := 0
	for crew:Dictionary in manifest.get(dest,[]):
		if crew.local_haul: continue
		through.append(crew)
		if crew.moving: moving += 1
	through.sort_custom(func(a:Dictionary,b:Dictionary)->bool: return a.km<b.km)
	for i in mini(3,through.size()):
		var crew := through[i]
		descriptions.append("%s%s %s（%.1f 公里）" % [crew.driver,"赶"+crew.kind if crew.kind!="行人" else "",crew.activity,crew.km])
	return "长途共 %d 班，%d 班赶路。距%s最近：%s" % [through.size(),moving,town,"　".join(descriptions)]
