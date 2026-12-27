extends RefCounted
## Animal IDs and home sites come from the seeded 512 m habitat cell. World time
## determines undisturbed meals. Only encounters that change that schedule are saved.

const MEALS := {
	"鹿": [Vector2(4.5,11.0),Vector2(14.75,20.5)],
	"水鸟": [Vector2(6.5,11.0),Vector2(14.75,18.5)],
	"鲤鱼": [Vector2(5.,9.),Vector2(17.,21.)],
	"青海湖裸鲤": [Vector2(5.,9.),Vector2(17.,21.)],
}
const FOOD := {"鹿":"啃食草叶", "水鸟":"在浅滩啄食", "鲤鱼":"在水下觅食","青海湖裸鲤":"在湖中觅食"}
const RECOVERY := {"鹿":.28,"水鸟":.18,"鲤鱼":.10,"青海湖裸鲤":.10}
var encounters := {}

static func make_id(seed_value:int, cell:Vector2i, species:String, index:int) -> String:
	return "country/%d/%d/%d/%s/%d" % [seed_value,cell.x,cell.y,species,index]

# Offset is the local solar correction plus a repeatable variation for the individual.
static func undisturbed_meal(species:String, absolute_hour:float, offset:float) -> float:
	var local := absolute_hour+offset
	var midnight := floorf(local/24.)*24.-offset
	var latest := -INF
	for slot: Vector2 in MEALS[species]:
		var start := midnight+slot.x
		var finish := midnight+slot.y
		if start>absolute_hour:
			finish -= 24.
		latest = maxf(latest,minf(absolute_hour,finish))
	return latest if latest>=0. else -1.

# A disturbed animal can finish a missed feeding bout after it settles. The
# make-up window is short, and only applies while the species is normally awake.
static func catchup_until(visit:Dictionary, species:String, offset:float) -> float:
	var calm: float = visit.last+float(RECOVERY[species])
	var dawn: float = MEALS[species][0].x
	var dusk: float = MEALS[species][-1].y+.75
	var local := fposmod(calm+offset,24.)
	var last_due := undisturbed_meal(species,calm,offset)
	if local<dawn or local>=dusk or last_due<=visit.start: return calm
	return calm+minf(.5,minf(last_due-visit.start,dusk-local))

func last_meal(id:String,species:String,hour:float,offset:float) -> float:
	var meal := undisturbed_meal(species,hour,offset)
	var visit: Dictionary = encounters.get(id,{})
	if visit.is_empty(): return meal
	var calm: float = visit.last+float(RECOVERY[species])
	if meal>=visit.start and meal<=calm: meal = visit.fed_before
	if hour>calm:
		var finish := catchup_until(visit,species,offset)
		if finish>calm: meal = maxf(meal,minf(hour,finish))
	return meal

func catching_up(id:String,species:String,hour:float,offset:float) -> bool:
	var visit: Dictionary = encounters.get(id,{})
	if visit.is_empty(): return false
	var calm: float = visit.last+float(RECOVERY[species])
	return hour>calm and hour<catchup_until(visit,species,offset)

func disturb(id:String,species:String,hour:float,offset:float,direction:float) -> void:
	var visit: Dictionary = encounters.get(id,{})
	if visit.is_empty() or hour>=visit.last+float(RECOVERY[species]):
		# Resolve the last actual bite before replacing a previous encounter.
		visit = {"start":hour, "last":hour, "fed_before":last_meal(id,species,hour,offset), "direction":direction}
		encounters[id] = visit
	else:
		visit.last = hour
		visit.direction = direction

