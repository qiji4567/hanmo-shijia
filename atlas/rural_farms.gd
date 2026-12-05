extends RefCounted
## The register follows real homesteads in the projected map grid when their
## terrain and actors stream out. Distant unexplored countries consume no slots.
const Farms = preload("res://atlas/regional_farms.gd")
const Land = preload("res://atlas/country_land.gd")

class LocalEvents:
	var events: Array[Dictionary] = []
	func active() -> Array[Dictionary]: return events

var seed_value := 190
var sites := {}

func place_name(cell: Vector2i) -> String:
	return "田庄 %d·%d" % [cell.x,cell.y]

func _make_site(cell: Vector2i, altitude: float, counts: Array) -> Dictionary:
	var geo := Land.unproject(Vector2(cell)*512.)
	var place := place_name(cell)
	var book := Farms.new()
	book.setup([[place,103.+geo.x/2.8,34.-geo.y/2.4,0]],{place:{"position":geo,"altitude":altitude,"field_address":"本庄"}},"",seed_value,counts)
	var title: String = book.registers[place].homes[0].name+"庄"
	return {"cell":cell,"title":title,"point":geo,"altitude":altitude,"counts":counts.duplicate(),"place":place,"book":book}

func visit_site(cell: Vector2i, altitude: float, houses: int, plots: int, hour: int) -> Dictionary:
	if sites.has(cell): return sites[cell]
	var count := mini(houses,plots)
	if count<=0: return {}
	var counts := []
	for i in count: counts.append(floori(float(plots)/count)+(1 if i<plots%count else 0))
	var site := _make_site(cell,altitude,counts)
	site.book.ledgers[site.place].last_hour = hour
	sites[cell] = site
	return site

func advance_hour(hour: int, day: int, season: int, season_day: int, climate, hazards) -> void:
	for site: Dictionary in sites.values():
		var local := LocalEvents.new()
		for e: Dictionary in hazards.active_at(site.point):
			local.events.append({"place":site.place,"kind":e.kind})
		site.book.advance_hour(hour,day,season,season_day,climate,local)

func snapshot() -> Dictionary:
	var data := {}
	for key: Vector2i in sites:
		var site: Dictionary = sites[key]
		data[key] = {"counts":site.counts.duplicate(),"altitude":site.altitude,"farm":site.book.snapshot()}
	return data

func restore(data: Variant, number: int, hour: float) -> bool:
	if not data is Dictionary: return false
	var candidate := get_script().new() as RefCounted
	candidate.seed_value = number
	for key: Variant in data:
		if not key is Vector2i: return false
		var geo := Land.unproject(Vector2(key)*512.)
		if absf(geo.x)>84.1 or absf(geo.y)>48.1: return false
		var row: Variant = data[key]
		if not row is Dictionary or not row.get("altitude") is float or not is_finite(row.altitude): return false
		if not row.get("counts") is Array or row.counts.is_empty() or row.counts.size()>8: return false
		var total := 0
		for count: Variant in row.counts:
			if not count is int or count<1 or count>8: return false
			total += count
		if total>8: return false
		var site: Dictionary = candidate._make_site(key,row.altitude,row.counts)
		if not site.book.restore(row.get("farm"),floori(hour/24.)): return false
		if site.book.ledgers[site.place].last_hour != floori(hour): return false
		candidate.sites[key] = site
	seed_value = number
	sites = candidate.sites
	return true
