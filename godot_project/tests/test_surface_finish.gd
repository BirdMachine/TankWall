extends SceneTree
const State=preload("res://scripts/PetState.gd")
const Style=preload("res://scripts/AquariumStyle.gd")
const Adapter=preload("res://scripts/GusaiRigAdapter.gd")
const SAVE="user://surface-finish-test.json"
var failures=0
func _initialize():call_deferred("run")
func check(ok:bool,why:String):
	if not ok: failures+=1;push_error(why)
func inspect(rig,expected:float):
	var seen=0
	for m in rig.materials:
		var value=m.get_shader_parameter("finish_smooth")
		if m.get_meta("eye",false):
			check(value==null or is_zero_approx(float(value)),"Eye received skin finish")
			continue
		check(is_equal_approx(float(value),expected),"Body or fin failed to receive finish")
		if expected>0:
			var coarse:Texture2D=m.get_shader_parameter("soft_albedo")
			var broad:Texture2D=m.get_shader_parameter("broad_albedo")
			check(coarse!=null and broad!=null,"Low-frequency texture unavailable")
			if coarse and broad:
				check(maxi(coarse.get_width(),coarse.get_height())<=128 and maxi(broad.get_width(),broad.get_height())<=48,"Low-res texture too big")
			seen+=1
	if expected>0: check(seen>=5,"Not enough body/fin materials")
func run():
	var st=State.new()
	st.from_data({"version":1,"bond":42},Time.get_unix_time_from_system())
	check(st.style.fish.surface_smooth==0,"Older save got new finish")
	var bad=Style.sanitize({"fish":{"surface_smooth":2.0,"surface_detail":-2.0}})
	check(bad.fish.surface_smooth==1.0 and bad.fish.surface_detail==0.0,"Finish range invalid")
	st.save_to(SAVE)
	var main=load("res://scenes/Main.tscn").instantiate()
	main.companion_save_path=SAVE
	root.add_child(main)
	await process_frame
	await process_frame
	for v in 2:
		if not Adapter.available(v):continue
		main.set_model_variant(v)
		var fish=main.fish_nodes[0]
		var a=fish.rig_adapter
		main.choose_finish("Photographic")
		inspect(a,0)
		main.choose_finish("Jewel")
		inspect(a,.94)
		check(a.soft_texture_cache.size()>=2 and a.soft_texture_cache.size()<10,"Unexpected texture cache inventory")
		var cache_size=a.soft_texture_cache.size()
		var cache_ids=[]
		for pair in a.soft_texture_cache.values():
			for texture in pair:cache_ids.append(texture.get_instance_id())
		for n in 5:main.set_style_value("fish","surface_detail",n*.1)
		main.choose_palette("Jewel teal")
		inspect(a,.94)
		var after_ids=[]
		for pair in a.soft_texture_cache.values():
			for texture in pair:after_ids.append(texture.get_instance_id())
		check(after_ids==cache_ids and a.soft_texture_cache.size()==cache_size,"Palette/slider regenerated textures")
		check(main.fish_nodes[0]==fish,"Finish reset fish animation")
		main.set_iris_preset("Jackdaw")
		for m in a.materials:
			if m.get_meta("eye",false):
				check(is_equal_approx(float(m.get_shader_parameter("iris_amount")),.92),"Finish hid iris color")
		main.choose_finish("Photographic")
		inspect(a,0)
	if Adapter.available():
		main.choose_finish("Porcelain")
		var hud=main.get_node("AeroHUD")
		hud._show_finish()
		var slider=hud.modal_body.find_child("fish_surface_smooth",true,false)
		check(slider!=null,"Surface slider missing")
		if slider:slider.value=.75
		main.care._process(.6)
		var before=FileAccess.get_file_as_string(SAVE)
		var wp=load("res://scenes/Main.tscn").instantiate()
		wp.companion_save_path=SAVE
		wp.wallpaper_mode_override=true
		root.add_child(wp)
		await process_frame
		inspect(wp.fish_nodes[0].rig_adapter,.75)
		check(before==FileAccess.get_file_as_string(SAVE),"Wallpaper overwrote save")
		main.choose_finish("Photographic")
		main.care._process(.6)
		wp.care.reload_from_disk()
		inspect(wp.fish_nodes[0].rig_adapter,0)
		wp.free()
	main.free()
	for end in ["",".bak",".tmp"]:
		if FileAccess.file_exists(SAVE+end):DirAccess.remove_absolute(SAVE+end)
	print("Surface finish: old save, ranges, eye isolation, low-res textures, cached sliders, palette, real HUD, wallpaper reload; failures=",failures)
	quit(1 if failures else 0)
