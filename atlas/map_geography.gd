extends RefCounted

# The playable raster includes its boundary nodes and excludes the scenic horizon.
const WEST := 73.0
const EAST := 133.0
const SOUTH := 14.0
const NORTH := 54.0
const EARTH_RADIUS_KM := 6371.0
const METRES_PER_DEGREE := TAU * EARTH_RADIUS_KM * 1000.0 / 360.0
const CLOCK_LONGITUDE := 112.29 # The village register opens at 10:00 in Liuxi.

static func longitude(x: float) -> float:
	return 103.0 + x / 2.8

static func local_hour(absolute_hour: float, longitude_deg: float) -> float:
	return fposmod(absolute_hour + (longitude_deg - CLOCK_LONGITUDE) / 15.0, 24.0)

static func band_km2(width_deg: float, south: float, north: float) -> float:
	return EARTH_RADIUS_KM * EARTH_RADIUS_KM * deg_to_rad(width_deg) * (sin(deg_to_rad(north)) - sin(deg_to_rad(south)))

static func coverage(hydro: PackedByteArray, columns: int, rows: int) -> Dictionary:
	# Each sampled node represents the half-cell on either side. Border nodes
	# are clipped to the frame. Rivers and lakes are counted on the inland side.
	var sea := 0.0
	var latitude_step := (NORTH - SOUTH) / (rows - 1)
	var longitude_step := (EAST - WEST) / (columns - 1)
	for row in rows:
		var latitude := NORTH - row * latitude_step
		var cell_area := band_km2(longitude_step, maxf(SOUTH,latitude - latitude_step * 0.5), minf(NORTH,latitude + latitude_step * 0.5))
		var sea_cells := 0.0
		for col in columns:
			if hydro[row * columns + col] == 0:
				sea_cells += 0.5 if col == 0 or col == columns - 1 else 1.0
		sea += cell_area * sea_cells
	var total := band_km2(EAST - WEST, SOUTH, NORTH)
	return {"total":total, "inland":total - sea, "sea":sea}
