extends Node3D

# Individual crowns, rocks and animals occupy much less than a pixel on this
# geographic map. Represent woodland as an area fraction; metre-scale scenery
# belongs in the local view.
const Relief = preload("res://atlas/relief.gd")
const COVER_SIZE := Vector2i(Relief.W, Relief.H)
const SPAN := Vector2(168.0, 96.0)
const LEAF := [Color("#75a85a"),Color("#386941"),Color("#ba783d"),Color("#afbdad")]
const RegionalClimate = preload("res://atlas/seasonal_climate.gd")

var town_centres: Array = []
var canopy: ShaderMaterial
var flowers := Node3D.new()

func build(relief, map_seed: int) -> void:
	canopy = relief.material
	var groves := FastNoiseLite.new()
	groves.seed = map_seed + 173
	groves.frequency = 0.17
	groves.fractal_octaves = 3
	var pixels := PackedByteArray()
	pixels.resize(COVER_SIZE.x * COVER_SIZE.y * 3)
	for row in COVER_SIZE.y:
		var z := (row / float(COVER_SIZE.y - 1) - 0.5) * SPAN.y
		for col in COVER_SIZE.x:
			var x := (col / float(COVER_SIZE.x - 1) - 0.5) * SPAN.x
			var cell:=row*COVER_SIZE.x+col
			if relief.hydro[cell] != 1:
				continue
			var metres: float = relief.metres_at(x,z)
			var south := smoothstep(-27.0, 28.0, z)
			var east := smoothstep(-55.0, 25.0, x)
			var moist := 0.20 + east * 0.39 + south * 0.22
			# Broad river corridors support a ribbon of greener banks even
			# through relatively dry plains. Sea pixels do not count.
			if col>0 and col<COVER_SIZE.x-1 and row>0 and row<COVER_SIZE.y-1:
				if relief.hydro[cell-1]>=2 or relief.hydro[cell+1]>=2 or relief.hydro[cell-COVER_SIZE.x]>=2 or relief.hydro[cell+COVER_SIZE.x]>=2:
					moist+=.10
			var treeline := lerpf(2000.0, 4050.0, south)
			var alpine := smoothstep(treeline - 650.0, treeline + 150.0, metres)
			var texture_noise := groves.get_noise_2d(x,z) * 0.34
			var cover := smoothstep(0.27, 0.80, moist + texture_noise) * (1.0 - alpine)
			var evergreen := clampf(0.16 + 0.56 * smoothstep(600.0, 2300.0, metres)
				+ 0.30 * (1.0 - south) + 0.28 * smoothstep(0.80, 1.0, south), 0.0, 1.0)
			var winter_mean := RegionalClimate.winter_mean(34.0-z/2.4,metres)
			var offset := 3 * cell
			pixels[offset] = roundi(255.0 * cover)
			pixels[offset+1] = roundi(255.0 * evergreen)
			pixels[offset+2] = roundi(255.0 * smoothstep(7.0,12.0,winter_mean))
	var cover_image := Image.create_from_data(COVER_SIZE.x, COVER_SIZE.y, false, Image.FORMAT_RGB8, pixels)
	cover_image.generate_mipmaps()
	canopy.set_shader_parameter("forest_cover",ImageTexture.create_from_image(cover_image))
	add_child(flowers)

func apply_season(season: int) -> void:
	canopy.set_shader_parameter("tint",LEAF[season])

func animate(_elapsed: float, _delta: float, _storm: float) -> void:
	# The atlas only renders vegetation cover; weather animation is in the terrain shader.
	pass
