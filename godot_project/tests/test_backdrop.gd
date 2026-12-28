extends SceneTree
const State = preload("res://scripts/PetState.gd")
const SAVE := "user://backdrop-test.json"
const IMG := "user://backdrop-test-source.png"
var failures := 0
func _initialize(): call_deferred("run")
func check(ok:bool,text:String):
	if not ok: failures+=1;push_error(text)
func run():
	var old = State.new()
	old.from_data({"version":1,"pet_name":"Pearl","bond":42,"backdrop_kind":"image","backdrop_key":"../escape"},Time.get_unix_time_from_system())
	check(old.backdrop_kind=="solid" and old.backdrop_key.is_empty(),"Invalid path accepted")
	old.save_to(SAVE)
	var image := Image.create_empty(320,640,false,Image.FORMAT_RGB8)
	image.fill(Color("3473bd"))
	image.save_png(IMG)
	var Backdrop = preload("res://scripts/AquariumBackdrop.gd")
	var jpeg = image.save_jpg_to_buffer(0.85)
	var webp = image.save_webp_to_buffer()
	check(Backdrop._source_size(jpeg, "jpg")==Vector2i(320,640),"JPEG header validation broken")
	check(Backdrop._source_size(webp, "webp")==Vector2i(320,640),"WebP header validation broken")
	var oversize := image.save_png_to_buffer()
	# Change the PNG header dimensions only: reject before attempting decode.
	oversize[16]=0;oversize[17]=1;oversize[18]=0;oversize[19]=0
	var f := FileAccess.open(IMG+".large",FileAccess.WRITE)
	f.store_buffer(oversize)
	f.close()
	check(not Backdrop.import_image(IMG+".large").ok,"Oversized PNG allocation wasn't blocked")
	DirAccess.remove_absolute(IMG+".large")
	var main=load("res://scenes/Main.tscn").instantiate()
	main.companion_save_path=SAVE
	root.add_child(main)
	await process_frame
	check(main.import_backdrop(IMG),"Valid picture rejected")
	var key: String = main.care.state.backdrop_key
	check(key.length()==64 and FileAccess.file_exists("user://backgrounds/"+key+".png"),"Private image copy missing")
	check(main.get_node("WorldEnvironment").environment.background_mode==Environment.BG_CANVAS and main.backdrop.picture.visible,"Image didn't reach background canvas")
	check(not main.import_backdrop("user://nope.png") and main.care.state.backdrop_key==key,"Bad import replaced prior image")
	main.set_backdrop_fit("contain")
	main.care._process(0.6)
	check(main.backdrop.picture.stretch_mode==TextureRect.STRETCH_KEEP_ASPECT_CENTERED,"Contain wasn't applied")
	await process_frame
	check(main.backdrop.picture.size.distance_to(root.get_visible_rect().size)<1.0,"Backdrop did not fill viewport")
	var saved := FileAccess.get_file_as_string(SAVE)
	var wp=load("res://scenes/Main.tscn").instantiate()
	wp.wallpaper_mode_override=true
	wp.companion_save_path=SAVE
	root.add_child(wp)
	await process_frame
	check(wp.backdrop.loaded_key==key and wp.backdrop.picture.visible,"Wallpaper could not load shared private image")
	check(FileAccess.get_file_as_string(SAVE)==saved,"Wallpaper overwrote care")
	main.set_backdrop_kind("solid")
	main.care._process(0.6)
	wp.care.reload_from_disk()
	check(not wp.backdrop.picture.visible and wp.get_node("WorldEnvironment").environment.background_mode==Environment.BG_COLOR,"Wallpaper didn't restore solid background")
	check(main.care.state.bond==42 and wp.care.state.bond==42,"Background changed care")
	wp.free()
	main.free()
	for path in [SAVE,SAVE+".bak",SAVE+".tmp",IMG,"user://backgrounds/"+key+".png"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	print("Backdrop import, invalid path and file guards, private copy, aspect fit, shared wallpaper refresh, care preservation; failures=",failures)
	quit(1 if failures else 0)
