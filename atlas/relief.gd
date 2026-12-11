extends RefCounted

# Geographic raster nodes span 73–133°E and 54–14°N, north at row zero.
const W := 421
const H := 241
const STEP := 0.4
const METRES_PER_UNIT := 620.0
const DEM_WIDTH := 3601
const DEM_HEIGHT := 2401
static var regional_heights := PackedByteArray()

var source_heights: PackedByteArray
var hydro: PackedByteArray
var world_heights: PackedByteArray
var heights := PackedFloat32Array()
var noise := FastNoiseLite.new()
var material := ShaderMaterial.new()

func idx(x: float, z: float) -> int:
	return clampi(roundi(z / STEP + 120), 0, H-1) * W + clampi(roundi(x / STEP + 210), 0, W-1)

func metres_at(x: float, z: float) -> float:
	return maxf(0.,signed_metres(x,z))

func road_metres_at(x: float, z: float) -> float:
	# Keep trade routes stable when the visual terrain uses a finer elevation grid.
	return maxf(0.,source_heights.decode_s16(2*idx(x,z)))

func signed_metres(x:float,z:float) -> float:
	# Scenario tools can supply only the overview raster without building the 3D mesh.
	if world_heights.is_empty() and not source_heights.is_empty():
		return float(source_heights.decode_s16(2*idx(x,z)))
	if absf(x)>=84. or absf(z)>=48.:
		return world_metres(x,z)
	# ETOPO1 has grid nodes at whole arc minutes and row zero at 54° north.
	var u := (x/2.8+30.)*60.
	var v := (z/2.4+20.)*60.
	var col := clampi(floori(u),0,DEM_WIDTH-2)
	var row := clampi(floori(v),0,DEM_HEIGHT-2)
	var north := 2*(row*DEM_WIDTH+col)
	var south := north+2*DEM_WIDTH
	var a := lerpf(regional_heights.decode_s16(north),regional_heights.decode_s16(north+2),u-col)
	var b := lerpf(regional_heights.decode_s16(south),regional_heights.decode_s16(south+2),u-col)
	var regional := lerpf(a,b,v-row)
	var edge := maxf(smoothstep(82.4,84.,absf(x)),smoothstep(46.4,48.,absf(z)))
	return lerpf(regional,world_metres(x,z),edge) if edge>0. else regional

func elevation(x: float, z: float) -> float:
	# Interpolate on the same diagonal as the terrain triangles.
	var u := clampf(x / STEP + 210, 0, W-1)
	var v := clampf(z / STEP + 120, 0, H-1)
	var i := mini(floori(u), W-2)
	var j := mini(floori(v), H-2)
	var k := j*W+i
	var a := u-i
	var b := v-j
	if a+b < 1.0:
		return heights[k] + a*(heights[k+1]-heights[k]) + b*(heights[k+W]-heights[k])
	return heights[k+W+1] + (1-a)*(heights[k+W]-heights[k+W+1]) + (1-b)*(heights[k+1]-heights[k+W+1])

func lonlat(lon: float, lat: float) -> Vector3:
	var x := (lon-103)*2.8
	var z := (34-lat)*2.4
	return Vector3(x,elevation(x,z),z)

func level_lakes() -> void:
	# Lake islands and disconnected basins stay separate. Use a robust median
	# shore elevation so a single steep shore pixel cannot tilt the water.
	var visited := PackedByteArray()
	visited.resize(W*H)
	for start in W*H:
		if visited[start] or hydro[start] != 3: continue
		var cells := PackedInt32Array([start])
		var samples := PackedFloat32Array()
		visited[start] = 1
		var cursor := 0
		while cursor < cells.size():
			var i := cells[cursor]
			cursor += 1
			samples.append(heights[i])
			for n in [i-W, i+W, i-1, i+1]:
				if n < 0 or n >= W*H or absi(n%W-i%W)>1: continue
				if hydro[n] == 3 and not visited[n]:
					visited[n]=1
					cells.append(n)
		samples.sort()
		var level := samples[samples.size() >> 1]
		for i in cells: heights[i]=level

