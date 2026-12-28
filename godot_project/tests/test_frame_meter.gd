extends SceneTree
const State=preload("res://scripts/PetState.gd")
const SAVE="user://frame-meter-test.json"
var failures=0
func _initialize(): call_deferred("run")
func check(ok:bool,what:String):
	if not ok: failures+=1; push_error(what)
func run():
	var state=State.new()
	state.from_data({"version":1,"pet_name":"Pearl","bond":42},Time.get_unix_time_from_system())
	check(state.foreground_rate=="display" and state.wallpaper_rate=="balanced" and not state.show_frame_meter,"Unexpected migration")
	state.save_to(SAVE)
	var main=load("res://scenes/Main.tscn").instantiate()
	main.companion_save_path=SAVE
	root.add_child(main)
	await process_frame
	await process_frame
	check(not main.frame_meter.label.visible and not main.frame_meter.is_processing(),"Disabled meter consumes time")
	var hud=main.get_node("AeroHUD")
	hud._show_world()
	var foreground=hud.modal_body.find_child("choice_foreground_eco",true,false)
	check(foreground!=null,"Foreground pacing chooser missing")
	if foreground: foreground.pressed.emit()
	check(Engine.max_fps==30 and Engine.physics_ticks_per_second==60,"Foreground 30 policy not applied")
	var balanced=hud.modal_body.find_child("choice_foreground_balanced",true,false)
	if balanced: balanced.pressed.emit()
	check(Engine.max_fps==60 and Engine.physics_ticks_per_second==60,"Foreground 60 policy not applied")
	var meter=hud.modal_body.find_child("frame_meter",true,false)
	if meter: meter.button_pressed=true
	check(main.frame_meter.label.visible and main.frame_meter.label.text.contains("60 target"),"Meter wasn't enabled by HUD")
	main.set_foreground_rate("display")
	check(Engine.physics_ticks_per_second>=Engine.max_fps and Engine.max_fps>=30,"Display rate policy didn't raise simulation cadence")
	main.set_wallpaper_rate("eco")
	main.care._process(0.6)
	var saved=FileAccess.get_file_as_string(SAVE)
	var wp=load("res://scenes/Main.tscn").instantiate()
	wp.wallpaper_mode_override=true
	wp.companion_save_path=SAVE
	root.add_child(wp)
	await process_frame
	check(wp.frame_meter.label.visible and wp.frame_meter.label.text.contains("30 target"),"Wallpaper meter missing or wrong target")
	check(wp.care.state.foreground_rate=="display" and wp.care.state.wallpaper_rate=="eco","Independent frame targets collided")
	check(FileAccess.get_file_as_string(SAVE)==saved,"Meter changed care")
	main.set_frame_meter(false)
	main.care._process(.6)
	wp.care.reload_from_disk()
	check(not wp.frame_meter.label.visible and not wp.frame_meter.is_processing(),"Wallpaper meter didn't disable")
	wp.free()
	main.free()
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(SAVE+suffix):DirAccess.remove_absolute(SAVE+suffix)
	print("Foreground and wallpaper targets, optional frame meter, HUD, safe save and reload: failures=",failures)
	quit(1 if failures else 0)
