extends SceneTree

# godot --headless --script res://tools/bake_stars.gd -- path/to/hygdata_v40.csv
# Source and derived image are credited in THIRD_PARTY.md.
const WIDTH := 3072
const HEIGHT := WIDTH / 2
const LIMIT_MAG := 6.0
const OUTPUT := "res://atlas/surfaces/hyg_stars.png"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var file := FileAccess.open(args[0],FileAccess.READ) if args.size()==1 else null
	if not file:
		printerr("Expected the path to the uncompressed HYG v4.0 CSV.")
		quit(1)
		return
	var fields := file.get_csv_line()
	var id := fields.find("id")
	var ra := fields.find("ra")
	var dec := fields.find("dec")
	var mag := fields.find("mag")
	var ci := fields.find("ci")
	if mini(mini(id,ra),mini(dec,mini(mag,ci))) < 0:
		printerr("Missing HYG columns.")
		quit(1)
		return
	var image := Image.create_empty(WIDTH,HEIGHT,false,Image.FORMAT_RGB8)
	var count := 0
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() != fields.size() or row[id]=="0" or row[mag].is_empty(): continue
		var magnitude := row[mag].to_float()
		if magnitude > LIMIT_MAG: continue
		var bv := row[ci].to_float() if not row[ci].is_empty() else 0.5
		draw_star(image,row[ra].to_float(),row[dec].to_float(),magnitude,bv)
		count += 1
	var error := image.save_png(OUTPUT)
	print("Mapped %d HYG stars to %s (%s)" % [count,OUTPUT,error_string(error)])
	quit(0 if error == OK else 1)

func draw_star(image:Image,ra_hours:float,dec_degrees:float,mag:float,bv:float) -> void:
	# Atlas coordinates match the inverse horizontal-to-equatorial sky transform.
	var x := fposmod(ra_hours/24.0 + 0.5,1.0)*WIDTH - 0.5
	var y := (dec_degrees/180.0 + 0.5)*HEIGHT - 0.5
	var sigma := (0.074+0.06*clampf((4.0-mag)/5.0,0,1))*WIDTH/360.0
	var amplitude := clampf(2.8*pow(10.0,-0.205*mag),0.08,1.7)
	var white := Color(1.0,0.965,0.94)
	var tint := Color(0.69,0.80,1.0).lerp(white,smoothstep(-0.32,0.55,bv))
	tint = tint.lerp(Color(1.0,0.74,0.49),smoothstep(0.55,1.9,bv))
	# Project a circular angular footprint onto each latitude row. In these
	# small caps the spherical distance is well approximated by a tangent plane.
	var dec := deg_to_rad(dec_degrees)
	for py in range(maxi(0,floori(y-4*sigma)),mini(HEIGHT,ceili(y+4*sigma)+1)):
		var row_dec := ((py+0.5)/HEIGHT-0.5)*PI
		var stretch := maxf(0.0001,sqrt(maxf(0.0,cos(dec)*cos(row_dec))))
		var dx_max := minf(WIDTH*0.5,4*sigma/stretch)
		for px in range(floori(x-dx_max),ceili(x+dx_max)+1):
			var r2 := Vector2((px-x)*stretch,py-y).length_squared()/(sigma*sigma)
			var strength := amplitude*exp(-0.5*r2)
			if strength < 0.002: continue
			var sx := posmod(px,WIDTH)
			image.set_pixel(sx,py,image.get_pixel(sx,py)+tint*strength)
