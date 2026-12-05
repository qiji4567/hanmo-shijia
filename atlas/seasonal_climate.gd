extends RefCounted

# The calendar is shared. Dormancy follows the usual local winter rather than
# an afternoon reading, so a passing front cannot strip or regrow a forest.
const SEASON_TEMP := [0.0, 9.0, 1.0, -11.0]
const GRASS_DORMANCY := [0.0, 0.0, 0.55, 1.0]

static func sea_level_mean(map_z: float, season: int) -> float:
	var south := smoothstep(-38.0, 37.0, map_z)
	return 13.0 + map_z * 0.26 + SEASON_TEMP[season] * (1.15 - 0.50 * south)

static func winter_mean(latitude: float, altitude_m: float) -> float:
	return sea_level_mean((34.0 - latitude) * 2.4, 3) - maxf(0.0, altitude_m) * 0.006

static func winter_zone(mean_temp: float) -> String:
	if mean_temp >= 10.0: return "warm"
	if mean_temp > 0.0: return "cool"
	return "cold"

static func zone(latitude: float, altitude_m: float) -> String:
	return winter_zone(winter_mean(latitude, altitude_m))

static func season_label(season: int, local_zone: String) -> String:
	if season == 3:
		match local_zone:
			"warm": return "暖地凉季"
			"cool": return "凉冬"
			_: return "寒冬"
	return ["春", "夏", "秋"][season]

static func label(season: int, latitude: float, altitude_m: float) -> String:
	return season_label(season, zone(latitude, altitude_m))

static func calendar_caption(calendar: String, weather: Dictionary) -> String:
	var local: String = weather.get("season_label", calendar)
	return "冬 · " + local if calendar == "冬" and local != calendar else calendar

static func foliage_season(season: int, local_zone: String) -> int:
	if local_zone == "warm" and season >= 2:
		return 1 if season == 2 else 0
	return season
