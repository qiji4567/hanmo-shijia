extends Node3D

# The overview preserves regional cover at map scale. A point inspection always
# samples the metre-scale land model, including small forest clearings and shores.
const Land = preload("res://atlas/country_land.gd")
const COLORS = {
	"plain": Color("#b4bd72"), "woodland": Color("#408261"),
	"steppe": Color("#94b84e"),
	"highland": Color("#a89aac"), "arid": Color("#d9a158"),
	"shore": Color("#66bdb0"), "water": Color("#4486a6")
}
const LABELS = {
	"plain":"平原田野", "woodland":"林地", "highland":"高山",
	"steppe":"草原",
	"arid":"旱地", "shore":"水岸", "water":"水域"
}
const WIDTH := 420
const HEIGHT := 240

var landscape = Land.new()
var stations = preload("res://atlas/field_sites.gd").new()
var texture:ImageTexture
var current_seed:int
var source

func _init() -> void:
	add_child(landscape)
	add_child(stations)

func sample(p:Vector2) -> String:
	var local:Vector2 = landscape.from_map(p)
	return landscape.habitat_at(local.x,local.y)

func build(relief,seed_value:int) -> void:
	if texture == null or current_seed != seed_value or relief != source:
		current_seed = seed_value
		source = relief
		landscape.setup(relief,Vector2.ZERO,seed_value)
		var pixels := Image.create_empty(WIDTH,HEIGHT,false,Image.FORMAT_RGB8)
		var woodland := PackedByteArray()
		woodland.resize(WIDTH*HEIGHT)
		for y in HEIGHT:
			for x in WIDTH:
				var p := Vector2((x+.5)*168./WIDTH-84., (y+.5)*96./HEIGHT-48.)
				var biome := sample(p)
				# Render water from the finer hydrography texture so rivers much
				# narrower than a land-cover pixel retain their actual course.
				if biome in ["water","shore"]: biome = "plain"
				woodland[y*WIDTH+x] = 1 if biome == "woodland" else (0 if biome == "plain" else 2)
				pixels.set_pixel(x,y,COLORS[biome])
		# Summarize the local mosaic of pasture and woodland at this resolution.
		# Mountain, desert and water boundaries still follow their own layers.
		for y in range(1,HEIGHT-1):
			for x in range(1,WIDTH-1):
				if woodland[y*WIDTH+x] == 2: continue
				var trees := 0
				var count := 0
				for row in [-WIDTH,0,WIDTH]:
					for col in [-1,0,1]:
						var kind := woodland[y*WIDTH+x+row+col]
						if kind == 2: continue
						trees += kind
						count += 1
				var share := smoothstep(.19,.72,float(trees)/count)
				pixels.set_pixel(x,y,COLORS.plain.lerp(COLORS.woodland,share))
		pixels.generate_mipmaps()
		texture = ImageTexture.create_from_image(pixels)
	# Terrain regeneration may replace the material without changing the seed.
	relief.material.set_shader_parameter("habitat_map",texture)
	relief.material.set_shader_parameter("shore_key",COLORS.shore)
	relief.material.set_shader_parameter("water_key",COLORS.water)
