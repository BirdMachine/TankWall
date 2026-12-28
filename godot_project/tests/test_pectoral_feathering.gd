extends SceneTree
const Adapter = preload("res://scripts/GusaiRigAdapter.gd")
var failures := 0
func _initialize(): call_deferred("run")
func check(ok: bool, text: String):
	if not ok: failures+=1;push_error(text)
func run():
	for v in 2:
		if not Adapter.available(v): continue
		for feather in [false,true]:
			var f=load("res://scenes/Fish.tscn").instantiate()
			f.model_variant=v
			f.whole_fish_study=true
			root.add_child(f)
			f.set_physics_process(false)
			var a=f.rig_adapter
			a.study_fin_intent.feathered_pectorals=feather
			a.set_process(false)
			for c in a.skeleton.get_children():
				if c is SkeletonModifier3D:c.active=false
			a.animation_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			f.resting=true
			var min_angles: Array[float] = [180.0,180.0]
			var max_angles: Array[float] = [0.0,0.0]
			for i in 240:
				f._physics_process(1.0/60.0)
				a.skeleton.reset_bone_poses()
				a.animation_player.advance(1.0/60.0)
				a._process(1.0/60.0)
				a.update_pose(1.0/60.0)
				var s:Skeleton3D=a.skeleton
				for j in 2:
					var chain: Array=a.study_fin_intent.wing_chains[j]
					var r:=s.get_bone_global_pose(chain[0]).origin
					var m:=s.get_bone_global_pose(chain[1]).origin
					var t:=s.get_bone_global_pose(chain[-1]).origin
					var angle:=rad_to_deg((m-r).angle_to(t-m))
					check(is_finite(angle) and angle<70,"Pectoral ray folded or became invalid")
					if i>=60:
						min_angles[j]=minf(min_angles[j],angle)
						max_angles[j]=maxf(max_angles[j],angle)
			if feather:
				for j in 2: check(max_angles[j]-min_angles[j]>3.0,"Feathering left a rigid ray")
			print("Variant ",v," feather=",feather," min=",min_angles," max=",max_angles)
			f.free()
	print("Pectoral check: failures=",failures)
	quit(1 if failures else 0)
