extends SceneTree
## Long-duration simulated wallpaper behavior at balanced and high refresh.
## Deliberately manual pose stepping; a GPU callback profile is still required.
const Adapter = preload("res://scripts/GusaiRigAdapter.gd")
var failures := 0
func _initialize(): call_deferred("run")
func run():
	for variant in 2:
		if not Adapter.available(variant): continue
		for hz in [60,125]:
			var dt: float = 1.0 / float(hz)
			var f=load("res://scenes/Fish.tscn").instantiate()
			f.model_variant=variant
			f.whole_fish_study=true
			root.add_child(f)
			f.set_physics_process(false)
			f.rng.seed=1234
			f.set_swim_bounds(Vector3(-1.5,-3.1,-1.25),Vector3(1.5,3.1,1.25))
			f.brain=preload("res://scripts/FishBrain.gd").new()
			f.add_child(f.brain)
			f.brain.configure("curious",2345)
			f.retarget_time=0.0
			var a=f.rig_adapter
			a.set_process(false)
			for c in a.skeleton.get_children():
				if c is SkeletonModifier3D: c.active=false
			a.animation_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			var path:=0.0
			var max_turn:=0.0
			var max_head_error:=0.0
			var labels: Dictionary={}
			for frame in 90*hz:
				if frame==15*hz: f.set_follow_target(Vector3(-1.45,2.9,-1.19))
				if frame==23*hz: f.clear_follow_target()
				if frame==45*hz: f.resting=true
				if frame==49*hz: f.resting=false
				if frame==65*hz: f.brain.notice(Vector3(1.2,-2.2,0.8))
				var before: Vector3=f.position
				var before_q: Quaternion=f.quaternion
				f.brain._process(dt)
				f._physics_process(dt)
				a.skeleton.reset_bone_poses()
				a.animation_player.advance(dt)
				a._process(dt)
				a.update_pose(dt)
				var head: Vector3=a.skeleton.global_transform*a.skeleton.get_bone_global_pose(a.skeleton.find_bone("Head")).origin
				path+=f.position.distance_to(before)
				max_turn=maxf(max_turn,before_q.angle_to(f.quaternion)*hz)
				max_head_error=maxf(max_head_error,head.distance_to(f.position))
				labels[f.brain.state_label]=true
				if not f.position.is_finite() or not f.position.is_equal_approx(f._clamp_to_bounds(f.position)):
					failures+=1
				if not a.skeleton.get_bone_global_pose(a.skeleton.find_bone("end")).is_finite(): failures+=1
			if path<10.0 or labels.size()<3 or max_turn>20.0 or max_head_error>0.01: failures+=1
			print("Soak variant=",variant," hz=",hz," simulated=90 s length=",path," peak turn=",max_turn," head error=",max_head_error," behavior modes=",labels.size()," failures=",failures)
			f.free()
	print("Motion soak: failures=",failures)
	quit(1 if failures else 0)
