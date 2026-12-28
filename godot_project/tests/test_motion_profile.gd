extends SceneTree
const State = preload("res://scripts/PetState.gd")
const Adapter = preload("res://scripts/GusaiRigAdapter.gd")
const SAVE := "user://motion-profile-test.json"
var failures := 0
func _initialize(): call_deferred("run")
func check(ok: bool, text: String):
	if not ok:
		failures += 1
		push_error(text)
func run():
	var state = State.new()
	state.from_data({"version":1,"pet_name":"Pearl","bond":42,"model_variant":0,"motion_profile":"invalid","wallpaper_rate":"invalid"},Time.get_unix_time_from_system())
	check(state.motion_profile=="classic" and state.wallpaper_rate=="balanced","Older or invalid choices must remain safe defaults")
	state.save_to(SAVE)
	var main = load("res://scenes/Main.tscn").instantiate()
	main.companion_save_path = SAVE
	root.add_child(main)
	await process_frame
	await process_frame
	var hud = main.get_node("AeroHUD")
	if Adapter.available():
		hud._show_motion()
		var option = hud.modal_body.find_child("choice_fluid",true,false)
		check(option!=null, "Fluid mode absent from actual HUD")
		if option: option.pressed.emit()
		check(main.care.state.motion_profile=="fluid", "HUD didn't select fluid")
		check(main.fish_nodes[0].whole_fish_study and main.fish_nodes[0].rig_adapter.study_fin_intent.feathered_pectorals,"Actual fish didn't use study D")
		check(main.fish_nodes[0].rig_adapter.study_fin_intent.wing_chains.size()==2, "Each pectoral needs its own ray")
	hud._show_world()
	var before_fish = main.fish_nodes[0]
	var before_bounds: Vector3 = before_fish.swim_bounds_min
	var pond = hud.modal_body.find_child("choice_pond",true,false)
	check(pond!=null,"Pond viewpoint absent from HUD")
	if pond: pond.pressed.emit()
	check(main.care.state.camera_view=="pond" and root.get_camera_3d()==main.pond_camera,"Pond camera didn't become active")
	check(main.fish_nodes[0]==before_fish and before_fish.swim_bounds_min.is_equal_approx(before_bounds),"Camera change recreated fish or changed swimming bounds")
	var point = main._screen_to_fish_plane(root.get_visible_rect().size*0.5,before_fish.position)
	check(point is Vector3 and is_equal_approx(point.y,before_fish.position.y),"Overhead touch didn't preserve fish depth")
	hud._show_looks()
	hud.modal.hide()
	check(root.get_camera_3d()==main.pond_camera,"Palette preview didn't restore selected pond camera")
	hud._show_world()
	var display = hud.modal_body.find_child("choice_display",true,false)
	check(display!=null,"Display target absent from actual HUD")
	if display: display.pressed.emit()
	check(main.care.state.wallpaper_rate=="display","HUD didn't select display target")
	main.care._process(0.6)
	var original := FileAccess.get_file_as_string(SAVE)
	var wp = load("res://scenes/Main.tscn").instantiate()
	wp.wallpaper_mode_override = true
	wp.companion_save_path = SAVE
	root.add_child(wp)
	await process_frame
	check(wp.care.read_only and wp.get_node_or_null("AeroHUD")==null,"Wallpaper leaked foreground care UI")
	check(wp.care.state.camera_view=="pond" and wp.active_scene_camera()==wp.pond_camera,"Wallpaper lost pond camera preference")
	check(wp.care.state.wallpaper_rate=="display" and Engine.max_fps>0 and Engine.physics_ticks_per_second>=Engine.max_fps,"Wallpaper didn't request display-rate movement")
	if Adapter.available():
		check(wp.fish_nodes[0].whole_fish_study,"Wallpaper didn't load experimental motion")
	check(FileAccess.get_file_as_string(SAVE)==original,"Wallpaper overwrote care save")
	var old = State.new()
	old.load_from(SAVE,Time.get_unix_time_from_system())
	old.motion_profile="classic"
	old.camera_view="side"
	old.wallpaper_rate="eco"
	old.save_to(SAVE)
	wp.care.reload_from_disk()
	check(wp.active_scene_camera()==wp.get_node("Camera3D"),"Wallpaper did not restore side viewpoint")
	check(not wp.fish_nodes[0].whole_fish_study and Engine.max_fps==30 and Engine.physics_ticks_per_second==60,"Wallpaper did not update motion/rate settings")
	old.wallpaper_rate="display"
	old.save_to(SAVE)
	wp.care.reload_from_disk()
	wp.wallpaper_bridge._on_trim(10)
	check(Engine.max_fps==30,"Memory pressure should still cap the wallpaper")
	check(wp.care.state.bond==42 and wp.care.state.pet_name=="Pearl","Care progress changed")
	wp.free()
	main.free()
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(SAVE+suffix): DirAccess.remove_absolute(SAVE+suffix)
	Engine.max_fps=120
	Engine.physics_ticks_per_second=60
	print("Motion profile / high-refresh target: HUD, rig, safe migration, shared wallpaper reload, trim cap, care preservation; failures=",failures)
	quit(1 if failures else 0)
