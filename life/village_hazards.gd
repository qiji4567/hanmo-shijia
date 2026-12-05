extends RefCounted

# Amounts are village inventory units exposed per degree of a local event.
# Household stores stay separate from the fields, public granary and village wells.
const Farm = preload("res://life/millet_farm.gd")
const KINDS := {
	"locust":{"name":"蝗灾","exposure":{"field_grain":10},"work":"合围驱蝗，抢收熟穗","place":"field"},
	"pests":{"name":"田间虫害","exposure":{"field_grain":6},"work":"逐畦除虫，收护粟穗","place":"field"},
	"flood":{"name":"洪涝","exposure":{"field_grain":6,"grain":4,"well_water":6},"work":"排田水，护仓封井","place":"field"},
	"drought":{"name":"旱灾","exposure":{"well_water":10,"field_grain":4},"work":"护井节水，分畦灌溉","place":"well"},
	"snowstorm":{"name":"风雪灾","exposure":{"grain":4,"field_grain":3},"work":"扫开积雪，苫护粮垛","place":"market"},
	"quake":{"name":"地震","exposure":{"grain":6,"well_water":5},"work":"扶正粮囤，加固井栏","place":"well"},
	"landslide":{"name":"滑坡","exposure":{"field_grain":7,"well_water":4},"work":"疏通水沟，抢收坡脚田","place":"field"},
}
const STOCK := {"field_grain":"熟粟","green_stand":"在田禾苗","grain":"公仓粮","well_water":"井中清水"}
const RESCUE_HOURS := 12

static func amounts(stock: Dictionary) -> String:
	var parts := PackedStringArray()
	for key in STOCK:
		if stock.get(key, 0) > 0: parts.append("%s %d 份" % [STOCK[key], stock[key]])
	return "0 份" if parts.is_empty() else "、".join(parts)

static func active_event(event: Dictionary, clock: int) -> bool:
	if not KINDS.has(event.get("kind")) or not event.get("id") is String or event.id.is_empty(): return false
	if not event.get("severity") is int or event.severity < 1 or event.severity > 3: return false
	if not event.get("start") is int or not event.get("end") is int: return false
	return event.start <= clock and clock < event.end

static func sync(village, events: Array) -> void:
	var state: Dictionary = village.state
	var clock := int(state.hour) - 10
	var groups := {}
	for event: Dictionary in events:
		if not active_event(event, clock): continue
		if not groups.has(event.kind):
			groups[event.kind] = {"first":event.start, "last":event.end, "strongest":event}
		else:
			var group: Dictionary = groups[event.kind]
			group.first = mini(group.first, event.start)
			group.last = maxi(group.last, event.end)
			if event.severity > group.strongest.severity: group.strongest = event

	var reports: Dictionary = state.get("disaster_relief", {})
	for id in reports.keys():
		var report: Dictionary = reports[id]
		if report.end <= clock: continue
		var group: Dictionary = groups.get(report.kind, {})
		# A newly formed storm after the previous one cleared starts a fresh
		# ledger even when the old forecast expected several more days of rain.
		var new_onset: bool = not group.is_empty() and group.first == clock and state.hour > report.deadline - RESCUE_HOURS
		if group.is_empty() or new_onset:
			report.end = clock
			if report.pending.is_empty(): reports.erase(id)
		else:
			report.end = group.last
	for group: Dictionary in groups.values():
		apply(village, group.strongest, group.last)

# Adjacent stations can report the same local exposure. The deadline for
# protecting a stock belongs to that exposure, independently of the storm clock.
static func apply(village, event: Dictionary, episode_end := -1) -> bool:
	var state: Dictionary = village.state
	var clock := int(state.hour) - 10
	if not active_event(event, clock): return false
	var kind: String = event.kind
	var end := maxi(event.end, episode_end)
	var reports: Dictionary = state.get("disaster_relief", {})
	for report: Dictionary in reports.values():
		if report.kind == kind and clock < report.end:
			report.end = maxi(report.end, end)
			return false
	var losses := {}
	var pending := {}
	var exposure: Dictionary = KINDS[kind].exposure
	for source in exposure:
		var key: String = source
		if source == "field_grain" and state.economy.field_grain <= 0 and state.economy.get("green_stand", 0) > 0:
			key = "green_stand"
		var quantity: int = exposure[source] * event.severity
		if key == "green_stand":
			# Unripe plants are scattered among the plots; damage follows surviving density.
			# Ripe bundles on the threshing ground remain fully exposed.
			var capacity := maxi(1, int(state.economy.plots) * Farm.STANDS_PER_PLOT)
			var density := clampf(float(state.economy.green_stand) / capacity, 0., 1.)
			quantity = ceili(quantity * .5 * density)
		var at_risk := mini(state.economy[key], quantity)
		if at_risk <= 0: continue
		var lost := ceili(at_risk * .5)
		state.economy[key] -= lost
		losses[key] = lost
		if at_risk > lost: pending[key] = at_risk - lost
	reports[event.id] = {"kind":kind, "end":end, "severity":event.severity,
		"deadline":int(state.hour) + RESCUE_HOURS, "pending":pending}
	state.disaster_relief = reports
	var message := "%s波及柳溪，实损%s。" % [KINDS[kind].name, amounts(losses)]
	if not pending.is_empty():
		message += "另有%s待抢护，须在十二小时内出工。" % amounts(pending)
	village._event("hazard", [], message)
	return true

