extends SceneTree
const Brain=preload("res://scripts/FishBrain.gd")
const Adapter=preload("res://scripts/GusaiRigAdapter.gd")
var failures=0
func _initialize():call_deferred("run")
func check(ok:bool,why:String):
	if not ok:failures+=1;push_error(why)
func run():
	var brain=Brain.new()
	brain.configure("curious",432)
	var sign_a=brain.preferred_eye
	var phase_a=brain.stroke_offset
	brain.configure("dreamy",432)
	check(brain.preferred_eye==sign_a and is_equal_approx(brain.stroke_offset,phase_a),"Personality reset individual trait")
	brain.configure("curious",433)
	check(brain.preferred_eye!=sign_a,"Different seeds didn't vary eye-side preference")
	brain.notice(Vector3(3,0,0))
	check(brain.try_inspection(Vector3.ZERO,Vector3.RIGHT,Vector3.ONE*-4,Vector3.ONE*4,1.0).is_empty(),"Fish inspected a far ripple")
	brain._process(4.1)
	check(not brain.inspection_pending,"Interest didn't expire")
	brain.free()
	if Adapter.available():
		for v in 2:
			for hz in [30,60,120]:
				var f=load("res://scenes/Fish.tscn").instantiate()
				f.model_variant=v
				f.whole_fish_study=true
				root.add_child(f)
				f.set_physics_process(false)
				f.rng.seed=325
				f.set_swim_bounds(Vector3(-1.8,-1.7,-1.0),Vector3(1.8,1.7,1.0))
				f.position=Vector3.ZERO
				f.heading=Vector3.RIGHT
				f.quaternion=Quaternion.IDENTITY
				f.speed=.18
				f.brain=Brain.new()
				f.add_child(f.brain)
				f.brain.configure("curious",432+v)
				f.brain.notice(Vector3(.5,0,0))
				var dt=1.0/hz
				f._physics_process(dt)
				check(f.inspection_left>0 and not f.brain.inspection_pending,"Nearby ripple didn't start one-off inspection")
				var target=f.inspection_heading
				var selected=f.brain.preferred_eye
				check(signf(target.z)==-float(selected),"Didn't choose the expected side")
				var peak=0.0
				var final_dot=0.0
				var hover=false
				var count=0
				while f.inspection_left>0 and count<hz*5:
					var before=f.position
					f.brain._process(dt)
					f._physics_process(dt)
					check(f.position.is_finite() and f.position.is_equal_approx(f._clamp_to_bounds(f.position)),"Moved through tank boundary")
					if f.inspection_left>0:
						peak=maxf(peak,f.position.distance_to(before)/dt)
						final_dot=f.heading.dot(target)
						hover=hover or (f.speed<.005 and final_dot>.99)
					count+=1
				check(count<hz*5 and f.inspection_left==0.0,"Inspection never finished")
				check(hover and final_dot>.99 and peak<.25,"Inspection didn't slow and present eye")
				f._physics_process(dt)
				check(f.inspection_left==0.0,"Same stimulus repeatedly restarted")
				f.brain.notice(f.position+Vector3(.35,0,0))
				f.pivot.stage="cruise"
				f.departure_distance=0
				f._physics_process(dt)
				check(f.inspection_left>0,"New stimulus did not start")
				f.set_follow_target(Vector3(0,0,.5))
				check(f.inspection_left==0 and f.follow_active,"Follow didn't interrupt inspection")
				f.clear_follow_target()
				f.brain.notice(f.position+Vector3(.35,0,0))
				f.pivot.stage="cruise"
				f.departure_distance=0
				f._physics_process(dt)
				f.resting=true
				f._physics_process(dt)
				check(f.inspection_left==0.0,"Rest failed to cancel inspection")
				var low=1.0
				var high=0.0
				var deltas=[]
				for i in range(hz*18):
					var g=f.bout_gain(float(i)/hz,f.brain.stroke_offset)
					low=minf(low,g);high=maxf(high,g)
					check(g>=0.0 and g<=1.0,"Unbounded bout gain")
					if i>0:deltas.append(absf(g-f.bout_gain(float(i-1)/hz,f.brain.stroke_offset)))
				check(low<.05 and high>.95 and deltas.max()<.16,"Stroke/coast envelope not smooth and varied")
				print("Inspection v=",v," Hz=",hz," seconds=",float(count)/hz," final alignment=",final_dot," peak coast=",peak," side=",selected)
				f.free()
	print("Individual curiosity and natural stroke bouts, interruption and bounds; failures=",failures)
	quit(1 if failures else 0)
