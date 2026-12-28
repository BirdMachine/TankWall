extends SceneTree
const Iris=preload("res://scripts/IrisStyle.gd")
const State=preload("res://scripts/PetState.gd")
const Adapter=preload("res://scripts/GusaiRigAdapter.gd")
const SAVE="user://iris-style-test.json"
var failures=0
func _initialize():call_deferred("run")
func check(ok:bool,why:String):
	if not ok:failures+=1;push_error(why)
func examine(rig,amount:float,colour:Color):
	var eye_count=0
	var body_count=0
	for m in rig.materials:
		if m.get_meta("eye",false):
			eye_count+=1
			check(is_equal_approx(float(m.get_shader_parameter("iris_amount")),amount),"Eye material didn't get pigment amount")
			check(m.get_shader_parameter("iris_colour").is_equal_approx(colour),"Eye material didn't get pigment")
		else:
			body_count+=1
			var value=m.get_shader_parameter("iris_amount")
			check(value==null or is_zero_approx(float(value)),"Iris pigment leaked into body")
	check(eye_count==2 and body_count>0,"Eye/body mesh classification wrong")
func run():
	check(Iris.mask(Vector2(.727,.288))<.001 and Iris.mask(Vector2(.322,.705))<.001,"Pupil not protected")
	check(Iris.mask(Vector2(.92,.288))>.9 and Iris.mask(Vector2(.52,.705))>.9,"Iris ring not selected")
	check(Iris.mask(Vector2(.01,.01))<.001,"Non-iris texture not protected")
	check(is_equal_approx(Iris.mask(Vector2(.92,-.712)),Iris.mask(Vector2(.92,.288))),"Wrapped UV not stable")
	var state=State.new()
	state.from_data({"version":1,"pet_name":"Pearl","bond":42},Time.get_unix_time_from_system())
	check(state.iris_amount==0.0,"Retroactively tinted old pet")
	state.from_data({"version":1,"iris_amount":99,"iris_colour":"invalid","pet_name":"Pearl","bond":42},Time.get_unix_time_from_system())
	check(state.iris_amount==1.0 and state.iris_colour=="e4e8d0ff","Invalid iris style not sanitized")
	state.iris_amount=0.0
	state.model_variant=0
	state.save_to(SAVE)
	var main=load("res://scenes/Main.tscn").instantiate()
	main.companion_save_path=SAVE
	root.add_child(main)
	await process_frame
	await process_frame
	for v in 2:
		if not Adapter.available(v):continue
		main.set_model_variant(v)
		main.set_iris_preset("Jackdaw")
		examine(main.fish_nodes[0].rig_adapter,.92,Color("e4e8d0"))
		main.set_iris_colour(Color("b4e5f3"))
		main.set_iris_amount(.65)
		main.set_eye_scale(1.24)
		main.choose_palette("Ember")
		examine(main.fish_nodes[0].rig_adapter,.65,Color("b4e5f3"))
		check(is_equal_approx(main.fish_nodes[0].rig_adapter.eye_scale,1.24),"Morph limit unexpectedly clipped")
	if Adapter.available():
		var hud=main.get_node("AeroHUD")
		hud._show_fish()
		var ctl=hud.modal_body.find_child("iris_amount",true,false)
		check(ctl!=null,"Missing UI iris amount")
		if ctl:ctl.value=.8
		examine(main.fish_nodes[0].rig_adapter,.8,Color("b4e5f3"))
		main.care._process(.6)
		var before=FileAccess.get_file_as_string(SAVE)
		var wp=load("res://scenes/Main.tscn").instantiate()
		wp.companion_save_path=SAVE
		wp.wallpaper_mode_override=true
		root.add_child(wp)
		await process_frame
		examine(wp.fish_nodes[0].rig_adapter,.8,Color("b4e5f3"))
		check(before==FileAccess.get_file_as_string(SAVE),"Wallpaper modified save")
		main.set_iris_preset("Original")
		main.care._process(.6)
		wp.care.reload_from_disk()
		examine(wp.fish_nodes[0].rig_adapter,0,Color("b4e5f3"))
		wp.free()
	main.free()
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(SAVE+suffix):DirAccess.remove_absolute(SAVE+suffix)
	print("Iris UV masks, pupil guard, original defaults, isolated eye materials, palette, both variants, wallpaper and HUD; failures=",failures)
	quit(1 if failures else 0)
