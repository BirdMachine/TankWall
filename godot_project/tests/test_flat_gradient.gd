extends SceneTree
const State = preload("res://scripts/PetState.gd")
const PATH := "user://flat-gradient-test.json"
var failures := 0
func _initialize(): call_deferred("run")
func check(ok:bool, what:String):
	if not ok: failures+=1; push_error(what)
func run():
	var state = State.new()
	state.from_data({"version":1,"pet_name":"Pearl","bond":42,"backwall":"184152ff"}, Time.get_unix_time_from_system())
	check(state.tank_backwall=="184152ff" and state.backwall=="184152ff","Legacy wall migration failed")
	state.save_to(PATH)
	var main = load("res://scenes/Main.tscn").instantiate()
	main.companion_save_path=PATH
	root.add_child(main)
	await process_frame
	await process_frame
	var original = main.fish_nodes[0]
	var hud = main.get_node("AeroHUD")
	hud._show_world()
	var button = hud.modal_body.find_child("choice_gradient",true,false)
	check(button!=null,"Gradient not available from real HUD")
	if button: button.pressed.emit()
	check(main.care.state.backdrop_kind=="gradient","Gradient choice not applied")
	main.set_gradient_preset("Cherry dusk")
	check(main.backdrop.gradient_field.visible and not main.backdrop.picture.visible,"Gradient did not replace image")
	check(main.get_node("WorldEnvironment").environment.background_mode==Environment.BG_CANVAS,"Gradient canvas isn't active")
	main.set_gradient_colour("gradient_top",Color("ffeeaa"))
	main.set_gradient_shape("halo")
	var old_colour: String = main.care.state.backwall
	main.set_view_mode("tank")
	check(not main.backdrop.gradient_field.visible and main.tank_room.visible,"Flat gradient leaked into tank")
	main.set_backwall(Color("338866"))
	check(main.care.state.backwall==old_colour and main.care.state.tank_backwall=="338866ff","Tank modified flat colour")
	main.set_view_mode("showcase")
	check(main.backdrop.gradient_field.visible and main.care.state.gradient_top=="ffeeaaff","Return to flat lost gradient")
	main.set_camera_view("pond")
	check(main.fish_nodes[0]==original and main.backdrop.gradient_field.visible,"Overhead changed resident or backdrop")
	main.care._process(0.6)
	var before:=FileAccess.get_file_as_string(PATH)
	var wallpaper=load("res://scenes/Main.tscn").instantiate()
	wallpaper.companion_save_path=PATH
	wallpaper.wallpaper_mode_override=true
	root.add_child(wallpaper)
	await process_frame
	check(wallpaper.backdrop.gradient_field.visible and wallpaper.care.state.gradient_shape=="halo","Wallpaper didn't load gradient")
	check(wallpaper.care.state.gradient_top=="ffeeaaff" and wallpaper.care.state.tank_backwall=="338866ff","Wallpaper lost preferences")
	check(FileAccess.get_file_as_string(PATH)==before,"Wallpaper overwrote save")
	check(wallpaper.care.state.bond==42,"Background altered bond")
	main.set_backdrop_kind("solid")
	main.care._process(.6)
	wallpaper.care.reload_from_disk()
	check(not wallpaper.backdrop.gradient_field.visible and wallpaper.get_node("WorldEnvironment").environment.background_mode==Environment.BG_COLOR,"Wallpaper didn't return to solid")
	wallpaper.free()
	main.free()
	for ending in ["",".bak",".tmp"]:
		if FileAccess.file_exists(PATH+ending): DirAccess.remove_absolute(PATH+ending)
	print("Gradient/Flat separation, HUD, camera, private save migration and wallpaper reload: failures=", failures)
	quit(1 if failures else 0)
