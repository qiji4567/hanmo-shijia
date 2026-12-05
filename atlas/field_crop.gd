extends RefCounted

const STAGES := ["fallow", "sown", "growing", "heading", "ripe", "stubble"]
const DEFAULT := {"crop":"粟", "stage":"growing", "water":0.35, "channel":0.35, "lost":false}

static func state(farm: Dictionary) -> Dictionary:
	var stage: String = farm.get("stage","fallow")
	var water := clampf(farm.get("water",0.),0.,1.)
	return {"crop":"稻" if farm.get("crop") == "稻" else "粟",
		"stage":stage if stage in STAGES else "fallow", "water":water,
		"channel":clampf(farm.get("channel",water),0.,1.),
		"weeding_due":farm.get("weeding_due",false),
		"lost":farm.get("lost",false) or farm.get("label","") == "禾苗尽损"}

static func set_material(material: ShaderMaterial, farm: Dictionary) -> void:
	material.set_shader_parameter("crop_stage", STAGES.find(farm.stage))
	material.set_shader_parameter("rice", farm.crop == "稻")
	material.set_shader_parameter("field_water", farm.water)

static func register(plants, points: PackedVector3Array, farm: Dictionary) -> void:
	plants.plants.erase("粟")
	plants.plants.erase("稻")
	if farm.stage not in ["fallow","stubble"] and not points.is_empty():
		plants.plants[farm.crop] = points

static func describe(farm: Dictionary) -> String:
	var rice: bool = farm.crop == "稻"
	match farm.stage:
		"fallow": return "禾苗尽损，垄间已空" if farm.get("lost",false) else "田垄空着，尚无青苗"
		"sown": return "秧苗初青" if rice else "播下的粟种开始出苗"
		"growing":
			if rice: return "稻株分蘖，丛间见水" if farm.water > .48 else "稻株分蘖"
			return "青粟沿垄拔节"
		"heading": return "稻穗抽出，籽粒渐满" if rice else "青穗结籽，逐渐灌浆"
		"ripe": return "稻穗金黄，垂向田埂" if rice else "谷穗沉黄，等候收割"
	return "收割后留下短茬"

static func work(farm: Dictionary) -> String:
	if farm.stage in ["growing","heading"] and farm.get("weeding_due",false): return "沿垄除草"
	match farm.stage:
		"fallow": return "整地备耕"
		"sown": return "巡看出苗"
		"growing","heading": return "巡渠看水" if farm.water >= .5 else "疏沟引水"
		"ripe": return "收割"
	return "收拾田茬"

# A household's field day in local solar time, shared by its ledger and actors.
static func field_phase(hour: float, season: int, stage: String, weather: Dictionary) -> String:
	if hour < 5.5 or hour >= 20.: return "sleep"
	if hour < 6. or hour >= 17.5: return "yard"
	if (season == 3 and stage in ["fallow","stubble"]) or weather.get("kind",0) == 4 or float(weather.get("precip",0.)) >= .60:
		return "shelter"
	if hour < 6.5: return "outward"
	if hour >= 17.: return "homeward"
	if hour >= 12. and hour < 13.: return "meal"
	return "field"

static func shift_note(phase: String, field_task: String) -> String:
	match phase:
		"sleep": return "在屋里安睡"
		"yard": return "在自家院中料理农具"
		"shelter": return "留在檐下修整农具"
		"outward": return "扛农具从家出发，沿田埂下田"
		"homeward": return "收工，沿田埂回家"
		"meal": return "在田埂歇晌吃饭"
	return field_task

static func annotate(record: Dictionary, farm: Dictionary) -> void:
	record.farm_stage = farm.stage
	record.activity = describe(farm)