static func remaining_stock(state: Dictionary, report: Dictionary) -> Dictionary:
	var balance := {}
	for key in report.pending:
		var amount := mini(report.pending[key], state.economy[key])
		if amount > 0: balance[key] = amount
	return balance

static func advance(village) -> void:
	var state: Dictionary = village.state
	if not state.has("disaster_relief"): return
	var reports: Dictionary = state.disaster_relief
	for id in reports.keys():
		var report: Dictionary = reports[id]
		if not report.pending.is_empty():
			# A bundle harvested or drawn down before the deadline is already out of danger.
			report.pending = remaining_stock(state, report)
		if report.deadline <= state.hour and not report.pending.is_empty():
			for key in report.pending:
				state.economy[key] -= report.pending[key]
			village._event("hazard_loss", [], "%s灾后复点，未及抢护，再损%s。" % [KINDS[report.kind].name, amounts(report.pending)])
			report.pending.clear()
		if report.pending.is_empty() and report.end <= state.hour - 10:
			reports.erase(id)

static func wage(report: Dictionary) -> int:
	return 2 * int(report.severity)

static func can_work(state: Dictionary, p: Dictionary, report: Dictionary) -> bool:
	return not remaining_stock(state, report).is_empty() and state.hour < report.deadline and state.economy.cash >= wage(report) \
		and p.alive and p.age_years >= 18 and p.health >= 35 and p.busy_until <= state.hour and p.illness == "" \
		and p.get("sober_at", -1) <= state.hour

static func actions(state: Dictionary, p: Dictionary) -> Dictionary:
	var options := {}
	var reports: Dictionary = state.get("disaster_relief", {})
	for id in reports:
		var report: Dictionary = reports[id]
		if can_work(state, p, report):
			options["relief_" + str(id)] = "%s · %d 钱" % [KINDS[report.kind].work, wage(report)]
	return options

static func respond(village, p: Dictionary, id: String) -> void:
	var state: Dictionary = village.state
	var report: Dictionary = state.disaster_relief[id]
	var saved := remaining_stock(state, report)
	report.pending.clear()
	var fee := wage(report)
	state.economy.cash -= fee
	p.cash += fee
	p.place = KINDS[report.kind].place
	p.activity = KINDS[report.kind].work
	village._event("hazard_relief", [p.id], "%s%s，保住%s，公账付工钱 %d。" % [p.name,p.activity,amounts(saved),fee])

static func valid(state: Dictionary) -> bool:
	if not state.has("disaster_relief"): return true
	if not state.disaster_relief is Dictionary: return false
	for id in state.disaster_relief:
		if not id is String or id.is_empty(): return false
		var record = state.disaster_relief[id]
		if not record is Dictionary or not KINDS.has(record.get("kind")): return false
		if not record.get("end") is int or record.end < 0: return false
		if not record.get("severity") is int or record.severity < 1 or record.severity > 3: return false
		if not record.get("deadline") is int or record.deadline < state.registered_hour or record.deadline > state.hour + RESCUE_HOURS: return false
		if not record.get("pending") is Dictionary: return false
		if not record.pending.is_empty() and record.deadline <= state.hour: return false
		var exposure: Dictionary = KINDS[record.kind].exposure
		for key in record.pending:
			var source: String = "field_grain" if key == "green_stand" else key
			if not state.economy.has(key) or not exposure.has(source) or not record.pending[key] is int or record.pending[key] <= 0: return false
			if record.pending[key] > floori(exposure[source] * record.severity * .5): return false
	return true
