extends RefCounted
## Independent pectoral cadence and active fin recruitment. The inertial solver
## still owns fin lag and trailing; these are modest, attached target-pose edits.
var clip: Animation
var pectorals: Array[Vector2i] = []
var pectoral_time := 0.0
var tuck := 0.0
var feathered_pectorals := true
var wing_chains: Array = []
var wing_roots: Array[Vector2i] = []
var phase_clock := 0.0
var wing_base: Array = []
var yaw_effort := 0.0
func configure(s: Skeleton3D, animation: Animation) -> void:
	clip = animation
	pectorals.clear()
	wing_chains.clear()
	wing_roots.clear()
	wing_base.clear()
	for i in clip.get_track_count():
		var path := clip.track_get_path(i)
		if path.get_subname_count() == 0 or clip.track_get_type(i) != Animation.TYPE_ROTATION_3D: continue
		var name := String(path.get_subname(0))
		if "wing" not in name: continue
		var bone := s.find_bone(name)
		if bone >= 0:
			pectorals.append(Vector2i(i, bone))
			if name == "L wing" or name == "R wing":
				wing_roots.append(Vector2i(i, bone))
				var chain: Array[int] = [bone]
				var children := s.get_bone_children(bone)
				while not children.is_empty():
					var next := -1
					for candidate in children:
						if not s.get_bone_name(candidate).ends_with("wing t"):
							next = candidate
							break
					if next < 0: break
					chain.append(next)
					children = s.get_bone_children(next)
				wing_chains.append(chain)
				wing_base.append(animation.rotation_track_interpolate(i, 0.0).normalized())
func apply(s: Skeleton3D, rays: Array, dt: float, curvature: float, effort: float) -> void:
	if clip == null: return
	dt = clampf(dt, 0.0, 0.1)
	# Hovering uses the pectorals even while tail drive approaches zero.
	phase_clock += dt
	pectoral_time = fposmod(pectoral_time + dt * lerpf(0.85, 1.28, clampf(effort,0.0,1.0)), maxf(clip.length,0.001))
	for entry in pectorals:
		var value: Quaternion = clip.rotation_track_interpolate(entry.x, pectoral_time)
		s.set_bone_pose_rotation(entry.y, value.normalized())
	if feathered_pectorals:
		_feather(s, effort)
	# For long fins, lower the target fan angle before/during bends then
	# progressively redeploy. Each root remains attached to its own body joint.
	var want := smoothstep(0.12,1.40,curvature)*0.42 + clampf(effort,0.0,1.0)*0.06
	tuck = lerpf(tuck,want, 1.0-exp(-(11.0 if want>tuck else 4.0)*dt))
	for ray in rays:
		if ray.size()<2:continue # a single broad-fan joint cannot generate interior folds
		var bone:int=ray[0]
		var child:int=ray[1]
		var parent:=s.get_bone_parent(bone)
		var grand:=s.get_bone_parent(parent)
		if grand<0:continue
		var current:Vector3=s.get_bone_global_pose(child).origin-s.get_bone_global_pose(bone).origin
		var aft:Vector3=s.get_bone_global_pose(parent).origin-s.get_bone_global_pose(grand).origin
		if current.length_squared()<0.0001 or aft.length_squared()<0.0001:continue
		var frame:=s.get_bone_global_pose(parent).basis.orthonormalized()
		var a:=frame.inverse()*current.normalized()
		var b:=frame.inverse()*aft.normalized()
		var swing:=Quaternion.IDENTITY.slerp(Quaternion(a,b),tuck)
		s.set_bone_pose_rotation(bone,(swing*s.get_bone_pose_rotation(bone)).normalized())
		s.force_update_all_bone_transforms()


func _feather(s: Skeleton3D, effort: float) -> void:
	# Sample the original root motion; the stock split-tail clip barely
	# animates the remaining four ray joints. Let the ray trail its own root
	# rather than sweeping as a rigid paddle. Smooth phase differences,
	# not random per-frame jitter, keep the hover alive.
	for side in wing_roots.size():
		var entry := wing_roots[side]
		var chain: Array = wing_chains[side]
		if chain.size() < 3: continue
		var root_index := entry.y
		var side_sign := -1.0 if s.get_bone_name(root_index).begins_with("R ") else 1.0
		var turn_bias := clampf(yaw_effort * side_sign * 0.055, -0.17, 0.17)
		var time := pectoral_time + side_sign * 0.042 + 0.037 * sin(phase_clock * 1.7 + side * 1.9)
		var sampled: Quaternion = clip.rotation_track_interpolate(entry.x, fposmod(time, clip.length))
		var strength := clampf(0.93 + turn_bias + 0.05 * sin(phase_clock * 2.3 + side * 2.1), 0.76, 1.12)
		var base: Quaternion = wing_base[side]
		var current := base.slerp(sampled, strength).normalized()
		s.set_bone_pose_rotation(root_index, current)
		s.force_update_all_bone_transforms()
		var parent := s.get_bone_parent(root_index)
		var parent_frame := s.get_bone_global_pose(parent).basis.orthonormalized()
		# The mirrored right armature carries negative scale: transform vectors
		# through its basis instead of assuming an identical local axis.
		# Delay the ray at the tips, weighted continuously by distance from root.
		for j in range(1, chain.size()-1):
			var bone: int = chain[j]
			var child: int = chain[j+1]
			var portion := float(j) / float(chain.size()-1)
			var delayed: Quaternion = clip.rotation_track_interpolate(entry.x, fposmod(time - lerpf(0.055, 0.19, portion), clip.length))
			var target := base.slerp(delayed, strength).normalized()
			var lag := parent_frame * Basis(target) * Basis(current.inverse()) * parent_frame.inverse()
			var frame := s.get_bone_global_pose(bone).basis
			var ray := s.get_bone_global_pose(child).origin - s.get_bone_global_pose(bone).origin
			if ray.length_squared()<0.00001: continue
			var local := frame.inverse()*ray.normalized()
			var delayed_local := frame.inverse()*(lag*ray.normalized())
			if local.length_squared()<0.00001 or delayed_local.length_squared()<0.00001: continue
			var swing := Quaternion(local.normalized(), delayed_local.normalized())
			var angle := swing.get_angle()
			var weight := lerpf(0.28,0.48,portion)
			if angle>0.38: weight *= 0.38/angle
			s.set_bone_pose_rotation(bone, (s.get_bone_pose_rotation(bone)*Quaternion.IDENTITY.slerp(swing,weight)).normalized())
			s.force_update_all_bone_transforms()
