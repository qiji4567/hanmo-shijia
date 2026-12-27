extends SceneTree
## Godot movie writer: --fixed-fps 24 --write-movie /tmp/streets.avi --script tools/streets_reel.gd -- --reel
const Catalog=preload("res://atlas/settlement_catalog.gd")
const Stage=preload("res://luoyang/market.tscn")
const CUTS=[["洛阳",96,0],["洛阳",84,1],["柳溪村",90,2],["武威",72,3],["成都",72,4],["洛阳",78,5]]
var scene
var step=0
var tick=0
var tag:Label

func _initialize():
	call_deferred("start")

func start():
	tag=Label.new()
	var font=SystemFont.new()
	font.font_names=["Songti SC","STSong"]
	tag.add_theme_font_override("font",font)
	tag.add_theme_font_size_override("font_size",26)
	tag.add_theme_color_override("font_color",Color("ffebbd"))
	tag.add_theme_color_override("font_shadow_color",Color("1d120d"))
	tag.add_theme_constant_override("shadow_outline_size",6)
	tag.position=Vector2(40,663)
	root.add_child(tag)
	run_cut()

func run_cut():
	var cut=CUTS[step]
	if scene!=null: scene.free()
	scene=Stage.instantiate()
	scene.setup(cut[0],Catalog.tier(cut[0]),190)
	root.add_child(scene)
	scene.portrait_mode=cut[2]==1
	scene.set_process(false)
	tag.text=cut[0]+"  ·  "+scene.street_title
	tick=0

func _process(_dt):
	if scene==null:return false
	var cut=CUTS[step]
	var u=float(tick)/cut[1]
	var cam=scene.cam
	var t=float(tick)/24.
	match cut[2]:
		0:
			cam.position=Vector3(-.19+.32*u,1.44,11.17-2.56*u)
			cam.rotation=Vector3(.108,-.01,0)
		1:
			var pos=scene.walkers[3][0].position
			cam.position=pos+Vector3(-.63+.92*u,1.485,1.85-.49*u)
			cam.look_at(pos+Vector3(0,1.255,0))
			cam.fov=44.
		2:
			cam.position=Vector3(.02,1.57,10.-2.5*u)
			cam.rotation=Vector3(.076,.091*sin(PI*u),0.)
		3:
			cam.position=Vector3(-.5,1.54,9.8-2.4*u)
			cam.rotation=Vector3(.079,.193-.28*u,0)
		4:
			cam.position=Vector3(.37,1.54,6.4-1.53*u)
			cam.rotation=Vector3(.05,-.61+.46*u,0)
		5:
			cam.position=Vector3(-.36,1.54,-15.-3.8*u)
			cam.rotation=Vector3(.224+.146*u,-.024,0)
	scene._process(1./24.)
	tick+=1
	if tick>=cut[1]:
		step+=1
		if step>=CUTS.size():return true
		call_deferred("run_cut")
	return false
