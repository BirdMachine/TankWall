extends SceneTree
const State=preload("res://scripts/PetState.gd")
const Adapter=preload("res://scripts/GusaiRigAdapter.gd")
const SAVE="user://eye-morph-test.json"
var failures=0
func _initialize(): call_deferred("run")
func check(ok:bool,why:String):
	if not ok: failures+=1; push_error(why)
func run():
	var st=State.new()
	var now=Time.get_unix_time_from_system()
	st.from_data({"version":1,"pet_name":"Pearl","bond":42},now)
	check(st.eye_scale==1.0,"Legacy save changed eye shape")
	st.from_data({"version":1,"eye_scale":9.0},now)
	check(is_equal_approx(st.eye_scale,1.24),"Scale not bounded")
	st.from_data({"version":1,"eye_scale":"invalid","pet_name":"Pearl","bond":42},now)
	check(st.eye_scale==1.0,"Malformed eye shape accepted")
	st.model_variant=0
	st.save_to(SAVE)
	for v in 2:
		if not Adapter.available(v):continue
		for organic in [false,true]:
			var fish=load("res://scenes/Fish.tscn").instantiate()
			fish.model_variant=v
			fish.whole_fish_study=organic
			root.add_child(fish)
			var a=fish.rig_adapter
			var s=a.skeleton
			check(a.eye_bones.size()==2,"Two independent eye joints required")
			var j=s.find_bone("Head")
			var head:Vector3=s.get_bone_global_pose(j).origin
			var centres: Array=[]
			for eye in a.eye_bones: centres.append(s.get_bone_global_pose(eye).origin)
			a.set_eye_scale(1.15)
			for n in 120:
				a._apply_eye_scale()
			s.force_update_all_bone_transforms()
			for i in a.eye_bones.size():
				var eye=a.eye_bones[i]
				check(s.get_bone_pose_scale(eye).is_equal_approx(a.eye_base_scales[i]*1.15),"Eye scale compounded or lost mirror")
				check(s.get_bone_global_pose(eye).origin.is_equal_approx(centres[i]),"Eye shifted its pivot")
			check(s.get_bone_global_pose(j).origin.is_equal_approx(head),"Eye morph moved entire head")
			a.set_eye_scale(1.0)
			for i in a.eye_bones.size():
				check(s.get_bone_pose_scale(a.eye_bones[i]).is_equal_approx(a.eye_base_scales[i]),"Original eye scale not restored")
			fish.free()
	var main=load("res://scenes/Main.tscn").instantiate()
	main.companion_save_path=SAVE
	root.add_child(main)
	await process_frame
	await process_frame
	if Adapter.available():
		var hud=main.get_node("AeroHUD")
		hud._show_fish()
		var slider=hud.modal_body.find_child("eye_scale",true,false)
		check(slider!=null,"Shape tab slider missing")
		if slider: slider.value=1.12
		check(is_equal_approx(main.care.state.eye_scale,1.12),"HUD shape preference missing")
		main.choose_palette("Sea glass")
		check(is_equal_approx(main.care.state.eye_scale,1.12),"Palette replaced morphology")
		main.set_motion_profile("fluid")
		check(is_equal_approx(main.fish_nodes[0].rig_adapter.eye_scale,1.12),"New rig lost morphology")
		main.care._process(0.6)
		var before=FileAccess.get_file_as_string(SAVE)
		var wp=load("res://scenes/Main.tscn").instantiate()
		wp.companion_save_path=SAVE
		wp.wallpaper_mode_override=true
		root.add_child(wp)
		await process_frame
		check(is_equal_approx(wp.fish_nodes[0].rig_adapter.eye_scale,1.12),"Wallpaper didn't load morphology")
		check(before==FileAccess.get_file_as_string(SAVE),"Wallpaper modified save")
		main.set_eye_scale(1.0)
		main.care._process(0.6)
		wp.care.reload_from_disk()
		check(is_equal_approx(wp.fish_nodes[0].rig_adapter.eye_scale,1.0),"Wallpaper didn't restore original morphology")
		wp.free()
	main.free()
	for end in ["",".bak",".tmp"]:
		if FileAccess.file_exists(SAVE+end):DirAccess.remove_absolute(SAVE+end)
	print("Eye morph: signed base scales, stable pivots, repeatability, HUD, swap, palette, wallpaper and migration; failures=",failures)
	quit(1 if failures else 0)
