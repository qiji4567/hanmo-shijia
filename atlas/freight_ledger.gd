extends RefCounted
## Stock passes through three physical legs: village to station, station to station,
## and the receiving station to its market. Every occupied cart holds one waybill.
const Service := preload("res://atlas/road_service.gd")
const GRAINS := ["粟米","稻米"]
const CART_CAPACITY := {"马车":24,"驴车":12}
const BIN_NAMES := ["market","outbox","inbox","foreign_grain"]
const SPECIAL_OPENING := 96
const EPS := 0.00000001
const Workshops = preload("res://atlas/freight_workshops.gd")
var workshops := Workshops.new()
var book_ref: WeakRef
var farms
var hour := 10.
var yards := {}
var loads := {}
var history := {}
var delivered := {}
var inbound_grain := {}
var crews := {}
var schedules: Array = []
var wake_at := -INF

func setup(book, farm_model, clock: float) -> void:
	book_ref = weakref(book)
	workshops.setup(book.sites,book.cargo_by_origin)
	farms = farm_model
	hour = clock
	for name: String in book.sites:
		yards[name] = {"market":{},"outbox":{},"inbox":{},"foreign_grain":0}
		history[name] = []
		delivered[name] = {}
		inbound_grain[name] = 0
		if book.cargo_by_origin.has(name):
			var good: String = book.cargo_by_origin[name][1]
			if not good in GRAINS: yards[name].market[good] = SPECIAL_OPENING
	rebuild_schedule()

func rebuild_schedule() -> void:
	schedules.clear()
	crews.clear()
	wake_at = -INF
	for line: Service in book_ref.get_ref().services:
		var queue: Array = []
		var work := line.work_clock(hour if line.held_since < 0. else line.held_since)-line.delay
		for crew: Dictionary in line.crews:
			if crew.kind=="行人": continue
			var half: float = crew.dwell + crew.length/Service.SPEED[crew.kind]
			var phase := fposmod(work+crew.offset,2.*half)
			# Snap rounding noise at a previously settled departure/arrival on restore.
			if absf(phase-half)<EPS: phase = half
			if absf(phase-2.*half)<EPS: phase = 0.
			var outbound := phase<half
			var pos := phase if outbound else phase-half
			var quarter: float = crew.dwell*.25
			var stage := floori((pos+EPS)/quarter)
			var due := work-pos+(stage+1)*quarter
			if stage>=4:
				stage = 0
				outbound = not outbound
				due = work-pos+half+quarter
			queue.append({"work":due,"outbound":outbound,"stage":stage,"crew":crew})
			crews[crew.id] = {"line":line,"crew":crew}
		queue.sort_custom(_due_first)
		schedules.append(queue)

static func _due_first(a: Dictionary,b: Dictionary) -> bool:
	return a.work < b.work

static func _absolute(line: Service, effective_work: float) -> float:
	var work := effective_work+line.delay
	var day := floorf(work/Service.SHIFT_HOURS)
	var part := work-day*Service.SHIFT_HOURS
	if part <= EPS: return (day-1.)*24.+18.-line.solar_offset
	return day*24.+6.+part+(1. if part>6. else 0.)-line.solar_offset

func advance(clock: float,season := 0,climate = null) -> void:
	if clock <= hour: return
	var previous := hour
	hour = clock
	if clock+EPS < wake_at: return
	var book = book_ref.get_ref()
	var events: Array = []
	wake_at = workshops.queue_shifts(previous,clock,events)
	for line: Service in book.services:
		var queue: Array = schedules[line.index]
		if line.held_since >= 0. or queue.is_empty(): continue
		var work := line.work_clock(clock)-line.delay
		while queue[0].work <= work+EPS:
			var event: Dictionary = queue.pop_front()
			var crew: Dictionary = event.crew
			events.append({"hour":_absolute(line,event.work),"crew":crew,"line":line,
				"stage":event.stage,"outbound":event.outbound})
			event.work += .25*float(crew.dwell)
			if event.stage==3:
				event.work += crew.length/Service.SPEED[crew.kind]
				event.outbound = not event.outbound
			event.stage = (event.stage+1)%4
			queue.insert(queue.bsearch_custom(event,_due_first),event)
		wake_at = minf(wake_at,_absolute(line,queue[0].work))
	events.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.hour != b.hour: return a.hour < b.hour
		if a.has("shop") or b.has("shop"):
			if a.has("shop") and b.has("shop"): return a.shop<b.shop
			return a.has("shop")
		if a.stage != b.stage: return a.stage < b.stage
		return a.crew.id < b.crew.id)
	for event: Dictionary in events:
		if event.has("shop"):
			var weather := {}
			if climate!=null:
				var p: Vector2 = farms.sites[event.shop].point
				weather = climate.sample_at(p.x,p.y)
			var units := workshops.work(event.shop,event.shift,season,weather)
			if units>0: _add(yards[event.shop].market,workshops.PLANTS[event.shop].good,units)
		elif event.stage>=2: _load(event)
		else: _unload(event)