func build(map_seed: int) -> ArrayMesh:
	hydro = FileAccess.get_file_as_bytes("res://atlas/hydro.bin")
	source_heights = FileAccess.get_file_as_bytes("res://atlas/elevation_i16.bin")
	if regional_heights.is_empty():
		var packed := FileAccess.get_file_as_bytes("res://atlas/regional_relief_1m.bin")
		regional_heights = packed.decompress(DEM_WIDTH*DEM_HEIGHT*2,FileAccess.COMPRESSION_DEFLATE)
	world_heights=FileAccess.get_file_as_bytes("res://atlas/world_heights_i16.bin")
	assert(regional_heights.size()==DEM_WIDTH*DEM_HEIGHT*2 and world_heights.size()==1080*540*2 and hydro.size()==W*H)
	noise.seed=map_seed
	noise.frequency=.12
	noise.fractal_octaves=3
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var bands := PackedVector2Array()
	var indices := PackedInt32Array()
	heights.resize(W*H)
	points.resize(W*H)
	normals.resize(W*H)
	bands.resize(W*H)
	indices.resize((W-1)*(H-1)*6)
	for k in W*H:
		var x := (k%W-210)*STEP
		var z := (floori(k/float(W))-120)*STEP
		var metre := signed_metres(x,z)
		var n := noise.get_noise_2d(x,z)
		# The seed adds small ridge variation without displacing major landforms.
		var ridge := smoothstep(250.,3300.,metre)
		var h := .09 + maxf(0,metre)/METRES_PER_UNIT + n*(.055+ridge*.55)
		if hydro[k] == 0: h=0
		if hydro[k] == 2: h=maxf(.055,h-.055)
		heights[k]=h
		bands[k]=Vector2(clampf(-metre/3000.,0.,1.),n*.5+.5)
	level_lakes()
	for j in H:
		for i in W:
			var k := j*W+i
			points[k]=Vector3((i-210)*STEP,heights[k],(j-120)*STEP)
			var west := heights[j*W+maxi(0,i-1)]
			var east := heights[j*W+mini(W-1,i+1)]
			var north := heights[maxi(0,j-1)*W+i]
			var south := heights[mini(H-1,j+1)*W+i]
			normals[k]=Vector3(west-east,2.*STEP,north-south).normalized()
			if i==W-1 or j==H-1: continue
			var q := (j*(W-1)+i)*6
			indices[q]=k
			indices[q+1]=k+1
			indices[q+2]=k+W
			indices[q+3]=k+1
			indices[q+4]=k+W+1
			indices[q+5]=k+W
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV2]=bands
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	material.shader=preload("res://atlas/land.gdshader")
	material.set_shader_parameter("waterways",preload("res://atlas/coasts_and_rivers.png"))
	material.set_shader_parameter("river_names",preload("res://atlas/major_rivers.png"))
	material.set_shader_parameter("world_surface",preload("res://atlas/planet_summer.jpg"))
	mesh.surface_set_material(0,material)
	add_surroundings(mesh,normals)
	return mesh

# The coarser exterior is scenery. Selection, weather and navigation keep
# their original geographic grid. Sample the same ETOPO data used inside it.
func world_metres(x:float,z:float)->float:
	var lon:=103.+x/2.8
	var lat:=fposmod(34.-z/2.4+90.,360.)-90.
	if lat>90.:
		lat=180.-lat
		lon+=180.
	var u:=fposmod((lon-20.1666667)*3.,1080.)
	var v:=clampf((lat+89.8333333)*3.,0.,539.)
	var col:=floori(u)
	var east:=(col+1)%1080
	var row:=floori(v)*1080
	var north:=mini(floori(v)+1,539)*1080
	var south_h:=lerpf(world_heights.decode_s16(2*(row+col)),world_heights.decode_s16(2*(row+east)),u-col)
	var north_h:=lerpf(world_heights.decode_s16(2*(north+col)),world_heights.decode_s16(2*(north+east)),u-col)
	return lerpf(south_h,north_h,v-floorf(v))

func add_surroundings(mesh:ArrayMesh,edge_normals:PackedVector3Array)->void:
	# Every vertex of the playable border is shared geometrically with the
	# first ring. Spacing grows towards the horizon, where detail is subpixel.
	var border:=PackedInt32Array()
	for i in W-1: border.append(i)
	for j in H-1: border.append(j*W+W-1)
	for i in range(W-1,0,-1): border.append((H-1)*W+i)
	for j in range(H-1,0,-1): border.append(j*W)
	var offsets:=PackedFloat32Array([0.])
	var gap:=.60
	while offsets[-1]<650.:
		offsets.append(offsets[-1]+gap)
		gap=minf(gap*1.16,3.5) if offsets[-1]<140. else gap*1.18
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var bands:=PackedVector2Array()
	var indices:=PackedInt32Array()
	var previous_start:=0
	var previous_count:=border.size()
	for distance in offsets:
		# Each stride divides both map edges. Wider rings can drop vertices
		# without moving a corner or opening a crack in the next strip.
		var stride:=1
		if distance>95.: stride=12
		elif distance>16.: stride=4
		elif distance>3.: stride=2
		var start:=points.size()
		for i in range(0,border.size(),stride):
			var node:=border[i]
			var x:=(node%W-210)*STEP*(1.+distance/84.)
			var z:=(floori(node/float(W))-120)*STEP*(1.+distance/48.)
			var metres:=world_metres(x,z)
			var level:=maxf(0.,metres)/METRES_PER_UNIT
			if metres>0.:
				level+=.09+noise.get_noise_2d(x,z)*(.055+.55*smoothstep(250.,3300.,metres))
			level*=1.-smoothstep(75.,195.,distance)
			level-=.0025*pow(maxf(0.,Vector2(x,z).length()-100.),2)
			points.append(Vector3(x,heights[node] if start==0 else level,z))
			bands.append(Vector2(clampf(-metres/3000.,0.,1.),0.))
			normals.append(edge_normals[node] if start==0 else Vector3.UP)
		var count:=points.size()-start
		if start>0:
			@warning_ignore("integer_division")
			var ratio:=previous_count/count
			for i in count:
				var first:=start+i
				var second:=start+(i+1)%count
				var tangent:=points[second]-points[start+posmod(i-1,count)]
				var radial:=points[first]-points[previous_start+i*ratio]
				normals[first]=tangent.cross(radial).normalized()
				for sub in ratio:
					indices.append(previous_start+i*ratio+sub)
					indices.append(first)
					indices.append(previous_start+(i*ratio+sub+1)%previous_count)
				indices.append(previous_start+((i+1)*ratio)%previous_count)
				indices.append(first)
				indices.append(second)
		previous_start=start
		previous_count=count
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV2]=bands
	arrays[Mesh.ARRAY_INDEX]=indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(1,material)


