extends RefCounted
## Game populations. Keep the legacy "鹿" field ID and its encounter schedule.
## Index order is shared by the near skin and the simplified far silhouette.
enum { SIKA, ROE, RED }
const LABEL := ["梅花鹿","狍","马鹿"]
const SCALE := [1.,.72,1.23]
const ALERT := [13.,16.,14.5]
const DELAY := [.13,.065,.18]
const ACCEL := [11.,14.,9.]
const BURST := [5.1,5.7,5.45]
const TINT := [Vector3.ONE,Vector3(.89,1.06,1.20),Vector3(.85,.88,.94)]

# Game tuning. The western grazing belt includes the two Hexi settlements.
# Match the map coordinates even when a town occupies an irrigated plain.
const SPRINT := [8.1,8.55,7.85]
const STAMINA := [1.,.82,1.16]
static func at(latitude:float,biome:String,longitude:=112.) -> int:
	if biome=="steppe" or (longitude<=106. and latitude>=36.): return RED
	if latitude>=41.: return ROE
	return SIKA

static func settlement(town:String) -> int:
	for city in preload("res://atlas/settlement_catalog.gd").CITIES:
		if city[0]==town: return at(city[2],"",city[1])
	return SIKA

static func tracking_name(member:Dictionary,index:int) -> String:
	var place:="门外" if member.home.x>0 else "林缘"
	var young:="（幼年）" if member.stage=="幼年" else ""
	return "%s%s %d 号%s" % [place,LABEL[member.rig.cervid],index+1,young]
