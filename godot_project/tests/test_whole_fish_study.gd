extends SceneTree
## Private motion study regression. Uses the purchased rig if installed.
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool, message:String):
	if not ok:
		failures+=1
		push_error(message)
func fish_new(variant:int):
	var fish=load("res://scenes/Fish.tscn").instantiate()
	fish.model_variant=variant
	fish.whole_fish_study=true
	root.add_child(fish)
	fish.set_physics_process(false)
	fish.rng.seed=42
	fish.next_pause=1000
	fish.rig_adapter.set_process(false)
	for c in fish.rig_adapter.skeleton.get_children():
		if c is SkeletonModifier3D:c.active=false
	fish.rig_adapter.animation_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return fish
func step(fish,dt:float):
	fish._physics_process(dt)
	var a=fish.rig_adapter
	a.skeleton.reset_bone_poses()
	a.animation_player.advance(dt)
	a._process(dt)
	var snapshot=[]
	for i in a.skeleton.get_bone_count():snapshot.append(a.skeleton.get_bone_pose(i))
	# Root stripping is expected and intentionally excludes the root; ensure
	# every other joint retains authored position and scale.
	a.update_pose(dt)
	for i in a.skeleton.get_bone_count():
		var t=a.skeleton.get_bone_pose(i)
		if i!=a.root_bone:
			check(t.origin.distance_to(snapshot[i].origin)<0.001,"Local bone translation modified")
			check(t.basis.get_scale().distance_to(snapshot[i].basis.get_scale())<0.001,"Local bone scale modified")
		check(t.is_finite(),"Non-finite posed bone")
	a.skeleton.force_update_all_bone_transforms()
	return a.skeleton
func run():
	if not preload("res://scripts/GusaiRigAdapter.gd").available():
		print("Private motion study skipped (asset absent)");quit();return
	for variant in 2:
		var angles=[]
		var reversal_times=[]
		var max_head_error:=0.0
		var min_nose_dot:=1.0
		for fps in [30,60,120]:
			var fish=fish_new(variant)
			fish.set_swim_bounds(Vector3(-6,-5,-6),Vector3(6,5,6))
			fish.position=Vector3.ZERO
			fish.heading=Vector3.RIGHT
			fish.quaternion=Quaternion.IDENTITY
			fish.speed=0.5
			fish.set_follow_target(Vector3(-4,0,-0.13))
			var a=fish.rig_adapter
			var peak:=0.0
			var turn_time:=-1.0
			for i in fps*3:
				var s:Skeleton3D=step(fish,1.0/fps)
				var h:=s.get_bone_global_pose(s.find_bone("Head")).origin
				var b:=s.get_bone_global_pose(s.find_bone("Spine")).origin
				var hip:=s.get_bone_global_pose(s.find_bone("hip")).origin
				var end:=s.get_bone_global_pose(s.find_bone("end")).origin
				peak=maxf(peak,rad_to_deg((b-h).angle_to(end-hip)))
				max_head_error=maxf(max_head_error,(s.global_transform*h).distance_to(fish.position))
				var nose:Vector3=s.global_transform.basis*(h-b)
				# Head points slightly upward in the artist's original mesh. For this
				# yaw-only test, compare horizontal travel and visible head axis.
				nose.y=0.0
				var travel:Vector3=fish.heading
				travel.y=0.0
				if travel.length()>0.01: min_nose_dot=minf(min_nose_dot,nose.normalized().dot(travel.normalized()))
				if turn_time<0 and fish.heading.dot(Vector3.LEFT)>0.95:turn_time=float(i+1)/fps
			check(peak>60 and peak<135,"Tight turn must bend actual body without folding into itself")
			check(turn_time>0 and turn_time<1.4,"Turn timing outside the study envelope")
			angles.append(peak)
			reversal_times.append(turn_time)
			fish.resting=true
			for i in fps*2:step(fish,1.0/fps)
			check(fish.speed<0.001,"Hover failed to settle")
			check(a.study_spine.drive<0.01,"Stroke drive failed to settle")
			fish.free()
		check(max_head_error<0.001,"Head pivot drift")
		check(min_nose_dot>0.90,"Rendered nose and travel direction disagree")
		check(absf(angles[0]-angles[2])<12,"Peak curvature diverges across timing")
		check(absf(reversal_times[0]-reversal_times[2])<0.12,"Turn duration diverges across timing")
		print("Whole fish variant=",variant," peak angles=",angles," reversal times=",reversal_times," head error=",max_head_error," nose dot=",min_nose_dot)
	# Production controller bounds with the optional organic turn gait.
	var clamp_error:=0.0
	var max_rotation:=0.0
	var cases:=0
	for variant in 2:
		for corner in [Vector3(1,1,1),Vector3(-1,-1,-1),Vector3.LEFT,Vector3.RIGHT,Vector3.UP,Vector3.DOWN,Vector3.FORWARD,Vector3.BACK]:
			var fish=fish_new(variant)
			fish.set_swim_bounds(Vector3(-1.2,-1.8,-0.8),Vector3(1.2,1.8,0.8))
			var wall:Vector3=corner*Vector3(1.2,1.8,0.8)
			fish.position=wall-corner.normalized()*0.06
			fish.heading=corner.normalized()
			fish.speed=fish.sprint_speed
			fish.set_follow_target(wall)
			var escaped:=false
			var prev:Quaternion=fish.quaternion
			for frame in 240:
				var before:Vector3=fish.position
				fish._physics_process(1.0/60.0)
				var expected:Vector3=before+fish.heading*fish.speed/60.0
				clamp_error=maxf(clamp_error,expected.distance_to(fish.position))
				if frame>30:max_rotation=maxf(max_rotation,prev.angle_to(fish.quaternion)*60)
				prev=fish.quaternion
				check(fish.position.is_finite() and fish.position.is_equal_approx(fish._clamp_to_bounds(fish.position)),"Invalid wall state")
				escaped=escaped or fish.position.distance_to(wall)>0.20
			check(escaped,"Wall departure failed")
			fish.free();cases+=1
	check(clamp_error<0.0001,"Unexpected displacement from bounds clamp")
	check(max_rotation<15.0,"Body frame snaps")
	print("Whole fish wall cases=",cases," clamp=",clamp_error," max rotation rate=",max_rotation," failures=",failures)
	quit(1 if failures else 0)