func grain_at(place: String) -> int:
	var book = book_ref.get_ref()
	if place == "柳溪村" and book.source_village != null: return book.source_village.state.economy.grain
	return farms.public_grain(place)

func native_grain(place: String) -> String:
	var book = book_ref.get_ref()
	if place=="柳溪村" and book.source_village!=null: return "粟米"
	return "粟米" if farms.sites[place].crop=="粟" else "稻米"

func grain_available(place: String,good: String) -> int:
	var stock := grain_at(place)
	var foreign := mini(stock,yards[place].foreign_grain)
	return stock-foreign if native_grain(place)==good else foreign

func withdraw_grain(place: String,good: String,units: int) -> int:
	var book = book_ref.get_ref()
	var foreign := mini(grain_at(place),yards[place].foreign_grain)
	units = mini(grain_available(place,good),units)
	var taken := 0
	if place == "柳溪村" and book.source_village != null:
		book.source_village.state.economy.grain -= units
		taken = units
	else: taken = farms.withdraw_grain(place,units)
	yards[place].foreign_grain = foreign-(taken if native_grain(place)!=good else 0)
	return taken

func deposit(place: String,good: String,units: int) -> void:
	var book = book_ref.get_ref()
	if good in GRAINS:
		var foreign := mini(grain_at(place),yards[place].foreign_grain)
		yards[place].foreign_grain = foreign+(units if native_grain(place)!=good else 0)
		if place=="柳溪村" and book.source_village!=null:
			book.source_village.state.economy.grain += units
		else: farms.deposit_grain(place,units)
	else: _add(yards[place].market,good,units)

func _families(place: String) -> int:
	var book = book_ref.get_ref()
	if place == "柳溪村" and book.source_village != null: return book.source_village.state.households.size()
	return maxi(1,farms.house_count(place))

func _offer(from: String,to: String,cap: int,required_good: String) -> Dictionary:
	var book = book_ref.get_ref()
	var contract: Array = book.cargo_by_origin.get(from,[])
	if not contract.is_empty() and contract[0]==to and not contract[1] in GRAINS and (required_good.is_empty() or required_good==contract[1]):
		var merchandise: Dictionary = yards[from].market
		var units := mini(cap, int(merchandise.get(contract[1],0)))
		if units>0:
			_add(merchandise,contract[1],-units)
			return {"good":contract[1],"units":units}
	if not required_good.is_empty() and required_good not in GRAINS: return {}
	# Equalise communal reserves per household, counting consignments already
	# ordered for the destination. Seeds and household rations stay at home.
	var local_families := _families(from)
	var far_families := _families(to)
	var stock := grain_at(from)
	var reserve := 12*local_families
	if from=="柳溪村" and book.source_village!=null: reserve = maxi(reserve,book.VILLAGE_GRAIN_PER_BATCH)
	var far_stock: int = grain_at(to)+inbound_grain[to]
	var excess := floori((float(stock)*far_families-float(far_stock)*local_families)/(local_families+far_families))
	var amount := mini(cap,mini(stock-reserve,excess))
	if amount<=0: return {}
	var good := native_grain(from)
	if grain_available(from,good)==0: good = GRAINS[1] if good==GRAINS[0] else GRAINS[0]
	if not required_good.is_empty(): good = required_good
	var units := withdraw_grain(from,good,amount)
	if units<=0: return {}
	inbound_grain[to] += units
	return {"good":good,"units":units}

