extends SceneTree

const Roads = preload("res://atlas/post_roads.gd")
const PLACES = [["河庄",112.,34.,0],["集镇",112.04,34.,2]]
const PAIRS = [["河庄","集镇"]]
const GOODS = {"河庄":["集镇","麻布"]}

class Granaries:
	var sites := {"河庄":{"crop":"粟"},"集镇":{"crop":"粟"}}
	var counts := {"河庄":500,"集镇":0}
	func house_count(_place: String)->int: return 4
	func public_grain(place: String)->int: return counts[place]
	func withdraw_grain(place: String,n: int)->int:
		var amount := mini(counts[place],n)
		counts[place]-=amount
		return amount
	func deposit_grain(place: String,n: int)->void: counts[place]+=n

func tally(book, barns) -> Dictionary:
	var grain:int = barns.counts["集镇"]+barns.counts["河庄"]
	var result := {"粟米":grain,"麻布":0}
	for yard: Dictionary in book.freight.yards.values():
		for item: String in yard.market: result[item] += yard.market[item]
		for type in ["outbox","inbox"]:
			for items: Dictionary in yard[type].values():
				for item: String in items: result[item] += items[item]
	for lot: Dictionary in book.freight.loads.values(): result[lot.good] += lot.units
	return result

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var book := Roads.new(PLACES,PAIRS,GOODS)
	var barns := Granaries.new()
	book.bind_freight(barns,10.)
	var initial := tally(book,barns)
	var player := book.load_cargo(book.quote("河庄","集镇",0,0,-1,10.))
	assert(player.merch_units==12 and tally(book,barns)["麻布"]==initial["麻布"]-12)
	book.return_cargo(player)
	assert(tally(book,barns)==initial)
	var legs := {}
	var h := 10.
	while h<70.:
		h += .125
		book.advance_freight(h)
		assert(tally(book,barns)==initial)
		for row in book.traffic_on("河庄","集镇",h):
			if row.units<=0:
				assert(row.cargo=="" and not row.activity.begins_with("赶车送货"))
				continue
			var lot: Dictionary = book.freight.loads[row.id]
			assert(row.shipment==lot and row.home!="" and row.animal_id!="" and row.cargo==lot.good)
			legs[lot.leg] = true
		if legs.size()==3 and not book.freight.loads.is_empty(): break
	assert(legs.size()==3)
	book.set_closures({"河庄":"阻断"},h)
	var paused := book.freight_snapshot()
	var road_state := book.traffic_snapshot()
	book.advance_freight(h+48.)
	var waiting := book.freight_snapshot()
	assert(paused.loads==waiting.loads and paused.yards==waiting.yards)
	assert(book.valid_freight_snapshot(waiting,h+48.))
	var copy := Roads.new(PLACES,PAIRS,GOODS)
	var copy_barns := Granaries.new()
	copy_barns.counts = barns.counts.duplicate()
	copy.restore_traffic(road_state)
	copy.bind_freight(copy_barns,h+48.)
	copy.restore_freight(waiting)
	copy.set_closures({},h+48.)
	book.set_closures({},h+48.)
	var finish := h+48.+24.*25.
	book.advance_freight(finish)
	while copy.freight.hour<finish:
		copy.advance_freight(minf(finish,copy.freight.hour+.5))
	# Fast-forward and replay the same deliveries, including at a held depot.
	var after := book.freight_snapshot()
	var replay := copy.freight_snapshot()
	assert(tally(book,barns)==initial and tally(copy,copy_barns)==initial)
	assert(after.yards==replay.yards and after.delivered==replay.delivered and after.loads==replay.loads)
	assert(barns.counts==copy_barns.counts and barns.counts["集镇"]>0)
	assert(book.freight.delivered["集镇"]["麻布"]==book.freight.SPECIAL_OPENING)
	book.advance_freight(finish)
	assert(book.freight_snapshot()==after)
	assert(book.quote("河庄","集镇",0,26,-1,finish).cargo=="")
	# The same batch never becomes the local crop simply because it crossed into
	# a rice district. The donor and granary receipts agree after forwarding.
	barns.sites["集镇"].crop = "稻"
	barns.counts["集镇"] = 0
	book.freight.deposit("集镇","粟米",9)
	assert(book.freight.grain_available("集镇","稻米")==0)
	assert(book.freight.withdraw_grain("集镇","粟米",12)==9)
	test_handling()
	test_workshop()
	var invalid := waiting.duplicate(true)
	var id: String = invalid.loads.keys()[0]
	invalid.loads[id].units=-1
	assert(not book.valid_freight_snapshot(invalid,h+48.))
	test_live_save()
	print("PASS named crews, shared stocks, three physical handoffs, no phantom or duplicate loads, closed-road replay and conservation: ",initial)
	quit()