# A cart-side observer sees one second of takeoff per real second.
# Keep the last phase in the encounter so switching tiles, pausing or
# reloading cannot return a circling bird to the bank. During an unseen
# interval use the calendar conversion used by earlier saves.
static func flight_age(visit:Dictionary,hour:float,previous:float,dt:float)->float:
	var stamp:float=visit.get("flight_hour",visit.start)
	var seconds:float=visit.get("flight_seconds",0.)
	if hour>stamp:
		var continuous:=absf(previous-stamp)<.0000001 and dt>0. and dt<=.65 and hour-previous<=.25
		seconds+=dt if continuous else (hour-stamp)*20.
	elif hour<stamp:
		seconds=maxf(0.,(hour-visit.start)*20.)
	visit.flight_hour=hour
	visit.flight_seconds=seconds
	return seconds

func alarm(id:String,species:String,hour:float) -> float:
	var visit: Dictionary = encounters.get(id,{})
	if visit.is_empty(): return 0.
	return 1.-smoothstep(0.,RECOVERY[species],hour-float(visit.last))

func life_events(animal:Dictionary,hour:float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var meal := last_meal(animal.id,animal.species,hour,animal.clock_offset)
	if meal>=0.:
		var words: String = FOOD[animal.species]
		if catching_up(animal.id,animal.species,meal,animal.clock_offset): words += "，补上方才受惊耽搁的一顿"
		events.append({"hour":floori(meal),"text":words+"。"})
	var visit: Dictionary = encounters.get(animal.id,{})
	if not visit.is_empty():
		var reaction: String = {"鹿":"退到草坡另一头","水鸟":"振翅离开浅滩","鲤鱼":"沉入深水","青海湖裸鲤":"沉入深水"}[animal.species]
		events.append({"hour":floori(visit.start),"text":"岸上或草地上传来动静，它"+reaction+"。"})
	events.sort_custom(func(a,b): return a.hour<b.hour)
	var ago := "这次立册以来尚未取食"
	if meal>=0.:
		ago = "正在取食" if absf(hour-meal)<.001 and alarm(animal.id,animal.species,hour)<=0. else "距上次取食约 %.1f 时" % (hour-meal)
	events.append({"hour":floori(hour),"text":"此刻%s，%s。常驻%s。" % [animal.activity,ago,animal.habitat_label]})
	return events

static func locate(id:String,seed_value:int) -> Variant:
	var parts := id.split("/")
	if parts.size()!=6 or parts[0]!="country" or parts[1]!=str(seed_value) or not MEALS.has(parts[4]): return null
	for i in [2,3,5]:
		if not parts[i].is_valid_int() or str(parts[i].to_int())!=parts[i]: return null
	if parts[5].to_int()<0 or parts[5].to_int()>=(3 if parts[4]=="鹿" else 4): return null
	var cell := Vector2(parts[2].to_int(),parts[3].to_int())
	var point := preload("res://atlas/country_land.gd").unproject(cell*512.)
	if absf(point.x)>84.05 or absf(point.y)>48.05: return null
	return point

func snapshot() -> Dictionary:
	return encounters.duplicate(true)

func restore(data:Variant, seed_value:int, hour:float) -> bool:
	if not data is Dictionary: return false
	for key: Variant in data:
		if not key is String: return false
		if locate(key,seed_value) == null: return false
		var state: Variant = data[key]
		if not state is Dictionary: return false
		for field: String in ["start","last","fed_before","direction"]:
			if not state.get(field) is float or not is_finite(state[field]): return false
		if state.start<0. or state.last<state.start or state.last>hour+.00001: return false
		if state.has("flight_hour") or state.has("flight_seconds"):
			if key.get_slice("/",4)!="水鸟":return false
			for field in ["flight_hour","flight_seconds"]:
				if not state.get(field) is float or not is_finite(state[field]):return false
			if state.flight_hour<state.start or state.flight_hour>hour+.00001:return false
			if state.flight_seconds<0. or state.flight_seconds>(state.flight_hour-state.start)*3600.+1.:return false
		if state.fed_before < -1. or state.fed_before>state.start or absf(state.direction)!=1.: return false
	encounters = data.duplicate(true)
	return true