static func _add(bin: Dictionary,good: String,delta: int) -> void:
	var total := int(bin.get(good,0))+delta
	if total==0: bin.erase(good)
	else: bin[good] = total

static func _put(bin: Dictionary,other: String,good: String,units: int) -> void:
	if not bin.has(other): bin[other] = {}
	_add(bin[other],good,units)

static func _take(bin: Dictionary,other: String,cap: int,required_good: String) -> Dictionary:
	if not bin.has(other): return {}
	var goods: Dictionary = bin[other]
	var good: String = goods.keys()[0] if required_good.is_empty() else required_good
	if not goods.has(good): return {}
	var amount := mini(cap,goods[good])
	_add(goods,good,-amount)
	if goods.is_empty(): bin.erase(other)
	return {"good":good,"units":amount}

func _load(event: Dictionary) -> void:
	var line: Service = event.line
	var crew: Dictionary = event.crew
	var base := line.end if crew.from_end else line.start
	var far := line.start if crew.from_end else line.end
	var origin := base if event.outbound else far
	var dest := far if event.outbound else base
	var existing: Dictionary = loads.get(crew.id,{})
	var expected: String = existing.get("good","")
	var cap: int = CART_CAPACITY[crew.kind]
	cap = floori(cap*.5) if event.stage==2 else cap-int(existing.get("units",0))
	if cap<=0: return
	var lot: Dictionary
	var leg := "干线"
	if crew.local_haul and event.outbound:
		leg = "集货"
		lot = _offer(base,far,cap,expected)
	elif crew.local_haul:
		leg = "进城"
		lot = _take(yards[base].inbox,far,cap,expected)
	else:
		lot = _take(yards[origin].outbox,dest,cap,expected)
	if lot.is_empty(): return
	lot.merge({"origin":origin,"dest":dest,"leg":leg,"loaded":event.hour})
	if existing.is_empty(): loads[crew.id] = lot
	else: existing.units += lot.units
	_log(origin if leg!="进城" else dest,event,lot,"装")

func _unload(event: Dictionary) -> void:
	var id: String = event.crew.id
	if not loads.has(id): return
	var remaining: Dictionary = loads[id]
	var lot := remaining.duplicate()
	if event.stage==0: lot.units = ceili(lot.units*.5)
	remaining.units -= lot.units
	if remaining.units==0: loads.erase(id)
	var place: String = lot.dest
	match lot.leg:
		"集货":
			place = lot.origin
			_put(yards[place].outbox,lot.dest,lot.good,lot.units)
		"干线":
			_put(yards[place].inbox,lot.origin,lot.good,lot.units)
		"进城":
			deposit(place,lot.good,lot.units)
			if lot.good in GRAINS: inbound_grain[place] -= lot.units
			_add(delivered[place],lot.good,lot.units)
	_log(place,event,lot,"收")

func _log(place: String,event: Dictionary,lot: Dictionary,verb: String) -> void:
	var label := "%s→%s" % [lot.origin,lot.dest]
	var line := "第%d日 %02d时（基准） %s %s%s %s %d份　%s" % [1+floori(event.hour/24.),floori(fposmod(event.hour,24.)),event.crew.driver,lot.leg,verb,lot.good,lot.units,label]
	var logbook: Array = history[place]
	logbook.append(line)
	if logbook.size()>8: logbook.pop_front()

func report(place: String) -> String:
	var yard: Dictionary = yards[place]
	var pending := 0
	var awaiting := 0
	for goods: Dictionary in yard.outbox.values():
		for amount: int in goods.values(): pending += amount
	for goods: Dictionary in yard.inbox.values():
		for amount: int in goods.values(): awaiting += amount
	var text := "公仓粮 %d 份　已到郊驿待外运 %d 份　到驿待进城 %d 份" % [grain_at(place),pending,awaiting]
	for item: String in yard.market:
		text += "　%s %d 份" % [item,yard.market[item]]
	if workshops.shops.has(place):
		var s: Dictionary = workshops.shops[place]
		var plant: Dictionary = workshops.PLANTS[place]
		text += "\n%s · %s　存%s %d份，历次制成%d份　%s" % [plant.person,plant.source,plant.raw,s.raw,s.made,s.note]
	if not history[place].is_empty(): text += "\n最近交接　"+str(history[place][-1])
	return text