func test_handling() -> void:
	var book := Roads.new(PLACES,PAIRS,GOODS)
	var barns := Granaries.new()
	book.bind_freight(barns,10.)
	var handled := {}
	var departure_seen := false
	for tick in range(1,1201):
		var h := 10.+tick*.01
		book.advance_freight(h)
		for row: Dictionary in book.traffic_on("河庄","集镇",h):
			if not row.local_haul or row.home!="河庄" or row.cargo!="麻布": continue
			if row.activity.begins_with("装车") and row.units==6:
				handled["partial_load"] = true
			elif row.moving and row.units==12 and handled.has("partial_load"):
				departure_seen = true
			elif row.activity.begins_with("卸车") and row.units==6 and departure_seen:
				handled["partial_unload"] = true
		if handled.size()==2: break
	assert(handled.size()==2)
	assert(tally(book,barns)=={"粟米":500,"麻布":96})

func test_workshop() -> void:
	var places := [["河津镇",112.29,34.,2],["集镇",112.34,34.,2]]
	var book := Roads.new(places,[["河津镇","集镇"]],{"河津镇":["集镇","陶器"]})
	var barns := Granaries.new()
	barns.sites["河津镇"]={"crop":"粟"}
	barns.counts["河津镇"]=0
	book.bind_freight(barns,6.)
	book.advance_freight(7.)
	var shop: Dictionary = book.freight.workshops.shops["河津镇"]
	assert(shop.raw==12 and shop.gathered==12 and shop.source==shop.opening-12)
	book.advance_freight(15.)
	assert(shop.made==4 and shop.raw==0)
	book.advance_freight(15.)
	assert(shop.made==4)
	assert(book.freight.workshops.valid(book.freight.workshops.shops))
	var party := preload("res://atlas/road_party.gd").new()
	party.build("驴车")
	var meshes := {}
	for kind in ["生丝","陶器","竹材","麻布","干鱼","粟米"]:
		party.set_cargo(kind)
		meshes[party.load_bags.mesh] = true
	assert(meshes.size()==6)
	var full_mesh: Mesh = party.load_bags.mesh
	party.set_cargo("粟米",6)
	assert(party.load_bags.mesh.get_faces().size()<full_mesh.get_faces().size())
	party.set_cargo("")
	assert(not party.load_bags.visible)
	party.free()

func test_live_save() -> void:
	var atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.advance_time(27.3)
	var before: Dictionary = atlas.roads.freight_snapshot()
	assert(not before.loads.is_empty() and atlas.roads.freight.workshops.shops["河津镇"].gathered>0)
	var path := "user://test-freight-%s.save" % OS.get_process_id()
	var archive = preload("res://atlas/atlas_save.gd").new(path)
	assert(archive.save_atlas(atlas))
	atlas.advance_time(6.)
	var after: Dictionary = atlas.roads.freight_snapshot()
	var public_after: int = atlas.farms.public_grain("洛阳")
	assert(archive.load_atlas(atlas),archive.message)
	assert(atlas.roads.freight_snapshot()==before)
	atlas.advance_time(6.)
	var replay: Dictionary = atlas.roads.freight_snapshot()
	assert(after.yards==replay.yards and after.delivered==replay.delivered and after.history==replay.history)
	assert(after.workshops==replay.workshops and after.loads.keys().size()==replay.loads.keys().size())
	for id: String in after.loads:
		var a: Dictionary = after.loads[id].duplicate()
		var b: Dictionary = replay.loads[id].duplicate()
		assert(is_equal_approx(a.loaded,b.loaded))
		a.erase("loaded")
		b.erase("loaded")
		assert(a==b)
	assert(atlas.farms.public_grain("洛阳")==public_after)
	atlas.free()
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
