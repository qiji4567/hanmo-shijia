extends RefCounted

const Places = preload("res://atlas/settlement_catalog.gd")
const Layout = preload("res://atlas/city_layout.gd")

# Registered population. Visible street actors stay on a separate near-scene budget.
const PEOPLE := [860, 2400, 18000, 420000, 2600000, 9800000, 80000000]
const HOUSEHOLDS := [186, 420, 3100, 78000, 460000, 1700000, 14200000]
# Administrative jurisdiction in km². The nation tops out at one million.
# Capital, province, commandery, county, town, township and village then step down.
const NATION_KM2 := 1000000.
const REALM_KM2 := [32000., 52000., 85000., 140000., 230000., 380000., 620000.]
const REALM_BAND := 0.06
const NATION_ASPECT := 1.20

static func people_at(rank:int) -> int:
	return PEOPLE[clampi(rank, Places.Rank.VILLAGE, Places.Rank.CAPITAL)]

static func households_at(rank:int) -> int:
	return HOUSEHOLDS[clampi(rank, Places.Rank.VILLAGE, Places.Rank.CAPITAL)]

static func realm_factor(place_name:String) -> float:
	if place_name.is_empty() or place_name == "洛阳":
		return 1.0
	var unit := float(hash(place_name) & 0x7fffffff) / 2147483647.0
	return lerpf(1.0 - REALM_BAND, 1.0 + REALM_BAND, unit)

static func nation_km2() -> float:
	return NATION_KM2

static func nation_span_km() -> Vector2:
	var depth := sqrt(NATION_KM2 / NATION_ASPECT)
	return Vector2(NATION_KM2 / depth, depth)

static func nation_title(place_name:String="") -> String:
	if place_name.is_empty():
		return "汉"
	for place in Places.CITIES:
		if place[0] == place_name:
			return "汉"
	return "本境"

static func realm_title(cities:Array) -> String:
	for city in cities:
		for place in Places.CITIES:
			if place[0] == str(city[0]):
				return "汉"
	return "本境"

static func nation_caption(place_name:String="", title:String="") -> String:
	var span := nation_span_km()
	if title.is_empty():
		title = nation_title(place_name)
	return "国家 · %s　东西 %.0f 公里 × 南北 %.0f 公里　·　%s" % [
		title, span.x, span.y, format_realm(NATION_KM2)]

static func realm_km2(rank:int, place_name:String="") -> float:
	rank = clampi(rank, Places.Rank.VILLAGE, Places.Rank.CAPITAL)
	return REALM_KM2[rank] * realm_factor(place_name)

static func realm_span_km(rank:int, place_name:String="") -> Vector2:
	rank = clampi(rank, Places.Rank.VILLAGE, Places.Rank.CAPITAL)
	var area := realm_km2(rank, place_name)
	var aspect:float = Layout.WIDTH[rank] / Layout.DEPTH[rank]
	var depth := sqrt(area / aspect)
	return Vector2(area / depth, depth)

static func format_realm(km2:float) -> String:
	if km2 >= 1000000.0:
		return "%.2f 百万平方公里" % (km2 / 1000000.0)
	if km2 >= 10000.0:
		return "%.1f 万平方公里" % (km2 / 10000.0)
	return "%.0f 平方公里" % km2

static func meal_name(hour:float) -> String:
	var h := fposmod(hour, 24.0)
	if h >= 6.4 and h < 8.2: return "早饭"
	if h >= 11.4 and h < 13.2: return "午饭"
	if h >= 17.3 and h < 19.2: return "晚饭"
	return ""

static func eating(hour:float) -> bool:
	return not meal_name(hour).is_empty()

static func caption(rank:int, hour:float, place_name:String="") -> String:
	var meal := meal_name(hour)
	var text := "在籍 %s 人 · %s 户 · 辖区 %s · %s" % [
		format_count(people_at(rank)), format_count(households_at(rank)),
		format_realm(realm_km2(rank, place_name)), nation_caption(place_name)]
	if not meal.is_empty():
		text += " · 正在用" + meal
	return text

static func format_count(value:int) -> String:
	if value >= 100000000:
		return "%.1f 亿" % (float(value) / 100000000.0)
	if value >= 10000:
		return "%.0f 万" % (float(value) / 10000.0)
	return str(value)
