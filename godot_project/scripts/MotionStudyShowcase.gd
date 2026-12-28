extends SceneTree
## Isolated art/kinematics lab. Run with a graphical Godot editor/runtime:
## godot --path godot_project --script res://scripts/MotionStudyShowcase.gd
## T switches to a pond view, S switches back, B toggles baseline, 1/2 fish.
var world:Node3D
var cam:Camera3D
var fish:Node3D
var caption:Label
var top_down:=false
var baseline:=false
var shape:=0
var elapsed:=0.0
var route_index:=0
var route: Array[Vector3] = [Vector3(2.1,0,-1.25),Vector3(1.5,-0.25,2.1),Vector3(-2.0,0.12,1.6),Vector3(-1.6,0,-2.0),Vector3(1.5,-0.15,-1.9)]
func _initialize():call_deferred("start")
func start():
	if not preload("res://scripts/GusaiRigAdapter.gd").available():
		print("Motion study requires the private purchased model.");quit();return
	world=Node3D.new()
	root.add_child(world)
	var environment:=WorldEnvironment.new()
	environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR
	environment.environment.background_color=Color("102d35")
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color("b9dbdc")
	environment.environment.ambient_light_energy=0.6
	world.add_child(environment)
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-45,-35,0)
	key.light_energy=1.3
	world.add_child(key)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-100,120,0)
	fill.light_color=Color("87cce8")
	fill.light_energy=0.4
	world.add_child(fill)
	cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(cam)
	cam.current=true
	caption=Label.new()
	caption.position=Vector2(16,16)
	caption.add_theme_font_size_override("font_size",17)
	root.add_child(caption)
	spawn()
	process_frame.connect(frame)
func spawn():
	if is_instance_valid(fish):fish.free()
	fish=load("res://scenes/Fish.tscn").instantiate()
	fish.model_variant=shape
	fish.whole_fish_study=not baseline
	world.add_child(fish)
	fish.rng.seed=24601
	fish.set_swim_bounds(Vector3(-3,-0.65,-3),Vector3(3,0.65,3))
	fish.position=Vector3(-1.65,0,-1.2)
	fish.heading=Vector3.RIGHT
	fish.quaternion=Quaternion.IDENTITY
	fish.speed=0.43
	fish.next_pause=1000.0
	fish.retarget_time=1000.0
	route_index=0
	fish.wander_target=route[0]
	elapsed=0.0
	update_camera()
func update_camera():
	if top_down:
		cam.position=Vector3(0,8,0.001)
		cam.look_at(Vector3.ZERO,Vector3.FORWARD)
	else:
		cam.position=Vector3(0,1.1,9)
		cam.look_at(Vector3.ZERO)
	cam.size=6.6 if top_down else 5.3
	caption.text=("POND / TOP-DOWN" if top_down else "SIDE VIEW")+"  •  "+("v0.13" if baseline else "whole-fish study C")+"\nT: top  S: side  B: compare  1/2: model"
func frame():
	var dt:=root.get_process_delta_time()
	elapsed+=dt
	if elapsed>=3.2:
		elapsed=0.0
		route_index=(route_index+1)%route.size()
		fish.wander_target=route[route_index]
		fish.retarget_time=1000.0
	# Read exactly one edge per keypress; no application UI changes.
	if Input.is_physical_key_pressed(KEY_T) and not top_down:top_down=true;update_camera()
	if Input.is_physical_key_pressed(KEY_S) and top_down:top_down=false;update_camera()
	if Input.is_physical_key_pressed(KEY_1) and shape!=0:shape=0;spawn()
	if Input.is_physical_key_pressed(KEY_2) and shape!=1:shape=1;spawn()
	var pressed:=Input.is_physical_key_pressed(KEY_B)
	if pressed and not prior_b:baseline=not baseline;spawn()
	prior_b=pressed
var prior_b:=false