func snapshot() -> Dictionary:
	return {"hour":hour,"workshops":workshops.shops.duplicate(true),"yards":yards.duplicate(true),"loads":loads.duplicate(true),"history":history.duplicate(true),"delivered":delivered.duplicate(true)}

func _valid_goods(goods: Variant, allowed: Array) -> bool:
	if not goods is Dictionary: return false
	for key in goods:
		if not key in allowed or not goods[key] is int or goods[key]<=0: return false
	return true

func valid(data: Variant,clock: float) -> bool:
	if not data is Dictionary or not data.get("hour") is float or not is_finite(data.hour) or absf(data.hour-clock)>.0001: return false
	var book = book_ref.get_ref()
	if not workshops.valid(data.get("workshops")): return false
	var allowed: Array = GRAINS.duplicate()
	for spec: Array in book.cargo_by_origin.values(): allowed.append(spec[1])
	for key in ["yards","history","delivered"]:
		if not data.get(key) is Dictionary or data[key].size()!=yards.size(): return false
	for place: String in yards:
		var yard = data.yards.get(place)
		if not yard is Dictionary or yard.size()!=BIN_NAMES.size() or not yard.has_all(BIN_NAMES): return false
		if not yard.foreign_grain is int or yard.foreign_grain<0: return false
		if not _valid_goods(yard.market,allowed): return false
		for grain: String in GRAINS:
			if yard.market.has(grain): return false
		for key in ["outbox","inbox"]:
			if not yard[key] is Dictionary: return false
			for dest in yard[key]:
				if dest not in book.neighbors[place] or not _valid_goods(yard[key][dest],allowed) or yard[key][dest].is_empty(): return false
		var logbook = data.history.get(place)
		if not logbook is Array or logbook.size()>8: return false
		for msg in logbook:
			if not msg is String or msg.length()>512: return false
		if not _valid_goods(data.delivered.get(place),allowed): return false
	if not data.get("loads") is Dictionary: return false
	for id in data.loads:
		if not crews.has(id): return false
		var lot = data.loads[id]
		var crew: Dictionary = crews[id].crew
		var line: Service = crews[id].line
		if not lot is Dictionary or lot.get("good") not in allowed or not lot.get("units") is int or lot.units<=0 or lot.units>CART_CAPACITY[crew.kind]: return false
		if not lot.get("loaded") is float or not is_finite(lot.loaded) or lot.loaded<0. or lot.loaded>clock+EPS: return false
		if not (lot.get("origin")==line.start and lot.get("dest")==line.end or lot.get("origin")==line.end and lot.get("dest")==line.start): return false
		if crew.local_haul:
			var base := line.end if crew.from_end else line.start
			if lot.get("leg") not in ["集货","进城"] or (lot.origin if lot.leg=="集货" else lot.dest)!=base: return false
		elif lot.get("leg")!="干线": return false
	return true

func restore(data: Dictionary) -> void:
	hour = data.hour
	workshops.shops = data.workshops.duplicate(true)
	yards = data.yards.duplicate(true)
	loads = data.loads.duplicate(true)
	delivered = data.delivered.duplicate(true)
	history = data.history.duplicate(true)
	for place: String in yards: inbound_grain[place] = 0
	for place: String in yards:
		for key in ["outbox","inbox"]:
			for other: String in yards[place][key]:
				var bin: Dictionary = yards[place][key][other]
				inbound_grain[other if key=="outbox" else place] += int(bin.get("稻米",0))+int(bin.get("粟米",0))
	for lot: Dictionary in loads.values():
		if lot.good in GRAINS: inbound_grain[lot.dest] += lot.units
	rebuild_schedule()
